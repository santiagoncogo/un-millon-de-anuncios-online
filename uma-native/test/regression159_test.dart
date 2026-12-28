import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
void main(){
 test('All 26 categories have distinct existing artwork and descriptions',(){
  final rows=jsonDecode(File('assets/catalog.json').readAsStringSync())['categories'] as List;
  final names=<String>{};final images=<String>{};final descriptions=<String>{};
  for(final raw in rows){
   final name=categoryScene158(Map<String,dynamic>.from(raw as Map))!;
   expect(names.add(name),isTrue,reason:name);
   expect(images.add(base64Encode(File('assets/promo158-$name.webp').readAsBytesSync())),isTrue);
   expect(descriptions.add(categoryDescription159(name)),isTrue,reason:name);
  }
  expect(names.length,26);
 });
 test('Published own registration counted exactly once with or without fleet response',(){
  final own=<Obj>[{'id':7,'status':'publish'},{'id':12,'status':'pending'}];
  final fleet=<Obj>[{'transport_id':7}];
  expect(fleetSummary159(own,[],0),'Datos de transporte sincronizados · 1 vehículo · 0 propuestas');
  expect(fleetSummary159(own,fleet,0),fleetSummary159(own,[],0));
  expect(fleetSummary159(own,[...fleet,{'id':9}],1),'Datos de transporte sincronizados · 2 vehículos · 1 propuesta');
  expect(umaTranslate('en',fleetSummary159(own,[],0)),'Transport data synced · 1 Vehicle · 0 Proposals');
 });
 test('Favorite actions reflect the next operation in every supported locale',(){
  for(final lang in ['es','fr','en','pt','zh','ar']){
   expect(umaTranslate(lang,favoriteAction159(true)),isNot(umaTranslate(lang,favoriteAction159(false))));
  }
 });
}
