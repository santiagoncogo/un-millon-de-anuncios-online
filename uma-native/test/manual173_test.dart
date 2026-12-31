import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'package:uma_native/web_context.dart';

const digest =
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
const testCertificate = String.fromEnvironment('UMA_ANDROID_DIRECT_SHA256',
    defaultValue:
        'b2676251df96cb5fdcee2039bcbfd368ca85fe458cc45245a8d271b92f848c63');

String sums([String version = '2.0.33']) => [
      '$digest  UMA-$version-Android.apk',
      '${"e" * 64}  UMA-$version-Setup-x64.exe',
      '$testCertificate  UMA-Android-publico.cer',
      '${"a" * 64}  UMA-Windows-publico.cer',
      '${"1" * 64}  UMA-$version-Instaladores.zip',
    ].join('\r\n');

PlatformFile fakeFile(String name, List<int> bytes, {int? size}) =>
    PlatformFile(
        name: name,
        path: '/cache/file_picker/173/$name',
        size: size ?? bytes.length,
        readStream: Stream.fromIterable(
            [bytes.take(1).toList(), bytes.skip(1).toList()]));

class _StreamOnly extends PlatformFile {
  _StreamOnly()
      : super(name: 'uma.exe', size: 3, readStream: Stream.value([97, 98, 99]));
  @override
  String? get path => throw UnsupportedError('Web has no local path');
}

