import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'package:uma_native/web_context.dart';

const _digest =
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
PlatformFile example({String name = 'app.APK', int size = 3}) => PlatformFile(
    name: name,
    size: size,
    readStream: Stream.fromIterable([
      [97],
      [98, 99]
    ]));

void main() {
  testWidgets('Android compares selected metadata, a hash mismatch takes priority', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const bridge = MethodChannel('uma/updates169');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String answer = 'apkOther';
    var calls = 0;
    messenger.setMockMethodCallHandler(bridge, (call) async {
      calls++;
      expect(call.method, 'inspectLocalApk');
      expect(call.arguments, '/cache/file_picker/1/test.apk');
      return answer;
    });
    try {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
        child: InstallerCheck172('es', pick: () async => PlatformFile(
          name: 'test.apk', path: '/cache/file_picker/1/test.apk', size: 3,
          readStream: Stream.value([97,98,99])))))));
      for (final key in ['apkOther','apkOlder','apkSame','apkNewer','apkUnreadable']) {
        answer = key;
        await t.tap(find.text('Elegir APK o EXE'));
        await t.pumpAndSettle();
        expect(find.text(releaseLabel171('es',key)),
            umaIndependentAndroid172 ? findsOneWidget : findsNothing);
      }
      expect(calls,umaIndependentAndroid172 ? 5 : 0);
      await t.enterText(find.byType(TextField), 'a'*64);
      await t.pumpAndSettle();
      expect(find.text(releaseLabel171('es','apkUnreadable')),findsNothing);
      expect(find.text(releaseLabel171('es','mismatch')),findsOneWidget);
    } finally {
      messenger.setMockMethodCallHandler(bridge, null);
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('Installer comparison checks the stream and enforces byte bounds',
      () async {
    final progress = <double>[];
    expect(
        await installerDigest172(example(name: 'Setup.exe'),
            progress: progress.add),
        _digest);
    expect(progress.last, 1);
    expect(await installerDigest172(example()), _digest);
    for (final file in [
      example(size: 0),
      example(size: 4),
      example(size: 2),
      example(size: 536870913),
      example(name: 'file.apk.zip'),
      PlatformFile(name: '1234.exe', size: 12)
    ]) {
      await expectLater(installerDigest172(file), throwsFormatException);
    }
    await expectLater(installerDigest172(example(), canceled: () => true),
        throwsFormatException);
  });

  test('The public Android ID and the standalone ID are never interchangeable',
      () {
    const pinned =
        '02c951bc19508a76dbb8aedb0828f84ff055906492d1ce63e73f9ad82cd2f918';
    UmaRelease row(String platform, String cert) =>
        UmaRelease(platform, '4.0.0', 801, _digest, 200, 'Note', '', '', cert);
    expect(
        compatibleInstaller172(row('android', pinned),
            platform: 'android', independentAndroid: true),
        isFalse);
    expect(
        compatibleInstaller172(row('android', pinned),
            platform: 'android', independentAndroid: false),
        isTrue);
    expect(
        compatibleInstaller172(row('android', _digest),
            platform: 'android', independentAndroid: false),
        isFalse);
    for (final key in ['', pinned, 'x$_digest', '$_digest.']) {
      expect(
          compatibleInstaller172(row('windows', _digest),
              platform: 'windows', windowsPins: key),
          isFalse);
    }
    expect(
        compatibleInstaller172(row('windows', _digest),
            platform: 'windows', windowsPins: '$pinned,$_digest'),
        isTrue);
    expect(
        compatibleInstaller172(row('android', _digest),
            platform: 'windows', windowsPins: _digest),
        isFalse);
  });

  testWidgets(
      'Local checker compares a known digest and detects an invalid reference',
      (t) async {
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: InstallerCheck172('es', pick: () async => example())))));
    await t.tap(find.text('Elegir APK o EXE'));
    await t.pumpAndSettle();
    expect(find.text(_digest), findsOneWidget);
    for (final pair in [
      ('123', 'invalidDigest'),
      ('a' * 64, 'mismatch'),
      (_digest.toUpperCase(), 'match')
    ]) {
      await t.enterText(find.byType(TextField), pair.$1);
      await t.pumpAndSettle();
      expect(find.text(releaseLabel171('es', pair.$2)), findsOneWidget);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('Catalog verifier rejects a different platform or size even if content hashes match', (t) async {
    final files = [example(), example(name:'uma.exe', size:4), example(name:'uma.exe')];
    await t.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(
      child:InstallerCheck172('es',offer:UmaRelease('windows','2.0.34',177,_digest,3,'','','','b'*64),
        pick:() async=>files.removeAt(0))))));
    for (final key in ['wrongOS','size175','match']) {
      await t.tap(find.text(releaseLabel171('es','pickFile')));
      await t.pumpAndSettle();
      expect(find.text(releaseLabel171('es',key)),findsOneWidget);
      if(key!='match')expect(find.text(releaseLabel171('es','match')),findsNothing);
      expect(t.takeException(),isNull);
    }
  });

  testWidgets(
      'Manual checks share one request and can be dismissed while waiting',
      (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const bridge = MethodChannel('uma/updates169');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var calls = 0;
    messenger.setMockMethodCallHandler(bridge, (call) async {
      calls++;
      return {'state': 'current'};
    });
    SharedPreferences.setMockInitialValues({});
    final s = UmaStore();
    try {
      s.prefs = await SharedPreferences.getInstance();
      s.ready = true;
      s.online = true;
      var replies = Completer<Object?>();
      int count = 0;
      final controller =
          testUpdateController171(s, home: false, loadNews: (uri) async {
        count++;
        expect(uri.queryParameters['platform'], 'android');
        expect(uri.queryParameters['channel'],
            umaIndependentAndroid172 ? 'direct' : 'play');
        return replies.future;
      });
      await t.pumpWidget(MaterialApp(home: Scaffold(body: controller)));
      await t.pump();
      final dynamic state = t.state(find.byWidget(controller));
      state.manual();
      state.manual();
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Comprobando…'), findsOneWidget);
      expect(count, 1);
      await t.tap(find.text('Cerrar'));
      await t.pumpAndSettle();
      replies.complete({'schema': 1, 'slides': []});
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      state.manual();
      await t.pumpAndSettle();
      expect(count, 2);
      expect(find.text(umaIndependentAndroid172?'Actualizar novedades':'Comprobar actualizaciones'), findsOneWidget);
      expect(calls, umaIndependentAndroid172 ? 0 : 2);
      if (umaIndependentAndroid172) {
        expect(find.text('Google Play'), findsNothing);
        expect(find.text('Actualizar ahora'), findsNothing);
        expect(
            find.text(releaseLabel171('es', 'localUpdates')), findsOneWidget);
      }
      await t.ensureVisible(find.text(umaIndependentAndroid172?'Actualizar novedades':'Comprobar actualizaciones'));
      await t.pumpAndSettle();
      await t.tap(find.text(umaIndependentAndroid172?'Actualizar novedades':'Comprobar actualizaciones'));
      await t.pumpAndSettle();
      expect(count, 3);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(t.takeException(), isNull);
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      messenger.setMockMethodCallHandler(bridge, null);
      debugDefaultTargetPlatformOverride = null;
      s.dispose();
    }
  });

  testWidgets(
      'Certificate and file controls fit the compact dialog in every language',
      (t) async {
    const langs = ['es', 'en', 'fr', 'pt', 'zh', 'ar'];
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.binding.setSurfaceSize(const Size(320, 520));
    for (final lang in langs) {
      await t.pumpWidget(MaterialApp(
          key: ValueKey(lang),
          locale: Locale(lang),
          supportedLocales: langs.map((s) => Locale(s)),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
              body: AlertDialog(
                  insetPadding: const EdgeInsets.all(14),
                  scrollable: true,
                  content: SizedBox(
                      width: 440,
                      child: InstallerCheck172(lang,
                          pick: () async => example()))))));
      await t.pumpAndSettle();
      final pick = find.text(releaseLabel171(lang, 'pickFile'));
      await t.ensureVisible(pick);
      await t.pumpAndSettle();
      await t.tap(pick);
      await t.pumpAndSettle();
      expect(find.text(_digest), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });
}
