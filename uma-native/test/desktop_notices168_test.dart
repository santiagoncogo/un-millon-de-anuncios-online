import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/account.dart';
import 'package:uma_native/main.dart' show WindowsNotices168;

class _Inbox168 extends AccountSession {
  _Inbox168() {profile={'id':31};}
  List<Json> items=[];
  int reads=0;
  Completer<Json>? pendingReply;
  @override bool get connected=>profile['id']!=null;
  @override Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
    if(method!='GET'||path!='/wp-json/uma-flutter/v1/inbox')throw StateError('Se esperaba una lectura de la bandeja.');
    ++reads;
    final wait=pendingReply;
    if(wait!=null)return wait.future;
    return {'user_id':profile['id'],'items':items};
  }
}

void main(){
  testWidgets('Windows sondea la bandeja con permiso, evita repeticiones y se detiene al salir',(tester)async{
    const channel=MethodChannel('uma/windows-notices');
    final bus=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final sent=<MethodCall>[];
    int state=1;
    bool available=false;
    bus.setMockMethodCallHandler(channel,(call)async{
      sent.add(call);
      if(call.method=='trayState')return state;
      if(call.method=='tray'&&call.arguments==true)return available;
      return true;
    });
    addTearDown(()=>bus.setMockMethodCallHandler(channel,null));
    final a=_Inbox168();
    addTearDown(a.dispose);
    await a.setDesktopTray(true);
    expect(sent,isEmpty);
    await a.refreshNotices();
    a.setDesktopAlerts(true);
    await a.setDesktopTray(true);
    expect(a.desktopTrayEnabled,isFalse);
    expect(a.desktopTrayMessage,isNotEmpty);
    available=true;
    await a.setDesktopTray(true);
    expect(a.desktopTrayEnabled,isTrue);
    a.items.add({'id':7,'title':'Solicitud aceptada','body':'Tu anuncio ya está disponible'});
    await tester.pump(const Duration(seconds:20));
    expect(a.reads,1);
    state=2;
    await tester.pump(const Duration(seconds:20));
    await tester.pump();
    expect(a.reads,2);
    expect(sent.singleWhere((c)=>c.method=='show').arguments,
      {'title':'Solicitud aceptada','body':'Tu anuncio ya está disponible'});
    await tester.pump(const Duration(seconds:20));
    expect(sent.where((c)=>c.method=='show').length,1);
    await a.setDesktopTray(false);
    expect(a.desktopTrayEnabled,isFalse);
    final n=a.reads;
    await tester.pump(const Duration(seconds:60));
    expect(a.reads,n);
    await a.setDesktopTray(true);
    a.profile={'id':32};
    a.changed();
    await tester.pump();
    expect(a.desktopTrayEnabled,isFalse);
    expect(sent.lastWhere((c)=>c.method=='tray').arguments,isFalse);
    await tester.pump(const Duration(seconds:60));
    expect(a.reads,n);
  },variant:TargetPlatformVariant.only(TargetPlatform.windows));
  testWidgets('Windows usa una sola ventana, retira la anterior y limpia al cambiar de cuenta',(tester)async{
    const channel=MethodChannel('uma/windows-notices');
    final bus=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final sent=<MethodCall>[];
    bool available=true;
    bus.setMockMethodCallHandler(channel,(call)async{
      sent.add(call);
      return call.method=='clear'||available;
    });
    addTearDown(()=>bus.setMockMethodCallHandler(channel,null));
    final a=_Inbox168();
    addTearDown(a.dispose);
    a.setDesktopAlerts(true);
    await a.refreshNotices();
    expect(sent,isEmpty);
    a.items.add({'id':1,'title':'Respuesta','body':'Confirmada','href':'https://example.org'});
    await a.refreshNotices();
    expect(sent.single.method,'show');
    expect(sent.single.arguments,{'title':'Respuesta','body':'Confirmada'});
    expect(a.desktopNotice,isNull);
    await a.refreshNotices();
    expect(sent.length,1);
    a.setDesktopAlerts(false);
    await tester.pump();
    expect(sent.last.method,'clear');
    a.setDesktopAlerts(true);
    available=false;
    a.items.add({'id':2,'title':'Solicitud','body':'Revisada'});
    await a.refreshNotices();
    expect(a.desktopNotice?['id'],2);
    a.dismissDesktopNotice(a.desktopNotice!);
    available=true;
    a.items.add({'id':3,'title':'Otro aviso','body':'Descripción'});
    await a.refreshNotices();
    expect(sent.last.method,'show');
    a.profile={'id':32};
    a.changed();
    await tester.pump();
    expect(sent.last.method,'clear');
    expect(a.desktopEnabled,isFalse);
    expect(a.desktopNotice,isNull);
  },variant:TargetPlatformVariant.only(TargetPlatform.windows));
  test('Se recupera el texto del aviso frente a un encabezado genérico',(){
    final item=normalizeNotice168({
      'title':'Nuevo aviso en tu cuenta.',
      'body':'Entra en Un Millón de Anuncios para consultar tus notificaciones.',
      'notification':{'title':'<b>Cambio de estado</b>'},
      'data':{'description':'Tu solicitud está en revisión.'},
    });
    expect(item['title'],'Cambio de estado');
    expect(item['body'],'Tu solicitud está en revisión.');
    expect(androidNotice165(item)['body'],item['body']);
    expect(normalizeNotice168({'titulo':'Anuncio','mensaje':'Actualizado'})['title'],'Anuncio');
    expect(normalizeNotice168({'subject':'Venta','intro':'Nueva respuesta'})['body'],'Nueva respuesta');
  });
  test('El cuerpo único se conserva. Los avisos vacíos o leídos no se repiten',(){
    expect(androidNotice165({'message':'Cita a las 17 h'})['title'],'Cita a las 17 h');
    expect(androidNotice165({'title':'Nuevo aviso en tu cuenta'})['title'],'');
    expect(normalizeNotice168({'description':{'test':'no imprimir'}})['body'],'');
    expect(newNotices165([
      {'id':2,'title':'Nuevo aviso en tu cuenta'},
      {'id':3,'title':'<script>demo()</script>'},
      {'id':4,'title':'Leído','read':'1'},
      {'id':5,'title':'Leído','is_read':1},
      {'id':6,'text':'Llegó el paquete'},
    ],<String>{}).map((n)=>n['id']),[6]);
  });
  testWidgets('Windows exige consentimiento, descarta duplicados y aísla cada sesión',(tester)async{
    final a=_Inbox168();
    addTearDown(a.dispose);
    const channel=MethodChannel('uma/windows-notices');
    final bus=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bus.setMockMethodCallHandler(channel,(call)async=>call.method=='clear');
    addTearDown(()=>bus.setMockMethodCallHandler(channel,null));
    int opens=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:WindowsNotices168(account:a,openInbox:(){opens++;}))));
    a.items=[{'id':80,'title':'Existente'}];
    await a.refreshNotices();
    a.items.add({'id':81,'title':'Antes de aceptar'});
    await a.refreshNotices();
    expect(a.desktopNotice,isNull);
    a.setDesktopAlerts(true);
    a.items.addAll([
      {'id':82,'recipient_id':32,'title':'Otra cuenta'},
      {'id':83,'title':'Leída','read':true},
      {'id':101,'data':{'user_id':32,'title':'Cuenta diferente'}},
      {'id':84,'subject':'Respuesta','intro':'Gracias por tu oferta'},
      {'id':84,'subject':'Respuesta','intro':'Gracias por tu oferta'},
    ]);
    await a.refreshNotices();
    await tester.pumpAndSettle();
    expect(a.notices.where((r)=>r['id']==82||r['id']==101),isEmpty);
    expect(find.text('Respuesta'),findsOneWidget);
    expect(find.text('Gracias por tu oferta'),findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('uma-open-desktop-notice')));
    await tester.pumpAndSettle();
    expect(opens,1);
    expect(a.desktopNotice,isNull);
    final before=a.items;
    a.items=[];
    await a.refreshNotices();
    a.items=before;
    await a.refreshNotices();
    expect(a.desktopNotice,isNull);
    a.items.add({'id':85,'title':'Aviso posterior'});
    await a.refreshNotices();
    expect(a.desktopNotice?['id'],85);
    a.setDesktopAlerts(false);
    expect(a.desktopNotice,isNull);
    a.setDesktopAlerts(true);
    final lateReply=Completer<Json>();
    a.pendingReply=lateReply;
    final oldFlight=a.refreshNotices();
    a.profile={'id':32};
    a.changed();
    expect(a.notices,isEmpty);
    expect(a.desktopEnabled,isFalse);
    a.pendingReply=null;
    a.items=[{'id':90,'title':'Cuenta actual'}];
    await a.refreshNotices();
    lateReply.complete({'user_id':31,'items':[{'id':86,'title':'Cuenta anterior'}]});
    await oldFlight;
    await tester.pumpAndSettle();
    expect(a.notices.single['id'],90);
    expect(a.desktopNotice,isNull);
    expect(find.text('Cuenta anterior'),findsNothing);
    await tester.pumpWidget(const SizedBox());
  },variant:TargetPlatformVariant.only(TargetPlatform.windows));
}
