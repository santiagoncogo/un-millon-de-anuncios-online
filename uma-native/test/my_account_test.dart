import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/account.dart';
import 'package:uma_native/model.dart';

class _Member extends AccountSession{
 @override bool get connected=>true;
 @override Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
  expect(method,'GET');
  if(path.endsWith('/profile'))return {'owner':13,'name':'Eva','city':'Bata','moderate':false,'edit':true};
  return {'owner':13,'kind':'ads','page':1,'more':false,'items':[{'id':7,'title':'Prueba privada','state':'draft','edit':true,'trash':false}]};
 }
}
void main(){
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
   expect(find.text('Editar perfil'),findsOneWidget);
   expect(find.byTooltip('Eliminar mi anuncio'),findsNothing);
   expect(tester.takeException(),isNull);
  }
  await tester.pumpWidget(const SizedBox());
 });
}
