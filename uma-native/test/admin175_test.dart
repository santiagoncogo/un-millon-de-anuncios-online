import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/account.dart';
import 'package:uma_native/model.dart';
import 'carousel_fixtures173.dart';

class _Member extends AccountSession {
  String state, revision = 'a';
  final bool manage, stale;
  int reads = 0;
  final posts = <Json>[];
  final filters = <String>[];
  _Member(this.state, {this.manage = true, this.stale = false}) {
    profile = {
      'id': 13,
      'roles': ['administrator']
    };
  }
  @override
  bool get connected => true;
  @override
  Future<void> refresh() async {}
  Json get record => {
        'id': 7,
        'actor': 13,
        'state': state,
        'suspended': state == 'suspended',
        'revision': revision,
        'title': 'Ejemplo',
        'content': 'Detalle',
        'can_pending': manage && state == 'publish',
        'can_suspend': manage && state == 'publish',
        'can_reactivate': manage && state == 'suspended'
      };
  @override
  Future<Json> call(String method, String path,
      {Json? body,
      Map<String, String>? query,
      Map<String, List<MediaAttachment>>? files}) async {
    if (method == 'GET' && path.endsWith('/moderation')) {
      final tab = query!['state']!;
      filters.add(tab);
      return {
        'actor': 13,
        'items': [
          {'id': 7, 'title': 'Registro $tab', 'author': 'Editor', 'state': tab}
        ],
        'can_manage': manage,
        'more': false
      };
    }
    if (path != '/wp-json/uma-flutter/v1/listings/7/edit')
      throw StateError('Unexpected route');
    if (method == 'GET') {
      reads++;
      return {...record, if (stale && reads > 1) 'revision': 'late'};
    }
    posts.add(body!);
    revision = 'b';
    state = body['intent'] == 'suspend' ? 'suspended' : 'pending';
    return {...record, 'saved': true};
  }
}

class _ReceiptMember extends _Member {
  Json response = {};
  _ReceiptMember() : super('draft');
  @override
  Future<Json> call(String method, String path,
      {Json? body,
      Map<String, String>? query,
      Map<String, List<MediaAttachment>>? files}) async {
    if (method != 'GET' || !path.endsWith('/submissions/${pending['uuid']}'))
      throw StateError('Wrong request');
    return response;
  }
}

class _DelayedStorage extends FlutterSecureStorage {
  final started = Completer<void>(), release = Completer<String?>();
  @override
  Future<String?> read(
      {required String key,
      IOSOptions? iOptions,
      AndroidOptions? aOptions,
      LinuxOptions? lOptions,
      WebOptions? webOptions,
      MacOsOptions? mOptions,
      WindowsOptions? wOptions}) {
    if (!started.isCompleted) started.complete();
    return release.future;
  }
}

