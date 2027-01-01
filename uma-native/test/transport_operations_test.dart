import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:uma_native/account.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

// In-memory contract double. No production services, users, GPS or messages.
class _Member extends AccountSession {
  _Member() {
    profile = {'id': 14, 'name': 'Perfil de laboratorio'};
  }
  @override
  bool get connected => true;
  int serverOwner = 14;
  bool unavailable = false;
  bool rejected = false;
  String state = 'proposed';
  final writes = <Obj>[];
  final paths = <String>[];
  Completer<Json>? pendingPosition;
  @override
  Future<void> refresh() async {}
  @override
  Future<Json> call(String method, String path,
      {Json? body,
      Map<String, String>? query,
      Map<String, List<MediaAttachment>>? files}) async {
    paths.add(path);
    if (method == 'GET') {
      if (path != transportOperationsPath)
        throw StateError('Lectura inesperada');
      if (unavailable) throw const ApiFailure(503);
      return {
        'schema': 1,
        'owner': serverOwner,
        'can_join': true,
        'driver_id': 23,
        'vehicles': [
          {
            'id': 71,
            'role': 'owner',
            'title': 'Vehículo de laboratorio',
            'status': 'publish',
            'company_id': 15,
            'availability': 'Disponible',
            'actions': ['invite', 'position', 'withdraw', 'availability']
          },
          {
            'id': 72,
            'role': 'driver',
            'title': 'Vehículo asignado',
            'status': 'publish',
            'company_id': 91,
            'availability': 'Disponible',
            'actions': ['leave']
          }
        ],
        'requests': [
          {
            'id': 42,
            'role': 'passenger',
            'title': 'Trayecto de laboratorio',
            'status': state,
            'price_xaf': 1050,
            'eta_minutes': 16,
            'capacity': '2 plazas',
            'conditions': 'Pago al terminar',
            'actions': state == 'proposed' ? ['accept', 'reject'] : []
          }
        ]
      };
    }
    if (method != 'POST' || body == null || query != null)
      throw StateError('Escritura no autorizada');
    writes.add({...body});
    if (unavailable) throw const ApiFailure(503);
    if (path.endsWith('/transport/request'))
      return {'id': 518, 'status': 'new'};
    if (path != transportOperationsPath) throw StateError('Ruta no autorizada');
    if (rejected) return {'success': true};
    switch (body['action']) {
      case 'accept':
        state = 'accepted';
        return {
          'ok': true,
          'action': 'accept',
          'request_id': 42,
          'status': state
        };
      case 'position':
        if (pendingPosition != null && body['active'] == true)
          return pendingPosition!.future;
        return {
          'ok': true,
          'action': 'position',
          'transport_id': 71,
          'active': body['active']
        };
      case 'join':
        return {'ok': true, 'action': 'join', 'transport_id': 71};
      case 'withdraw':
        return {'ok': true, 'action': 'withdraw', 'transport_id': 71};
      default:
        throw StateError('Acción inesperada');
    }
  }
}

class _Store extends UmaStore {
  _Store(_Member account) : super(account: account);
  @override
  Future<void> refreshTransport() async {}
}

Listing _service(String state) => Listing({
      'title': 'Servicio de laboratorio',
      'url':
          'https://unmillondeanuncios.online/transporte/servicio/laboratorio/',
      'id': 71,
      'status': 'publish',
      'transport_service': true,
      'availability': state
    });
Position _point({double accuracy = 12}) => Position(
    latitude: 1,
    longitude: 1,
    timestamp: DateTime.now(),
    accuracy: accuracy,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 5,
    speedAccuracy: 1);
Widget _gps(_Member a, Future<Position> Function(bool) reader) => MaterialApp(
    home: DriverLocation(
        account: a,
        owner: '14',
        generation: a.sessionRevision,
        transportId: 71,
        title: 'Vehículo de laboratorio',
        available: true,
        readPosition: reader));
