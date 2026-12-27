import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

void main(){
 test('Notificaciones solo abren destinos compatibles de UMA',(){
  expect(umaNotificationPath('https://unmillondeanuncios.online/transporte/',[]),'/transporte/');
  expect(umaNotificationPath('/anuncios/?id=27',[]),'/anuncios/?id=27');
  for(final path in ['https://example.org/empleos/','//unmillondeanuncios.online/','/wp-admin/','/anuncios/?id=0','javascript:alert(1)']){
   expect(umaNotificationPath(path,[]),'/notificaciones/');
  }
 });
 test('No duplica imágenes y rechaza URL de otros sitios',(){
  const item={'path':'/publicar/','image':'https://unmillondeanuncios.online/c.webp'};
  expect(umaCampaigns([item,item,{...item,'path':'//example.com'},{...item,'image':'https://example.com/c.jpg'}]),[item]);
  expect(umaCampaigns([]),isEmpty);
 });
 test('Formularios comprueban el dato conservando los campos opcionales',(){
  expect(umaFieldError({'type':'text','required':true},'  '),isNotNull);
  expect(umaFieldError({'type':'email'},''),isNull);
  expect(umaFieldError({'type':'email'},'abc'),isNotNull);
  expect(umaFieldError({'type':'email'},'test@example.org'),isNull);
  expect(umaFieldError({'type':'url'},'javascript:alert(1)'),isNotNull);
  expect(umaFieldError({'type':'tel'},'+240 000 000 000'),isNull);
 });
}