class _Store extends UmaStore {
  @override
  final _DelayedStorage secure = _DelayedStorage();
  _Store(_Member a) : super(account: a);
  @override
  Future<void> refresh({bool force = false, bool automatic = false}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });
  test(
      'Public catalog is ready while private storage is pending. Editing remains locked.',
      () async {
    final store = _Store(_Member('draft'));
    addTearDown(store.dispose);
    final boot = store.init(synchronize: false);
    await store.secure.started.future;
    expect(store.ready, isTrue);
    expect(store.catalog, isNotEmpty);
    expect(store.readingDraft175, isTrue);
    await expectLater(
        store.saveDraft({'title': 'No sustituir'}), throwsStateError);
    store.secure.release.complete('{"title":"Borrador conservado"}');
    await boot;
    expect(store.readingDraft175, isFalse);
    expect(store.draftUnavailable, isFalse);
    expect(store.draft['title'], 'Borrador conservado');
  });
  test(
      'The last submission cannot be replaced by a different owner or a stale receipt',
      () async {
    final member = _ReceiptMember();
    addTearDown(member.dispose);
    final uid = uuid4();
    member.pending = {'uuid': uid, 'owner': '13', 'state': 'processing'};
    for (final bad in [
      {'uuid': uuid4()},
      {'actor': 99},
      {'owner': 50},
      {'state': 'undefined'}
    ]) {
      member.response = {'uuid': uid, 'state': 'received', 'owner': 13, ...bad};
      await member.checkReceipt();
      expect(member.pending['state'], 'processing');
      expect(member.listingRevision, 0);
    }
    member.response = {
      'uuid': uid,
      'state': 'received',
      'post_id': 44,
      'owner': 13
    };
    await member.checkReceipt();
    expect(member.pending['post_id'], 44);
    expect(member.listingRevision, 1);
    await member.checkReceipt();
    expect(member.listingRevision, 1);
  });

  test('Action grant is strict and matches the current state', () {
    for (final op in ['approve', 'pending', 'suspend', 'reactivate']) {
      for (final role in ['subscriber', 'editor', 'administrator']) {
        expect(
            listingAction175({
              'state': 'pending',
              'roles': [role],
              'can_$op': 'true'
            }, op),
            isFalse);
      }
    }
    expect(
        listingAction175({
          'state': 'pending',
          'can_publish': true,
          'publication_hold': 'review'
        }, 'approve'),
        isFalse);
    expect(
        listingAction175({'state': 'suspended', 'can_publish': true}, 'save'),
        isFalse);
    expect(
        listingAction175(
            {'state': 'publish', 'can_reactivate': true}, 'reactivate'),
        isFalse);
  });
  for (final op in ['pending', 'suspend', 'reactivate', 'stale']) {
    testWidgets(
        'Confirm $op exactly once with actor, server grant, revision and readback',
        (t) async {
      final action = op == 'stale' ? 'suspend' : op;
      final a = _Member(op == 'reactivate' ? 'suspended' : 'publish',
          stale: op == 'stale');
      final store = _Store(a)..listings = [product173(7)];
      store.prefs = await SharedPreferences.getInstance();
      await store.prefs.setString('uma.native.public.v1', 'cache');
      store.secure.release.complete('{}');
      addTearDown(store.dispose);
      await t.binding.setSurfaceSize(const Size(410, 1050));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(home: ListingEditor(s: store, id: '7')));
      await t.pumpAndSettle();
      final button = find.byKey(ValueKey('moderate-$action'));
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button);
      await t.pumpAndSettle();
      expect(a.posts, isEmpty);
      await t.tap(find.text('Confirmar'));
      await t.pumpAndSettle();
      expect(a.posts, [
        {'revision': 'a', 'intent': action}
      ]);
      expect(a.reads, 2);
      expect(store.listings, isEmpty);
      expect(store.prefs.containsKey('uma.native.public.v1'), isFalse);
      expect(find.text(releaseLabel171('es', '${action}Done175')),
          op == 'stale' ? findsNothing : findsOneWidget);
      if (op == 'stale') expect(find.text('Volver a abrir'), findsOneWidget);
      if (op == 'suspend')
        expect(
            find.byKey(const ValueKey('moderate-reactivate')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  for (final manage in [false, true]) {
    testWidgets('Queue requires explicit admin grants, manage=$manage',
        (t) async {
      final a = _Member('pending', manage: manage);
      final s = _Store(a);
      addTearDown(s.dispose);
      await t.pumpWidget(MaterialApp(home: ModerationQueue(s: s)));
      await t.pumpAndSettle();
      expect(a.filters, ['pending']);
      expect(find.text('Registro pending'), findsOneWidget);
      for (final tab in ['publish', 'suspended', 'draft']) {
        final chip = find.byKey(ValueKey('queue-$tab'));
        expect(chip, manage ? findsOneWidget : findsNothing);
        if (!manage) continue;
        await t.tap(chip);
        await t.pumpAndSettle();
        expect(a.filters.last, tab);
        expect(find.text('Registro $tab'), findsOneWidget);
      }
      expect(t.takeException(), isNull);
    });
  }
}
