import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;

void main(){
  test('Progreso de Play solo con contadores observados',(){
    final stamp=DateTime.utc(2026);
    final a=UmaDownload169.from({'state':'downloading','done':10,'total':100},at:stamp);
    final b=UmaDownload169.from({'state':'downloading','done':40,'total':100},previous:a,at:stamp.add(const Duration(seconds:2)));
    expect(a.speed,isNull);expect(b.progress,.4);expect(b.speed,15);expect(b.caption,contains('40 %'));
    expect(UmaDownload169.from({'done':12,'total':0}).progress,isNull);
    expect(UmaDownload169.from({'done':22,'total':21}).progress,isNull);
    expect(UmaDownload169.from({'state':'ready'}).busy,isFalse);
    expect(UmaDownload169.from({'state':'installing'}).busy,isTrue);
  });
  final item=<String,dynamic>{'status':'published','platform':'windows','version':'2.0.28','code':171,'date':'2026-12-31','size':1690,
   'url':'https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download/v2.0.28/UMA-2.0.28-Setup-x64.exe',
   'sha256':'a'*64,'signer':'b'*64,'notes':'Mejoras de lectura.'};
  List<UmaRelease> read(List data)=>UmaRelease.parse({'schema':1,'releases':data});
  test('El catálogo vacío no ofrece una descarga ficticia',(){expect(read([]),isEmpty);});
  test('La versión debe avanzar en código y nombre',(){
    expect(read([item]).single.newer,isTrue);
    expect(read([{...item,'code':umaClientBuild}]).single.newer,isFalse);
    expect(read([{...item,'version':'2.0.24','url':(item['url'] as String).replaceAll('2.0.28','2.0.24')}]).single.newer,isFalse);
  });
  test('Sin confundir canales ni aceptar destinos arbitrarios',(){
    expect(()=>read([item,item]),throwsFormatException);
    for(final diff in [{'url':'https://example.org/x.exe'},{'code':0},{'status':'draft'},{'size':-2},{'date':'2026-02-30'},{'platform':'android'},{'notes':'<b>x</b>'},{'signer':''},{'sha256':'abc'},{'unexpected':true},{'notes':' Actualización'}]){
      expect(()=>read([{...item,...diff}]),throwsFormatException);
    }
  });
  test('La web se compara con su propio paquete y una versión posterior',(){
    final web={'package_name':'uma_native','app_name':'uma_native','build_number':'171','version':'2.0.28'};
    expect(umaClientBuild,170);
    expect(umaClientVersion,'2.0.27');
    expect(UmaWebRelease169.parse(web).newer,isTrue);
    for(final older in [{'build_number':'170'},{'version':'2.0.27'},{'version':'2.0.25'}]){
      expect(UmaWebRelease169.parse({...web,...older}).newer,isFalse);
    }
    for(final bad in [{'app_name':'otra'},{'package_name':'otra'},{'build_number':'0169'},{'build_number':'2147483648'},{'version':'2.2.3-beta'}]){
      expect(()=>UmaWebRelease169.parse({...web,...bad}),throwsFormatException);
    }
    expect(()=>UmaWebRelease169.parse(item),throwsFormatException);
  });
  test('Se cancela la descarga si la versión cambia o ya no figura',(){
    final r=read([item]).single;
    expect(r.samePackage(read([item]).single),isTrue);
    expect(r.samePackage(null),isFalse);
    for(final edit in [{'size':1984},{'code':172},{'sha256':'d'*64},{'signer':'c'*64},{'notes':'Novedades distintas'}]){
      expect(r.samePackage(read([{...item,...edit}]).single),isFalse);
    }
  });
  testWidgets('La barra muestra el progreso solo durante la consulta y no duplica la acción',(tester)async{
    int count=0;
    Future<void> draw(bool busy)async{
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:Align(alignment:Alignment.topCenter,child:
        SizedBox(width:310,child:UmaUpdateBar169(
          label:busy?'Comprobando versiones…':'UMA 2.0.28 disponible',
          action:busy?'Espera…':'Ver novedades',busy:busy,available:!busy,open:(){count++;}))))));
    }
    await draw(true);
    expect(find.byType(LinearProgressIndicator),findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('uma-version-details')));
    expect(count,0);
    await draw(false);
    expect(find.byType(LinearProgressIndicator),findsNothing);
    expect(find.text('Ver novedades'),findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('uma-version-details')));
    expect(count,1);
    await tester.pumpAndSettle();
    expect(tester.takeException(),isNull);
  });
}
