import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart';
import 'package:uma_native/account.dart';
import 'package:uma_native/model.dart';

Listing demo157(String id,{bool live=true})=>Listing({
 'id':id,'title':'Artículo $id','status':live?'publish':'draft','url':'$root/articulo/$id/',
});

class _Account157 extends AccountSession {
 final List<Json> writes=[];
 String serverOwner='41';
 _Account157(){
   profile={'id':'41'};
   notices=[{'id':'a'.padRight(64,'a'),'title':'Revisión','date':'2026-12-27T10:00:00Z','read':false}];
 }
 @override bool get connected=>true;
 @override Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
   if(path!='/wp-json/uma-flutter/v1/inbox')throw StateError('Unexpected API');
   if(method=='GET')return {'user_id':serverOwner,'items':notices,'seen':seenListingIds.toList()};
   if(body==null)throw StateError('Missing body');
   writes.add(body);
   if(body.containsKey('seen'))return {'user_id':serverOwner,'seen':body['seen']};
   for(final n in notices){
     if((body['ids'] as List).contains(n['id']))n['read']=true;
   }
   return {'user_id':serverOwner,'read':body['ids']};
 }
}

void main(){
 setUp(()=>FlutterSecureStorage.setMockInitialValues({}));
 test('Unseen listings are separate from unread events, public and unique',()async{
   final s=UmaStore()..listings=[demo157('1'),demo157('1'),demo157('2',live:false)];
   expect(unseen157(s).length,1);
   expect(unread157(s.account),0);
   await seenListing157(s,s.listings.first);
   expect(unseen157(s),isEmpty);
   expect(s.account.seenListingIds,isEmpty);
 });
 test('Read receipts never target an external link or an admin URL',(){
   for(final href in ['https://example.org/transporte/','//example.org','/wp-admin/','/anuncios/?id=0']){
     expect(noticeTarget157({'href':href},[]),'/mi-cuenta/');
   }
   expect(noticeTarget157({'post_id':2},[demo157('2')]),'/anuncios/?id=2');
   expect(noticeTarget157({'context':'transport_request'},[]),'/transporte/');
   expect(noticeTarget157({'href':'/empleos/'},[]),'/empleos/');
 });
 test('Seen writes require the owner receipt and never mark notices',()async{
   final a=_Account157(),s=UmaStore(account:a);
   a.serverOwner='99';
   await seenListing157(s,demo157('12'));
   expect(a.seenListingIds,isEmpty);
   a.serverOwner='41';
   await seenListing157(s,demo157('12'));
   await seenListing157(s,demo157('12'));
   expect(a.seenListingIds,{'12'});
   expect(a.writes,[{'seen':'12'},{'seen':'12'}]);
   expect(unread157(a),1);
 });
 testWidgets('Bell opens an animated inbox and marks only delivered IDs', (t)async{
   final a=_Account157(),s=UmaStore(account:a);
   await t.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c)=>Bell157(s:s,dark:true,onTap:()=>showInbox157(c,s,(_){}))))));
   await t.tap(find.byTooltip('Notificaciones'));
   await t.pumpAndSettle();
   expect(find.text('Revisión'),findsOneWidget);
   await t.tap(find.text('Marcar todas como leídas'));
   await t.pumpAndSettle();
   expect(unread157(a),0);
   expect(a.writes.single,{'ids':['a'.padRight(64,'a')]});
   await t.tap(find.byKey(const ValueKey('close-inbox')));
   await t.pumpAndSettle();
   expect(find.text('Tus notificaciones'),findsNothing);
 });
}
