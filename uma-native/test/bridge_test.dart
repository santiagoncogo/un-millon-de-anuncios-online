import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/account.dart';
import 'package:uma_native/main.dart';
import 'package:uma_native/model.dart';
void main(){
 test('Offline bundled parent and child categories are preserved',(){
  final rows=publicationTree(obj(jsonDecode(File('assets/catalog.json').readAsStringSync())));
  expect(rows.length,26);
  expect(validCategoryPair(rows,'26','29'),isTrue);
  expect(validCategoryPair(rows,'48','29'),isFalse);
  expect(validCategoryPair(rows,'48','49'),isTrue);
 });
 test('Only accept a child that belongs to the chosen parent',(){
  final rows=<Obj>[{'id':12,'children':[{'id':16}]}];
  expect(validCategoryPair(rows,'12','16'),isTrue);
  expect(validCategoryPair(rows,'19','16'),isFalse);
  expect(validCategoryPair(rows,'12','17'),isFalse);
  expect(validCategoryPair(rows,'12',''),isFalse);
 });
 test('No editor bypass through path parameters or actions',(){
  for(final method in ['GET','POST']){
   expect(allowedPrivate('/wp-json/uma-flutter/v1/listings/42/edit',method),isTrue);
   expect(allowedPrivate('/wp-json/uma-flutter/v1/listings/../edit',method),isFalse);
   expect(allowedPrivate('/wp-json/uma-flutter/v1/listings/0/edit',method),isFalse);
  }
  expect(allowedPrivate('/wp-json/uma-flutter/v1/moderation','POST'),isFalse);
  expect(allowedPrivate('/wp-json/uma-flutter/v1/listings/23/edit','DELETE'),isFalse);
 });
}
