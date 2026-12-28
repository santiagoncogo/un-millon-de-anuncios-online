import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart';
void main(){
 for(final width in [320.0,390.0,1280.0,1920.0]){
  testWidgets('Footer fills width at $width',(t)async{
   t.view.devicePixelRatio=1;
   t.view.physicalSize=Size(width,900);
   addTearDown(t.view.resetPhysicalSize);
   addTearDown(t.view.resetDevicePixelRatio);
   await t.pumpWidget(MaterialApp(home:Scaffold(body:ListView(padding:EdgeInsets.zero,children:[UmaFooter(route:(_){})]))));
   await t.pump();
   expect(t.takeException(),isNull);
   final footer=t.getRect(find.byKey(const ValueKey('uma-footer-full')));
   expect(footer.left,0);
   expect(footer.right,width);
   expect(find.byType(ExpansionTile),findsNothing);
   await t.pumpWidget(const SizedBox());
  });
 }
}
