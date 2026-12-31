import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'carousel_fixtures173.dart';

class PendingDetail extends PublicApi {
  final pending = Completer<Obj>();
  @override
  Future<Obj> get(String path, {Map<String, String>? query}) async {
    if (path == '/wp-json/uma/v1/listings/7') return pending.future;
    throw const UmaHttpFailure171(404);
  }
}

class SynchronizedCatalog extends UmaStore {
  SynchronizedCatalog(PublicApi api) : super(api: api);
  void replace(List<Listing> items) {
    listings = items;
    notifyListeners();
  }
}

void main() {
  final original = product173(7, photos: 2);
  for (final code in [403, 404, 410, 200]) {
    testWidgets(
        'Product detail honors a withdrawal before a delayed HTTP $code',
        (tester) async {
      final api = PendingDetail();
      final store = SynchronizedCatalog(api)
        ..online = true
        ..listings = [original];
      await primePhotos173([original]);
      await tester.pumpWidget(MaterialApp(
          home: Detail(s: store, item: original.withCover173(photo173(7)))));
      await tester.pump();
      final gallery = find.byType(ListingGallery157);
      expect(gallery, findsOneWidget);
      if (code == 200) {
        final now = product173(7, fields: {
          'images': [
            {'url': photo173(7), 'moderation_status': 'rejected'},
            {'url': photo173(7, 2)}
          ]
        });
        store.replace([now]);
        api.pending.complete({'data': original.raw});
        await tester.pumpAndSettle();
        final item = tester.widget<ListingGallery157>(gallery).item;
        expect(item.images.map(item.imageUrl), [photo173(7, 2)]);
        store.replace([]);
      } else {
        api.pending.completeError(UmaHttpFailure171(code));
      }
      await tester.pumpAndSettle();
      expect(gallery, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
    });
  }
}
