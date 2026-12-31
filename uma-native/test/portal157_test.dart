import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'carousel_fixtures173.dart';

void main(){
 test('La comunidad adapta el número de tarjetas al ancho útil',(){
  expect([320.0,600.0,700.0,960.0,1280.0,1560.0].map(communityColumns157),[1,1,2,3,4,4]);
 });
 testWidgets('El carrusel deja navegar y abre la ficha que corresponde',(tester)async{
  String selected='';
  final items=[for(int i=1;i<=2;i++)product173(i,fields:{'title':'UMA $i','description':'Muestra $i'})];
  await primePhotos173(items);
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:SizedBox(width:300,height:360,child:LatestCarousel(items:items,detail:(x)=>selected=x.id)))));
  expect(find.text('UMA 1'),findsOneWidget);
  expect(find.text('Malabo'),findsOneWidget);
  await tester.drag(find.byType(PageView),const Offset(-265,0));
  await tester.pumpAndSettle();
  expect(find.text('UMA 2'),findsOneWidget);
  await tester.tap(find.text('UMA 2'));
  expect(selected,'2');
  await tester.pumpWidget(const SizedBox.shrink());
 });
 testWidgets('La galería descarta vídeos externos y permite elegir un vídeo de UMA',(tester)async{
  final x=Listing({'id':10,'videos':[{'url':'https://example.org/one.mp4'},{'url':'https://unmillondeanuncios.online/c.mp4'}]});
  await tester.pumpWidget(MaterialApp(home:Scaffold(body:SizedBox(width:300,child:ListingGallery157(item:x)))));
  expect(find.byIcon(Icons.play_circle_outline),findsOneWidget);
  expect(find.byIcon(Icons.chevron_right),findsNothing);
 });
 testWidgets('Las tarjetas bloquean los enlaces que suplantan WhatsApp',(tester)async{
  await tester.pumpWidget(const MaterialApp(home:Scaffold(body:CommunityCard157(item:{'type':'channel','url':'https://whatsapp.com.example.org/channel/bad','title':'Invalido'}))));
  expect(find.text('Invalido'),findsNothing);
  expect(find.byType(FilledButton),findsNothing);
 });
}
