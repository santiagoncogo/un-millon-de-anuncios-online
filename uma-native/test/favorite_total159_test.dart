import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/account.dart';
import 'package:uma_native/main.dart' show FavoriteTotal159;
import 'package:uma_native/model.dart';

class _Account extends AccountSession {
  _Account() { profile = {'id': 42}; }
  bool member = true;
  bool selected = false;
  int queued = 0;
  @override bool get connected => member;
  @override bool get favoritesKnown => member;
  @override Set<String> get remoteFavorites => selected ? {'5'} : <String>{};
  @override int get favoritePending => queued;
}

Obj _ad(dynamic total, {int id = 5}) => {
  'id': id, 'title': 'Prueba', 'url': '$root/prueba/', 'status': 'publish',
  'favorites': total,
};

class _Public extends PublicApi {
  final calls = <String>[];
  final replies = <Completer<Obj>>[];
  @override
  Future<Obj> get(String path, {Map<String,String>? query}) {
    calls.add(path);
    final reply = Completer<Obj>();
    replies.add(reply);
    return reply.future;
  }
}

class _Store extends UmaStore {
  _Store(_Account account, _Public api) : super(account: account, api: api) {
    online = true;
  }
  void update() => notifyListeners();
}

void main() {
  late _Account account;
  late _Public api;
  late _Store store;

  Future<void> mount(WidgetTester t) async {
    account = _Account();
    api = _Public();
    store = _Store(account, api);
    addTearDown(store.dispose);
    await t.pumpWidget(MaterialApp(home: Scaffold(
      body: FavoriteTotal159(store: store, listing: Listing(_ad(3))),
    )));
    expect(find.text('Favoritos: 3'), findsOneWidget);
  }

  testWidgets('Waits for sync and connectivity, uses the server total rather than a local delta', (t) async {
    await mount(t);
    account.selected = true;
    account.queued = 1;
    store.update();
    await t.pump();
    expect(api.calls, isEmpty);
    expect(find.text('Favoritos: 3'), findsOneWidget);
    store.online = false;
    account.queued = 0;
    store.update();
    expect(api.calls, isEmpty);
    store.online = true;
    store.update();
    expect(api.calls, ['/wp-json/uma/v1/listings/5']);
    api.replies.single.complete({'data': _ad('7')});
    await t.pumpAndSettle();
    expect(find.text('Favoritos: 7'), findsOneWidget);
    store.update();
    expect(api.calls.length, 1);
  });

  testWidgets('A conflict reloads the public figure and stale data is retried once', (t) async {
    await mount(t);
    account.selected = true;
    account.queued = 1;
    store.update();
    account.selected = false;
    account.queued = 0;
    store.update();
    api.replies.single.complete({'data': _ad(3)});
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    expect(api.calls.length, 2);
    api.replies.last.complete({'data': _ad(3)});
    await t.pump();
    await t.pump(const Duration(seconds: 8));
    expect(find.text('Favoritos: 3'), findsOneWidget);
    expect(api.calls.length, 2);
  });

  testWidgets('Does not accept an outdated, unrelated or malformed listing total', (t) async {
    await mount(t);
    account.selected = true;
    store.update();
    account.selected = false;
    store.update();
    api.replies.last.complete({'data': _ad(0)});
    await t.pumpAndSettle();
    api.replies.first.complete({'data': _ad(11)});
    await t.pumpAndSettle();
    expect(find.text('Favoritos: 0'), findsOneWidget);
    account.selected = true;
    store.update();
    api.replies.last.complete({'data': _ad(18, id: 66)});
    await t.pumpAndSettle();
    account.selected = false;
    store.update();
    api.replies.last.complete({'data': _ad(-8)});
    await t.pumpAndSettle();
    expect(find.text('Favoritos: 0'), findsOneWidget);
  });

  testWidgets('Late responses after logout and local guest favorites cannot change the total', (t) async {
    await mount(t);
    account.selected = true;
    store.update();
    account.member = false;
    store.update();
    api.replies.single.complete({'data': _ad(8)});
    await t.pumpAndSettle();
    account.selected = false;
    store.update();
    await t.pump(const Duration(seconds: 5));
    expect(api.calls.length, 1);
    expect(find.text('Favoritos: 3'), findsOneWidget);
  });
}
