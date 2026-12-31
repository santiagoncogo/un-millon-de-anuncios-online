import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'carousel_fixtures173.dart';
import 'detail174_test.dart' show SynchronizedCatalog;
import 'dart:async';

Listing strict(int n, {Set<int> revoked = const {}}) => product173(n, fields: {
      'image_approval_required': true,
      'images': [
        {
          'id': 5000 + n,
          'url': photo173(n, 20),
          'moderation_status': 'pending'
        },
        {
          'id': 6000 + n,
          'url': photo173(n, 21),
          'moderation_status': 'rejected'
        },
        {'id': 7000 + n, 'url': photo173(n, 22)},
        for (var k = 1; k <= (n == 99 ? 3 : 1); k++)
          {
            'id': n * 10 + k,
            'url': photo173(n, k),
            'moderation_status': revoked.contains(k) ? 'rejected' : 'approved'
          },
        {
          'id': n * 10 + 1,
          'url': photo173(n, 23),
          'moderation_status': 'approved'
        },
      ]
    });
List<Listing> feed({Set<int> removed = const {}}) => [
      product173(999, fields: {'blocked': true}),
      product173(998, fields: {'status': 'pending'}),
      for (int n = 1; n <= 99; n++)
        strict(n, revoked: removed.contains(n) ? {1} : {}),
    ];

class Api extends PublicApi {
  final old = Completer<Obj>();
  @override
  Future<Obj> get(String path, {Map<String, String>? query}) async {
    if (path.endsWith('/listings/99')) return old.future;
    throw const UmaHttpFailure171(404);
  }
}

void main() {
  testWidgets(
      '101 approved covers at normal cadence, click each, wrap once. Never show hidden, pending, duplicate, rejected or missing grants',
      (t) async {
    final ads = feed();
    await primePhotos173(ads);
    Listing? selected;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SizedBox(
                width: 350,
                height: 370,
                child: LatestCarousel(
                    items: ads, detail: (item) => selected = item)))));
    await t.pumpAndSettle();
    final seen = <String>{};
    final view = t.widget<PageView>(find.byType(PageView)).controller!;
    for (var k = 1; k <= 102; k++) {
      if (k > 1) {
        await t.pump(const Duration(seconds: 8));
        await t.pumpAndSettle(const Duration(milliseconds: 120));
      }
      final expectedId = k == 102
          ? 1
          : k >= 99
              ? 99
              : k;
      final expectedPhoto = k == 100
          ? 2
          : k == 101
              ? 3
              : 1;
      selected = null;
      final label = find.text('Producto $expectedId').hitTestable();
      expect(label, findsOneWidget, reason: 'step $k');
      final elements = find
          .descendant(
              of: find.byType(LatestCarousel), matching: find.byType(Image))
          .evaluate();
      final viewport = t.getRect(find.byType(PageView));
      final widgetPhotos = elements.where((e) {
        final box = e.findRenderObject() as RenderBox;
        return (box.localToGlobal(Offset.zero) & box.size)
            .contains(viewport.center);
      }).map((e) => e.widget as Image);
      expect(widgetPhotos, isNotEmpty);
      expect(
          widgetPhotos.any((im) => im.image
              .toString()
              .contains('product-$expectedId-$expectedPhoto.webp')),
          isTrue,
          reason: 'Visible source does not match the card at step $k');
      await t.tap(label);
      await t.pumpAndSettle();
      expect(selected?.id, expectedId.toString());
      expect(selected?.cover173, photo173(expectedId, expectedPhoto));
      final gallery = selected!.images.map(selected!.imageUrl);
      expect(gallery.first, selected!.cover173);
      expect(
          gallery,
          unorderedEquals([
            for (var p = 1; p <= (expectedId == 99 ? 3 : 1); p++)
              photo173(expectedId, p)
          ]));
      expect(seen.add(selected!.cover173!), k != 102);
      if ([1, 49, 50, 51, 52, 99, 100, 101, 102].contains(k)) {
        print(
            'Position $k, visible page ${view.page}, destination ${selected!.id}, cover ${gallery.first.split('/').last}, gallery ${gallery.length}');
      }
      expect(t.takeException(), isNull);
    }
    expect(seen, hasLength(101));
    await t.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(minutes: 4)));
  testWidgets(
      'Revoking a staged image and the active image at a batch boundary keeps the surviving queue',
      (t) async {
    var ads = feed();
    await primePhotos173(ads);
    Listing? selected;
    Future<void> render() async {
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SizedBox(
                  width: 350,
                  height: 370,
                  child: LatestCarousel(
                      items: ads, detail: (a) => selected = a)))));
      await t.pumpAndSettle();
    }

    await render();
    final pages = t.widget<PageView>(find.byType(PageView)).controller!;
    pages.jumpToPage(49);
    await t.pumpAndSettle();
    expect(find.text('Producto 50'), findsOneWidget);
    ads = feed(removed: {51});
    await render();
    expect(find.text('Producto 50'), findsOneWidget);
    await t.pump(const Duration(seconds: 8));
    await t.pumpAndSettle();
    await t.tap(find.text('Producto 52').hitTestable());
    expect(selected!.id, '52');
    ads = feed(removed: {51, 52});
    await render();
    expect(find.text('Producto 52'), findsNothing);
    await t.tap(find.text('Producto 53').hitTestable());
    expect(selected!.id, '53');
    await t.pumpWidget(const SizedBox.shrink());
    expect(t.takeException(), isNull);
  });
  testWidgets(
      'Revoked gallery cover cannot be restored after slow detail response',
      (t) async {
    final original = strict(99);
    final api = Api();
    final store = SynchronizedCatalog(api)
      ..online = true
      ..listings = [original];
    await primePhotos173([original]);
    await t.pumpWidget(MaterialApp(
        home: Detail(s: store, item: original.withCover173(photo173(99, 3)))));
    await t.pump();
    final gallery = find.byType(ListingGallery157);
    expect(t.widget<ListingGallery157>(gallery).item.images, hasLength(3));
    store.replace([
      strict(99, revoked: {3})
    ]);
    api.old.complete({'data': original.raw});
    await t.pumpAndSettle();
    final now = t.widget<ListingGallery157>(gallery).item;
    expect(now.images.map(now.imageUrl), [photo173(99), photo173(99, 2)]);
    store.replace([]);
    await t.pumpAndSettle();
    expect(gallery, findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    store.dispose();
    expect(t.takeException(), isNull);
  });
}
