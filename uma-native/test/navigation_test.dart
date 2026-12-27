import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uma_native/main.dart';
import 'package:uma_native/model.dart';

void main(){
 testWidgets('mobile navigation opens local views, no redirection', (tester) async {
  tester.view.physicalSize=const Size(390,844);tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final s=UmaStore();s.prefs=await SharedPreferences.getInstance();s.catalog=obj(jsonDecode(await rootBundle.loadString('assets/catalog.json')));s.ready=true;s.message='Copia local';
  await tester.pumpWidget(MaterialApp(home:Shell(store:s)));
  await tester.pump();
  expect(find.text('Bienvenido a Un Millón de Anuncios'),findsOneWidget);
  expect(tester.takeException(),isNull);
  await tester.tap(find.byTooltip('Abrir menú').first);await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile,'Transporte').first);await tester.pumpAndSettle();
  expect(find.text('Transporte y movilidad'),findsOneWidget);expect(find.text('Actualizar mi ubicación'),findsOneWidget);
  expect(tester.takeException(),isNull);
  await tester.tap(find.byTooltip('Abrir menú').first);await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile,'Cuenta').first);await tester.pumpAndSettle();
  expect(find.text('Mi cuenta'),findsOneWidget);expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox.shrink());s.dispose();
 });
}
