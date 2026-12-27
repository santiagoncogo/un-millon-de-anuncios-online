import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;

void main() {
  test('Formularios, catálogos y notificaciones traducen etiquetas sin cambiar identificadores', () {
    for (final lang in ['fr','en','pt','zh','ar']) {
      for (final source in ['Buscar','No se pudo completar la comprobación.',
        'Usuario o contraseña incorrectos.','Plazas no válidas','Cambio de aceite',
        'Solicitud n.º 983 registrada en UMA. Consulta su estado en Mi cuenta.']) {
        expect(umaTranslate(lang,source),isNot(source),reason:'$lang  $source');
      }
      expect(umaTranslate(lang,'Ficha n.º 502 recibida. Está pendiente de revisión.'),contains('502'));
      expect(umaTranslate(lang,'Registro n.º 121 recibido. Estado: pendiente de revisión.'),contains('121'));
      expect(umaTranslate(lang,'ABC91345E7AF'),'ABC91345E7AF');
      expect(umaTranslate(lang,'Mi negocio en Malabo'),'Mi negocio en Malabo');
    }
    expect(umaTranslate('en','Canal de avisos: Habilitado'),'Alert channel: Enabled');
    expect(umaTranslate('en','Última recepción: 11:34 · Canal bloqueado'),'Last received: 11:34 · Channel blocked');
    expect(umaTranslate('en','Ver anuncios: Vehículos'),startsWith('View ads: '));
    expect(umaTranslate('es','Canal de avisos: Habilitado'),'Canal de avisos: Habilitado');
  });

  test('Localiza etiquetas, respeta los campos obligatorios y los textos desconocidos', () {
    expect(umaTranslate('en', 'Transporte y movilidad'), 'Transport and mobility');
    expect(umaTranslate('en', 'Precio *'), 'Price *');
    expect(umaTranslate('es', 'Precio *'), 'Precio *');
    expect(umaTranslate('ar', 'Pasajeros'), 'الركاب');
    expect(umaTranslate('de', 'Pasajeros'), 'Pasajeros');
    const text = 'Anuncio personal de transporte en Malabo';
    expect(umaTranslate('ar', text), text);
  });
  testWidgets('Las seis lenguas cambian en pantalla y solo el árabe activa RTL', (tester) async {
    const languages = ['es','fr','en','pt','zh','ar','es'];
    const labels = ['Pasajeros','Passagers','Passengers','Passageiros','乘客','الركاب','Pasajeros'];
    for (int i = 0; i < languages.length; i++) {
      final lang = languages[i];
      await tester.pumpWidget(MaterialApp(
        locale: Locale(lang),
        supportedLocales: const [Locale('es'),Locale('fr'),Locale('en'),Locale('pt'),Locale('zh'),Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (c, child) => UmaLocaleScope(lang: lang, child: child!),
        home: const Scaffold(body: UmaLabel('Pasajeros')),
      ));
      await tester.pumpAndSettle();
      expect(find.text(labels[i]), findsOneWidget);
      expect(Directionality.of(tester.element(find.byType(UmaLabel))),
        lang == 'ar' ? TextDirection.rtl : TextDirection.ltr);
    }
  });
}
