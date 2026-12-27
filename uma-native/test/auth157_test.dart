import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uma_native/account.dart';

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 setUp(()=>FlutterSecureStorage.setMockInitialValues({}));
 test('Registration counts digits and requires consent before the request',()async{
  expect(validAccountPhone('+240 123 456 789'),isTrue);
  expect(validAccountPhone('----()()'),isFalse);
  expect(validAccountPhone('1234567890123456'),isFalse);
  var attempts=0;
  final s=AccountSession(api:AccountApi(MockClient((r)async{attempts++;return http.Response('{}',409);})));
  addTearDown(s.dispose);
  expect(await s.passwordAccess('','test-only',name:'Test',phone:'123456'),isFalse);
  expect(attempts,0);
  expect(await s.passwordAccess('','test-only',name:'Test',phone:'123456',consent:true),isFalse);
  expect(attempts,1);
  expect(s.connected,isFalse);
 });
 test('Recovery requires an explicit receipt and never authenticates',()async{
  final requests=<http.Request>[];
  final s=AccountSession(api:AccountApi(MockClient((r)async{
   requests.add(r);
   return http.Response(requests.length==1?'{"other":true}':'{"success":true}',200);
  })));
  addTearDown(s.dispose);
  await s.recover('  test@example.invalid  ');
  expect(s.status,startsWith('No se pudo'));
  await s.recover('test@example.invalid');
  expect(s.status,startsWith('Solicitud recibida.'));
  expect(s.connected,isFalse);
  expect(jsonDecode(requests.first.body),{'usuario':'test@example.invalid'});
  expect(requests.first.url.query,isEmpty);
 });
 test('Google cancellation and interruption leave the chooser available with fresh challenge',()async{
  final challenges=<String>{};
  var exchanges=0,calls=0;
  final s=AccountSession(api:AccountApi(MockClient((r)async{
   if(r.url.path.endsWith('/challenge')){
    challenges.add(r.url.queryParameters['_uma']??'');
    return http.Response(jsonEncode({'nonce':List.filled(64,'c').join(),'audience':'123-test.apps.googleusercontent.com'}),200);
   }
   exchanges++;
   return http.Response('{}',409);
  })),googleCredential:(n,a)async{
   calls++;
   if(calls<3)throw PlatformException(code:calls==1?'GOOGLE_CANCELLED':'GOOGLE_INTERRUPTED');
   return 'simulated-credential';
  });
  addTearDown(s.dispose);
  await s.google();expect(s.busy,isFalse);expect(s.status,contains('cancelado'));
  await s.google();expect(s.busy,isFalse);expect(s.status,contains('interrumpió'));
  await s.google();expect(s.connected,isFalse);expect(s.status,contains('ya existe'));
  expect(challenges.length,3);expect(exchanges,1);
 });
 test('Invalid audience never reaches chooser or credential exchange',()async{
  var calls=0;
  final s=AccountSession(api:AccountApi(MockClient((r)async{
   return http.Response(jsonEncode({'nonce':List.filled(64,'d').join(),'audience':'123-example.invalid'}),200);
  })),googleCredential:(n,a)async{calls++;return null;});
  addTearDown(s.dispose);
  await s.google();expect(s.connected,isFalse);expect(s.busy,isFalse);expect(calls,0);
 });
}
