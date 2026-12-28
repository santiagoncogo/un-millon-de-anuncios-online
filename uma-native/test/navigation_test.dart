import 'dart:convert';
import 'package:flutter/material.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart';
import 'package:uma_native/model.dart';

class NativeModuleApi extends PublicApi {
 @override Future<Obj> get(String path,{Map<String,String>? query})async {
  if(path.endsWith('transport/live'))return {'items':[],'count':0};
  if(path.endsWith('directories'))return {'success':true,'data':{'items':[{'id':1,'name':'Directorio de prueba','description':'Descripción pública','city':'Malabo','zone':'Centro'}]}};
  return {'success':true,'data':{}};
 }
}
void main(){
 testWidgets('mobile navigation opens local views, no redirection', (tester) async {
  tester.view.physicalSize=const Size(390,844);tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  final s=UmaStore(api:NativeModuleApi());s.catalog=obj(jsonDecode(File('assets/catalog.json').readAsStringSync()));s.ready=true;s.message='Copia local';
  await tester.pumpWidget(MaterialApp(home:Shell(store:s)));
  await tester.pump();
  expect(find.text('Bienvenido a'),findsOneWidget);
  expect(tester.takeException(),isNull);
  for(final key in primaryKeys){expect(find.byKey(ValueKey('nav-$key')),findsOneWidget);expect(tester.getRect(find.byKey(ValueKey('nav-$key'))).width,greaterThanOrEqualTo(48));}
  expect(find.byKey(const ValueKey('status-ribbon')),findsOneWidget);
  expect(find.byKey(const ValueKey('static-ad-slot')),findsOneWidget);
  expect(find.byTooltip('Notificaciones'),findsOneWidget);await tester.tap(find.byTooltip('Notificaciones').first);await tester.pumpAndSettle();
  expect(find.text('Tus notificaciones'),findsOneWidget);await tester.tap(find.byKey(const ValueKey('close-inbox')));await tester.pumpAndSettle();
  expect(find.byKey(const ValueKey('static-ad-slot')),findsOneWidget);
  await tester.tap(find.byTooltip('Más opciones').first);await tester.pumpAndSettle();
  for(final label in ['Planes de publicidad','Planes de publicación','Gestionar mis solicitudes','Privacidad','Crear mi directorio','Publicar empleo','Vincular canal']){
   expect(find.descendant(of:find.byType(Drawer),matching:find.text(label)),findsWidgets);
  }
  await tester.tap(find.byKey(const ValueKey('open-notices')));await tester.pumpAndSettle();
  expect(find.text('Tus notificaciones'),findsOneWidget);
  await tester.tap(find.byKey(const ValueKey('close-inbox')));await tester.pumpAndSettle();
  expect(find.byType(Drawer),findsNothing);
  expect(noticeTarget157({'context':'plans'},[]),'/mis-solicitudes-planes/');
  expect(pageBody162(['  ','[internal]','Texto oficial']),['Texto oficial']);
  expect(find.byKey(const ValueKey('nav-home')),findsOneWidget);
  await tester.tap(find.byKey(const ValueKey('nav-home')));await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Abrir menú').first);await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile,'Transporte').first);await tester.pumpAndSettle();
  expect(find.text('Transporte y movilidad'),findsOneWidget);expect(find.text('Actualizar mi ubicación'),findsOneWidget);
  expect(tester.takeException(),isNull);
  await tester.tap(find.byTooltip('Abrir menú').first);await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile,'Mi cuenta').first);await tester.pumpAndSettle();
  expect(find.descendant(of:find.byType(Account),matching:find.text('Mi cuenta')),findsOneWidget);expect(tester.takeException(),isNull);
  await tester.tap(find.byTooltip('Abrir menú').first);await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile,'Directorios').first);await tester.pumpAndSettle();
  expect(find.text('Directorio de prueba'),findsOneWidget);expect(tester.takeException(),isNull);
  tester.view.physicalSize=const Size(320,740);await tester.pumpAndSettle();
  for(final key in primaryKeys){final rect=tester.getRect(find.byKey(ValueKey('nav-$key')));expect(rect.width,greaterThanOrEqualTo(40));expect(rect.left,greaterThanOrEqualTo(0));expect(rect.right,lessThanOrEqualTo(320));expect(rect.bottom,lessThanOrEqualTo(740));}
  expect(tester.takeException(),isNull);
  tester.view.physicalSize=const Size(1366,900);await tester.pumpAndSettle();
  expect(find.byType(DesktopNav),findsOneWidget);expect(find.byType(MobileBar),findsNothing);expect(find.byType(CampaignRail),findsNothing);expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox.shrink());s.dispose();
 });
}
