import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;

void main(){
  final item=<String,dynamic>{'status':'published','platform':'windows','version':'2.0.26','code':169,'date':'2026-12-31','size':1690,
   'url':'https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download/v2.0.26/UMA-2.0.26-Setup-x64.exe',
   'sha256':'a'*64,'signer':'b'*64,'notes':'Mejoras de lectura.'};
  List<UmaRelease> read(List data)=>UmaRelease.parse({'schema':1,'releases':data});
  test('El catálogo vacío no ofrece una descarga ficticia',(){expect(read([]),isEmpty);});
  test('La versión debe avanzar en código y nombre',(){
    expect(read([item]).single.newer,isTrue);
    expect(read([{...item,'code':umaClientBuild}]).single.newer,isFalse);
    expect(read([{...item,'version':'2.0.24','url':(item['url'] as String).replaceAll('2.0.26','2.0.24')}]).single.newer,isFalse);
  });
  test('Sin confundir canales ni aceptar destinos arbitrarios',(){
    expect(()=>read([item,item]),throwsFormatException);
    for(final diff in [{'url':'https://example.org/x.exe'},{'code':0},{'status':'draft'},{'size':-2},{'date':'2026-02-30'},{'platform':'android'},{'notes':'<b>x</b>'},{'signer':''},{'sha256':'abc'},{'unexpected':true},{'notes':' Actualización'}]){
      expect(()=>read([{...item,...diff}]),throwsFormatException);
    }
  });
}
