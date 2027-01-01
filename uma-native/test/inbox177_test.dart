import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/account.dart';
import 'package:uma_native/model.dart';
import 'inbox157_test.dart' show demo157;
class Actor177 extends AccountSession{
 Actor177(){profile={'id':'73'};}
 @override bool get connected=>profile.isNotEmpty;
 List<Json> deliveries=[
 {'id':'a'*64,'context':'transport_request','subject':'Solicitud de viaje','message':'Malabo a Rebola','recipient_id':73,'date':DateTime.now().toIso8601String()},
 {'id':'a'*64,'title':'Repetida','recipient_id':73},
 {'id':'b'*64,'context':'price','title':'Precio actualizado','body':'Nuevo precio publicado','recipient_id':73,'read':true},
 {'id':'c'*64,'context':'account','title':'Otra cuenta','data':{'user_id':'74'}},
 ];
 final writes=<String>[];
 @override Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
  if(method=='GET')return {'user_id':'73','items':deliveries};
  final ids=List<String>.from(body!['ids']);
  expect(ids.length,lessThanOrEqualTo(80));writes.addAll(ids);
  for(final row in deliveries){if(ids.contains(row['id']))row['read']=true;}
  return {'user_id':73,'read':ids};
 }
}
void main(){
 setUp(()=>FlutterSecureStorage.setMockInitialValues({}));
 test('Calendario local, búsqueda y categorías independientes del idioma',(){
   final now=DateTime(2027,1,1,0,1);
   expect(noticeDay177({'date':'2026-12-31T23:59:00'},now),'Ayer');
   expect(noticeDay177({'date':'2027-01-01T00:00:00'},now),'Hoy');
   expect(noticeDay177({'date':'x'},now),'Anteriores');
   expect(noticeGroup177({'context':'uma_play_alpha'}),'updates');
   expect(noticeGroup177({'context':'price_drop'}),'saved');
   expect(noticeGroup177({'context':'transport_request'}),'transport');
   expect(noticeFilter177([{'title':'Mi compra','body':'En rebola'}],'all','REbola  compra'),hasLength(1));
   for(final l in ['fr','en','pt','zh','ar']){
    expect(umaTranslate(l,'Descubrir novedades'),isNot('Descubrir novedades'));
   }
 });
 test('Se conserva un solo evento, su texto completo y su lectura ya confirmada',()async{
   final a=Actor177();
   a.deliveries[1]['read']=true;
   await a.refreshNotices();
   expect(a.notices,hasLength(2));expect(unread157(a),0);
   expect(a.notices.first['body'],'Malabo a Rebola');
   a.dispose();
 });
 testWidgets('Se confirman 81 avisos propios en dos lotes sin repetir', (t)async{
  final a=Actor177(),s=UmaStore(account:a);
  a.deliveries=List.generate(81,(i)=>{'id':i.toRadixString(16).padLeft(64,'0'),'title':'A $i','read':false});
  await t.pumpWidget(MaterialApp(home:Scaffold(body:Notices(s:s))));
  await t.pumpAndSettle();
  expect(unread157(a),81);
  await t.tap(find.text('Marcar todas como leídas'));await t.pumpAndSettle();
  expect(a.writes.toSet().length,81);expect(a.writes.length,81);expect(unread157(a),0);
 });
 for(final width in [360.0,1230.0]){
  testWidgets('Centro en $width mantiene la ruta y separa las novedades', (t)async{
   t.view.devicePixelRatio=1;t.view.physicalSize=Size(width,780);
   addTearDown(t.view.resetDevicePixelRatio);addTearDown(t.view.resetPhysicalSize);
   final a=Actor177(),s=UmaStore(account:a)..listings=[demo157('9')];
   await t.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c)=>Bell157(s:s,dark:false,onTap:()=>showInbox157(c,s,(_)=>fail('Cambio de ruta')))))));
   await t.tap(find.byType(Bell157));await t.pumpAndSettle();
   expect(find.byKey(ValueKey(width>780?'notice-side-177':'notice-mobile-177')),findsOneWidget);
   expect(find.text('Otra cuenta'),findsNothing);expect(find.text('Malabo a Rebola'),findsOneWidget);
   expect(find.text('Artículo 9'),findsNothing);expect(unread157(a),1);
   await t.tap(find.byKey(const ValueKey('discover-177')));await t.pumpAndSettle();
   expect(find.text('Artículo 9'),findsOneWidget);expect(find.text('Malabo a Rebola'),findsNothing);
   expect(a.writes,isEmpty);
   await t.tap(find.byKey(const ValueKey('notice-filter-unread')));await t.pumpAndSettle();
   expect(find.text('Malabo a Rebola'),findsOneWidget);expect(find.text('Precio actualizado'),findsNothing);
   await t.tap(find.text('Marcar todas como leídas'));await t.pumpAndSettle();
   expect(a.writes,['a'*64]);expect(unread157(a),0);
   await t.tap(find.byKey(const ValueKey('close-inbox')));await t.pumpAndSettle();
   expect(find.byType(Bell157),findsOneWidget);expect(t.takeException(),isNull);
  });
 }
}
