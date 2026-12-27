import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/model.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Obj row(int id,{String status='publish',String expiry='2099-12-31T00:00:00Z'})=>{'id':id,'title':'Taxi Malabo','description':'Vehículo en alquiler','url':'https://unmillondeanuncios.online/taxi-malabo/','status':status,'expires_at':expiry,'price':2800000,'currency':'XAF','location':{'city':'Malabo'},'categories':[{'id':406,'name':'Transporte','slug':'transporte'}],'images':[{'url':'https://unmillondeanuncios.online/wp-content/taxi.png'},{'url':'https://outside.invalid/image.png'}],'public_contact':{'phone':'+240222000000'}};
class FakeApi extends PublicApi {
 final List<Obj> pages;
 FakeApi(this.pages);
 @override Future<Obj> get(String path,{Map<String,String>? query})async=>pages[int.parse(query!['page']!)-1];
}
Obj page(int n,int total,bool next,List<Obj> items)=>{'success':true,'data':{'items':items,'pagination':{'page':n,'total':total,'has_next':next}}};
void main(){
 test('transport search uses origin and destination independently',(){
 final l=Listing({...row(1),'route':{'origin':'Malabo','destination':'Bata'}});
 expect(transportMatches(l,'Taxi','Malabo','Bata'),true);
 expect(transportMatches(l,'Taxi','Bata','Malabo'),false);
 expect(transportMatches(l,'Taxi','Malabo','Luba'),false);
 expect(transportMatches(Listing(row(1)),'Taxi','Malabo','Bata'),false);
 });
 test('transport service returns real bare array including empty routes',()async{
  final a=PublicApi(MockClient((r)async{expect(r.url.path,'/wp-json/uma/v2/transport/routes');return http.Response('[]',200);}));
  expect((await a.get('/wp-json/uma/v2/transport/routes'))['items'],isEmpty);
 });
 test('transport taxonomy recognizes subcategories without forcing GPS coordinates',(){
  final l=Listing({...row(7),'categories':[{'id':999,'name':'Transporte de pasajeros','slug':'transporte-pasajeros'}]});
  expect(transportMatches(l,'Taxi','Malabo',''),true);
  expect(transportMatches(l,'Taxi','Bata',''),false);
 });
 test('transport-specific catalogue remains distinct from marketplace',()async{
 final raw={...row(4744),'title':'Toyota','transport_service':true,'categories':[{'id':912,'name':'Taxis'}],'route':{'origin':'Malabo Centro','destination':'Bata'}};
 final a=PublicApi(MockClient((r)async{expect(r.url.path,'/wp-json/uma-flutter/v1/transport/services');return http.Response.bytes(utf8.encode(jsonEncode(page(1,1,false,[raw]))),200,headers:{'content-type':'application/json; charset=utf-8'});}));
 final l=(await a.listings(transport:true)).single;
 expect(l.transportService,true);expect(transportMatches(l,'Taxi','Malabo','Bata'),true);expect(transportMatches(l,'Taxi','Bata','Malabo'),false);
 });
 test('complete listing schema and public contacts only',(){final l=Listing(row(1));expect(l.live,true);expect(l.matches('alquiler malabo','406'),true);expect(l.price,'2.800.000 XAF');expect(l.images.length,1);expect(l.contact['phone'],'+240222000000');});
 test('expired or unpublished never displayed',(){expect(Listing(row(2,status:'draft')).live,false);expect(Listing(row(3,expiry:'2020-01-01T00:00:00Z')).live,false);});
 test('route safety and no retired modules',(){for(final p in ['//other.test','/crm-msv/','/canal-sol/','/wp-admin/','/transporte/gemini/','https://example.com','/a/../b']){expect(permittedRoute(p),false);}expect(permittedRoute('/directorios/?sector=salud'),true);expect(validSite('https://unmillondeanuncios.online.evil.test'),false);});
 test('complete pagination with exact IDs',()async{final a=FakeApi([page(1,2,true,[row(1)]),page(2,2,false,[row(2)])]);expect((await a.listings()).map((x)=>x.id),['1','2']);});
 test('partial or duplicate catalog rejected',()async{await expectLater(FakeApi([page(1,2,false,[row(1)])]).listings(),throwsFormatException);await expectLater(FakeApi([page(1,2,true,[row(1)]),page(2,2,false,[row(1)])]).listings(),throwsFormatException);});
}

