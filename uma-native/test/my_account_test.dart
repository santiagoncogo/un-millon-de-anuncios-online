import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/account.dart';
import 'package:uma_native/model.dart';

class _Member extends AccountSession{
 bool studio=false;
 @override bool get connected=>true;
 @override Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
  expect(method,'GET');
  if(path.endsWith('/profile'))return {'owner':13,'name':'Eva','city':'Bata','moderate':false,'studio':studio,'edit':true};
  return {'owner':13,'kind':'ads','page':1,'more':false,'items':[{'id':7,'title':'Prueba privada','state':'draft','edit':true,'trash':false}]};
 }
}
class _ListingMember extends _Member{
 int writes=0,reads=0;
 bool offline=false;
 @override Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
  if(path.endsWith('/profile'))return super.call(method,path,body:body,query:query,files:files);
  if(path.endsWith('/dashboard')){
   expect(method,'GET');
   reads++;
   if(offline)throw const ApiFailure(503);
   return {'owner':13,'kind':'ads','page':1,'more':false,'items':[{'id':7,'title':writes==0?'Antes de la revisión':'Después de la revisión','state':writes==0?'pending':'publish'}]};
  }
  expect(method,'POST');
  expect(path,'/wp-json/uma-flutter/v1/listings/7/edit');
  expect(body?['intent'],'approve');
  writes++;
  if(offline)throw const ApiFailure(412);
  return {'id':7,'actor':13,'state':'publish','saved':true};
 }
}
class _DelayedMember extends AccountSession{
 bool online=false;
 int reads=0;
 @override bool get connected=>online;
 @override Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
  if(!connected||profile['id']==null||method!='GET')throw StateError('Solicitud prematura o escritura inesperada');
  reads++;
  final owner=profile['id'];
  if(path.endsWith('/moderation'))return {'actor':owner,'items':[{'id':7,'title':'Pendiente de cuenta $owner','author':'Prueba'}],'more':false};
  if(path.endsWith('/listings/7/edit'))return {'actor':owner,'id':7,'revision':'demo','state':'pending','can_publish':true,'title':'Ejemplo','content':'Descripción'};
  throw StateError('Ruta inesperada');
 }
}
class _ApprovalMember extends _Member{
 _ApprovalMember(this.outcome);
 final String outcome;
 int writes=0,reads=0;
 @override Future<void> refresh()async{}
 @override Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
  if(path!='/wp-json/uma-flutter/v1/listings/7/edit')throw StateError('Ruta inesperada');
  const item={'id':7,'actor':13,'title':'Ejemplo','content':'Descripción'};
  if(method=='GET'){
   reads++;
   if(reads==1)return {...item,'revision':'a','state':'pending','can_publish':true};
   if(outcome=='offline')throw const ApiFailure(503);
   return {...item,'revision':outcome=='changed'?'c':'b','state':outcome=='reverted'?'draft':'publish','can_publish':false};
  }
  if(method!='POST'||body?['intent']!='approve'||body?['revision']!='a')throw StateError('Acción inesperada');
  writes++;
  return {...item,'revision':'b','state':outcome=='pending'?'pending':'publish','saved':true};
 }
}
class _ApprovalStore extends UmaStore{
 _ApprovalStore(AccountSession a):super(account:a);
 int refreshes=0;
 @override Future<void> refresh({bool force=false,bool automatic=false})async{refreshes++;}
}
void main(){
 // Account transitions also read the protected per-owner draft.
 setUp(()=>FlutterSecureStorage.setMockInitialValues({}));
 test('A failed draft read prevents writes until a valid retry',()async{
   const key='uma.native.private.draft.guest';
   FlutterSecureStorage.setMockInitialValues({key:'malformed'});
   final store=UmaStore();
   addTearDown(store.dispose);
   await store.retryDraft173();
   expect(store.draftUnavailable,isTrue);
   await expectLater(store.saveDraft({'title':'new'}),throwsStateError);
   expect(await store.secure.read(key:key),'malformed');
   await store.secure.write(key:key,value:'{"title":"older"}');
   await store.retryDraft173();
   expect(store.draftUnavailable,isFalse);
   expect(store.draft['title'],'older');
   await store.saveDraft({'title':'saved'});
   expect(store.draft['title'],'saved');
 });
 for(final outcome in ['confirmed','pending','reverted','changed','offline']){
  testWidgets('Only confirm approval after matching WordPress read, result=$outcome',(tester)async{
   final member=_ApprovalMember(outcome)..profile={'id':13};
   final store=_ApprovalStore(member);
   addTearDown(store.dispose);
   addTearDown(()=>tester.binding.setSurfaceSize(null));
   await tester.binding.setSurfaceSize(const Size(800,950));
   await tester.pumpWidget(MaterialApp(home:ListingEditor(s:store,id:'7')));
   await tester.pumpAndSettle();
   await tester.tap(find.text('Aprobar y publicar'));
   await tester.pumpAndSettle();
   expect(member.writes,0);
   await tester.tap(find.text('Confirmar'));
   await tester.pumpAndSettle();
   final confirmed=outcome=='confirmed';
   expect(member.writes,1);
   expect(member.reads,2);
   expect(store.refreshes,confirmed?1:0);
   expect(find.text('Publicación confirmada.'),confirmed?findsOneWidget:findsNothing);
   expect(find.text('Volver a abrir'),confirmed?findsNothing:findsOneWidget);
   expect(find.text('Aprobar y publicar'),findsNothing);
   expect(tester.takeException(),isNull);
   await tester.pumpWidget(const SizedBox());
  });
 }
 for(final editor in [false,true]){
  testWidgets('Direct access waits for an authenticated account, editor=$editor',(tester)async{
   final a=_DelayedMember();
   final store=UmaStore(account:a);
   addTearDown(store.dispose);
   await tester.pumpWidget(MaterialApp(home:editor?ListingEditor(s:store,id:'7'):ModerationQueue(s:store)));
   await tester.pumpAndSettle();
   expect(a.reads,0);
   a.online=true;
   a.changed();
   await tester.pumpAndSettle();
   expect(a.reads,0);
   a.profile={'id':13};
   a.changed();
   await tester.pumpAndSettle();
   expect(a.reads,1);
   expect(find.text(editor?'Aprobar y publicar':'Pendiente de cuenta 13'),findsOneWidget);
   a.changed();
   await tester.pumpAndSettle();
   expect(a.reads,1);
   a.profile={'id':14};
   a.changed();
   await tester.pumpAndSettle();
   expect(a.reads,2);
   expect(find.text('Pendiente de cuenta 13'),findsNothing);
   expect(find.text(editor?'Aprobar y publicar':'Pendiente de cuenta 14'),findsOneWidget);
   a.online=false;
   a.changed();
   await tester.pumpAndSettle();
   expect(find.text('Aprobar y publicar'),findsNothing);
   expect(find.text('Pendiente de cuenta 14'),findsNothing);
   expect(tester.takeException(),isNull);
   await tester.pumpWidget(const SizedBox());
  });
 }

 test('Publication consent is bound to a user and session, including after sign-out',(){
  final member=_Member()..profile={'id':13};final rev=member.sessionRevision;
  expect(member.sameSession(rev,'13'),isTrue);
  expect(member.sameSession(rev+1,'13'),isFalse);
  member.profile={'id':14};
  expect(member.sameSession(rev,'13'),isFalse);
  member.dispose();
  expect(member.sameSession(rev,'14'),isFalse);
 });
 test('Restored drafts reject categories and parent-child pairs absent from the authoritative tree',(){
  final tree=<Obj>[{'id':10,'children':[{'id':22}]}];
  expect(validDraftCategory(tree,{'category_id':10}),isTrue);
  expect(validDraftCategory(tree,{'category_id':10,'subcategory_id':'22'}),isTrue);
  expect(validDraftCategory(tree,{'category_id':10,'subcategory_id':'25'}),isFalse);
  expect(validDraftCategory(tree,{'category_id':11}),isFalse);
  expect(validDraftCategory([],{'category_id':10}),isFalse);
 });
 test('Only exact account endpoints are allowed and ownership is required',(){
  const base='/wp-json/uma-flutter/v1/account';
  expect(allowedPrivate('$base/dashboard','GET'),isTrue);
  expect(allowedPrivate('$base/dashboard','POST'),isFalse);
  expect(allowedPrivate('$base/profile','POST'),isTrue);
  expect(allowedPrivate('$base/profile/1','POST'),isFalse);
  expect(allowedPrivate('$base/profile','DELETE'),isFalse);
  expect(accountReceiptFor({'owner':13},'13'),isTrue);
  expect(accountReceiptFor({'owner':13},'18'),isFalse);
  expect(accountReceiptFor({},''),isFalse);
  expect(accountListingState('publicado'),'publish');
  expect(accountListingState('draft'),'draft');
  expect(accountDisplayName('  '),isNotNull);
  expect(accountDisplayName('<h1>'),isNotNull);
  expect(accountDisplayName('María'),isNull);
 });
 testWidgets('Reload the dashboard after approval and hide old drafts on failed reads',(tester)async{
  final member=_ListingMember()..profile={'id':13,'listings':[{'id':7,'title':'Borrador antiguo','state':'draft'}]};
  final store=UmaStore(account:member);
  addTearDown(store.dispose);
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:Account(s:store,detail:(_){},route:(_){})))));
  await tester.pumpAndSettle();
  expect(find.text('Antes de la revisión'),findsOneWidget);
  final first=member.reads;
  final session=member.sessionRevision;
  await expectLater(member.submitListingEdit('7',{'intent':'approve'},session+1,'13'),throwsA(isA<ApiFailure>()));
  await expectLater(member.submitListingEdit('7',{'intent':'approve'},session,'14'),throwsA(isA<ApiFailure>()));
  expect(member.writes,0);
  await member.submitListingEdit('7',{'intent':'approve'},session,'13');
  await tester.pumpAndSettle();
  expect(member.reads,first+1);
  expect(member.writes,1);
  expect(find.text('Antes de la revisión'),findsNothing);
  expect(find.text('Después de la revisión'),findsOneWidget);
  member.offline=true;
  await expectLater(member.submitListingEdit('7',{'intent':'approve'},session,'13'),throwsA(isA<ApiFailure>()));
  await tester.pumpAndSettle();
  expect(member.reads,first+2);
  expect(member.writes,2);
  expect(find.text('Borrador antiguo'),findsNothing);
  expect(find.text('Después de la revisión'),findsNothing);
  expect(find.text('No se pudieron cargar todos los datos.'),findsOneWidget);
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());
 });
 testWidgets('Studio appears in the action grid only after the server allows it', (tester)async{
  final member=_Member()..profile={'id':13}..studio=true;
  final s=UmaStore(account:member);
  addTearDown(s.dispose);
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  for(final width in [360.0,1366.0]){
   await tester.binding.setSurfaceSize(Size(width,900));
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:Account(s:s,detail:(_){},route:(_){})))));
   await tester.pumpAndSettle();
   final button=find.byKey(const ValueKey('account-action-studio'));
   expect(button,findsOneWidget);
   final material=tester.element(button).findAncestorWidgetOfExactType<Material>();
   expect(material?.color,const Color(0xff083f78));
   expect(find.byKey(const ValueKey('studio-web')),findsNothing);
   await tester.ensureVisible(button);await tester.pumpAndSettle();
   await tester.tap(button);await tester.pumpAndSettle();
   expect(find.byKey(const ValueKey('studio-web')),findsOneWidget);
   expect(find.byKey(const ValueKey('studio-downloads')),findsOneWidget);
   expect(find.byType(Dialog),findsNothing);
   await tester.tap(button);await tester.pumpAndSettle();
   expect(find.byKey(const ValueKey('studio-web')),findsNothing);
   expect(tester.takeException(),isNull);
  }
  await tester.pumpWidget(const SizedBox());
 });
 testWidgets('Mobile and desktop do not grant moderation from a role string', (tester)async{
  final member=_Member()..profile={'id':13,'roles':['administrator']};
  final s=UmaStore(account:member);
  addTearDown(s.dispose);
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  for(final w in [360.0,1366.0]){
   await tester.binding.setSurfaceSize(Size(w,900));
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:Account(s:s,detail:(_){},route:(_){})))));
   await tester.pumpAndSettle();
   expect(find.text('Prueba privada'),findsOneWidget);
   expect(find.byKey(const ValueKey('account-action-admin')),findsNothing);
   expect(find.byKey(const ValueKey('account-action-studio')),findsNothing);
   expect(find.text('Editar perfil'),findsOneWidget);
   expect(find.byTooltip('Eliminar mi anuncio'),findsNothing);
   expect(tester.takeException(),isNull);
  }
  await tester.pumpWidget(const SizedBox());
 });
}
