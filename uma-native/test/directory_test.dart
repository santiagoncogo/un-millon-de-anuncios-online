import 'package:flutter/material.dart';
import 'package:uma_native/model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart';
import 'package:uma_native/account.dart';

class _FormSession extends AccountSession{
  @override bool get connected=>true;
  @override Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
    expect(method,'GET');
    expect(path,'$directoryApi/options');
    return {
      'types':{'local':'Empresa','hotel':'Hotel'},
      'schemas':{
        'local':[{'name':'specific_1','label':'Sector','kind':'text'}],
        'hotel':[{'name':'specific_1','label':'Habitaciones','kind':'number'}]
      },
      'country':'GQ','countries':{'GQ':'Guinea Ecuatorial'},
      'regions':{'BN':'Bioko Norte'},'cities':{'GQ-BN':['Malabo']}
    };
  }
}

void main(){
  testWidgets('El tipo seleccionado carga sus campos y ciudades en pantalla estrecha',(tester)async{
    await tester.binding.setSurfaceSize(const Size(360,760));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final store=UmaStore(account:_FormSession());
    await tester.pumpWidget(MaterialApp(home:DirectoryFormPage(s:store,initialType:'hotel')));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w)=>w is TextField&&w.decoration?.label is UmaLabel&&(w.decoration!.label as UmaLabel).data=='Habitaciones'),findsOneWidget);
    expect(find.byWidgetPredicate((w)=>w is TextField&&w.decoration?.label is UmaLabel&&(w.decoration!.label as UmaLabel).data=='Sector'),findsNothing);
    expect(find.text('Malabo'),findsNothing);
    await tester.ensureVisible(find.text('Bioko Norte'));
    await tester.tap(find.text('Bioko Norte'));
    await tester.pumpAndSettle();
    expect(find.text('Malabo'),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    store.dispose();
  });
  test('El formulario solo admite los dos métodos y rutas previstos',(){
    expect(allowedPrivate('$directoryApi/options','GET'),isTrue);
    expect(allowedPrivate('$directoryApi/create','POST'),isTrue);
    expect(allowedPrivate('$directoryApi/options','POST'),isFalse);
    expect(allowedPrivate('$directoryApi/create','GET'),isFalse);
    expect(allowedPrivate('$directoryApi/create/1','POST'),isFalse);
  });
  test('No se confirma una ficha distinta ni un borrador',(){
    final uuid=uuid4();
    final result=<String,dynamic>{'id':14,'uuid':uuid,'status':'pending'};
    expect(directoryReceipt(result,uuid),isTrue);
    expect(directoryReceipt(result,uuid4()),isFalse);
    expect(directoryReceipt({...result,'status':'draft'},uuid),isFalse);
    expect(directoryReceipt({...result,'id':0},uuid),isFalse);
  });
  test('Los adjuntos respetan el formato, el número y el peso conjunto',(){
    const photo=MediaAttachment(name:'logo.WEBP',size:8*1024*1024);
    const video=MediaAttachment(name:'visita.mp4',size:24*1024*1024);
    expect(validDirectoryMedia({'featured_image':[photo],'videos[]':[video]}),isTrue);
    expect(validDirectoryMedia({'featured_image':[photo,photo]}),isFalse);
    expect(validDirectoryMedia({'gallery[]':[photo,photo],'videos[]':[video]}),isFalse);
    expect(validDirectoryMedia({'gallery[]':[video]}),isFalse);
    expect(validDirectoryMedia({'videos[]':[photo]}),isFalse);
    expect(validDirectoryMedia({'file':[photo]}),isFalse);
    expect(validDirectoryMedia({'gallery[]':List.filled(11,const MediaAttachment(name:'foto.jpg',size:18))}),isFalse);
  });
}
