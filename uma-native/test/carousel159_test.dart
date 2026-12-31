import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'carousel_fixtures173.dart';

void main() {
  test('Autoplay waits for the next decoded image, even after multiple ticks', () async {
    final buffer = CarouselBuffer159();
    final frame = Completer<bool>();
    final requested = <int>[];
    Future<bool> load(int i) { requested.add(i); return frame.future; }
    buffer.stage(2, 3, load);
    expect(buffer.advance(2, 3, load), isNull);
    expect(buffer.advance(2, 3, load), isNull);
    expect(requested, [0]);
    frame.complete(true);
    await Future<void>.delayed(Duration.zero);
    expect(buffer.advance(2, 3, load), 0);
  });

  test('An older completion cannot replace the destination after a swipe or list update', () async {
    final buffer = CarouselBuffer159();
    final old = Completer<bool>();
    final current = Completer<bool>();
    buffer.stage(0, 3, (_) => old.future);
    buffer.stage(1, 3, (_) => current.future);
    old.complete(true);
    await Future<void>.delayed(Duration.zero);
    expect(buffer.advance(1, 3, (_) => current.future), isNull);
    current.complete(true);
    await Future<void>.delayed(Duration.zero);
    expect(buffer.advance(1, 3, (_) => current.future), 2);
  });

  test('A broken image waits for another tick, then stages the next candidate', () async {
    final buffer = CarouselBuffer159();
    final attempts = <int>[];
    Future<bool> load(int page) async {
      attempts.add(page);
      return page == 2;
    }
    buffer.stage(0, 3, load);
    await Future<void>.delayed(Duration.zero);
    expect(attempts, [1]);
    expect(buffer.advance(0, 3, load), isNull);
    expect(attempts, [1, 2]);
    await Future<void>.delayed(Duration.zero);
    expect(buffer.advance(0, 3, load), 2);
  });

  testWidgets('Timeout ignores a late frame and teardown cancels the pending deadline', (tester) async {
    final buffer = CarouselBuffer159();
    final slow = Completer<bool>();
    final attempts = <int>[];
    Future<bool> next(int i) { attempts.add(i); return slow.future; }
    buffer.stage(0, 3, next);
    await tester.pump(const Duration(seconds: 16));
    slow.complete(true);
    await tester.pump();
    expect(buffer.advance(0, 3, next), isNull);
    expect(attempts, [1, 2]);
    buffer.stage(1, 3, (_) => Completer<bool>().future);
    buffer.clear();
    await tester.pump();
  });

  testWidgets('Reduced motion keeps the listing still, gestures and details remain available',(tester)async{
    final rows=[for(int i=1;i<=3;i++)product173(i)];
    await primePhotos173(rows);
    String selected='';
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:MediaQuery(
      data:const MediaQueryData(disableAnimations:true),
      child:SizedBox(width:320,height:350,child:LatestCarousel(items:rows,detail:(x)=>selected=x.id)),
    ))));
    await tester.pump(const Duration(seconds:18));
    expect(find.text('Producto 1'),findsOneWidget);
    expect(find.text('Últimas publicaciones'),findsNothing);
    expect(find.byType(IconButton),findsNothing);
    for(final icon in [Icons.chevron_left,Icons.chevron_right,Icons.play_circle,Icons.pause_circle]){
      expect(find.byIcon(icon),findsNothing);
    }
    expect(find.byType(LinearProgressIndicator),findsNothing);
    expect(find.textContaining(RegExp(r'^\d+\s*/\s*\d+$')),findsNothing);
    await tester.drag(find.byType(PageView),const Offset(-280,0));
    await tester.pumpAndSettle();
    expect(find.text('Producto 2'),findsOneWidget);
    await tester.pump(const Duration(seconds:17));
    await tester.tap(find.text('Producto 2'));
    expect(selected,'2');
    await tester.drag(find.byType(PageView),const Offset(280,0));
    await tester.pumpAndSettle();
    expect(find.text('Producto 1'),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
