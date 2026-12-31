import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart';
import 'package:uma_native/model.dart';
import 'carousel_fixtures173.dart';

const _screens157=<String,Size>{
  'phone S':Size(320,568),
  'phone M':Size(360,740),
  'phone L':Size(390,844),
  'phone XL':Size(412,915),
  'phone XXL':Size(430,932),
  'phone landscape':Size(844,390),
  'tablet portrait':Size(768,1024),
  'tablet landscape':Size(1024,768),
  'tablet large portrait':Size(820,1180),
  'tablet large landscape':Size(1180,820),
  'desktop compact':Size(1024,768),
  'desktop HD':Size(1280,720),
  'desktop laptop':Size(1366,768),
  'desktop':Size(1440,900),
  'desktop full HD':Size(1920,1080),
  'desktop QHD':Size(2560,1440),
};

const _desktopOrder157=[
  'home','categories','directories','transport',
  'community','jobs','publish','account',
];

// Use the transformed corners: a FittedBox may paint smaller than its child.
Rect _bounds157(Element element){
  final box=element.findRenderObject()! as RenderBox;
  return Rect.fromPoints(box.localToGlobal(Offset.zero),
    box.localToGlobal(box.size.bottomRight(Offset.zero)));
}

void _inside157(Rect outer,Rect inner,String description){
  expect(inner.isFinite,isTrue,reason:description);
  expect(inner.isEmpty,isFalse,reason:description);
  expect(inner.left,greaterThanOrEqualTo(outer.left-.5),reason:description);
  expect(inner.top,greaterThanOrEqualTo(outer.top-.5),reason:description);
  expect(inner.right,lessThanOrEqualTo(outer.right+.5),reason:description);
  expect(inner.bottom,lessThanOrEqualTo(outer.bottom+.5),reason:description);
}

Rect _visible157(Finder finder,Rect area,String label){
  expect(finder,findsOneWidget,reason:label);
  final rect=_bounds157(finder.evaluate().single);
  _inside157(area,rect,label);
  return rect;
}

void _separate157(Map<String,Rect> controls){
  final checked=<String,Rect>{};
  for(final item in controls.entries){
    for(final other in checked.entries){
      expect(item.value.deflate(.25).overlaps(other.value.deflate(.25)),isFalse,
        reason:'${item.key} ${item.value} overlaps ${other.key} ${other.value}');
    }
    checked[item.key]=item.value;
  }
}

Future<void> _mount157(WidgetTester t,UmaStore s,Size screen) async {
  t.view.devicePixelRatio=1;
  t.view.physicalSize=screen;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  // Preload the shipped asset before the first Home frame. A non-empty
  // InkWell alone would also pass if the logo were missing or undecodable.
  const preloadKey=Key('preload-logo');
  await t.pumpWidget(const MaterialApp(home:SizedBox(key:preloadKey)));
  final context=t.element(find.byKey(preloadKey));
  await t.runAsync(() async {
    await precacheImage(const AssetImage('assets/logo.webp'),context)
      .timeout(const Duration(seconds:10));
  });
  await primePhotos173(s.listings);
  await t.pumpWidget(MaterialApp(home:Shell(store:s)));
  await t.pumpAndSettle();
}

UmaStore _home157()=>UmaStore()
  ..catalog=obj(jsonDecode(File('assets/catalog.json').readAsStringSync()))
  ..message='Copia local'
  ..ready=true
  ..listings=[
    product173(12,fields:{'title':'Bicicleta de paseo',
      'excerpt':'Disponible en Malabo','location':{'city':'Malabo'},
      'url':'$root/bicicleta/','price':50000,'currency':'XAF'}),
  ];

