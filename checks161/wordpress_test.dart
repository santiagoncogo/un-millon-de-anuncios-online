import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

void main(){
 testWidgets('A change in the PHP feed renders on phone and desktop without reinstalling',(t)async{
   final fixtures=jsonDecode(File('hybrid-test.json').readAsStringSync()) as List;
   final old=HybridHome.parse(obj(fixtures[0]));
   final next=HybridHome.parse(obj(fixtures[1]));
   expect(next.services.first,'jobs');
   expect(next.recent,7);
   t.view.devicePixelRatio=1;
   addTearDown(t.view.resetPhysicalSize);
   addTearDown(t.view.resetDevicePixelRatio);
   for(final width in [320.0,1366.0]){
     t.view.physicalSize=Size(width,768);
     for(final home in [old,next,old]){
       await t.pumpWidget(MaterialApp(home:Scaffold(body:ListView(children:[HybridPages(home:home)]))));
       await t.pumpAndSettle();
       expect(find.text('Aviso de prueba'),home==next?findsOneWidget:findsNothing);
       expect(find.byKey(const ValueKey('wordpress-7')),home==next?findsOneWidget:findsNothing);
       expect(t.takeException(),isNull);
     }
   }
 });
}
