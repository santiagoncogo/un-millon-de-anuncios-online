import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/account.dart';
import 'package:uma_native/main.dart' show noticeTarget157, playBanner165;

void main() {
  test('El aviso de la portada abre Google Play solo si anuncia una versión',(){
    expect(playBanner165('UMA 2.0.22 ya está en la prueba cerrada de Google Play. Pulsa Actualizar.'),isTrue);
    expect(playBanner165('¿Ya participas en la prueba de UMA? Abre Google Play y pulsa «Actualizar».'),isTrue);
    expect(playBanner165('Actualiza tu perfil de usuario.'),isFalse);
    expect(playBanner165('Horario de atención'),isFalse);
  });
  const play = 'https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app';
  const reaction = <String, dynamic>{
    'id': 'n-12',
    'context': 'Reaccion',
    'title': '<b>Nueva reacción</b>',
    'body': '  Ana\nreaccionó a tu <em>anuncio</em> Bicicleta en Malabo.  ',
    'listing': true,
    'post_id': 123,
    'read': false,
  };

  test('La primera sincronización no vuelve a anunciar la bandeja existente', () {
    expect(newNotices165([reaction], null), isEmpty);
    expect(newNotices165([reaction], {'n-12'}), isEmpty);
    expect(newNotices165([reaction], <String>{}), [reaction]);
  });

  test('Solo se notifican entradas nuevas, distintas, con texto y sin leer', () {
    final known = {'old'};
    final fresh = newNotices165([
      {'id': 'old', 'title': 'Conocida'},
      {'id': 'seen', 'title': 'Leída', 'read': true},
      {'id': 'empty', 'body': '  '},
      {'title': 'Sin identificador'},
      reaction,
      reaction,
      {'id': 98, 'body': 'Segunda novedad'},
    ], known);
    expect(fresh.map((n) => n['id']), ['n-12', 98]);
    expect(known, {'old'});
  });

  test('Una reacción muestra su descripción y abre el anuncio correcto', () {
    final native = androidNotice165(reaction);
    expect(native, {
      'id': 'n-12',
      'context': 'reaccion',
      'title': 'Nueva reacción',
      'body': 'Ana reaccionó a tu anuncio Bicicleta en Malabo.',
      'url': '/anuncios/?id=123',
    });
    expect(noticeTarget157(reaction, []), native['url']);
  });

  test('Las actualizaciones de cada canal abren solo la ficha oficial de UMA', () {
    for (final context in ['uma_play_alpha', 'uma_play_production', 'UMA_PLAY_ALPHA']) {
      for (final link in ['/aplicacion/', 'https://example.org/', '']) {
        final row = {...reaction, 'context': context, 'href': link};
        expect(androidNotice165(row)['url'], play);
        expect(noticeTarget157(row, []), play);
      }
    }
  });

  test('Se mantienen las rutas de cuenta, planes y transporte', () {
    expect(noticeTarget157({'context': 'plans'}, []), '/mis-solicitudes-planes/');
    expect(noticeTarget157({'context': 'transport_request'}, []), '/transporte/');
    expect(noticeTarget157({'context': 'other', 'href': 'https://example.org/'}, []), '/mi-cuenta/');
    expect(androidNotice165({'listing': true, 'post_id': 0})['url'], '/notificaciones/');
  });

  test('El texto largo se limita por caracteres Unicode sin romper los pares', () {
    final text = List.filled(520, '🚲').join();
    final notice = androidNotice165({'title': text, 'body': text});
    expect(notice['title']!.runes.length, 160);
    expect(notice['body']!.runes.length, 480);
    expect(notice['body']!.runes.every((r) => r == 0x1f6b2), isTrue);
  });
}
