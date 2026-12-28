// Run with flutter test test/play_banner_web_test.dart on the Ubuntu runner.
import 'dart:io';
import 'dart:ui' as ui;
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
  test('Reserve the Play heading on compact Android screens', () {
    expect(mobileHeroHeight162(390, 430, playNotice: true), 302.0);
    expect(mobileHeroHeight162(390, 300, playNotice: true), 254.0);
    expect(mobileHeroHeight162(340, 312), 288.0);
  });
  testWidgets('Play banner follows the live notice and opens only the two UMA links', (t) async {
    final original = UrlLauncherPlatform.instance;
    final links = _Links();
    UrlLauncherPlatform.instance = links;
    addTearDown(() { UrlLauncherPlatform.instance = original; });
    // Exercise the Android store bridge and the external HTTPS fallback.
    const channel = MethodChannel('uma/push');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final nativeCalls = <String>[];
    bool nativeAvailable = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      nativeCalls.add(call.method);
      return nativeAvailable;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    t.view.devicePixelRatio = 1;
    await t.runAsync(_fonts);

    final key = GlobalKey();
    final join = find.byKey(const ValueKey('play-tester-join'));
    final update = find.byKey(const ValueKey('play-store-update'));
    Future<void> render(HybridHome home, double width,
        {String lang = 'es', double scale = 1}) async {
      t.view.physicalSize = Size(width, 1900);
      await t.pumpWidget(MaterialApp(
        locale: Locale(lang),
        supportedLocales: const [Locale('es'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          fontFamily: 'Roboto',
          colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green, surface: Colors.white),
          filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48), backgroundColor: green, foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          )),
        ),
        home: UmaLocaleScope(lang: lang, child: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(size: Size(width, 1900), textScaler: TextScaler.linear(scale)),
            child: SingleChildScrollView(child: RepaintBoundary(
              key: key,
              child: ColoredBox(color: bg, child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 2),
                child: HybridPages(home: home),
              )),
            )),
          ),
        )),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    expect(joinUrl163, 'https://play.google.com/apps/testing/com.unmillondeanuncios.app');
    expect(installUrl163, 'https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app');
    for (final width in [390, 1200]) {
      await render(_home(_alpha), width.toDouble());
      expect(find.text('UMA 2.0.21'), findsOneWidget);
      expect(find.text('Quiero ser tester'), findsOneWidget);
      expect(find.text('Actualizar en Google Play'), findsOneWidget);
      expect(t.getRect(join).overlaps(t.getRect(update)), isFalse);
      expect(links.calls, isEmpty);
      await _capture(t, key, '$width');
      await t.tap(join);
      await t.pumpAndSettle();
      expect(links.calls, [joinUrl163]);
      expect(nativeCalls, isEmpty);
      await t.tap(update);
      await t.pumpAndSettle();
      expect(nativeCalls, ['openPlayStore']);
      expect(links.calls, [joinUrl163, installUrl163]);
      nativeCalls.clear();
      links.calls.clear();
      nativeAvailable = true;
      await t.tap(update);
      await t.pumpAndSettle();
      expect(nativeCalls, ['openPlayStore']);
      expect(links.calls, isEmpty);
      nativeCalls.clear();
      nativeAvailable = false;
    }

    await render(_home(_alpha), 390, lang: 'ar', scale: 1.5);
    expect(Directionality.of(t.element(join)), TextDirection.rtl);
    expect(t.getRect(join).overlaps(t.getRect(update)), isFalse);
    await _capture(t, key, 'rtl');

    await render(_home(_alpha.replaceFirst('2.0.21', '2.0.22')), 320);
    expect(find.text('UMA 2.0.21'), findsNothing);
    expect(find.text('UMA 2.0.22'), findsOneWidget);
    await render(_home(_public), 390);
    expect(join, findsNothing);
    await t.tap(update);
    await t.pumpAndSettle();
    expect(nativeCalls, ['openPlayStore']);
    expect(links.calls, [installUrl163]);

    await render(_home(_alpha, page: true), 360);
    expect(join, findsOneWidget);
    expect(update, findsOneWidget);
    expect(find.text('Contacto'), findsOneWidget);
    await render(_home(''), 360);
    expect(join, findsNothing);
    expect(update, findsNothing);
    const message = 'Horarios de atención en https://example.invalid/aviso';
    await render(_home(message, page: true), 390);
    expect(find.text(message), findsOneWidget);
    expect(find.text('Contacto'), findsOneWidget);
    expect(join, findsNothing);
    expect(update, findsNothing);
    expect(links.calls, [installUrl163]);
  });
}
