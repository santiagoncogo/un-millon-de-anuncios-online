import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uma_native/account.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Json snapshot(int revision,List<int> ids,{List<String> acked=const[],List<Json> conflicts=const[],int user=7})=>{'protocol_version':2,'user_id':user,'revision':revision,'ids':ids,'acked':acked,'conflicts':conflicts};
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('favorites retain and reload a pending offline operation, with stable UUID',(){
  final f=FavoriteLedger()..accept(snapshot(5,[11]),'7');
  f.toggle('12');expect(f.visible,{'11','12'});
  final copy=FavoriteLedger()..restore(mapOf(jsonDecode(jsonEncode(f.toJson()))));
  expect(copy.operations.first['operation_id'],f.operations.first['operation_id']);
  expect(copy.operations.first['base_revision'],5);expect(copy.visible,{'11','12'});
  final op=copy.operations.first;
  expect(copy.receipt(snapshot(6,[11,12],acked:[op['operation_id'] as String]),'7',op),false);
  expect(copy.operations,isEmpty);expect(copy.visible,{'11','12'});
 });
 test('revision conflict preserves website favorites and does not silently retry',(){
  final f=FavoriteLedger()..accept(snapshot(5,[11]),'7');f.toggle('12');final op=f.operations.first;
  f.accept(snapshot(6,[11,13]),'7');
  final conflict={'operation_id':op['operation_id'],'code':'revision_conflict'};
  expect(f.receipt(snapshot(6,[11,13],conflicts:[conflict]),'7',op),true);
  expect(f.visible,{'11','13'});expect(f.operations,isEmpty);
 });
 test('reject wrong account and ambiguous acknowledgment',(){
  final f=FavoriteLedger()..accept(snapshot(5,[11]),'7');f.toggle('12');
  expect(()=>f.accept(snapshot(5,[99],user:8),'7'),throwsFormatException);
  expect(()=>f.receipt(snapshot(6,[11,12]),'7',f.operations.first),throwsFormatException);
  expect(f.operations.length,1);
 });
 test('successive offline operations advance only their known revision',(){
  final f=FavoriteLedger()..accept(snapshot(5,[11]),'7');
  f.toggle('12');f.toggle('13');final op=f.operations.first;
  f.receipt(snapshot(6,[11,12],acked:[op['operation_id'] as String]),'7',op);
  expect(f.operations.first['base_revision'],6);
 });
 test('google challenge/session and authenticated favorites actual client flow with simulated OAuth and WordPress',()async{
  FlutterSecureStorage.setMockInitialValues({});
  final token='uw1_${List.filled(43,'A').join()}';final nonce=List.filled(64,'f').join();
  var online=true;var ids=[11];var revision=1;var posts=0;
  final api=AccountApi(MockClient((r)async{
   if(r.url.path.endsWith('/challenge'))return http.Response(jsonEncode({'nonce':nonce,'audience':'123-uma.apps.googleusercontent.com'}),200);
   if(r.url.path.endsWith('/google/session')){expect(jsonDecode(r.body)['nonce'],nonce);expect(jsonDecode(r.body)['id_token'],'test-credential');return http.Response(jsonEncode({'token':token,'expires_at':DateTime.now().millisecondsSinceEpoch~/1000+3600,'profile':{'id':7}}),200);}
   expect(r.headers['Authorization'],'Bearer $token');
   if(r.url.path.endsWith('/account'))return http.Response('{"id":7,"name":"Test"}',200);
   if(r.url.path.endsWith('/notices'))return http.Response('{"user_id":7,"items":[]}',200);
   if(r.url.path.endsWith('/favorites')){
    if(!online)return http.Response('{}',503);
    if(r.method=='POST'){
     final op=jsonDecode(r.body)['operations'][0];expect(op['base_revision'],revision);expect(op['listing_id'],12);expect(op['active'],true);
     posts++;ids=[11,12];revision++;return http.Response(jsonEncode(snapshot(revision,ids,acked:[op['operation_id'] as String])),200);
    }
    return http.Response(jsonEncode(snapshot(revision,ids)),200);
   }
   if(r.url.path.endsWith('/auth/revoke'))return http.Response('{"revoked":true}',200);
   return http.Response('{}',404);
  }));
  final a=AccountSession(api:api,googleCredential:(n,a)async{expect(n,nonce);expect(a,'123-uma.apps.googleusercontent.com');return 'test-credential';});
  await a.google();expect(a.connected,true);expect(a.remoteFavorites,{'11'});
  online=false;await a.changeFavorite('12');await a.syncFavorites();expect(a.remoteFavorites,{'11','12'});expect(a.favoritePending,1);expect(posts,0);
  online=true;await a.syncFavorites();expect(posts,1);expect(a.favoritePending,0);expect(a.remoteFavorites,{'11','12'});
  await a.signOut();expect(a.remoteFavorites,isEmpty);a.dispose();
 });
}
