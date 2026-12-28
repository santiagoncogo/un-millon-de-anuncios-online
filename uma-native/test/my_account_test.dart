import 'package:flutter/material.dart';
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
void main(){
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
