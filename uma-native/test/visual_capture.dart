// Offline Flutter widget capture. No live tokens or external writes. Run with
// flutter test test/visual_capture.dart on the Ubuntu runner.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
class _Offline extends PublicApi{
 @override Future<Obj> get(String path,{Map<String,String>? query})async{
  if(path.endsWith('/jobs'))return {'page':1,'items':[],'more':false};
  return {};
 }
}
void main(){
 testWidgets('Visual navigation without network or a browser',(tester)async{
  debugDefaultTargetPlatformOverride=TargetPlatform.linux;
  addTearDown((){debugDefaultTargetPlatformOverride=null;});
  tester.view.devicePixelRatio=1;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.runAsync(()async{
   final fonts={'Roboto':'/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
    'MaterialIcons':'${Platform.environment["FLUTTER_ROOT"]}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'};
   for(final f in fonts.entries){
    if(File(f.value).existsSync()){
     final font=FontLoader(f.key)..addFont(Future.value(ByteData.sublistView(File(f.value).readAsBytesSync())));
     await font.load();
    }
   }
  });
  final store=UmaStore(api:_Offline())..catalog=obj(jsonDecode(File('assets/catalog.json').readAsStringSync()))..ready=true;
  final boundary=GlobalKey();
  tester.view.physicalSize=const Size(390,844);
  await tester.pumpWidget(MaterialApp(locale:const Locale('es'),supportedLocales:const [Locale('es')],localizationsDelegates:GlobalMaterialLocalizations.delegates,theme:ThemeData(fontFamily:'Roboto',scaffoldBackgroundColor:bg,colorScheme:ColorScheme.fromSeed(seedColor:green,primary:green,surface:Colors.white)),home:RepaintBoundary(key:boundary,child:Shell(store:store))));
  await tester.pumpAndSettle();
  await tester.runAsync(()async{
   await precacheImage(const AssetImage('assets/logo.webp'),boundary.currentContext!);
   for(final f in Directory('assets').listSync().where((f)=>f.path.contains('promo158-')&&f.path.endsWith('.webp'))){
    await precacheImage(AssetImage(f.path.replaceAll('\\','/')),boundary.currentContext!);
   }
  });
  await tester.pump();
  Future<void> capture(String name)async{
   await tester.pumpAndSettle();
   if(name!='avisos-ensayo'&&!name.startsWith('pie-'))expect(find.byKey(const ValueKey('status-ribbon')),findsOneWidget);
   if(name!='avisos-ensayo'&&!name.startsWith('pie-'))expect(find.byKey(const ValueKey('static-ad-slot')),findsOneWidget);
   expect(tester.takeException(),isNull);
   final render=boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
   final result=await tester.runAsync(()async{
    final image=await render.toImage(pixelRatio:1.5);
    final png=await image.toByteData(format:ui.ImageByteFormat.png);
    image.dispose();
    Directory('visual').createSync(recursive:true);
    return File('visual/UMA-c163-$name.png').writeAsBytesSyncAndCount(png!);
   });
   expect(result,greaterThan(3500));
  }
  await capture('movil-sin-red');
  tester.view.physicalSize=const Size(1366,900);
  await capture('escritorio-sin-red');
  tester.view.physicalSize=const Size(390,844);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('nav-jobs')));
  await capture('empleos-ensayo');
  await tester.tap(find.byKey(const ValueKey('nav-publish')));
  await capture('publicar-ensayo');
  for(final key in ['categories','directories','transport','community','account']){
   await tester.tap(find.byKey(ValueKey('nav-$key')));
   await capture('$key-ensayo');
  }
  await tester.tap(find.byTooltip('Notificaciones'));
  await capture('avisos-ensayo');
  await tester.pumpWidget(const SizedBox.shrink());
  for(final width in [390.0,1366.0]){
    tester.view.physicalSize=Size(width,875);
    await tester.pumpWidget(MaterialApp(home:RepaintBoundary(key:boundary,child:Scaffold(body:SingleChildScrollView(child:UmaFooter(route:(_){}))))));
    await capture('pie-${width.toInt()}');
  }
  await tester.pumpWidget(const SizedBox.shrink());store.dispose();debugDefaultTargetPlatformOverride=null;
 });
}
extension on File{
 int writeAsBytesSyncAndCount(ByteData data){
  writeAsBytesSync(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes));return lengthSync();
 }
}
