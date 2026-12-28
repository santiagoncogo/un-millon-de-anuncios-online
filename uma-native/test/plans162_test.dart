import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'package:uma_native/account.dart';

const ad=<String,dynamic>{
 'id':'publicidad:3','family':'publicidad','type':'advertising','name':'Campaña de prueba',
 'group':'Publicidad','price':3000,'currency':'XAF','terms':'test-terms','duration_days':30,'features':['Prueba'],
};
const listing=<String,dynamic>{
 'id':'articulos:1','family':'articulos','type':'publication','name':'Ficha de prueba',
 'group':'Artículos','price':2500,'currency':'XAF','terms':'publication-test','duration_days':30,
};
class _Public extends PublicApi{
 @override Future<Obj> get(String path,{Map<String,String>? query})async{
  if(path!=plansCatalog162)throw StateError(path);
  return {'success':true,'items':[ad,listing]};
 }
}
class _Private extends AccountSession{
 bool signedIn=true;
 bool reviewer=false;
 Obj? sent;
 @override bool get connected=>signedIn;
 final row=<String,dynamic>{...ad,'id':42,'plan_id':ad['id'],'status':'pending','created_at':'2026-12-28','own':true,'can_cancel':true};
 @override Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
  if(!signedIn||path!=plansMine162&&!(reviewer&&path==plansReview162))throw const ApiFailure(403);
  if(method=='GET')return {'success':true,'items':[row],'can_review':reviewer,'page':1,'has_next':false};
  sent=body;
  if(body?['action']=='cancel')row['status']='cancelled';
  return {'success':true,'item':row,'duplicate':false};
 }
}
void main(){
 test('Plan aliases point to the correct catalogue and never to privileged actions',(){
  expect(plansTab162('/planes-publicacion/'),'publication');
  expect(plansTab162('/planes/'),'advertising');
  expect(plansTab162('/planes/?familia=articulos'),'publication');
  expect(plansTab162('/planes-publicacion/?familia=publicidad'),'advertising');
  expect(isPlansRoute162('/publicidad/'),isFalse);
  for(final path in [plansMine162,plansReview162]){
   expect(allowedPrivate(path,'GET'),isTrue);
   expect(allowedPrivate(path,'POST'),isTrue);
   expect(allowedPrivate(path,'DELETE'),isFalse);
   expect(allowedPrivate('$path/1','POST'),isFalse);
  }
  expect(allowedPrivate(plansCatalog162,'POST'),isFalse);
 });
 test('Requests require a quoted price and verifiable acknowledgement',(){
  expect(validCatalogPlan162(ad),isTrue);
  expect(validCatalogPlan162({...ad,'terms':''}),isFalse);
  expect(validCatalogPlan162({...ad,'price':-1}),isFalse);
  const result=<String,dynamic>{'success':true,'item':{'id':42,'plan_id':'publicidad:3','status':'pending'}};
  expect(validPlanReceipt162(result,plan:'publicidad:3',state:'pending'),isTrue);
  expect(validPlanReceipt162(result,plan:'articulos:3',state:'pending'),isFalse);
  expect(validPlanReceipt162(result,plan:'publicidad:3',state:'active'),isFalse);
  expect(validPlanReceipt162(result,plan:'publicidad:3',state:'pending',id:51),isFalse);
 });
 testWidgets('Mobile visitors can request advertising, see their pending order and withdraw it',(t)async{
  await t.binding.setSurfaceSize(const Size(370,1100));
  addTearDown(()=>t.binding.setSurfaceSize(null));
  final account=_Private()..profile={'id':12,'phone':'+240 222 000 000'};
  final store=UmaStore(api:_Public(),account:account);
  await t.pumpWidget(MaterialApp(home:Plans162(s:store,path:'/planes-publicacion/',route:(_){})));
  await t.pumpAndSettle();
  expect(find.text('Ficha de prueba'),findsOneWidget);
  expect(find.byKey(const ValueKey('cover163-publish')),findsOneWidget);
  await t.tap(find.text('Planes de publicidad'));await t.pumpAndSettle();
  expect(find.text('Campaña de prueba'),findsOneWidget);
  expect(find.byKey(const ValueKey('cover163-marketing')),findsOneWidget);
  await t.tap(find.byKey(const ValueKey('apply-publicidad:3')));await t.pumpAndSettle();
  final send=find.byKey(const ValueKey('submit-plan'));
  await t.ensureVisible(send);await t.tap(send);await t.pumpAndSettle();
  expect(account.sent,isNull);
  await t.enterText(find.byKey(const ValueKey('plan-campaign_title')),'Promoción local');
  await t.ensureVisible(send);await t.pumpAndSettle();await t.tap(send);await t.pumpAndSettle();
  expect(account.sent?['plan_id'],'publicidad:3');
  expect(account.sent?['terms'],'test-terms');
  expect(account.sent?['campaign_title'],'Promoción local');
  expect(account.sent?['price'],isNull);
  expect(find.text('Revisar solicitudes'),findsNothing);
  expect(find.text('Pendiente'),findsOneWidget);
  expect(find.byKey(const ValueKey('cover163-insurance')),findsOneWidget);
  await t.tap(find.text('Retirar solicitud'));await t.pumpAndSettle();
  await t.tap(find.widgetWithText(FilledButton,'Retirar solicitud'));await t.pumpAndSettle();
  expect(account.sent?['action'],'cancel');expect(find.text('Cancelada'),findsOneWidget);
  await t.pumpWidget(const SizedBox.shrink());store.dispose();
 });
 testWidgets('Reviewer cannot activate their own plan or approve without payment confirmation',(t)async{
  final account=_Private()..profile={'id':7}..reviewer=true;
  account.row.addAll({'revision':'r1','actions':['activate','reject']});
  final store=UmaStore(api:_Public(),account:account);
  await t.pumpWidget(MaterialApp(home:Plans162(s:store,path:'/planes-pendientes/',route:(_){})));
  await t.pumpAndSettle();
  expect(find.text('Activar plan'),findsNothing);
  account.row['own']=false;
  await t.tap(find.byIcon(Icons.refresh));await t.pumpAndSettle();
  expect(find.byKey(const ValueKey('cover163-bank')),findsOneWidget);
  await t.ensureVisible(find.text('Activar plan'));await t.pumpAndSettle();
  await t.tap(find.text('Activar plan'));await t.pumpAndSettle();
  final dialog=find.descendant(of:find.byType(AlertDialog),matching:find.byType(FilledButton));
  expect(t.widget<FilledButton>(dialog).onPressed,isNull);
  await t.tap(find.text('Cancelar'));await t.pumpAndSettle();
  expect(account.sent,isNull);
  await t.pumpWidget(const SizedBox.shrink());store.dispose();
 });
}
