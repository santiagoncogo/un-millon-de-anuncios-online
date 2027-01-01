import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/account.dart';

class _Inbox extends AccountSession {
  _Inbox() {
    profile = {'id': 31};
  }
  List<Json> rows = [];
  @override
  bool get connected => profile['id'] != null;
  @override
  Future<Json> call(
    String method,
    String path, {
    Json? body,
    Map<String, String>? query,
    Map<String, List<MediaAttachment>>? files,
  }) async {
    if (method != 'GET' || path != '/wp-json/uma-flutter/v1/inbox') {
      throw StateError('Lectura externa no permitida');
    }
    return {'user_id': profile['id'], 'items': rows};
  }
}

void main() {
  const channel = MethodChannel('uma/windows-notices');
  const title = 'Anuncio aprobado';
  const body = 'Puedes ver tu publicación en Malabo.';
  const contents = {'title': title, 'body': body};
  final win = TargetPlatformVariant.only(TargetPlatform.windows);
  late _Inbox inbox;
  late List<dynamic> calls;
  late int trayState;

  Future<void> begin({List<Json> initial = const []}) async {
    calls = [];
    trayState = 2;
    final bus =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bus.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'trayState') return trayState;
      if (call.method == 'show') calls.add(call.arguments);
      return true;
    });
    addTearDown(() => bus.setMockMethodCallHandler(channel, null));
    inbox = _Inbox()..rows = initial;
    addTearDown(inbox.dispose);
    await inbox.refreshNotices();
    inbox.setDesktopAlerts(true);
    await inbox.setDesktopTray(true);
    expect(inbox.desktopTrayEnabled, isTrue);
  }

  Future<void> poll(WidgetTester t, List<Json> rows) async {
    inbox.rows = rows;
    await t.pump(const Duration(seconds: 20));
    await t.pump();
  }

  testWidgets('Recuperar texto tardío una sola vez al cerrar en la bandeja', (
    t,
  ) async {
    const generic = {'id': 10, 'title': 'Nuevo aviso en tu cuenta.'};
    await begin(
      initial: const [
        {'id': 9, 'title': 'Nuevo aviso en tu cuenta.'},
      ],
    );
    await poll(t, const [generic]);
    await poll(t, const [generic]);
    expect(calls, isEmpty);
    const full = {'id': 10, 'notification': contents};
    await poll(t, const [
      {'id': 9, ...contents},
      full,
    ]);
    await poll(t, const [full]);
    await poll(t, const []);
    await poll(t, const [full]);
    expect(calls, [contents]);
    expect(inbox.desktopNotice, isNull);
    await inbox.setDesktopTray(false);
  }, variant: win);

  testWidgets('El último elemento incompleto no oculta un aviso completo', (
    t,
  ) async {
    await begin();
    await poll(t, const [
      {'id': 1, 'title': 'Primero', 'body': 'Cambio previo'},
      {'id': 2, ...contents},
      {'id': 3, 'title': 'Sin detalle'},
    ]);
    expect(calls, [contents]);
    expect(inbox.notices.length, 3);
    await poll(t, const [
      {'id': 3, 'title': 'Sin detalle', 'body': 'Se completó'},
    ]);
    expect(calls.last, {'title': 'Sin detalle', 'body': 'Se completó'});
    expect(calls.length, 2);
    await inbox.setDesktopTray(false);
  }, variant: win);

  testWidgets('Si cuerpo y título coinciden usa la descripción auténtica', (
    t,
  ) async {
    await begin();
    await poll(t, const [
      {
        'id': 4,
        'title': title,
        'body': title,
        'data': {'description': body},
      },
    ]);
    expect(calls, [contents]);
    await inbox.setDesktopTray(false);
  }, variant: win);

  testWidgets(
    'Prioriza el duplicado completo y respeta destinatario y lectura',
    (t) async {
      await begin();
      await poll(t, const [
        {'id': 5, 'title': 'Parcial'},
        {'id': 5, 'user_id': 99, 'title': 'Ajeno', 'body': 'No mostrar'},
        {'id': 5, ...contents},
      ]);
      expect(calls, [contents]);
      expect(inbox.notices.single['body'], body);
      await poll(t, const [
        {'id': 6, ...contents},
        {'id': 6, 'read': true},
      ]);
      expect(inbox.notices.single['read'], isTrue);
      expect(calls.length, 1);
      await inbox.setDesktopTray(false);
    },
    variant: win,
  );

  testWidgets(
    'No revivir avisos leídos, descartados o de una sesión anterior',
    (t) async {
      await begin();
      await poll(t, const [
        {'id': 7, 'title': title},
      ]);
      expect(inbox.dismissDesktopNotice(inbox.desktopNotice!), isTrue);
      await poll(t, const [
        {'id': 7, ...contents},
        {'id': 8, 'title': title},
      ]);
      await poll(t, const [
        {'id': 8, ...contents, 'read': true},
      ]);
      await poll(t, const [
        {'id': 8, ...contents},
        {'id': 11},
      ]);
      inbox.setDesktopAlerts(false);
      inbox.setDesktopAlerts(true);
      await inbox.setDesktopTray(true);
      await poll(t, const [
        {'id': 11, ...contents},
      ]);
      expect(calls, isEmpty);
      expect(inbox.desktopNotice, isNull);
      await inbox.setDesktopTray(false);
    },
    variant: win,
  );

  testWidgets(
    'Sin avisos durante bloqueo ni después de desactivar la bandeja',
    (t) async {
      await begin();
      trayState = 1;
      await poll(t, const [
        {'id': 23, ...contents},
      ]);
      expect(calls, isEmpty);
      trayState = 2;
      await poll(t, const [
        {'id': 23, ...contents},
      ]);
      expect(calls, [contents]);
      await inbox.setDesktopTray(false);
      await poll(t, const [
        {'id': 24, ...contents},
      ]);
      expect(calls.length, 1);
    },
    variant: win,
  );
}
