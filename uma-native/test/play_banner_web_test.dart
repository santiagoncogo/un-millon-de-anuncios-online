// Run with flutter test test/play_banner_web_test.dart on the Ubuntu runner.
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
// Intercept url_launcher's platform calls. No browser, network or accounts.
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

const _alpha = 'UMA 2.0.21 ya está en la prueba cerrada de Google Play. '
    'Si eres tester, abre la tienda con tu cuenta de prueba y pulsa «Actualizar» si aparece.';
const _public = 'UMA 2.0.23 para Android ya está en Google Play. '
    'Abre la tienda y pulsa «Actualizar» si aparece.';

class _Links extends UrlLauncherPlatform {
  @override
  Null get linkDelegate => null;

  final calls = <String>[];

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    calls.add(url);
    return true;
  }
}

HybridHome _home(String notice, {bool page = false}) => HybridHome.parse({
  'success': true, 'schema': 1,
  'data': {
    'services': ['jobs', 'transport'], 'notice': notice,
    'recent': 4, 'featured': 8, 'viewed': 5, 'invitations': true,
    'pages': [if (page) {'id': 10, 'title': 'Contacto'}],
  },
});

Future<void> _fonts() async {
  final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
  final fonts = {
    'Roboto': File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'),
    'MaterialIcons': File('${artifacts.path}/material_fonts/MaterialIcons-Regular.otf'),
  };
  for (final entry in fonts.entries) {
    if (!entry.value.existsSync()) continue;
    final data = ByteData.sublistView(entry.value.readAsBytesSync());
    await (FontLoader(entry.key)..addFont(Future.value(data))).load();
  }
}

