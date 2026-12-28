import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

void main(){
 test('Office slides open only the specific office or mail address shown',(){
   final items=homeArt159([]);
   for(final row in items){
     final destination=campaignContact162(txt(row['image']));
     final label=txt(row['caption']);
     if(label.startsWith('+')){
       expect(destination?.host,'wa.me');
       expect(destination?.path,'/'+label.replaceAll(RegExp(r'\D'),''));
     }else if(label.contains('@')){
       expect(destination?.scheme,'mailto');
       expect(destination?.path,label);
     }else{
       expect(destination,isNull);
     }
   }
   expect(campaignContact162('https://unmillondeanuncios.online/assets/spot159-0.webp'),isNull);
   expect(campaignCaption162({'path':'/anuncios/?id=13'}),'Ver anuncio');
   expect(campaignCaption162({'path':'/planes-publicidad/'}),'Ver planes de publicidad');
   expect(campaignCaption162({'description':'Promoción del mes'}),'Promoción del mes');
 });
 test('Desktop lead accounts for the real available area; phone hero stays within a portrait screen',(){
   for(final width in [900.0,1080.0,1400.0,2140.0]){
    for(final viewport in [380.0,432.0,516.0,760.0,992.0]){
      final lead=homeLead162(width,viewport,populated:true);
      expect(lead.side+lead.panel+12+30,lessThanOrEqualTo(viewport-23.99));
      expect(lead.side,greaterThanOrEqualTo(212));
    }
   }
   expect(mobileHeroHeight162(340,312),288.0);
 });
 testWidgets('Legible campaign content and green status at small and large widths',(t)async{
  final s=UmaStore();
  addTearDown(s.dispose);
  for(final width in [320.0,1280.0]){
    t.view.devicePixelRatio=1;
    t.view.physicalSize=Size(width,720);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for(final item in homeArt159([])){
      await t.pumpWidget(MaterialApp(home:Scaffold(body:Column(children:[
        StatusRibbon(s:s),SizedBox.square(dimension:212,child:artCard159(item))
      ]))));
      expect(t.widget<Material>(find.byKey(const Key('status-ribbon'))).color,green);
      expect(find.text(txt(item['description'])),findsOneWidget);
      expect(find.text(txt(item['caption'])),findsOneWidget);
      expect(t.takeException(),isNull);
    }
  }
  await t.pumpWidget(const SizedBox.shrink());
 });
}