void main() {
  testWidgets(
      'A stream-only EXE yields a single result without consulting the local path',
      (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: InstallerCheck172('es',
                      pick: () async => _StreamOnly())))));
      await t.enterText(find.byType(TextField), digest);
      await t.tap(find.text('Elegir APK o EXE'));
      await t.pumpAndSettle();
      expect(find.text(releaseLabel171('es', 'match')), findsOneWidget);
      expect(find.text(releaseLabel171('es', 'readError')), findsNothing);
      expect(t.takeException(), isNull);
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
    }
  });
  test('Local references distinguish OS, signing marker and upgrade direction',
      () {
    LocalReference173 parse(String raw) => LocalReference173.parse(raw,
        platform: 'android', certificate: testCertificate);
    final android = parse(sums());
    expect(android.digest, digest);
    expect(android.file, 'UMA-2.0.33-Android.apk');
    expect(android.comparison, 1);
    expect(parse(sums(umaClientVersion)).comparison, 0);
    expect(parse(sums('2.0.29')).comparison, -1);
    expect(parse(sums('2.0.9')).comparison, -1);
    expect(parse(sums('2.0.100')).comparison, 1);
    final desktop = LocalReference173.parse(sums(),
        platform: 'windows', certificate: 'a' * 64);
    expect(desktop.file, 'UMA-2.0.33-Setup-x64.exe');
    expect(desktop.digest, 'e' * 64);
    for (final row in [
      '',
      sums().replaceAll(testCertificate, 'b' * 64),
      sums().replaceFirst('  UMA-', '  ../UMA-'),
      sums().replaceFirst('Android.apk', 'Android.apk.exe'),
      sums().replaceFirst(digest, 'x' * 64),
      sums().replaceFirst('2.0.33', '02.0.33'),
      sums().replaceFirst('Android-publico', 'Otro'),
      '${sums()}\n$digest  UMA-2.0.34-Android.apk',
      '${sums()}\n$digest  UMA-2.0.33-Android.apk',
      '${sums()}\n$digest  UMA-2.0.33-android.apk',
      'a' * 33000,
    ]) {
      expect(() => parse(row), throwsFormatException);
    }
    expect(
        () => LocalReference173.parse(sums(),
            platform: 'web', certificate: testCertificate),
        throwsFormatException);
  });
  test(
      'Local manifest reader rejects larger, truncated and malformed input streams',
      () async {
    final bytes = utf8.encode(sums());
    Future<LocalReference173> load(PlatformFile f) => LocalReference173.read(f,
        platform: 'android', certificate: testCertificate);
    expect((await load(fakeFile('SHA256SUMS.txt', bytes))).digest, digest);
    for (final f in [
      fakeFile('file.zip', bytes),
      fakeFile('a.txt', bytes, size: bytes.length + 1),
      fakeFile('a.txt', bytes, size: bytes.length - 1),
      fakeFile('a.txt', bytes, size: 65536),
      fakeFile('a.txt', [255, 255, 255])
    ]) {
      await expectLater(load(f), throwsFormatException);
    }
  });
  testWidgets('Local update is visible offline in the standalone build only',
      (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final store = UmaStore();
    try {
      await t.pumpWidget(
          MaterialApp(home: Scaffold(body: localUpdateEntry173(store))));
      final entry = find.byKey(const ValueKey('local-update-173'));
      expect(entry, umaIndependentAndroid172 ? findsOneWidget : findsNothing);
      if (umaIndependentAndroid172) {
        await t.tap(entry);
        await t.pumpAndSettle();
        expect(find.byType(ManualUpdate173), findsOneWidget);
        expect(find.text('Elegir APK'), findsOneWidget);
        expect(find.text('Google Play'), findsNothing);
      }
      expect(t.takeException(), isNull);
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      debugDefaultTargetPlatformOverride = null;
      store.dispose();
    }
  });
  testWidgets(
      'Only matching, newer local APK triggers explicit requests. Settings requires another tap.',
      (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const ch = MethodChannel('uma/updates169');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var attempts = 0, metadata = 'apkOther';
    messenger.setMockMethodCallHandler(ch, (call) async {
      if (call.method == 'inspectLocalApk') return metadata;
      expect(call.method, 'openLocalApk');
      expect(call.arguments,
          {'sha256': digest, 'path': '/cache/file_picker/173/test.apk'});
      return ++attempts == 1 ? 'settings' : 'opened';
    });
    try {
      await t.binding.setSurfaceSize(const Size(380, 900));
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: InstallerCheck172('es',
                      manual: true,
                      pickList: () async =>
                          fakeFile('SHA256SUMS.txt', utf8.encode(sums())),
                      pick: () async => fakeFile('test.apk', [97, 98, 99]))))));
      final open = find.text('Instalar actualización');
      if (!umaIndependentAndroid172) {
        expect(open, findsNothing);
        expect(find.text('Elegir APK'), findsNothing);
        return;
      }
      Future<void> tap(String text) async {
        final target = find.text(text);
        await t.ensureVisible(target);
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        await t.tap(target);
        await t.pump();
        // Let the file stream close outside Flutter's fake frame clock.
        await t.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
      }

      await tap('Importar SHA256SUMS.txt');
      expect(find.text('UMA-2.0.33-Android.apk'), findsOneWidget);
      for (final state in [
        'apkSame',
        'apkOlder',
        'apkOther',
        'apkUnreadable',
        'unexpected'
      ]) {
        metadata = state;
        await tap('Elegir APK');
        expect(open, findsNothing);
      }
      metadata = 'apkNewer';
      await tap('Elegir APK');
      expect(open, findsOneWidget);
      expect(attempts, 0);
      await tap('Instalar actualización');
      expect(attempts, 1);
      await tap('Reintentar');
      expect(attempts, 2);
      expect(find.text('Instalador abierto'), findsOneWidget);
      await tap('Cambiar referencia');
      expect(open, findsNothing);
      await tap('Elegir APK');
      expect(open, findsNothing);
      await t.enterText(find.byType(TextField), 'f' * 64);
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      expect(open, findsNothing);
      expect(find.text(releaseLabel171('es', 'mismatch')), findsOneWidget);
      expect(t.takeException(), isNull);
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      messenger.setMockMethodCallHandler(ch, null);
      await t.binding.setSurfaceSize(null);
      debugDefaultTargetPlatformOverride = null;
    }
  },
      skip: umaIndependentAndroid172 &&
          const String.fromEnvironment('UMA_ANDROID_DIRECT_SHA256').isEmpty);
  testWidgets('Manual panel fits compact screens in every language', (t) async {
    const langs = ['es', 'en', 'fr', 'pt', 'zh', 'ar'];
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      await t.binding.setSurfaceSize(const Size(320, 520));
      for (final lang in langs) {
        await t.pumpWidget(MaterialApp(
            key: ValueKey(lang),
            locale: Locale(lang),
            supportedLocales: langs.map((l) => Locale(l)),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: ManualUpdate173(lang)));
        await t.pumpAndSettle();
        expect(find.text(releaseLabel171(lang, 'manualFile')), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      await t.binding.setSurfaceSize(null);
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
