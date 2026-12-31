import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

import 'carousel_fixtures173.dart';

String cover(Listing ad) => ad.imageUrl(ad.images.first);
List<String> covers(List<Listing> batch) => batch.map(cover).toList();

void main() {
  test('50, 50 and 27 distinct photos in feed order, then restart', () {
    final items = [for (int i = 1; i <= 127; i++) product173(i)];
    final batches = ListingBatches173(items);
    final shown = <String>[];
    for (final count in [50, 50, 27]) {
      expect(batches.current, hasLength(count));
      shown.addAll(covers(batches.current));
      expect(batches.next(), isTrue);
    }
    expect(shown, covers(items));
    expect(shown.toSet(), hasLength(items.length));
    expect(covers(batches.current), covers(items.take(50).toList()));
  });

  test(
      '38 products and 88 photos: first cover of every product before second photos',
      () {
    final products = [
      for (int i = 1; i <= 38; i++) product173(i, photos: i <= 12 ? 3 : 2)
    ];
    final batches = ListingBatches173(products);
    expect(batches.current, hasLength(50));
    final first = [...batches.current];
    expect(covers(first.sublist(0, 38)), covers(products));
    expect(batches.next(), isTrue);
    expect(batches.current, hasLength(38));
    final all = [...first, ...batches.current];
    expect(covers(all), [
      for (int id = 1; id <= 38; id++) photo173(id),
      for (int id = 1; id <= 38; id++) photo173(id, 2),
      for (int id = 1; id <= 12; id++) photo173(id, 3),
    ]);
    for (final ad in all) {
      final original = products[int.parse(ad.id) - 1];
      expect(ad.images.map(ad.imageUrl),
          unorderedEquals(original.images.map(original.imageUrl)));
    }
    // Selecting a later photo must not mutate the original listing.
    expect(covers(products), [for (int id = 1; id <= 38; id++) photo173(id)]);
    expect(batches.next(), isTrue);
    expect(covers(batches.current), covers(first));
  });

  test(
      'No duplicate records or duplicate cover URLs, including across the batch boundary',
      () {
    final rows = [
      for (int i = 1; i <= 51; i++) product173(i),
      product173(3, fields: {
        'images': [
          {'url': photo173(999)}
        ]
      }),
      product173(52, fields: {
        'images': [
          {'url': photo173(1)}
        ]
      }),
      product173(53, fields: {
        'images': [
          {'url': photo173(53)},
          {'url': photo173(53)}
        ]
      }),
    ];
    final batches = ListingBatches173(rows);
    final seen = covers(batches.current);
    batches.next();
    seen.addAll(covers(batches.current));
    expect(seen, [for (int i = 1; i <= 51; i++) photo173(i), photo173(53)]);
  });

  test(
      'Only approved, live public items participate. Keep the other approved photos',
      () {
    const denied = ['draft', 'pending', 'rejected', 'expired', 'blocked'];
    final rejected = [
      for (int i = 0; i < denied.length; i++)
        product173(i + 1, fields: {'status': denied[i]}),
      product173(6, fields: {'expires_at': '2001-01-01T12:00:00Z'}),
      product173(7, fields: {'images': []}),
      product173(8, fields: {
        'images': [
          {'url': 'https://example.org/other.jpg'}
        ]
      }),
      product173(9, fields: {'url': 'https://example.org/ad/'}),
      product173(10, fields: {
        'images': [
          {'url': photo173(10), 'moderation_status': 'rejected'}
        ]
      }),
    ];
    final empty = ListingBatches173(rejected);
    expect(empty.current, isEmpty);
    expect(empty.next(), isFalse);
    final one = ListingBatches173([product173(11)]);
    expect(one.current.single.id, '11');
    expect(one.next(), isFalse);
    final item = product173(12, fields: {
      'images': [
        {'url': photo173(12), 'status': 'rejected'},
        {'url': photo173(12, 2), 'moderation_status': 'approved'},
        {'url': photo173(12, 3), 'moderation_status': 'rejected'},
        {'url': photo173(12, 4)},
      ]
    });
    final albums = ListingBatches173([...rejected, item]);
    final approved = [photo173(12, 2), photo173(12, 4)];
    expect(covers(albums.current), approved);
    for (final ad in albums.current) {
      expect(ad.images.map(ad.imageUrl), unorderedEquals(approved));
    }
    expect(albums.next(), isTrue);
  });

  test(
      'Sync keeps the active batch and avoids replay. Withdrawn products disappear immediately',
      () {
    final rows = [for (int i = 1; i <= 120; i++) product173(i)];
    final queue = ListingBatches173(rows);
    final shown = covers(queue.current);
    queue.next();
    final active = covers(queue.current);
    final fresh = product173(121);
    queue.update([fresh, ...rows]);
    expect(covers(queue.current), active);
    expect(queue.next(), isTrue);
    final rest = covers(queue.current);
    expect(rest.toSet(),
        {photo173(121), for (int i = 101; i <= 120; i++) photo173(i)});
    final cycle = [...shown, ...active, ...rest];
    expect(cycle.toSet(), hasLength(121));
    expect(cycle, hasLength(121));
    queue.update([fresh, ...rows.where((x) => x.id != '105')]);
    expect(covers(queue.current), isNot(contains(photo173(105))));
    queue.update([]);
    expect(queue.current, isEmpty);
    expect(queue.next(), isFalse);
    queue.update([fresh]);
    expect(cover(queue.current.single), photo173(121));
  });

  testWidgets(
      'Swiping to a second picture opens that product with its approved gallery',
      (t) async {
    final ad = product173(7, fields: {
      'images': [
        {'url': photo173(7)},
        {'url': photo173(7, 2), 'moderation_status': 'rejected'},
        {'url': photo173(7, 3)},
      ]
    });
    await primePhotos173([ad]);
    Listing? selected;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: SizedBox(
          width: 320,
          height: 335,
          child:
              LatestCarousel(items: [ad], detail: (item) => selected = item)),
    ))));
    final pages = find.descendant(
        of: find.byType(LatestCarousel), matching: find.byType(PageView));
    await t.drag(pages, const Offset(-270, 0));
    await t.pumpAndSettle();
    await t.tap(find.text('Producto 7'));
    expect(selected?.id, '7');
    expect(cover(selected!), photo173(7, 3));
    expect(selected!.images.map(selected!.imageUrl),
        unorderedEquals([photo173(7), photo173(7, 3)]));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'Home supplies every ad past the previous 20 item limit on phones and desktop',
      (t) async {
    final store = UmaStore()
      ..ready = true
      ..listings = [for (int i = 1; i <= 57; i++) product173(i)];
    await primePhotos173(store.listings);
    try {
      for (final size in [const Size(360, 760), const Size(1280, 800)]) {
        await t.binding.setSurfaceSize(size);
        await t.pumpWidget(MaterialApp(
            home: Scaffold(
                body: SingleChildScrollView(
                    child: Home(
                        s: store,
                        route: (_) {},
                        category: (_) {},
                        query: (_) {},
                        detail: (_) {})))));
        await t.pump();
        final hero = find.byType(LatestCarousel);
        expect(hero, findsOneWidget);
        expect(t.widget<LatestCarousel>(hero).items.map((x) => x.id),
            store.listings.map((x) => x.id));
        expect(find.descendant(of: hero, matching: find.byType(IconButton)),
            findsNothing);
        expect(
            find.descendant(
                of: hero, matching: find.text('Últimas publicaciones')),
            findsNothing);
        // The independent promotional carousel must still be navigable.
        final campaigns = find.byKey(
            ValueKey(size.width >= 870 ? 'welcome-square159' : 'squares'));
        expect(
            find.descendant(
                of: campaigns, matching: find.byIcon(Icons.chevron_right)),
            findsWidgets);
        expect(t.takeException(), isNull);
      }
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      await t.binding.setSurfaceSize(null);
      store.dispose();
    }
  });
}
