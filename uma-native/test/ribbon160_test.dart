import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

void main() {
  testWidgets('Connection, time and date stay legible in all six languages', (t) async {
    final s = UmaStore();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1024, 768);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    Future<void> show(String lang) async {
      await t.pumpWidget(MaterialApp(
        locale: Locale(lang),
        supportedLocales: [Locale(lang)],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: UmaLocaleScope(lang: lang, child: Scaffold(body: StatusRibbon(s: s))),
      ));
      await t.pumpAndSettle();
    }
    try {
      for (final lang in ['es','fr','en','pt','zh','ar']) {
        s.online = true;
        await show(lang);
        expect(find.byIcon(Icons.wifi), findsOneWidget);
        final status = find.text(umaTranslate(lang, 'Conectado'));
        expect(t.widget<Text>(status).style!.fontSize, greaterThanOrEqualTo(16));
        final icon = t.getCenter(find.byIcon(Icons.wifi));
        final text = t.getRect(status);
        final gap = lang == 'ar' ? icon.dx - text.right : text.left - icon.dx;
        expect(gap, inInclusiveRange(0, 20));
        expect(find.textContaining(RegExp(r'\d\d:\d\d:\d\d')), findsOneWidget);
        expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget);
        s.online = false;
        await show(lang);
        expect(find.byIcon(Icons.wifi_off), findsOneWidget);
        expect(find.text(umaTranslate(lang, 'Sin conexión')), findsOneWidget);
        expect(t.takeException(), isNull);
      }
      s.loading = true;
      await show('es');
      expect(find.text('Actualizando'), findsOneWidget);
      t.view.physicalSize = const Size(390, 844);
      await t.pumpAndSettle();
      expect(find.text('Actualizando'), findsNothing);
      expect(find.byTooltip('Actualizando'), findsOneWidget);
      expect(t.getSize(find.byKey(const Key('status-ribbon'))).height, 27);
      expect(t.takeException(), isNull);
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      s.dispose();
    }
  });
}
