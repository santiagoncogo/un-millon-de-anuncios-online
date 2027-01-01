import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'carousel_fixtures173.dart';

void main() {
  testWidgets(
    'Conserva la primera foto pendiente al retirar una anterior y la activa',
    (tester) async {
      final ads = [for (int id = 1; id <= 6; id++) product173(id)];
      await primePhotos173(ads);
      Listing? selected;
      Future<void> render(List<Listing> rows) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 350,
                height: 370,
                child: LatestCarousel(
                  items: rows,
                  detail: (ad) => selected = ad,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await render(ads);
      tester.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(2);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Producto 3').hitTestable());
      expect(selected?.id, '3');
      await render([ads[1], ads[3], ads[4], ads[5]]);
      await tester.tap(find.text('Producto 4').hitTestable());
      expect(selected?.id, '4');
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'La guía ampliada en los seis idiomas tiene más de 16 entradas locales y no duplica identificadores',
    () {
      for (final lang in ['es', 'fr', 'pt', 'en', 'zh', 'ar']) {
        final guide = welcome169(lang);
        expect(guide.index.length, greaterThan(16), reason: lang);
        expect(guide.index.map((s) => s.id).toSet().length, guide.index.length);
        for (final slide in guide.index) {
          expect(slide.title.trim(), isNotEmpty);
          expect(slide.indexTitle(lang).trim(), isNotEmpty);
          expect(slide.description.trim(), isNotEmpty);
        }
      }
    },
  );
  test(
    'Sigue con la primera pendiente al retirar varias fotos cerca del límite',
    () {
      final rows = [for (int id = 1; id <= 102; id++) product173(id)];
      final queue = ListingBatches173(rows);
      final newRows = rows
          .where((ad) => !{'2', '3', '48', '49', '50', '51'}.contains(ad.id))
          .toList();
      final cursor = queue.refreshAt(newRows, 47);
      expect(queue.current[cursor].id, '52');
      expect(queue.current.length, 50);
      expect(queue.current.map((ad) => ad.id).toSet().length, 50);
      final pending = queue.current.skip(cursor).map((ad) => ad.id).toList();
      queue.next();
      pending.addAll(queue.current.map((ad) => ad.id));
      expect(pending, [for (var id = 52; id <= 102; id++) '$id']);
    },
  );

  test(
    'Una renovación que coincide con la página de enlace conserva el turno',
    () {
      final rows = [for (int id = 1; id <= 54; id++) product173(id)];
      final queue = ListingBatches173(rows);
      expect(queue.following?.id, '51');
      final cursor = queue.refreshAt([product173(55), ...rows], 50);
      expect(queue.current[cursor].id, '51');
      expect(queue.current.map((ad) => ad.id), ['51', '52', '53', '54', '55']);
    },
  );

  test(
    'La siguiente tanda descarta las publicaciones vencidas fuera de pantalla',
    () {
      final rows = [for (int id = 1; id <= 55; id++) product173(id)];
      final queue = ListingBatches173(rows);
      rows[53].raw['expires_at'] = '2000-01-01T00:00:00Z';
      expect(queue.next(), isTrue);
      expect(queue.current.map((ad) => ad.id), ['51', '52', '53', '55']);
    },
  );

  for (final reduced in [false, true]) {
    testWidgets(
      'El vencimiento se comprueba sin avance automático, movimiento reducido = $reduced',
      (t) async {
        final until = DateTime.now().toUtc().add(const Duration(minutes: 1));
        final ad = product173(
          1,
          fields: {'expires_at': until.toIso8601String()},
        );
        final rows = [ad, if (reduced) product173(2)];
        await primePhotos173(rows);
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: SizedBox(
                  width: 350,
                  height: 370,
                  child: LatestCarousel(
                    items: rows,
                    detail: (_) => fail('caducado'),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Producto 1'), findsOneWidget);
        // A Flutter widget test advances its virtual timers independently of
        // DateTime.now. Reflect the same deadline in the catalogue fixture.
        ad.raw['expires_at'] = '2000-01-01T00:00:00Z';
        await t.pump(const Duration(seconds: 61));
        await t.pumpAndSettle();
        expect(find.text('Producto 1'), findsNothing);
        if (reduced) expect(find.text('Producto 2'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
        expect(t.takeException(), isNull);
      },
    );
  }
  test(
    'El índice ampliado respeta la configuración de Studio y evita duplicados',
    () {
      final guide = welcome169(
        'fr',
        data: {
          'schema': 1,
          'disabled': ['drafts'],
          'slides': [
            {
              'enabled': true,
              'lang': 'fr',
              'id': 'channels',
              'order': 1,
              'title': 'Installer UMA',
              'description': 'Conseils pratiques',
              'path': '/wp-admin/',
            },
          ],
        },
      );
      expect(guide.tour.single.id, 'channels');
      expect(
        guide.index.where((entry) => entry.id == 'channels'),
        hasLength(1),
      );
      expect(guide.index.first.path, '/aplicacion/');
      expect(guide.index.any((entry) => entry.id == 'drafts'), isFalse);
      expect(guide.index.any((entry) => entry.id == 'testers'), isFalse);
      expect(
        guide.index.where((entry) => entry.id == 'connection'),
        hasLength(1),
      );
    },
  );
}
