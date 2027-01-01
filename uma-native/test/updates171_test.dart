import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'package:uma_native/web_context.dart';

class TestApi171 extends PublicApi {
  int? code;
  bool stale=false;
  int healthChecks=0;
  @override Future<Obj> get(String path,{Map<String,String>? query}) async {
    if(path==umaHealthPath171){
      healthChecks++;
      return {'schema':1,'ok':true,'eco':stale?'123456':query!['eco'],'version':'2.0.28','build':171};
    }
    if(path==publicRevisionPath)return {'success':true,'data':{
      for(final group in ['listings','campaigns','categories','transport'])group:'e'*32,
    }};
    if(path.endsWith('/listings')||path.endsWith('/services')){
      if(code!=null)throw UmaHttpFailure171(code!);
      return {'data':{'items':[],'pagination':{'page':1,'total':0,'has_next':false}}};
    }
    if(path.endsWith('/campaigns'))return {'square':[],'wide':[]};
    if(path.endsWith('/advertising'))return {'data':{'items':[]}};
    if(path.endsWith('/public-metrics'))return {'values':{}};
    if(path.endsWith('/publication/categories'))return {'items':[{'id':4,'name':'Servicios'}]};
    throw StateError('Unexpected request');
  }
}

void main(){
  test('Solo ofrece el APK más reciente si sus datos son inequívocos', () {
    Map<String, dynamic> file(int build, String digest) {
      final version = '2.0.${build - 143}';
      return {
        'app': 'uma', 'availability': 'public', 'platform': 'android',
        'channel': 'direct', 'package': 'com.unmillondeanuncios.app',
        'status': 'published', 'format': 'apk', 'notes': 'Prueba de selección',
        'code': build, 'version': version, 'date': '2026-12-31',
        'size': 1200, 'sha256': digest * 64,
        'signer': '02c951bc19508a76dbb8aedb0828f84ff055906492d1ce63e73f9ad82cd2f918',
        'url': 'https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download/v$version/UMA-$version-Android.apk',
      };
    }
    UmaRelease? choose(List<Object> rows) => InstallPolicy171.parse({
      'schema': 1, 'prompts': <String,dynamic>{}, 'releases': rows,
    }).apk;
    final current = file(171, 'a'), prior = file(170, 'b');
    for (final rows in [[prior, current], [current, prior], [current, current]]) {
      expect(choose(rows)?.code, 171);
    }
    expect(choose([prior, current, file(171, 'c')]), isNull);
    expect(choose([file(171, 'c'), prior, current, current]), isNull);
    expect(choose([file(170, 'a'), prior, current])?.code, 171);
    expect(choose([current, {...current, 'size': 1201}]), isNull);
    expect(choose([{...current, 'availability': 'private'}]), isNull);
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  test('Transporte, acceso a Internet y estado UMA se evalúan por separado',(){
    for(final kind in [ConnectivityResult.wifi,ConnectivityResult.mobile,ConnectivityResult.ethernet,ConnectivityResult.none]){
      expect(transport171([kind]),kind.name);
    }
    expect(transport171([ConnectivityResult.none,ConnectivityResult.ethernet]),'ethernet');
    expect(classify171(TimeoutException(''),internet:false),'offline');
    expect(classify171(TimeoutException(''),internet:true),'timeout');
    expect(classify171(Exception('certificate error')),'tls');
    expect(classify171(Exception('failed host lookup')),'dns');
    expect(classify171(Exception('Failed to fetch')),'unconfirmed');
    expect(classify171(Exception('Failed to fetch'),internet:true),'server');
    expect(classify171(const FormatException()),'response');
    expect(freshHealth171({'schema':1,'ok':true,'eco':'123456'},'654321'),isFalse);
    expect(freshHealth171({'schema':1,'ok':true,'eco':'654321'},'654321'),isTrue);
  });
  test('Red perdida no bloquea actualizar y HTTP nunca significa sin Internet',()async{
    SharedPreferences.setMockInitialValues({});
    final api=TestApi171();
    final s=UmaStore(api:api);
    addTearDown(s.dispose);
    s.prefs=await SharedPreferences.getInstance();
    s.networkChanged171([ConnectivityResult.none]);
    await s.refresh(force:true);
    expect(s.connectionState,'connected');
    expect(s.connection.version,'2.0.28 · 171');
    for(final e in {401:'auth',403:'forbidden',429:'limit',503:'server'}.entries){
      api.code=e.key;
      await s.refresh(force:true);
      expect(s.connectionState,e.value);
    }
    api.code=null;
    s.networkChanged171([ConnectivityResult.wifi]);
    await s.refresh(force:true);
    expect(s.online,isTrue);
    expect(s.connection.transport,'wifi');
    expect(api.healthChecks,greaterThanOrEqualTo(6));
  });
  test('Novedades se limitan a instalación, idioma, versión y rutas públicas',(){
    const row={'id':'search','title':'Buscar','description':'Aplica filtros.','image':'','lang':'es','order':1,'button':'Probar','route':'/buscar/','type':'app','code':176,'minCode':176,'maxCode':0,'channel':'direct','platform':'android','revision':2};
    List<UmaNews171> read(List data)=>parseNews171({'schema':1,'slides':data},lang:'es',platform:'android',channel:'direct');
    expect(read([row,row]).single.route,'/buscar/');
    for(final changed in [{'code':177},{'minCode':177},{'maxCode':170},{'platform':'studio'},{'channel':'play'},{'route':'/wp-admin/'},{'route':'https://example.org/'},{'title':'<b>x</b>'},{'lang':'ar'},{'revision':0}]){
      expect(read([{...row,...changed}]),isEmpty);
    }
    expect(read([{...row,'type':'content','image':'https://example.org/test.png'}]).single.image,isEmpty);
    expect(read(List.filled(25,row)),isEmpty);
    expect(downloadCentre171().toString(),'https://unmillondeanuncios.online/descargas/?app=uma');
  });
  testWidgets(umaIndependentAndroid172 ? 'La edición independiente omite Play y sus avisos' : 'Play aplaza por versión sin segunda ventana, barra ni descarga externa',(t)async{
    debugDefaultTargetPlatformOverride=TargetPlatform.android;
    const ch=MethodChannel('uma/updates169');
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls=<String>[];
    messenger.setMockMethodCallHandler(ch,(call)async{
      calls.add(call.method);
      return {'state':'available','code':177};
    });
    SharedPreferences.setMockInitialValues({'uma.reminder.hours':6,'uma.android.defer.170':1});
    final s=UmaStore();
    try{
      s.prefs=await SharedPreferences.getInstance();
      s.ready=true;s.online=true;
      Future<void> draw(bool home)async{
        await t.pumpWidget(MaterialApp(home:Scaffold(body:testUpdateController171(s,home:home,loadNews:(uri)async{
          expect(uri.queryParameters['channel'],umaIndependentAndroid172?'direct':'play');
          return {'schema':1,'slides':[]};
        }))));
        await t.pumpAndSettle();
      }
      await draw(true);
      if(umaIndependentAndroid172){
        expect(find.text('¡Nueva actualización disponible!'),findsNothing);
        expect(find.text('Actualizar ahora'),findsNothing);
        expect(calls,isEmpty);
        expect(t.takeException(),isNull);
        return;
      }
      expect(find.text('¡Nueva actualización disponible!'),findsOneWidget);
      expect(find.text('Actualizar ahora'),findsOneWidget);
      expect(find.byKey(const ValueKey('uma-version-details')),findsNothing);
      expect(s.prefs.containsKey('uma.android.defer.170'),isFalse);
      await t.ensureVisible(find.text('Más tarde'));
      await t.pumpAndSettle();
      await t.tap(find.text('Más tarde'));
      await t.pumpAndSettle();
      final after=s.prefs.getInt('uma.android.defer.play.177')!;
      expect(after-DateTime.now().millisecondsSinceEpoch,closeTo(21600000,120000));
      await draw(false);await draw(true);
      expect(find.byType(AlertDialog),findsNothing);
      expect(calls,['query']);
      expect(t.takeException(),isNull);
    }finally{
      await t.pumpWidget(const SizedBox.shrink());
      messenger.setMockMethodCallHandler(ch,null);
      debugDefaultTargetPlatformOverride=null;
      s.dispose();
    }
  });
  testWidgets('Cortinas en seis idiomas y árabe RTL sin desbordamientos',(t)async{
    const langs=['es','en','fr','pt','zh','ar'];
    for(final labels in releaseCopy171.values){
      expect(labels,hasLength(6));
      expect(labels.every((s)=>s.trim().isNotEmpty),isTrue);
    }
    addTearDown(()=>t.binding.setSurfaceSize(null));
    for(final lang in langs){
      await t.binding.setSurfaceSize(lang=='fr'?const Size(1200,800):const Size(320,520));
      await t.pumpWidget(MaterialApp(key:ValueKey(lang),locale:Locale(lang),
        supportedLocales:langs.map((s)=>Locale(s)),
        localizationsDelegates:GlobalMaterialLocalizations.delegates,
        home:NewsTour171(lang:lang,pages:installedNews171(lang))));
      await t.pumpAndSettle();
      expect(find.text(releaseLabel171(lang,'discover')),findsOneWidget);
      expect(Directionality.of(t.element(find.byType(NewsTour171))),lang=='ar'?TextDirection.rtl:TextDirection.ltr);
      final next=find.byType(FilledButton);
      await t.ensureVisible(next);
      await t.pumpAndSettle();
      await t.tap(next);
      await t.pumpAndSettle();
      expect(find.text(releaseLabel171(lang,'net')),findsOneWidget);
      expect(t.takeException(),isNull);
    }
  });
}
