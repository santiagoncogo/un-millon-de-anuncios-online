import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Listing vehicle(int id,{Obj changes=const{}})=>Listing({
 'id':id,'title':'Camry $id','url':'https://unmillondeanuncios.online/anuncio/$id/',
 'price':4000000,'currency':'XAF','status':'publish','location':{'city':'Malabo'},
 'categories':[{'id':2,'name':'Vehículos'}],
 'condition':'Usado','attributes':{'brand':'Toyota','model':'Camry','mileage':'23000 km'},
 ...changes});
const features={'schema':1,'search':true,'compare':true};
Obj endpoint(int now,{Obj changes=const{}})=>{
 'schema':1,'as_of':now,'next_cursor':null,'items':[
 {'id':1,'url':vehicle(1).url,'expires':now+120,'price':3000000,'original':4000000,...changes}]};
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 setUp((){comercio170.apply(features);SharedPreferences.setMockInitialValues({});FlutterSecureStorage.setMockInitialValues({});});
 tearDown(()=>comercio170.apply(null));
 test('Presupuesto, condición y ciudad se convierten en filtros conservables, sin ubicaciones ocultas',(){
   final cars=[vehicle(1),vehicle(2,changes:{'price':5000000}),vehicle(3,changes:{'show_location':false}),
     vehicle(4,changes:{'condition':'Nuevo'}),vehicle(5,changes:{'price':null}),
     vehicle(6,changes:{'currency':'EUR'}),vehicle(7,changes:{'location':{'city':'Bata'}})];
   const search=Search170(query:'Toyota usado en Malabo por menos de 5.000.000 FCFA');
   final parsed=naturalSearch177(search,cars);
   expect(parsed.query,'Toyota');expect(parsed.condition,'used');expect(parsed.city,'Malabo');expect(parsed.max,4999999);
   expect(search.results(cars).single.id,'1');expect(Search170.parse(parsed.data)!.results(cars).single.id,'1');
   expect(const Search170(query:'Toyota usado en Malabo hasta 5 000 000 XAF').results(cars),hasLength(2));
   expect(const Search170(query:'Toyota usado en Malabo por menos de 5.000.000 EUR').results(cars),isEmpty);
   expect(const Search170(query:'Toyota usado en Malabo por menos de 5.000,000 XAF').results(cars),isEmpty);
   expect(const Search170(query:'Toyota usado en Malabo por menos de 5.000.000 FCFA',min:6000000).results(cars),isEmpty);
 });
 test('Las referencias y GTIN son exactos y no se buscan en datos privados',(){
  expect(validProductCode177('4006381333931'),isTrue);expect(validProductCode177('4006381333932'),isFalse);
  expect(validProductCode177('036000291452'),isTrue);expect(validProductCode177('00000000'),isFalse);
  final cars=[vehicle(1,changes:{'ean':'4006381333931','sku':'TT-23'}),vehicle(2,changes:{'ean':'4006381333932','sku':'TT-231'}),
    vehicle(3,changes:{'status':'draft','sku':'TT-23'}),vehicle(4,changes:{'public_contact':{'sku':'TT-23'}})];
  expect(const Search170(query:'ref:tt-23').results(cars).single.id,'1');
  expect(const Search170(query:'ean:4006381333931').results(cars).single.id,'1');
  expect(const Search170(query:'EAN:4006381333932').results(cars),isEmpty);
  expect(Search170.parse({...const Search170().data,'code':'<no>'}),isNull);
 });
 test('Facetas y comparación usan atributos declarados solo en grupos aplicables',(){
   for(final row in [('Vehículos','mileage','Kilometraje'),('Inmuebles','surface','Superficie'),
    ('Tecnología','ram','Memoria RAM'),('Moda','size','Talla'),('Empleos','contract','Contrato'),
    ('Servicios','specialty','Especialidad'),('Empresas','supplier_type','Tipo de proveedor')]){
     final ad=vehicle(1,changes:{'categories':[{'id':2,'name':row.$1}],'attributes':{row.$2:'dato','phone':'privado'}});
     final f=facets176(ad);
     expect(f[row.$3],'dato',reason:row.$1);expect(compareFields170(ad)[row.$3],'dato');
     expect(f.values, isNot(contains('privado')));
     expect(Search170.parse(Search170(category:'2',facets:{row.$3:'dato'}).data)!.results([ad]),hasLength(1));
    }
 });
 test('Las ofertas solo aparecen con precio, vigencia, origen e identidad verificados',(){
   final now=ShopOffers177.now;
   final items=[vehicle(1)];
   expect(ShopOffers177.parse(endpoint(now)).resolve(items).single.price,3000000);
   expect(ShopOffers177.parse(endpoint(now)).resolve([vehicle(1,changes:{'status':'pending'})]),isEmpty);
   expect(ShopOffers177.parse(endpoint(now)).resolve([vehicle(1,changes:{'available':false})]),isEmpty);
   for(final changes in <Obj>[{'expires':null},{'expires':now},{'original':3000000},{'price':null},{'price':7000000},{'url':'https://example.com/'},{'url':vehicle(2).url}]){
     expect(ShopOffers177.parse(endpoint(now,changes:changes)).resolve(items),isEmpty);
   }
   expect(()=>ShopOffers177.parse(endpoint(now-300)),throwsFormatException);
   expect(()=>ShopOffers177.parse({...endpoint(now),'next_cursor':5},cursor:5),throwsFormatException);
 });
 test('Un registro dañado no se reemplaza por una lista vacía',(){
   expect(readLists177(null),isEmpty);expect(readLists177('{"Viajes":["17"]}')['Viajes'],['17']);
   for(final raw in ['[]','{"x":["1","1"]}','{"<x>":["1"]}','{"x":["-1"]}','{"x":[{}]}']){
     expect(()=>readLists177(raw),throwsFormatException);
   }
 });
 testWidgets('Inicio conserva acciones operativas en seis idiomas, RTL y temas claro y oscuro',(t)async{
   await t.binding.setSurfaceSize(const Size(320,600));addTearDown(()=>t.binding.setSurfaceSize(null));
   for(final lang in ['es','fr','en','pt','zh','ar']){
     final s=UmaStore()..listings=[vehicle(1),vehicle(2,changes:{'sku':'REF-1'})]..lang=lang;
     await t.pumpWidget(MaterialApp(theme:lang=='ar'?ThemeData.dark():ThemeData.light(),
       home:Scaffold(body:Directionality(textDirection:lang=='ar'?TextDirection.rtl:TextDirection.ltr,
         child:Shop177(s:s,query:(_){})))));
     await t.pumpAndSettle();expect(find.byIcon(Icons.qr_code_2),findsOneWidget);
     expect(find.byIcon(Icons.compare_arrows_rounded),findsOneWidget);expect(find.byIcon(Icons.local_offer_outlined),findsNothing);
     expect(t.takeException(),isNull);
   }
   comercio170.apply(null);await t.pumpAndSettle();expect(find.byType(InkWell),findsNothing);
   await t.pumpWidget(const SizedBox());
 });
 testWidgets('El acceso a Ofertas se confirma con la API y conduce a la selección pública',(t)async{
   var calls=0;
   final payload=jsonEncode(endpoint(ShopOffers177.now));
   final client=MockClient((r)async{
      expect(r.url.path,'/wp-json/uma-centro/v1/ofertas');calls++;
      return http.Response(payload,200,headers:{'content-type':'application/json'});
   });
   final s=UmaStore(api:PublicApi(client))..online=true..ready=true..lastSync=DateTime.now()..listings=[vehicle(1)];
   await t.pumpWidget(MaterialApp(home:Scaffold(body:Shop177(s:s,query:(_){}))));
   // Wait for the capability check, the response stream and the rebuild.
   for(int i=0;i<10&&find.byIcon(Icons.local_offer_outlined).evaluate().isEmpty;i++){
     await t.runAsync(() async => Future<void>.delayed(const Duration(milliseconds:25)));
     await t.pump(const Duration(milliseconds:50));
   }
   await t.pumpAndSettle();
   expect(calls,1);
   final dynamic state=t.state(find.byType(Shop177));
   expect(state.busy,isFalse,reason:'HTTP should finish before opening the offer');
   expect(state.offers,isA<ShopOffers177>(),reason:'No response was retained');
   expect((state.offers as ShopOffers177).rows,hasLength(1));
   expect((state.offers as ShopOffers177).resolve(s.listings),hasLength(1));
   expect(comercio170.search,isTrue);
   expect(find.byIcon(Icons.local_offer_outlined),findsOneWidget);
   await t.tap(find.byIcon(Icons.local_offer_outlined));await t.pumpAndSettle();
   expect(find.text('3000000 FCFA'),findsOneWidget);expect(find.text('Camry 1'),findsOneWidget);
   await t.pumpWidget(const SizedBox());client.close();
 });
 testWidgets('Guardar para después funciona sin red y conserva solo el ID local',(t)async{
   final s=UmaStore()..listings=[vehicle(1)]..prefs=await SharedPreferences.getInstance();
   await t.pumpWidget(MaterialApp(home:Scaffold(body:Builder(builder:(c)=>listsButton177(c,s,s.listings.first)))));
   await t.tap(find.text('Añadir a una lista'));await t.pumpAndSettle();
   await t.tap(find.byIcon(Icons.bookmark_border));await t.pumpAndSettle();
   expect(await s.secure.read(key:shopScope177(s)!), '{"":["1"]}');
   await t.tap(find.byIcon(Icons.bookmark));await t.pumpAndSettle();
   expect(await s.secure.read(key:shopScope177(s)!),isNull);
   await t.pumpWidget(const SizedBox());
 });
}
