import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/account.dart';
import 'dart:typed_data';

void main() {
 test('Profile preview rejects malformed, remote, oversized and non-image content',(){
  expect(profilePhoto159(null),isNull);
  expect(profilePhoto159('https://example.invalid/image.jpg'),isNull);
  expect(profilePhoto159('AAAA'),isNull);
  expect(profilePhoto159('A'*480001),isNull);
  expect(profilePhoto159('VGhpcyBpcyB0ZXh0Lg=='),isNull);
  expect(profilePhoto159('iVBORw0KGgo='),isNotNull);
 });
 test('Thumbnail rejects missing photo, oversized or inconsistent size before decoding',()async{
  for(final f in [
   PlatformFile(name:'empty.png',size:0),
   PlatformFile(name:'incomplete.png',size:500,bytes:Uint8List(2)),
   PlatformFile(name:'large.png',size:8388609,bytes:Uint8List(8388609)),
  ]){
   await expectLater(accountThumbnail159(f),throwsFormatException);
  }
 });
 test('Avatar updates only use the authenticated private account route',(){
  const path='/wp-json/uma-flutter/v1/account/profile';
  expect(allowedPrivate(path,'POST'),isTrue);
  expect(allowedPrivate('$path/12','POST'),isFalse);
  expect(accountReceiptFor({'owner':12,'photo':'abc'},'13'),isFalse);
 });
}
