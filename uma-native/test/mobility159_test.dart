import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/account.dart';
import 'package:uma_native/model.dart';

void main(){
 test('La vinculación exige registro publicado, cuenta correcta y recibo exacto',(){
  final rows=<Obj>[
   {'id':1,'kind':'vehicle','status':'publish'},
   {'id':1,'kind':'vehicle','status':'publish'},
   {'id':2,'kind':'company','status':'publish'},
   {'id':3,'kind':'vehicle','status':'pending'},
   {'id':4,'kind':'company','status':'draft'},
   {'id':0,'kind':'vehicle','status':'publish'},
  ];
  expect(linkChoices159(rows,'company').single['id'],2);
  expect(linkChoices159(rows,'vehicle').single['id'],1);
  expect(linkChoices159(rows,'driver'),isEmpty);
  const route='/wp-json/uma-flutter/v1/transport/link';
  expect(allowedPrivate(route,'POST'),isTrue);
  expect(allowedPrivate(route,'GET'),isFalse);
  expect(allowedPrivate('$route/1','POST'),isFalse);
  final receipt=<String,dynamic>{'owner':7,'linked':true,'transport_id':1,'company_id':2};
  expect(linkReceipt159(receipt,'7','1','2'),isTrue);
  expect(linkReceipt159(receipt,'8','1','2'),isFalse);
  expect(linkReceipt159(receipt,'7','2','1'),isFalse);
  expect(linkReceipt159({...receipt,'linked':false},'7','1','2'),isFalse);
 });
 testWidgets('Seis acciones distintas en dos filas en escritorio',(t)async{
  t.view.devicePixelRatio=1;
  t.view.physicalSize=const Size(1260,720);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final paths=<String>[];
  await t.pumpWidget(MaterialApp(home:Scaffold(body:MobilityActions159(route:paths.add))));
  final tiles=find.byType(PromoTile158);
  expect(tiles,findsNWidgets(6));
  expect(t.getTopLeft(tiles.at(0)).dy,t.getTopLeft(tiles.at(2)).dy);
  expect(t.getTopLeft(tiles.at(3)).dy,greaterThan(t.getBottomLeft(tiles.first).dy));
  for(var i=0;i<6;i++){await t.tap(tiles.at(i));await t.pump();}
  expect(paths.toSet(),hasLength(6));
  expect(paths.every(permittedRoute),isTrue);
  expect(t.takeException(),isNull);
  await t.pumpWidget(const SizedBox.shrink());
 });
}
