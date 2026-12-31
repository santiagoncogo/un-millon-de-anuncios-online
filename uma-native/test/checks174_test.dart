import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/web_context.dart';

const digest =
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
void main() {
  test(
      'Unresponsive streams stop on timeout or cancellation before any chunk arrives',
      () async {
    for (final interrupt in [true, false]) {
      final source = StreamController<List<int>>();
      final file =
          PlatformFile(name: 'test.apk', size: 3, readStream: source.stream);
      final stop = ValueNotifier(false);
      final read = installerDigest172(file,
          stop: stop, idleLimit: const Duration(milliseconds: 120));
      final result = expectLater(read,
          interrupt ? throwsFormatException : throwsA(isA<TimeoutException>()));
      if (interrupt) stop.value = true;
      await result;
      expect(source.hasListener, isFalse);
      stop.dispose();
      await source.close();
    }
  });

  test('History ignores foreign fields and malformed or excessive entries',
      () async {
    const record = LocalCheck174(123456, 3, digest, 'mismatch',
        version: '2.0.32', apk: 'apkNewer');
    final raw = record.encode();
    for (final invalid in [
      raw.replaceFirst(digest, '/tmp/private'),
      raw.replaceFirst('2.0.32', 'bad.txt'),
      raw.replaceFirst('mismatch', 'installed'),
      raw.replaceFirst('apkNewer', '/tmp/file'),
      raw.replaceFirst('123456', '-1'),
      '[]',
      '{}',
      '['
    ]) {
      expect(LocalCheck174.decode(invalid), isNull);
    }
    SharedPreferences.setMockInitialValues(
        {LocalCheck174.key: List.filled(23, raw)});
    final prefs = await SharedPreferences.getInstance();
    final rows = LocalCheck174.read(prefs);
    expect(rows, hasLength(10));
    expect(
        rows.first.summary('es'), contains(releaseLabel171('es', 'mismatch')));
    expect(rows.first.summary('es'),
        isNot(contains(releaseLabel171('es', 'apkNewer'))));
  });

  testWidgets(
      'Compact local history in six languages, with summary and confirmed deletion',
      (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const langs = ['es', 'en', 'fr', 'pt', 'zh', 'ar'];
    const entry = LocalCheck174(1726340000000, 18479842, digest, 'match',
        version: '2.0.32', apk: 'apkSame');
    SharedPreferences.setMockInitialValues({
      LocalCheck174.key: [entry.encode()]
    });
    final p = await SharedPreferences.getInstance();
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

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
        final history = find.text(releaseLabel171(lang, 'checks174'));
        if (!umaIndependentAndroid172) {
          expect(history, findsNothing);
          continue;
        }
        await tap(history);
        await tap(find.text(entry.stamp));
        expect(find.text(releaseLabel171(lang, 'copy174')), findsOneWidget);
        expect(find.text(entry.summary(lang)), findsOneWidget);
        expect(find.text('Instalar actualización'), findsNothing);
        expect(t.takeException(), isNull);
        if (lang == langs.last) {
          await tap(find.text(releaseLabel171(lang, 'erase174')));
          await tap(find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(FilledButton)));
          expect(find.text(entry.stamp), findsNothing);
          expect(p.containsKey(LocalCheck174.key), isFalse);
        }
      }
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      await t.binding.setSurfaceSize(null);
      debugDefaultTargetPlatformOverride = null;
    }
  });
  testWidgets('Retry reads a new file and never stores display names or paths',
      (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    var count = 0;
    try {
      await t.binding.setSurfaceSize(const Size(560, 980));
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: InstallerCheck172('es',
                      manual: true,
                      pick: () async => PlatformFile(
                          name: 'private.apk',
                          size: ++count == 1 ? 4 : 3,
                          readStream: Stream.value([97, 98, 99])))))));
      await t.enterText(find.byType(TextField), digest);
      await t.tap(find
          .text(umaIndependentAndroid172 ? 'Elegir APK' : 'Elegir APK o EXE'));
      await t.pumpAndSettle();
      expect(find.text(releaseLabel171('es', 'stalled174')), findsOneWidget);
      expect(p.containsKey(LocalCheck174.key), isFalse);
      await t.tap(find.text('Reintentar'));
      await t.pumpAndSettle();
      expect(count, 2);
      expect(find.text(releaseLabel171('es', 'match')), findsOneWidget);
      if (umaIndependentAndroid172) {
        final row = LocalCheck174.read(p).single;
        expect(row.outcome, 'match');
        expect(row.digest, digest);
        expect(row.encode(), isNot(contains('private')));
      }
      expect(t.takeException(), isNull);
    } finally {
      await t.pumpWidget(const SizedBox.shrink());
      await t.binding.setSurfaceSize(null);
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