Future<void> _capture(WidgetTester t, GlobalKey key, String name) async {
  final layer = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final size = await t.runAsync(() async {
    final image = await layer.toImage(pixelRatio: 1);
    try {
      final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      Directory('visual').createSync(recursive: true);
      final file = File('visual/UMA-Play-$name.png');
      file.writeAsBytesSync(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      return file.lengthSync();
    } finally {
      image.dispose();
    }
  });
  expect(size, greaterThan(1000));
}

void main() {
  const active=InstallPolicy171(install:true,testers:true,join:true,play:'closed');
  const empty=InstallChoice171();
  test('Public and privileged destinations are explicit and never interchangeable',(){
    expect(downloadCentre171().toString(),'https://unmillondeanuncios.online/descargas/?app=uma');
    expect(studioCentre171().toString(),'https://unmillondeanuncios.online/descargas/?app=studio');
    for(final path in ['/aplicacion/','/descargas','/descargas/','/uma-estudio/descargas/','/instalar-aplicacion/']){
      expect(publicInstallRoute171(path),isTrue);
    }
    expect(publicInstallRoute171('/publicar/'),isFalse);
    expect(joinUrl163,'https://play.google.com/apps/testing/com.unmillondeanuncios.app');
    expect(installUrl163,'https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app');
    expect(mobileHeroHeight162(390,430),greaterThan(mobileHeroHeight162(390,430,playNotice:true)));
  });
  test('Descargas conserva seis idiomas y solo envía plataformas nativas conocidas', () {
    for (final lang in ['es', 'en', 'fr', 'pt', 'zh', 'ar']) {
      for (final platform in [TargetPlatform.android, TargetPlatform.windows, TargetPlatform.iOS, null]) {
        for (final app in ['uma', 'studio']) {
          final uri = app == 'uma'
              ? downloadCentre171(lang: lang, platform: platform)
              : studioCentre171(lang: lang, platform: platform);
          expect(uri.origin, 'https://unmillondeanuncios.online');
          expect(uri.path, '/descargas/');
          expect(uri.queryParameters, {
            'app': app,
            'mv_lang': lang,
            if (platform != null && platform != TargetPlatform.iOS) 'platform': platform.name,
          });
        }
      }
    }
    expect(downloadCentre171(lang: 'fr&app=studio'), downloadCentre171());
    expect(studioCentre171(lang: 'de'), studioCentre171());
  });

  testWidgets('Abrir Descargas usa el idioma actual de UMA y la plataforma del dispositivo', (t) async {
    final original = UrlLauncherPlatform.instance;
    final links = _Links();
    UrlLauncherPlatform.instance = links;
    try {
      for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
        debugDefaultTargetPlatformOverride = platform;
        for (final lang in ['fr', 'ar']) {
          await t.pumpWidget(MaterialApp(home: UmaLocaleScope(lang: lang, child: Scaffold(
            body: Builder(builder: (c) => Column(children: actions162(c, '/aplicacion/'))),
          ))));
          await t.pumpAndSettle();
          await t.tap(find.byIcon(Icons.open_in_new));
          await t.pumpAndSettle();
          final url = Uri.parse(links.calls.last);
          expect(url.queryParameters, {'app':'uma', 'mv_lang':lang, 'platform':platform.name});
          expect(t.takeException(), isNull);
        }
      }
      expect(links.calls, hasLength(4));
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
      UrlLauncherPlatform.instance = original;
    }
  });

  test('Solo las pruebas abiertas o cerradas de Play permiten invitar al usuario', () {
    InstallPolicy171 policy(String play, {bool testers = true, bool join = true}) =>
        InstallPolicy171.parse({'schema': 1, 'prompts': {
          'install': true, 'play': play, 'testers': testers, 'join': join,
        }});
    String offer(InstallPolicy171 p) => p.offer(empty, browser:true, android:true, member:false, now:1);
    for (final play in ['open', 'closed']) {
      final enabled = policy(play);
      expect(enabled.play, play);
      expect(enabled.canJoin(empty), isTrue);
      expect(offer(enabled), 'join');
      expect(offer(policy(play, testers:false)), 'downloads');
      expect(offer(policy(play, join:false)), 'downloads');
      expect(enabled.canJoin(const InstallChoice171(tester:true)), isFalse);
      expect(enabled.canJoin(const InstallChoice171(installed:true)), isFalse);
    }
    expect(offer(policy('production')), 'play');
    expect(offer(policy('unknown')), 'downloads');
    for (final track in ['none', 'unknown', 'production']) {
      expect(policy(track).canJoin(empty), isFalse);
    }
  });

  test('Explicit choices, server policy and tester enrollment stay separate',(){
    const now=100000;
    String offer(InstallChoice171 state,{InstallPolicy171 policy=active,bool android=true,bool browser=true,int stamp=now})=>
        policy.offer(state,browser:browser,android:android,member:false,now:stamp);
    expect(offer(empty),'join');
    expect(offer(empty,browser:false),'none');
    expect(offer(empty,android:false),'downloads');
    expect(offer(empty,policy:const InstallPolicy171(install:true,play:'production')),'play');
    expect(offer(empty,policy:const InstallPolicy171(install:true,audience:'members')),'none');
    expect(offer(empty,policy:InstallPolicy171.parse({'schema':1,'prompts':{'install':true,'play':'none'}})),'downloads');
    final later=InstallChoice171.parse(empty.decide('later',7,now).encode());
    expect(later.until,now+604800000);
    expect(offer(later),'none');
    expect(offer(later,stamp:later.until),'join');
    expect(offer(empty.decide('installed',7,now),stamp:later.until),'none');
    expect(offer(empty.decide('tester',7,now),stamp:later.until),'none');
    final clicked=empty.decide('open',7,now);
    expect(clicked.tester,isFalse);expect(clicked.installed,isFalse);
    expect(InstallChoice171.parse('{').installed,isFalse);
    expect(InstallChoice171.parse('{"installed":"true","tester":"0"}').tester,isFalse);
    expect(InstallPolicy171.parse({'schema':1,'prompts':{'days':0}}).days,7);
    expect(InstallPolicy171.parse({'schema':1,'prompts':{'days':14}}).days,14);
  });

  testWidgets('Red invitation closes without a gap and preserves other WordPress notices',(t)async{
    final original=UrlLauncherPlatform.instance;
    final links=_Links();
    UrlLauncherPlatform.instance=links;
    addTearDown((){UrlLauncherPlatform.instance=original;});
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    t.view.devicePixelRatio=1;
    await t.runAsync(_fonts);
    final s=UmaStore()..online=true;
    addTearDown(s.dispose);
    final key=GlobalKey();
    final card=find.byKey(const ValueKey('install-card171'));
    Finder action(String name)=>find.byKey(ValueKey('install-$name-171'));
    final primary=find.byKey(const ValueKey('install-action171'));
    Future<void> draw(InstallController171 controller,{String lang='es',int width=390,double scale=1,
        bool android=true,bool browser=true,String notice=_alpha,bool page=false})async{
      s.lang=lang;
      t.view.physicalSize=Size(width.toDouble(),1900);
      await t.pumpWidget(MaterialApp(locale:Locale(lang),
        supportedLocales:const [Locale('es'),Locale('en'),Locale('fr'),Locale('pt'),Locale('zh'),Locale('ar')],
        localizationsDelegates:GlobalMaterialLocalizations.delegates,
        theme:ThemeData(fontFamily:'Roboto',colorScheme:ColorScheme.fromSeed(seedColor:green,primary:green)),
        home:UmaLocaleScope(lang:lang,child:Scaffold(body:MediaQuery(
          data:MediaQueryData(size:Size(width.toDouble(),1900),textScaler:TextScaler.linear(scale)),
          child:SingleChildScrollView(child:RepaintBoundary(key:key,child:ColoredBox(color:bg,
            child:Column(children:[
              InstallOffer171.preview(s,controller:controller,browser:browser,android:android),
              HybridPages.preview(home:_home(notice,page:page),inBrowser:browser),
            ]),
          ))),
        )))));
      await t.pumpAndSettle();
      expect(t.takeException(),isNull);
      expect(find.text(_alpha),findsNothing);
      expect(find.byKey(const ValueKey('play-update-165')),findsNothing);
    }
    for(final lang in ['es','fr','pt','en','zh','ar']){
      for(final scale in [1.0,1.5,2.0]){
        final controller=InstallController171()..policy=active;
        await draw(controller,lang:lang,width:320,scale:scale);
        expect(card,findsOneWidget);
        expect(Directionality.of(t.element(card)),lang=='ar'?TextDirection.rtl:TextDirection.ltr);
        expect(t.getRect(primary).overlaps(t.getRect(action('later'))),isFalse);
        if(scale==1&&['es','ar'].contains(lang))await _capture(t,key,'171-$lang');
        await t.tap(action('later'));
        await t.pumpAndSettle();
        expect(card,findsNothing);
        expect(t.getSize(find.byType(InstallOffer171)).height,0);
        await draw(controller,page:true);
        expect(card,findsNothing);
        expect(find.text('Contacto'),findsOneWidget);
      }
    }
    for(final key in ['close','installed','tester']){
      final ctl=InstallController171()..policy=active;
      await draw(ctl);
      await t.tap(key=='close'?find.byKey(const ValueKey('install-close171')):action(key));
      await t.pumpAndSettle();
      expect(card,findsNothing);
      expect(ctl.choice.installed,key=='installed');
      expect(ctl.choice.tester,key=='tester');
      expect(t.getSize(find.byType(InstallOffer171)).height,0);
    }
    expect(links.calls,isEmpty);
    final join=InstallController171()..policy=active;
    await draw(join);
    await t.tap(primary);await t.pumpAndSettle();
    expect(links.calls,[joinUrl163]);
    expect(join.choice.tester,isFalse);
    final openTest=InstallController171()..policy=InstallPolicy171.parse({
      'schema':1,'prompts':{'play':'open','testers':true,'join':true},
    });
    await draw(openTest,lang:'fr');
    await t.tap(primary);await t.pumpAndSettle();
    expect(links.calls,[joinUrl163,joinUrl163]);
    final windows=InstallController171()..policy=active;
    await draw(windows,width:1200,android:false,lang:'fr');
    await t.tap(primary);await t.pumpAndSettle();
    expect(links.calls.last,'https://unmillondeanuncios.online/descargas/?app=uma&mv_lang=fr');
    final installed=InstallController171()..policy=active;
    for(final notice in [_alpha,_public,'¿Ya participas en la prueba de UMA? Abre Google Play']){
      await draw(installed,browser:false,notice:notice);
      expect(card,findsNothing);expect(find.text(notice),findsNothing);
      expect(t.getSize(find.byType(HybridPages)).height,0);
    }
    await draw(installed,browser:false,notice:'Horario de atención');
    expect(find.text('Horario de atención'),findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
