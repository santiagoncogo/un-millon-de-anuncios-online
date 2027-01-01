// Prueba local del cliente de anuncios. No crea sesiones ni publica en WordPress.
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uma_native/account.dart';

// Se simula una sesión ya autenticada. El formulario y las credenciales están
// fuera del alcance. La serialización HTTP sigue usando el AccountApi de UMA.
class _CuentaFicticia extends AccountSession {
  _CuentaFicticia(http.Client client) : super(api: AccountApi(client)) {
    profile = {'id': 13};
  }

  @override
  bool get connected => true;

  @override
  Future<Json> call(String method, String path,
      {Json? body,
      Map<String, String>? query,
      Map<String, List<MediaAttachment>>? files}) {
    return api.send(method, path, body: body, query: query, files: files);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('175 | Acuse perdido: 1 POST, reenvío bloqueado y 1 GET con el mismo UUID',
      () async {
    FlutterSecureStorage.setMockInitialValues({});
    const storageKey = 'uma.native.pending.v2.13';
    const titulo = 'Anuncio ficticio 175';
    const campos = <String, dynamic>{'title': titulo};
    const adjuntos = <String, List<MediaAttachment>>{};
    final historial = <String>[];
    final registros = <String, Json>{};
    String? formulario;
    String? tipo;
    int? bytesConsulta;
    Future<http.Response> servidor(http.Request req) async {
      final ruta = req.url.path;
      historial.add('${req.method} $ruta');
      final uuid = req.url.pathSegments.last;
      if (req.method == 'POST') {
        tipo = req.headers['content-type'];
        formulario = utf8.decode(req.bodyBytes);
        // El servidor alcanza a registrar el anuncio. El cliente pierde el acuse.
        registros[uuid] = {
          'uuid': uuid, 'owner': 13, 'actor': 13,
          'state': 'received', 'post_id': 9001,
        };
        throw http.ClientException('Acuse perdido en la conexión simulada');
      }
      if (req.method == 'GET' && registros.containsKey(uuid)) {
        bytesConsulta = req.bodyBytes.length;
        return http.Response(jsonEncode(registros[uuid]), 200);
      }
      return http.Response('{}', 404);
    }

    final primero = _CuentaFicticia(MockClient(servidor));
    try {
      await expectLater(primero.submit(campos, adjuntos),
          throwsA(isA<http.ClientException>()));
      expect(primero.pending['state'], 'unknown');
      expect(primero.listingRevision, 0);
      expect(primero.status, contains('Envío sin confirmación'));
      expect(tipo, startsWith('multipart/form-data'));
      expect(formulario, contains(titulo));
    } finally {
      primero.dispose();
    }

    // Una instancia nueva descarta el estado en memoria. Solo persiste la
    // copia del almacenamiento protegido simulado del mismo titular.
    final recuperada = _CuentaFicticia(MockClient(servidor));
    addTearDown(recuperada.dispose);
    Future<Json> leerRecibo() async => mapOf(jsonDecode(
        (await recuperada.storage.read(key: storageKey))!));
    final guardado = await leerRecibo();
    expect(guardado['state'], 'unknown');
    expect(guardado['owner'], '13');
    final id = guardado['uuid'] as String;
    expect(id, matches(RegExp(
        r'^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$')));
    final ruta = '/wp-json/uma-windows/v1/submissions/$id';
    expect(historial, ['POST $ruta']);
    expect(registros.keys, [id]);
    expect(recuperada.pending, isEmpty);
    await expectLater(recuperada.submit(campos, adjuntos), throwsStateError);
    expect(historial, ['POST $ruta']);
    expect(recuperada.pending['uuid'], id);

    await recuperada.checkReceipt();
    expect(historial, ['POST $ruta', 'GET $ruta']);
    expect(bytesConsulta, 0);
    expect(registros.length, 1);
    expect(recuperada.pending['uuid'], id);
    expect(recuperada.pending['state'], 'received');
    expect(recuperada.pending['post_id'], 9001);
    expect(recuperada.listingRevision, 1);
    expect(await leerRecibo(), recuperada.pending);
  });
}
