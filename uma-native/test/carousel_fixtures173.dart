import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/model.dart';

String photo173(int id, [int n = 1]) =>
    '$root/wp-content/uploads/2026/12/product-$id-$n.webp';
Listing product173(int id, {int photos = 1, Obj fields = const {}}) => Listing({
      'id': id,
      'title': 'Producto $id',
      'status': 'publish',
      'url': '$root/anuncio/$id/',
      'images': [
        for (int n = 1; n <= photos; n++) {'url': photo173(id, n)}
      ],
      'price': 500,
      'location': {'city': 'Malabo'},
      ...fields,
    });

// Prime the real providers without invoking the native cache or any network.
// The hero uses the original, the recent items grid uses a resized provider.
Future<void> primePhotos173(Iterable<Listing> listings) async {
  final cache = PaintingBinding.instance.imageCache;
  final keys = <Object>{};
  for (final ad in listings) {
    for (final photo in ad.images) {
      final provider = CachedNetworkImageProvider(ad.imageUrl(photo));
      for (final candidate in <ImageProvider>[
        provider,
        ResizeImage(provider, width: 450)
      ]) {
        final key = await candidate.obtainKey(ImageConfiguration.empty);
        if (!keys.add(key)) continue;
        cache.putIfAbsent(key, () {
          final recorder = ui.PictureRecorder();
          ui.Canvas(recorder).drawColor(Colors.green, BlendMode.src);
          final picture = recorder.endRecording();
          final image = picture.toImageSync(16, 16);
          picture.dispose();
          return OneFrameImageStreamCompleter(
              SynchronousFuture(ImageInfo(image: image)));
        });
      }
    }
  }
  addTearDown(() {
    for (final key in keys) {
      cache.evict(key);
    }
  });
}
