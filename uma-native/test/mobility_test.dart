import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

Listing service(int id,{bool authorized=true,String state='Disponible',String publish='publish'})=>Listing({
 'id':id,'title':'Toyota Taxi','transport_service':authorized,'status':publish,
 'url':'https://unmillondeanuncios.online/transporte/servicio/taxi-$id/',
 'categories':[{'id':2,'name':'Taxis','slug':'taxi'}],
 'location':{'city':'Bioko Norte, Malabo'},'route':{'origin':'Malabo','destination':'Luba'},
 'availability':state,'seats':4,
});
void main(){
 test('Un único GPS por vehículo publicado y categoría propia de la ficha',(){
  final result=uniqueFleet([{'id':9,'status':'publish'},{'id':11,'status':'publish'},{'id':17,'status':'pending'}],[{'id':33,'transport_id':9}]);
  expect(result,hasLength(2));
  expect(result.first['id'],'9');
  expect(result.first['from_registration'],isFalse);
  expect(result.last['from_registration'],isTrue);
  expect(serviceRequestCategory(Listing({'categories':[{'slug':'cargo'}]})),'cargo');
  expect(serviceRequestCategory(Listing({'service_kind':'Minibús'})),'bus');
  expect(serviceRequestCategory(Listing({})),'other');
 });

 test('Un coche en venta no es un servicio aunque coincidan título, ruta y categoría',(){
  expect(mobilityRequestCategory('Minibús'),'bus');
  expect(mobilityRequestCategory('Camión'),'cargo');
  expect(providerMatches(service(1,authorized:false),kind:'Taxi'),isFalse);
  expect(providerMatches(service(2,publish:'pending')),isFalse);
  expect(providerMatches(service(3),kind:'Taxi',province:'Bioko Norte',city:'Malabo',to:'Luba',people:4),isTrue);
  expect(providerMatches(service(3),people:5),isFalse);
  expect(providerMatches(service(3),kind:'bus'),isFalse);
  expect(providerMatches(service(3),province:'Litoral'),isFalse);
  expect(providerMatches(service(3,state:'Ocupado'),available:true),isFalse);
  expect(providerMatches(service(3),from:'Luba',to:'Malabo'),isFalse);
 });
 test('La búsqueda GPS ordena distancias y descarta datos antiguos, inválidos, repetidos y ajenos',(){
  final now=DateTime.utc(2026,12,27);
  final ts=now.millisecondsSinceEpoch~/1000;
  Obj point(int id,double offset,{int age=10})=>{'id':id,'latitude':3.75+offset,'longitude':8.77,'seen':ts-age};
  final positions=[point(1,.0015),point(2,.0005),point(2,.0005),point(3,.0005,age:125),point(4,.0005),point(5,.0005),point(6,double.nan),point(7,.003),point(999,.0005)];
  final providers=[service(1),service(2),service(3),service(4,authorized:false),service(5,state:'Desconectado'),service(6),service(7)];
  final results=nearbyProviders(positions,providers,3.75,8.77,.25,now:now);
  expect(results.map((r)=>r['id']).toList(),['2','1']);
  expect(nearbyProviders(positions,providers,3.75,8.77,.1,now:now),hasLength(1));
  expect(nearbyProviders(positions,providers,3.75,8.77,10,now:now),isEmpty);
  expect(mobilityRadii,[.1,.25,.5,1,2,3,5]);
 });
 test('Valida teléfonos, licencia, plazas y tarifas antes de enviar',(){
  expect(mobilityFieldError('price','-10',false),isNotNull);
  expect(mobilityFieldError('seats','0',false),isNotNull);
  expect(mobilityFieldError('license_expiry','2027-02-30',false),isNotNull);
  expect(mobilityFieldError('license_expiry','2027-02-28',false),isNull);
  expect(mobilityFieldError('whatsapp','----',true),isNotNull);
  expect(mobilityFieldError('whatsapp','+240 222 000 000',true),isNull);
  expect(mobilityFieldError('name','',true),isNotNull);
 });
}
