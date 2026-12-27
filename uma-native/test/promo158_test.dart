import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart';
void main(){
 test('all 26 real top-level category IDs have semantic assets',(){
  final catalog=jsonDecode(File('assets/catalog.json').readAsStringSync()) as Map;
  for(final term in catalog['categories'] as List){
   final scene=categoryScene158(Map<String,dynamic>.from(term as Map));
   expect(scene,isNotNull,reason:term['label'].toString());
   expect(File('assets/promo158-$scene.webp').existsSync(),isTrue);
  }
  expect(categoryScene158({'value':'999999','label':'Otro concepto'}),isNull);
 });
 test('subcategories inherit correct domain, not a random image',(){
  expect(categoryScene158({'value':'pisos','label':'Pisos','parent':'inmobiliaria'}),'realestate');
  expect(categoryScene158({'value':'ordenadores','label':'Ordenadores'}),'electronics');
 });
}
