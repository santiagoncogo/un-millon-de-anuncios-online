import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/account.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main(){
 test('pairing restricted to the official authorization path',(){
  const code='ABCDE-12345';
  expect(safePairing(Uri.parse('https://unmillondeanuncios.online/wp-admin/admin-post.php?action=uma_windows_authorize&user_code=$code'),code),true);
  for(final url in ['http://unmillondeanuncios.online/wp-admin/admin-post.php?action=uma_windows_authorize&user_code=$code','https://unmillondeanuncios.online.evil.test/wp-admin/admin-post.php?action=uma_windows_authorize&user_code=$code','https://unmillondeanuncios.online/wp-admin/admin-post.php?action=other&user_code=$code']){expect(safePairing(Uri.parse(url),code),false);}
 });
 test('UUID v4 used for idempotent receipts',(){final a=uuid4(),b=uuid4();expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(a),true);expect(a,isNot(b));});
 test('private API refuses unapproved external or administrative routes',(){expect(allowedPrivate('$win/account','GET'),true);expect(allowedPrivate('$win/account','POST'),false);expect(allowedPrivate('/wp-json/wp/v2/users','GET'),false);expect(allowedPrivate('https://evil.test','GET'),false);});
 test('bearer sent only to fixed HTTPS host and redirects disabled',()async{
  final token='uw1_${List.filled(43,'A').join()}';
  final a=AccountApi(MockClient((r)async{expect(r.url.host,authority);expect(r.url.scheme,'https');expect(r.headers['Authorization'], 'Bearer $token');return http.Response('{"id":1,"name":"Test"}',200);}));
  expect((await a.send('GET','$win/account',token:token))['id'],1);
  await expectLater(a.send('GET','$win/account',token:'bad'),throwsA(isA<ApiFailure>()));
 });
 test('transport accepts the real bare array shape, including empty records',()async{
  final a=AccountApi(MockClient((r)async=>http.Response(r.url.path.endsWith('/fleet')?'[]':'[{"id":4,"title":"Propuesta"}]',200)));
  expect((await a.send('GET','$native/transport/fleet'))['items'],isEmpty);
  expect(mapList((await a.send('GET','$native/transport/proposals'))['items']).single['id'],4);
  await expectLater(a.send('GET','$win/account'),throwsFormatException);
 });
 test('HTTP failure is not accepted as a session',()async{final a=AccountApi(MockClient((r)async=>http.Response('{"status":"approved","token":"bad"}',401)));await expectLater(a.send('POST','$win/auth/poll',body:{'device_code':'x'}),throwsA(isA<ApiFailure>()));});
}
