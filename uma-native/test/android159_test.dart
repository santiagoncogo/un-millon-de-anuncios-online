import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart';
import 'package:uma_native/account.dart';

void main(){
 final photo={'ext':'jpg','bytes':Uint8List.fromList([1,2,3])};
 test('Shared photos fill only a fresh form. No consent or contact is imported.',(){
  final result=ShareDraft159.parse('  Se vende coche  ',[photo,photo]);
  final fields=<String,dynamic>{};
  final files=<String,List<MediaAttachment>>{};
  result.fillAd(fields,files);
  expect(fields,{'content':'Se vende coche'});
  expect(files['featured_image']!.single.name,'uma-1.jpg');
  expect(files['gallery[]']!.single.name,'uma-2.jpg');
  expect(files['featured_image']!.single.path,isNull);
 });
 test('Share text stays literal, including URLs',(){
  final fields=<String,dynamic>{};
  ShareDraft159.parse('https://example.org',[]).fillAd(fields,{});
  expect(fields['content'],'https://example.org');
 });
 test('Reject unsupported files, excessive counts and empty imports',(){
  expect(()=>ShareDraft159.parse('',[]),throwsFormatException);
  expect(()=>ShareDraft159.parse('',List.filled(6,photo)),throwsFormatException);
  expect(()=>ShareDraft159.parse('',[{...photo,'ext':'html'}]),throwsFormatException);
  expect(()=>ShareDraft159.parse('',[{...photo,'bytes':Uint8List(0)}]),throwsFormatException);
  expect(()=>ShareDraft159.parse('x'*16001,[]),throwsFormatException);
 });
}
