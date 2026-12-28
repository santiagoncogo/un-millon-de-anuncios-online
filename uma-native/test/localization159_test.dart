import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
void main(){
 test('c159 localizes account, enrollment, browser, transport, sharing and catalog controls',(){
  const labels=[
   '¿Quieres probar UMA en Android?', 'Más tarde', 'No volver a mostrar',
   'Ya participo', 'Participar en la prueba', 'Abrir Google Play',
   'Usa tu cuenta de Google para participar. Si la prueba requiere invitación, necesitarás una cuenta autorizada. Después podrás instalar o actualizar UMA en Google Play.',
   'Avisos en el navegador', 'Bloquear UMA al salir','No leídas','Leídas',
   'Compartir en UMA','¿Reemplazar el borrador guardado?',
   'Vincular mi empresa','Vincular mi vehículo','Vincular canal',
   'Casas, pisos, locales y terrenos','Estamos ubicados en Malabo, Guinea Ecuatorial',
  ];
  for(final label in labels){
   expect(umaTranslate('es',label),label);
   for(final lang in ['fr','en','pt','zh','ar']){
    expect(umaTranslate(lang,label),isNot(label),reason:'$lang $label');
   }
  }
 });
 test('c159 translates only the ribbon label and preserves contact and ad data',(){
  expect(umaTranslate('en','Destacado · Casa en Bata · 85.000 XAF'),'Featured · Casa en Bata · 85.000 XAF');
  expect(umaTranslate('en','Gerencia · correo@example.org'),'Management · correo@example.org');
  expect(umaTranslate('fr','España · +34 123'),'Espagne · +34 123');
  expect(umaTranslate('ar','Mi coche · 800.000 XAF'),'Mi coche · 800.000 XAF');
 });
}
