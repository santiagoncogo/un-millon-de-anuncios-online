import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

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

  testWidgets('Pause and reduced motion keep the visible listing clickable', (tester) async {
    String selected = '';
    Widget page(bool reduced) => MaterialApp(home: Scaffold(body: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: SizedBox(width: 320, height: 350, child: LatestCarousel(
        items: [for (int i=1; i<=3; i++) Listing({'id':i,'title':'Listing $i'})],
        detail: (item) => selected=item.id,
      )),
    )));
    await tester.pumpWidget(page(false));
    await tester.tap(find.byIcon(Icons.pause_circle));
    await tester.pump();
    await tester.pump(const Duration(seconds: 9));
    expect(find.text('Listing 1'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Listing 3'));
    expect(selected, '3');
    await tester.tap(find.byIcon(Icons.play_circle));
    await tester.pumpWidget(page(true));
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.text('Listing 3'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
