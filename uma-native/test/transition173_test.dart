import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'carousel_fixtures173.dart';

void main() {
  testWidgets('Autoplay crosses 50, shows the tail once and restarts with the correct destination', (t) async {
    final ads = [for (var i=1; i<=53; i++) product173(i)];
    await primePhotos173(ads);
    Listing? selected;
    await t.pumpWidget(MaterialApp(home:Scaffold(body:SizedBox(
      width:330, height:340,
      child:LatestCarousel(items:ads, detail:(entry) => selected=entry),
    ))));
    await t.pumpAndSettle();
    final controller = t.widget<PageView>(find.byType(PageView)).controller!;
    controller.jumpToPage(48);
    await t.pumpAndSettle();
    expect(find.text('Producto 49'), findsOneWidget);
    for (final id in [50,51,52,53,1,2]) {
      await t.pump(const Duration(seconds:8));
      await t.pumpAndSettle();
      final label = find.text('Producto $id');
      expect(label, findsOneWidget,reason:'The expected picture belongs to product $id');
      await t.tap(label);
      await t.pumpAndSettle();
      expect(selected?.id, '$id');
      expect(selected?.cover173, photo173(id));
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const SizedBox.shrink());
  });
}
