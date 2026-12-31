import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'carousel_fixtures173.dart';

Listing reviewed(int id, List<Obj> pictures, {Object? policy = true}) =>
    product173(id,
        fields: {'image_approval_required': policy, 'images': pictures});

Obj pic(int id, {String? state = 'approved', int? alias}) => {
      'id': id,
      'url': photo173(alias ?? id),
      if (state != null) 'moderation_status': state,
    };

void main() {
  test('A strict gallery never infers individual approval from publication',
      () {
    final item = reviewed(21, [
      pic(1, state: null),
      pic(2, state: 'pending'),
      pic(3, state: 'rejected'),
      pic(4, state: 'unknown'),
      {'url': photo173(5), 'moderation_status': 'approved'},
      {...pic(6), 'status': 'draft'},
      pic(7),
      {...pic(8), 'hidden': true},
      {...pic(9), 'public': false},
    ]);
    expect(item.live, isTrue);
    expect(item.images.map(item.imageUrl), [photo173(7)]);
    expect(item.withCover173(photo173(3)).images.map(item.imageUrl),
        [photo173(7)]);
    expect(ListingBatches173([item]).current.single.cover173, photo173(7));
    expect(reviewed(23, [pic(1, state: null)], policy: false).images,
        hasLength(1));
    expect(reviewed(23, [pic(1, state: null)], policy: 'bad').images, isEmpty);
  });

  test('Duplicate media cannot restore a denied URL or attachment', () {
    final x = reviewed(9, [
      pic(1),
      pic(2, alias: 1, state: 'pending'),
      pic(3),
      pic(3, alias: 8, state: 'rejected'),
      pic(4),
      {...pic(5), 'url': photo173(4) + '#copy'},
      pic(6),
    ]);
    expect(x.images.map(x.imageUrl), [photo173(4), photo173(6)]);
    final queue = ListingBatches173([
      x,
      reviewed(12, [pic(4, alias: 99), pic(7)])
    ]);
    expect(queue.current.map((e) => e.cover173),
        [photo173(4), photo173(6), photo173(7)]);
  });

  test(
      'Approved batches stay full across withdrawals, failures, refresh and wrap',
      () {
    final ads = [
      for (int i = 1; i <= 118; i++) reviewed(i, [pic(i)])
    ];
    final queue = ListingBatches173(ads);
    final first = queue.current.map((x) => x.cover173).toList();
    expect(queue.skipFailed174(photo173(14)), isTrue);
    expect(queue.current, hasLength(50));
    expect(queue.current.last.cover173, photo173(51));
    expect(queue.following?.cover173, photo173(52));
    expect(queue.next(), isTrue);
    queue.update([
      for (var ad in ads)
        if (ad.id == '60') reviewed(60, [pic(60, state: 'pending')]) else ad
    ]);
    final second = queue.current.map((x) => x.cover173).toList();
    expect(second, hasLength(50));
    expect(second, isNot(contains(photo173(60))));
    expect(
        first
            .where((x) => x != photo173(14))
            .toSet()
            .intersection(second.toSet()),
        isEmpty);
    queue.next();
    expect(queue.current, hasLength(17));
    expect(queue.following?.cover173, photo173(1));
    queue.next();
    expect(queue.current.first.cover173, photo173(1));
  });

  test('A revoked batch cannot supply a detail page or a bridging photo', () {
    final ads = [
      for (var id = 1; id <= 51; id++) reviewed(id, [pic(id)])
    ];
    final queue = ListingBatches173(ads);
    expect(queue.following?.id, '51');
    queue.update([
      for (var id = 1; id <= 51; id++)
        reviewed(id, [pic(id, state: 'rejected')])
    ]);
    expect(queue.current, isEmpty);
    expect(queue.following, isNull);
    expect(queue.next(), isFalse);
  });
}