void _geometry157(Size screen){
  final frame=Offset.zero & screen;
  final wide=screen.width>=950;
  final header=_visible157(find.byType(AdaptiveHeader),frame,'header');
  final ribbon=_visible157(find.byKey(const Key('status-ribbon')),frame,'ribbon');
  expect(ribbon.bottom,lessThanOrEqualTo(header.top+.5));
  expect(ribbon.height,lessThanOrEqualTo(32));
  final fixed=<String,Rect>{'header':header,'ribbon':ribbon};
  final slot=find.byKey(const Key('static-ad-slot'));
  if(screen.height>410||slot.evaluate().isNotEmpty){
    fixed['advertising']=_visible157(slot,frame,'advertising');
    expect(fixed['advertising']!.top,greaterThanOrEqualTo(header.bottom-.5));
  }
  final logo=find.byKey(const Key('logo-home'));
  final actions=<String,Rect>{
    'logo':_visible157(logo,header,'logo'),
    'menu':_visible157(find.byTooltip('Abrir menú'),header,'menu'),
    'bell':_visible157(find.byTooltip('Notificaciones'),header,'bell'),
    'more':_visible157(find.byTooltip('Más opciones'),header,'more'),
    'search':_visible157(find.byKey(const Key('uma-search')),header,'search'),
  };
  final image=find.descendant(of:logo,matching:find.byType(RawImage));
  final imageRect=_visible157(image,actions['logo']!,'logo bitmap');
  final bitmap=image.evaluate().single.widget as RawImage;
  expect(bitmap.image,isNotNull);
  expect(bitmap.fit,anyOf(BoxFit.contain,BoxFit.scaleDown));
  expect(imageRect.width,greaterThan(30));
  expect(imageRect.height,greaterThan(8));
  final headerButtons=find.descendant(of:find.byType(AdaptiveHeader),
    matching:find.byWidgetPredicate((w)=>w is IconButton||w is ButtonStyleButton));
  for(final b in headerButtons.evaluate()){
    _inside157(header,_bounds157(b),'header button ${b.widget.runtimeType}');
  }

  expect(find.byType(MobileBar),wide?findsNothing:findsOneWidget);
  expect(find.byType(DesktopNav),wide?findsOneWidget:findsNothing);
  final nav=_visible157(find.byType(wide?DesktopNav:MobileBar),wide?header:frame,'navigation');
  if(!wide)fixed['mobile bar']=nav;
  final navKeys=wide?_desktopOrder157:primaryKeys;
  double? last;
  for(final key in navKeys){
    final id=wide?'desktop-nav-$key':'nav-$key';
    final rect=_visible157(find.byKey(ValueKey(id)),nav,id);
    expect(rect.width,greaterThanOrEqualTo(39.5),reason:id);
    if(last!=null)expect(rect.left,greaterThanOrEqualTo(last-.5),reason:'order at $id');
    last=rect.right;
    actions[id]=rect;
  }
  _separate157(actions);
  _separate157(fixed);
  final page=_visible157(find.byKey(const PageStorageKey('home')),frame,'Home viewport');
  expect(page.height,greaterThan(100),reason:'Fixed bars leave no space for Home');
  _separate157({...fixed,'Home':page});
  expect(find.byType(Home),findsOneWidget);
  final home=_bounds157(find.byType(Home).evaluate().single);
  expect(home.left,greaterThanOrEqualTo(page.left-.5));
  expect(home.right,lessThanOrEqualTo(page.right+.5));
  expect(home.overlaps(page),isTrue);
  if(wide){
    final lead=_bounds157(find.byKey(const Key('home-lead160')).evaluate().single);
    _inside157(page,lead,'Complete pair of desktop carousels');
    final left=_visible157(find.byType(LatestCarousel),lead,'main carousel');
    final welcome=_visible157(find.byKey(const Key('welcome-surface160')),lead,'welcome');
    final art=find.byKey(const Key('welcome-square159'));
    final campaign=_visible157(find.descendant(of:art,matching:find.byType(PageView)),lead,'campaign');
    expect(left.left,closeTo(home.left,.5));
    expect(left.bottom,closeTo(lead.bottom,.5));
    expect(welcome.left-left.right,closeTo(12,.5));
    expect(welcome.right,closeTo(home.right,.5));
    expect(campaign.left,closeTo(welcome.left,.5));
    expect(campaign.right,closeTo(home.right,.5));
    expect(campaign.height,closeTo(campaign.width,.5));
    expect(campaign.top-welcome.bottom,closeTo(12,.5));
  }
}

void main(){
  for(final spec in _screens157.entries){
    testWidgets('Home and controls • ${spec.key} ${spec.value}',(t)async{
      final s=_home157();
      try{
        await _mount157(t,s,spec.value);
        expect(t.takeException(),isNull,reason:'Initial layout');
        _geometry157(spec.value);
        await t.pump(const Duration(seconds:1));
        expect(t.takeException(),isNull,reason:'Live clock repaint');
        if(spec.key=='tablet portrait'){
          // Rotate the same live Shell to catch stale constraints and controllers.
          for(final rotated in [spec.value.flipped,spec.value]){
            t.view.physicalSize=rotated;
            await t.pumpAndSettle();
            _geometry157(rotated);
            expect(t.takeException(),isNull,reason:'After rotation to $rotated');
          }
        }
        if(spec.key=='phone S'||spec.key=='desktop compact'){
          await t.tap(find.byTooltip('Notificaciones'));
          await t.pumpAndSettle();
          _visible157(find.byKey(const Key('close-inbox')),Offset.zero & spec.value,'close inbox');
          await t.tap(find.byKey(const Key('close-inbox')));
          await t.pumpAndSettle();
          final prefix=spec.value.width>=950?'desktop-nav-':'nav-';
          await t.tap(find.byKey(ValueKey('${prefix}categories')));
          await t.pumpAndSettle();
          expect(find.byType(Categories),findsOneWidget);
          await t.tap(find.byKey(const Key('logo-home')));
          await t.pumpAndSettle();
          expect(find.byType(Home),findsOneWidget);
          expect(t.takeException(),isNull,reason:'Return home via logo');
        }
      }finally{
        await t.pumpWidget(const SizedBox.shrink());
        s.dispose();
      }
    });
  }
}