Future<void> hit(WidgetTester t, String text) async {
  final f = find.text(text);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test('Solo las dos operaciones privadas se permiten en la ruta exacta', () {
    for (final method in ['GET', 'POST']) {
      expect(allowedPrivate(transportOperationsPath, method), isTrue);
    }
    for (final method in ['PUT', 'DELETE', 'PATCH', 'post']) {
      expect(allowedPrivate(transportOperationsPath, method), isFalse);
    }
    expect(allowedPrivate('$transportOperationsPath/', 'GET'), isFalse);
    expect(
        allowedPrivate('$transportOperationsPath?code=demo', 'POST'), isFalse);
  });
  test(
      'GPS exige una fecha, una disponibilidad afirmativa y el punto más reciente',
      () {
    final now = DateTime.utc(2027), ts = now.millisecondsSinceEpoch ~/ 1000;
    Obj row(double d, int age) =>
        {'id': 71, 'latitude': 1 + d, 'longitude': 1, 'seen': ts - age};
    List<Obj> nearby(List<Obj> rows, [String state = 'Disponible']) =>
        nearbyProviders(rows, [_service(state)], 1, 1, .25, now: now);
    expect(nearby([row(.0005, 10)..remove('seen')]), isEmpty);
    expect(nearby([row(.0005, 120)]), isEmpty);
    expect(nearby([row(.0005, -6)]), isEmpty);
    expect(nearby([row(.0005, 5)], ''), isEmpty);
    expect(nearby([row(.0005, 5)], 'En servicio'), isEmpty);
    expect(nearby([row(.0005, 10), row(.01, 5)]), isEmpty);
    expect(nearby([row(.01, 5), row(.0005, 10)]), isEmpty);
    expect(nearby([row(.0005, 10), row(.0001, 5)]).single['seen'], ts - 5);
  });
  test('No basta success para confirmar GPS, propuesta o asignación', () {
    expect(legacyPositionReceipt({'success': true}, 71, true), isFalse);
    expect(
        legacyPositionReceipt({
          'success': true,
          'data': {'active': false, 'id': 71}
        }, 71, true),
        isFalse);
    expect(
        legacyPositionReceipt({'active': true, 'id': 72}, 71, true), isFalse);
    expect(
        legacyPositionReceipt({'active': false, 'id': 71}, 71, false), isTrue);
    final body = {'action': 'position', 'transport_id': 71, 'active': true};
    expect(transportReceipt(body, {'ok': true, ...body, 'active': false}),
        isFalse);
    expect(transportReceipt(body, {'ok': true, ...body}), isTrue);
    final accept = {'action': 'accept', 'request_id': 42};
    expect(
        transportReceipt(accept, {'ok': true, ...accept, 'status': 'proposed'}),
        isFalse);
    expect(
        transportReceipt(accept,
            {'ok': true, ...accept, 'status': 'accepted', 'request_id': 24}),
        isFalse);
    expect(
        transportReceipt(accept, {'ok': true, ...accept, 'status': 'accepted'}),
        isTrue);
    final join = {'action': 'join', 'code': '71-ABCDEF0123456789'};
    expect(
        transportReceipt(
            join, {'ok': true, 'action': 'join', 'transport_id': 72}),
        isFalse);
    expect(
        transportReceipt(
            join, {'ok': true, 'action': 'join', 'transport_id': 71}),
        isTrue);
  });
  test('La localidad se valida con su padre y no se duplica', () {
    const valid = {'name': 'Municipio', 'parent_id': 4, 'id': 6};
    expect(
        transportLocations([
          valid,
          valid,
          {...valid, 'id': 7, 'parent_id': 1},
          {...valid, 'id': 0},
          {...valid, 'id': 9, 'name': ''}
        ], '4'),
        [valid]);
  });
  test(
      'Solicitud valida teléfono, ruta, carga y mantiene separados los datos de pasajeros',
      () {
    for (final field in ['origin', 'destination', 'capacity', 'phone']) {
      expect(transportRequestError(field, '  ', cargo: false), isNotNull);
    }
    expect(transportRequestError('phone', '------', cargo: false), isNotNull);
    expect(transportRequestError('budget', '-500', cargo: false), isNotNull);
    expect(transportRequestError('capacity', '0', cargo: false), isNotNull);
    expect(transportRequestError('capacity', '450 kg', cargo: true), isNull);
    expect(transportRequestError('goods', '', cargo: true), isNotNull);
    const details = {
      'description': 'Solicitud de laboratorio',
      'time': '10:25',
      'delivery': 'Entrega privada'
    };
    expect(transportDescription(details, cargo: false),
        isNot(contains('Entrega privada')));
    expect(transportDescription(details, cargo: true),
        contains('Entrega privada'));
    expect(transportDescription(details, cargo: true), contains('10:25'));
  });
  test('Frecuencia más alta cuando hay movimiento y buena precisión', () {
    expect(transportHeartbeat(8, 14).inSeconds, 20);
    expect(transportHeartbeat(1, 14).inSeconds, 30);
    expect(transportHeartbeat(0, 14).inSeconds, 55);
    expect(transportHeartbeat(8, 80).inSeconds, 45);
  });
  testWidgets('Una cuenta distinta no puede recibir los registros de otra',
      (t) async {
    final account = _Member()..serverOwner = 88;
    final s = _Store(account);
    addTearDown(s.dispose);
    await t.pumpWidget(MaterialApp(home: TransportCenter(s: s)));
    await t.pumpAndSettle();
    expect(find.text('Vehículo de laboratorio'), findsNothing);
    expect(find.textContaining('No se pudo consultar'), findsOneWidget);
    expect(account.writes, isEmpty);
  });
  testWidgets('Flota excluye asignaciones ajenas y borra al cambiar la sesión',
      (t) async {
    final account = _Member();
    final s = _Store(account);
    addTearDown(s.dispose);
    await t.pumpWidget(
        MaterialApp(home: TransportCenter(s: s, initial: 'Mi flota')));
    await t.pumpAndSettle();
    expect(find.text('Vehículo de laboratorio'), findsOneWidget);
    expect(find.text('Vehículo asignado'), findsNothing);
    expect(find.text('Editar y enviar a revisión'), findsNothing);
    account.profile = {'id': 88};
    account.changed();
    await t.pumpAndSettle();
    expect(find.text('Vehículo de laboratorio'), findsNothing);
    expect(find.text('Invitar conductor'), findsNothing);
    expect(account.writes, isEmpty);
  });
  testWidgets(
      'Solo se acepta una propuesta tras confirmar y recargar del servidor',
      (t) async {
    final account = _Member();
    final s = _Store(account);
    addTearDown(s.dispose);
    await t.pumpWidget(
        MaterialApp(home: TransportCenter(s: s, initial: 'Mis solicitudes')));
    await t.pumpAndSettle();
    await hit(t, 'Aceptar propuesta');
    expect(account.writes, isEmpty);
    await hit(t, 'Confirmar');
    expect(account.writes.single, {'request_id': 42, 'action': 'accept'});
    expect(account.paths.length, 3);
    expect(find.textContaining('Aceptada'), findsOneWidget);
    expect(find.text('Aceptar propuesta'), findsNothing);
    expect(t.takeException(), isNull);
  });
  testWidgets('Error 503 retira datos anteriores y no simula una lista vacía',
      (t) async {
    final account = _Member();
    final s = _Store(account);
    addTearDown(s.dispose);
    await t.pumpWidget(MaterialApp(home: TransportCenter(s: s)));
    await t.pumpAndSettle();
    account.unavailable = true;
    await t.tap(find.byTooltip('Actualizar'));
    await t.pumpAndSettle();
    expect(find.textContaining('HTTP 503'), findsOneWidget);
    expect(find.text('Vehículo de laboratorio'), findsNothing);
    expect(find.textContaining('No hay registros'), findsNothing);
  });
  testWidgets(
      'GPS simulado exige consentimiento y se detiene al pasar a segundo plano',
      (t) async {
    final account = _Member();
    addTearDown(account.dispose);
    final asks = <bool>[];
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpWidget(_gps(account, (ask) async {
      asks.add(ask);
      return _point();
    }));
    await t.pumpAndSettle();
    expect(asks, isEmpty);
    expect(account.writes, isEmpty);
    await hit(t, 'Acepto y activo el GPS');
    expect(asks, [true]);
    expect(account.writes.single['active'], isTrue);
    await t.pump(const Duration(seconds: 21));
    await t.pump();
    expect(asks, [true, false]);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    await t.pump();
    final session = account.writes.first['session'];
    expect(session, isNotNull);
    expect(session, hasLength(36));
    expect(account.writes.first['begin'], isTrue);
    expect(account.writes[1]['begin'], isFalse);
    expect(account.writes[1]['session'], session);
    expect(account.writes.last, {
      'action': 'position',
      'transport_id': 71,
      'active': false,
      'consent': false,
      'session': session
    });
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump(const Duration(seconds: 65));
    expect(asks, [true, false]);
    expect(account.writes, hasLength(3));
  });
  testWidgets('GPS no transmite una posición de precisión insuficiente',
      (t) async {
    final account = _Member();
    addTearDown(account.dispose);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpWidget(_gps(account, (_) async => _point(accuracy: 200)));
    await hit(t, 'Acepto y activo el GPS');
    expect(account.writes, isEmpty);
    expect(find.textContaining('No se confirmó la posición'), findsOneWidget);
  });
  testWidgets('Retirada GPS espera al envío pendiente y nunca reactiva',
      (t) async {
    final account = _Member()..pendingPosition = Completer<Json>();
    addTearDown(account.dispose);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpWidget(_gps(account, (_) async => _point()));
    await hit(t, 'Acepto y activo el GPS');
    await hit(t, 'Detener y retirar ubicación');
    expect(account.writes, hasLength(1));
    account.pendingPosition!.complete(
        {'ok': true, 'action': 'position', 'transport_id': 71, 'active': true});
    await t.pump();
    await t.pump(const Duration(seconds: 65));
    await t.pumpAndSettle();
    expect(account.writes.map((e) => e['active']), [true, false]);
    expect(find.textContaining('UMA confirmó la retirada'), findsOneWidget);
  });
  testWidgets('Un acuse incompleto no confirma la propuesta', (t) async {
    final account = _Member()..rejected = true;
    final s = _Store(account);
    addTearDown(s.dispose);
    await t.pumpWidget(
        MaterialApp(home: TransportCenter(s: s, initial: 'Mis solicitudes')));
    await t.pumpAndSettle();
    await hit(t, 'Aceptar propuesta');
    await hit(t, 'Confirmar');
    expect(account.writes, hasLength(1));
    expect(find.textContaining('No se confirmó'), findsOneWidget);
    expect(find.textContaining('Cambio confirmado'), findsNothing);
    expect(find.textContaining('Aceptada'), findsNothing);
  });
  testWidgets(
      'Código de invitación solo por POST y se borra de la vista después de usarlo',
      (t) async {
    final account = _Member();
    final s = _Store(account);
    addTearDown(s.dispose);
    await t.pumpWidget(MaterialApp(home: TransportCenter(s: s)));
    await t.pumpAndSettle();
    await hit(t, 'Aceptar invitación');
    await t.enterText(find.byType(TextFormField), 'incorrecto');
    await hit(t, 'Confirmar');
    expect(account.writes, isEmpty);
    await t.enterText(find.byType(TextFormField), '71-abcdef0123456789');
    await hit(t, 'Confirmar');
    expect(account.writes.single,
        {'action': 'join', 'code': '71-ABCDEF0123456789'});
    expect(account.paths.every((p) => p == transportOperationsPath), isTrue);
    expect(find.byType(TextFormField), findsNothing);
  });
  testWidgets(
      'Solicitud privada exige consentimiento y mantiene el UUID al reintentar',
      (t) async {
    final account = _Member();
    final s = _Store(account);
    addTearDown(s.dispose);
    await t.pumpWidget(MaterialApp(
        home: TransportRequestPage(
            s: s,
            origin: 'Salida lab',
            destination: 'Destino lab',
            transportId: 71)));
    await t.pumpAndSettle();
    final phone = find.byKey(const ValueKey('trip-phone'));
    await t.ensureVisible(phone);
    await t.enterText(phone, '+240 000 000 000');
    final desc = find.byKey(const ValueKey('trip-description'));
    await t.ensureVisible(desc);
    await t.enterText(desc, 'Prueba local');
    await t.pumpAndSettle();
    expect(account.writes, isEmpty);
    final consent = find.byType(Checkbox);
    await t.ensureVisible(consent);
    await t.pumpAndSettle();
    await t.tap(consent);
    await t.pumpAndSettle();
    account.unavailable = true;
    await hit(t, 'Registrar solicitud');
    expect(account.writes, hasLength(1));
    expect(find.textContaining('HTTP 503'), findsOneWidget);
    account.unavailable = false;
    await hit(t, 'Registrar solicitud');
    expect(account.writes.last['uuid'], account.writes.first['uuid']);
    expect(account.writes.last['transport_id'], 71);
    expect(account.writes.last['consent'], isTrue);
    expect(find.textContaining('Solicitud n.º 518'), findsOneWidget);
  });
}
