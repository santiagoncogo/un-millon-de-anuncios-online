import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;

void main() {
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
