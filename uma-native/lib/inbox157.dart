part of 'main.dart';

const _inboxApi157 = '/wp-json/uma-flutter/v1/inbox';
final _eventId157 = RegExp(r'^[a-f0-9]{64}$');

class _Views157 {
  final guest = <String>{};
  final pending = <String>{};
  int generation = -1;
  bool syncing = false;
}

final _storeViews157 = Expando<_Views157>();
_Views157 _views157(UmaStore store) {
  final v = _storeViews157[store] ?? _Views157();
  _storeViews157[store] = v;
  if (v.generation != store.account.sessionRevision) {
    v.pending.clear();
    v.generation = store.account.sessionRevision;
  }
  return v;
}

Future<void> seenListing157(UmaStore store, Listing listing) async {
  if (!listing.live || listing.transportService || !validRecordId(listing.id))
    return;
  final v = _views157(store);
  if (!store.account.connected) {
    v.guest.add(listing.id);
    if (v.guest.length > 250) v.guest.remove(v.guest.first);
    return;
  }
  if (store.account.seenListingIds.contains(listing.id)) return;
  v.pending.add(listing.id);
  if (v.pending.length > 250) v.pending.remove(v.pending.first);
  await _syncViews157(store);
}

Future<void> _syncViews157(UmaStore store) async {
  final a = store.account,
      v = _views157(store),
      g = a.sessionRevision,
      owner = txt(a.profile['id']);
  if (v.syncing || !a.sameSession(g, owner)) return;
  v.syncing = true;
  try {
    while (v.pending.isNotEmpty && a.sameSession(g, owner)) {
      final id = v.pending.first;
      try {
        final result = await a.call('POST', _inboxApi157, body: {'seen': id});
        if (!a.sameSession(g, owner) ||
            txt(result['user_id']) != owner ||
            txt(result['seen']) != id) return;
        v.pending.remove(id);
        a.seenListingIds.add(id);
        a.changed();
      } on ApiFailure catch (e) {
        if (!a.sameSession(g, owner) || e.status != 404) return;
        v.pending.remove(id);
      }
    }
  } catch (_) {/* Retry when opening the inbox or another listing. */} finally {
    v.syncing = false;
  }
}

List<Listing> unseen157(UmaStore s) {
  final v = _views157(s);
  final hidden = s.account.connected
      ? {...s.account.seenListingIds, ...v.pending}
      : v.guest.toSet();
  return s.listings
      .where((l) =>
          l.live &&
          !l.transportService &&
          validRecordId(l.id) &&
          hidden.add(l.id))
      .take(8)
      .toList();
}

String noticeTarget157(Obj n, List<Listing> items) {
  if (playNotice165(n)) return installUrl163;
  if (const {'plan', 'plans', 'plan_request', 'mv_plan_request'}
      .contains(txt(n['context']).toLowerCase()))
    return '/mis-solicitudes-planes/';
  if (n['moderation'] == true) return '/panel-admin-publicaciones/';
  final id = txt(n['post_id']);
  if (validRecordId(id)) {
    for (final l in items) {
      if (l.id == id && l.live)
        return '/anuncios/?id=$id' +
            (l.transportService ? '&type=transport' : '');
    }
    if (n['listing'] == true) return '/anuncios/?id=$id';
  }
  final route = umaNotificationPath(txt(n['href']), items);
  if (route != '/notificaciones/') return route;
  final kind = txt(n['context']).toLowerCase();
  if (kind.contains('transport')) return '/transporte/';
  if (kind.contains('job') || kind.contains('empleo')) return '/empleos/';
  if (kind.contains('director')) return '/directorios/';
  return '/mi-cuenta/';
}

int unread157(AccountSession a) =>
    a.connected ? a.notices.where((n) => n['read'] != true).length : 0;

// Alternativa integrada cuando Windows no muestra la ventana temporal.
class WindowsNotices168 extends StatelessWidget {
  final AccountSession account;
  final VoidCallback openInbox;
  const WindowsNotices168(
      {super.key, required this.account, required this.openInbox});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: account,
      builder: (c, _) {
        final n = account.desktopNotice;
        if (n == null || MediaQuery.sizeOf(c).height < 430)
          return const SizedBox.shrink();
        final title = txt(n['title']), body = txt(n['body']);
        final label = umaLocalize(c, 'Consultar bandeja');
        return Material(
            color: Theme.of(c).colorScheme.secondaryContainer,
            child: Row(children: [
              Expanded(
                  child: InkWell(
                      key: const ValueKey('uma-open-desktop-notice'),
                      onTap: () {
                        if (account.dismissDesktopNotice(n)) openInbox();
                      },
                      child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 8, horizontal: 14),
                          child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (title.isNotEmpty)
                                  Text(title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                if (body.isNotEmpty && title != body)
                                  Text(body,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis),
                                Text(label,
                                    style: const TextStyle(
                                        decoration: TextDecoration.underline)),
                              ])))),
              IconButton(
                  tooltip: MaterialLocalizations.of(c).closeButtonTooltip,
                  icon: const Icon(Icons.close),
                  onPressed: () => account.dismissDesktopNotice(n))
            ]));
      });
}

class Bell157 extends StatelessWidget {
  final UmaStore s;
  final VoidCallback onTap;
  final bool dark;
  const Bell157(
      {super.key, required this.s, required this.onTap, required this.dark});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: s.account,
      builder: (c, _) {
        final count = unread157(s.account);
        return IconButton(
            tooltip: umaLocalize(c, 'Notificaciones'),
            onPressed: onTap,
            icon: Badge.count(
                count: count,
                isLabelVisible: count > 0,
                child: Icon(Icons.notifications_none_rounded,
                    color: dark ? Colors.white : navy)));
      });
}

Future<void> showInbox157(
    BuildContext context, UmaStore s, ValueChanged<String> route) async {
  final wide = MediaQuery.sizeOf(context).width >= 780;
  final result = await Navigator.of(context).push<String>(PageRouteBuilder<
          String>(
      settings: const RouteSettings(name: '/notificaciones/'),
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.black.withAlpha(wide ? 68 : 105),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 235),
      reverseTransitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 175),
      pageBuilder: (c, animation, _) => LayoutBuilder(builder: (ctx, box) {
            final side = box.maxWidth >= 780;
            final body = SizedBox(
                key: ValueKey(side ? 'notice-side-177' : 'notice-mobile-177'),
                width: side
                    ? (box.maxWidth * .39).clamp(430.0, 560.0).toDouble()
                    : box.maxWidth,
                height: box.maxHeight,
                child: Material(
                    elevation: 10,
                    child: Scaffold(
                        body: SafeArea(
                            child: ListenableBuilder(
                                listenable: s.account,
                                builder: (c, _) => Notices(
                                    key: ValueKey((
                                      s.account.sessionRevision,
                                      s.account.connected,
                                      txt(s.account.profile['id'])
                                    )),
                                    s: s))))));
            return Align(
                alignment: Alignment.centerRight,
                child: SlideTransition(
                    position: Tween<Offset>(
                            begin: side
                                ? const Offset(1, 0)
                                : const Offset(0, .085),
                            end: Offset.zero)
                        .chain(CurveTween(curve: Curves.easeOutCubic))
                        .animate(animation),
                    child: side
                        ? body
                        : FadeTransition(opacity: animation, child: body)));
          })));
  if (context.mounted && result != null) route(result);
}

const _groups177 = <String, (String, IconData)>{
  'all': ('Todas', Icons.inbox_outlined),
  'unread': ('No leídas', Icons.mark_email_unread_outlined),
  'account': ('Mi cuenta', Icons.person_outline_rounded),
  'messages': ('Mensajes y solicitudes', Icons.chat_bubble_outline),
  'ads': ('Mis anuncios', Icons.campaign_outlined),
  'saved': ('Ofertas y favoritos', Icons.favorite_outline),
  'transport': ('Transporte', Icons.directions_car_outlined),
  'updates': ('Actualizaciones', Icons.system_update_outlined),
  'read': ('Leídas', Icons.done_all_rounded),
};
String noticeGroup177(Obj n) {
  final k =
      [n['context'], n['type'], n['event']].map(txt).join(' ').toLowerCase();
  if (playNotice165(n) ||
      RegExp('release|actualiza|update').hasMatch(k) && !k.contains('listing'))
    return 'updates';
  if (RegExp('transport|driver|vehicle|ride|fleet|flota|viaje').hasMatch(k))
    return 'transport';
  if (RegExp('price|offer|favorite|oferta|precio|favorito|alerta|saved')
      .hasMatch(k)) return 'saved';
  if (RegExp('request|message|mensaje|quote|solicitud|chat|consulta')
      .hasMatch(k)) return 'messages';
  if (n['listing'] == true ||
      RegExp('listing|anuncio|renew|vencim|publica|expir|post|moder')
          .hasMatch(k)) return 'ads';
  return 'account';
}

DateTime? noticeTime177(Obj n) =>
    DateTime.tryParse(txt(n['date'] ?? n['created_at']))?.toLocal();
String noticeDay177(Obj n, DateTime now) {
  final d = noticeTime177(n);
  if (d == null) return 'Anteriores';
  final delta = DateTime.utc(now.year, now.month, now.day)
      .difference(DateTime.utc(d.year, d.month, d.day))
      .inDays;
  return delta == 0
      ? 'Hoy'
      : delta == 1
          ? 'Ayer'
          : 'Anteriores';
}

List<Obj> noticeFilter177(Iterable<Obj> rows, String category, String query) {
  final words = query.toLowerCase().trim().split(RegExp(r'\s+'));
  final list = rows.where((row) {
    final read = row['read'] == true;
    if (category != 'all' &&
        !(category == 'read' && read) &&
        !(category == 'unread' && !read) &&
        noticeGroup177(row) != category) return false;
    final str = [row['title'], row['body']].map(txt).join(' ').toLowerCase();
    return words.every(str.contains);
  }).toList();
  list.sort((l, r) => (noticeTime177(r)?.millisecondsSinceEpoch ?? 0)
      .compareTo(noticeTime177(l)?.millisecondsSinceEpoch ?? 0));
  return list;
}

class Notices extends StatefulWidget {
  final UmaStore s;
  const Notices({super.key, required this.s});
  @override
  State<Notices> createState() => _NoticesState();
}

class _NoticesState extends State<Notices> {
  bool loading = false, writing = false, failed = false;
  String filter = 'all', query = '';
  bool searching = false, settings = false;
  final searchInput = TextEditingController();
  @override
  void dispose() {
    searchInput.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.s.account.connected) unawaited(reload());
  }

  Future<void> reload() async {
    if (loading || !widget.s.account.connected || !mounted) return;
    setState(() => loading = true);
    await _syncViews157(widget.s);
    await widget.s.account.refreshNotices(afterCurrent: true);
    if (mounted) setState(() => loading = false);
  }

  Future<void> mark(Iterable<Obj> rows) async {
    final a = widget.s.account,
        g = a.sessionRevision,
        owner = txt(a.profile['id']);
    if (writing || !a.sameSession(g, owner)) return;
    final ids = rows
        .where((r) => a.notices.contains(r))
        .where((r) => r['read'] != true)
        .map((r) => txt(r['id']))
        .toSet();
    if (ids.isEmpty) return;
    setState(() {
      writing = true;
      failed = false;
    });
    try {
      if (ids.every(_eventId157.hasMatch)) {
        // WordPress accepts up to 80 ids. Bind every batch to this session.
        final snapshot=ids.toList(growable:false);
        for(var offset=0;offset<snapshot.length;offset+=80){
          if(!a.sameSession(g,owner))return;
          final batch=snapshot.skip(offset).take(80).toList(growable:false);
          final receipt=await a.call('POST',_inboxApi157,body:{'ids':batch});
          if(!a.sameSession(g,owner))return;
          if(txt(receipt['user_id'])!=owner||receipt['read'] is! List||
             !(receipt['read'] as List).toSet().containsAll(batch)){
            throw const FormatException('Invalid receipt');
          }
        }
      } else if (ids.every((id) => RegExp(r'^[0-9]+$').hasMatch(id))) {
        await a.call('POST', '$win/notice-reads', body: {'ids': ids.toList()});
      } else {
        throw const FormatException('Invalid event');
      }
      await a.refreshNotices(afterCurrent: true);
      if (a.sameSession(g, owner) &&
          a.notices.any((n) => ids.contains(txt(n['id'])) && n['read'] != true))
        failed = true;
    } catch (_) {
      if (a.sameSession(g, owner)) {
        failed = true;
        await a.refreshNotices(afterCurrent: true);
      }
    } finally {
      if (mounted) setState(() => writing = false);
    }
  }

  String stamp(BuildContext c, Obj n) {
    final date =
        DateTime.tryParse(txt(n['date'] ?? n['created_at']))?.toLocal();
    if (date == null) return '';
    final f = MaterialLocalizations.of(c);
    return '${f.formatMediumDate(date)} · ${f.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
  }

  Widget event(BuildContext c, Obj n, List<Listing> items) {
    final read = n['read'] == true, a = widget.s.account, t = Theme.of(c);
    final title = txt(n['title']),
        body = txt(n['body']),
        g = a.sessionRevision,
        owner = txt(a.profile['id']);
    final group = _groups177[noticeGroup177(n)]!,
        accent =
            t.brightness == Brightness.dark ? const Color(0xff8ce6b4) : green;
    final image = txt(n['thumb']);
    bool current() =>
        mounted && a.sameSession(g, owner) && a.notices.contains(n);
    return Card(
        key: ValueKey('notice-' + txt(n['id'])),
        margin: const EdgeInsets.only(bottom: 8),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        color: read
            ? t.colorScheme.surface
            : Color.alphaBlend(accent.withAlpha(17), t.colorScheme.surface),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(
                color: read
                    ? t.colorScheme.outlineVariant
                    : accent.withAlpha(105))),
        child: InkWell(
            onTap: writing
                ? null
                : () {
                    if (!current()) return;
                    final dest = noticeTarget157(n, items);
                    if (!read) unawaited(mark([n]));
                    if (dest == installUrl163) {
                      unawaited(openLink(c, Uri.parse(installUrl163)));
                      return;
                    }
                    final id = txt(n['post_id']);
                    if (dest.startsWith('/anuncios/?id=') &&
                        validRecordId(id) &&
                        !items.any((l) => l.live && l.id == id)) {
                      ScaffoldMessenger.of(c).showSnackBar(SnackBar(
                          content: const UmaLabel(
                              'El anuncio ya no está disponible en este catálogo.'),
                          action: SnackBarAction(
                              label: umaLocalize(c, 'Mi cuenta'),
                              onPressed: () {
                                if (current()) Navigator.pop(c, '/perfil/');
                              })));
                      return;
                    }
                    Navigator.pop(c, dest);
                  },
            child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 8, 9),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox.square(
                          dimension: 38,
                          child: validSite(image)
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: assetPicture(image,
                                      height: 38, width: 38, fit: BoxFit.cover))
                              : CircleAvatar(
                                  backgroundColor: accent.withAlpha(26),
                                  child:
                                      Icon(group.$2, color: accent, size: 20))),
                      const SizedBox(width: 11),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Row(children: [
                              if (!read) ...[
                                Icon(Icons.circle,
                                    color: accent,
                                    size: 8,
                                    semanticLabel: umaLocalize(c, 'Sin leer')),
                                const SizedBox(width: 6)
                              ],
                              Expanded(
                                  child: UmaLabel(group.$1,
                                      style: t.textTheme.labelMedium?.copyWith(
                                          color: accent,
                                          fontWeight: FontWeight.w700)))
                            ]),
                            gap(4),
                            if (title.isEmpty && body.isEmpty)
                              const UmaLabel('Consultar aviso')
                            else
                              Text(title.isEmpty ? body : title,
                                  style: t.textTheme.titleSmall?.copyWith(
                                      fontWeight: read
                                          ? FontWeight.w500
                                          : FontWeight.w800)),
                            if (title.isNotEmpty &&
                                body.isNotEmpty &&
                                body != title) ...[
                              gap(4),
                              Text(body,
                                  style: t.textTheme.bodyMedium,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis)
                            ],
                            gap(6),
                            Text(stamp(c, n),
                                style: t.textTheme.labelSmall?.copyWith(
                                    color: t.colorScheme.onSurfaceVariant)),
                          ])),
                      if (!read)
                        IconButton(
                            tooltip: umaLocalize(c, 'Marcar leído'),
                            onPressed: writing
                                ? null
                                : () {
                                    if (current()) unawaited(mark([n]));
                                  },
                            icon: Icon(Icons.mark_email_read_outlined,
                                size: 21, color: accent))
                      else
                        const Padding(
                            padding:
                                EdgeInsetsDirectional.only(start: 6, top: 6),
                            child: Icon(Icons.chevron_right_rounded, size: 19)),
                    ]))));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.s,
      builder: (c, _) {
        final s = widget.s,
            a = s.account,
            unread = unread157(a),
            fresh = unseen157(s),
            items = s.allListings,
            t = Theme.of(c);
        final rows = a.connected ? a.notices : <Obj>[];
        final categories = rows.map(noticeGroup177).toSet();
        final tabs = _groups177.keys.where((k) =>
            k == 'all' ||
            k == 'unread' ||
            k == 'read' ||
            categories.contains(k));
        final chosen =
            filter == 'discover' || tabs.contains(filter) ? filter : 'all';
        final visible = noticeFilter177(rows, chosen, query),
            now = DateTime.now();
        final device = isAndroid ||
            isWindows && a.connected ||
            kIsWeb && browserAlertsAvailable159();
        final discover = chosen == 'discover';
        void change(String k) {
          setState(() {
            filter = k;
            query = '';
            searchInput.clear();
            searching = false;
          });
        }

        final groups = <String, List<Obj>>{};
        for (final n in visible) {
          (groups[noticeDay177(n, now)] ??= []).add(n);
        }
        return Column(children: [
          Material(
              color: navy,
              child: IconTheme(
                  data: const IconThemeData(color: Colors.white),
                  child: Row(children: [
                    const SizedBox(width: 16),
                    Expanded(
                        child: UmaLabel(
                            settings ? 'Ajustes de avisos' : 'Notificaciones',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800))),
                    if (!settings && rows.isNotEmpty && !discover)
                      IconButton(
                          key: const ValueKey('notice-search-177'),
                          tooltip: umaLocalize(c, 'Buscar en avisos'),
                          onPressed: () => setState(() {
                                searching = !searching;
                                query = '';
                                searchInput.clear();
                              }),
                          icon: Icon(
                              searching ? Icons.search_off : Icons.search)),
                    if (device)
                      IconButton(
                          key: const ValueKey('notice-settings-177'),
                          tooltip: umaLocalize(
                              c, settings ? 'Volver' : 'Ajustes de avisos'),
                          onPressed: () => setState(() => settings = !settings),
                          icon: Icon(settings
                              ? Icons.arrow_back
                              : Icons.tune_rounded)),
                    IconButton(
                        key: const ValueKey('close-inbox'),
                        tooltip: MaterialLocalizations.of(c).closeButtonTooltip,
                        onPressed: () => Navigator.pop(c),
                        icon: const Icon(Icons.close))
                  ]))),
          if (loading || writing) const LinearProgressIndicator(minHeight: 2),
          Expanded(
              child: RefreshIndicator(
                  onRefresh: reload,
                  child: ListView(
                      key: ValueKey((chosen, settings)),
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        if (settings && device) ...[
                          if (isWindows && a.connected)
                            SwitchListTile(
                                key: const ValueKey('uma-desktop-alerts'),
                                value: a.desktopEnabled,
                                title: const UmaLabel(
                                    'Mostrar avisos de esta cuenta en Windows'),
                                subtitle: const UmaLabel(
                                    'Ventanas con título y descripción mientras usas UMA. Solo durante esta sesión.'),
                                onChanged: a.setDesktopAlerts),
                          if (isWindows && a.desktopEnabled) ...[
                            SwitchListTile(
                                key: const ValueKey('uma-windows-tray'),
                                value: a.desktopTrayEnabled,
                                title: const UmaLabel(
                                    'Seguir recibiendo avisos al cerrar la ventana'),
                                subtitle: const UmaLabel(
                                    'UMA seguirá en la bandeja de Windows y consultará tu buzón cada 20 segundos. Los avisos pueden verse sobre otras ventanas. Para detenerlos, haz clic derecho en el icono de UMA y elige Salir.'),
                                onChanged: a.desktopTrayBusy
                                    ? null
                                    : (on) => unawaited(a.setDesktopTray(on))),
                            if (a.desktopTrayMessage.isNotEmpty)
                              Text(a.desktopTrayMessage),
                          ],
                          if (isAndroid)
                            ExpansionTile(
                                key: const PageStorageKey('uma-device-alerts'),
                                leading: const Icon(
                                    Icons.notifications_active_outlined),
                                title:
                                    const UmaLabel('Avisos en este teléfono'),
                                subtitle: const UmaLabel(
                                    'Activar publicaciones y avisos de mi cuenta'),
                                children: [
                                  PublicPushSettings(
                                      key: ValueKey(a.sessionRevision),
                                      account: a)
                                ]),
                          if (kIsWeb && browserAlertsAvailable159())
                            Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: OutlinedButton.icon(
                                    key:
                                        const ValueKey('browser-device-alerts'),
                                    onPressed: () => openBrowserAlerts159(
                                        Localizations.localeOf(c).languageCode),
                                    icon: const Icon(
                                        Icons.notifications_active_outlined),
                                    label: const UmaLabel(
                                        'Avisos en el navegador'))),
                        ] else ...[
                          Row(children: [
                            const Expanded(
                                child: UmaLabel('Tus notificaciones',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold))),
                            if (a.connected) ...[
                              Text('$unread ',
                                  style: t.textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.bold)),
                              const Flexible(child: UmaLabel('Sin leer')),
                              IconButton(
                                  tooltip: umaLocalize(c, 'Actualizar avisos'),
                                  onPressed: loading || writing ? null : reload,
                                  icon: const Icon(Icons.refresh)),
                            ]
                          ]),
                          if (!a.connected) ...[
                            gap(12),
                            panel(Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const UmaLabel(
                                      'Conecta tu cuenta para consultar los avisos reales de tus anuncios, solicitudes y servicios.'),
                                  gap(10),
                                  FilledButton.icon(
                                      onPressed: () =>
                                          Navigator.pop(c, '/perfil/'),
                                      icon: const Icon(Icons.person_outline),
                                      label: const UmaLabel('Ir a Mi cuenta'))
                                ])),
                            gap(12)
                          ],
                          if (a.connected) ...[
                            if (searching && !discover)
                              TextField(
                                  controller: searchInput,
                                  autofocus: true,
                                  maxLength: 100,
                                  onChanged: (v) => setState(() => query = v),
                                  decoration: const InputDecoration(
                                      prefixIcon: Icon(Icons.search),
                                      counterText: '',
                                      label: UmaLabel('Buscar en avisos'))),
                            SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(children: [
                                  for (final k in tabs)
                                    Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                                end: 7),
                                        child: ChoiceChip(
                                            key: ValueKey('notice-filter-' + k),
                                            label: UmaLabel(_groups177[k]!.$1),
                                            selected: chosen == k,
                                            onSelected: (_) => change(k))),
                                ])),
                            if (unread > 0 && !discover)
                              Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextButton.icon(
                                      onPressed: writing
                                          ? null
                                          : () => mark(a.notices),
                                      icon:
                                          const Icon(Icons.done_all, size: 18),
                                      label: const UmaLabel(
                                          'Marcar todas como leídas'))),
                            if (failed)
                              const UmaLabel(
                                  'No se pudo confirmar la lectura. Inténtalo de nuevo.'),
                            if (a.noticeStatus.isNotEmpty &&
                                a.noticeStatus != 'Avisos actualizados')
                              UmaLabel(a.noticeStatus),
                          ],
                          if (fresh.isNotEmpty || discover)
                            OutlinedButton.icon(
                                key: const ValueKey('discover-177'),
                                onPressed: () =>
                                    change(discover ? 'all' : 'discover'),
                                icon: Icon(discover
                                    ? Icons.arrow_back
                                    : Icons.explore_outlined),
                                label: UmaLabel(discover
                                    ? 'Volver a los avisos'
                                    : 'Descubrir novedades')),
                          if (discover) ...[
                            gap(12),
                            const UmaLabel(
                                'Anuncios recientes que aún no has visto',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            if (fresh.isEmpty)
                              const UmaLabel('No hay novedades disponibles.'),
                            for (final l in fresh)
                              ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: SizedBox.square(
                                      dimension: 46,
                                      child: l.images.isEmpty
                                          ? const Icon(Icons.image_outlined)
                                          : assetPicture(
                                              l.imageUrl(l.images.first),
                                              height: 46,
                                              width: 46,
                                              fit: BoxFit.cover)),
                                  title: Text(l.title),
                                  subtitle: Text([l.city, l.price]
                                      .where((x) => x.isNotEmpty)
                                      .join(' · ')),
                                  onTap: () => Navigator.pop(
                                      c, '/anuncios/?id=' + l.id)),
                          ] else if (a.connected) ...[
                            if (!loading && visible.isEmpty)
                              empty(
                                  rows.isEmpty
                                      ? 'No hay avisos disponibles.'
                                      : 'No hay coincidencias.',
                                  icon: Icons.notifications_none),
                            for (final day in ['Hoy', 'Ayer', 'Anteriores'])
                              if (groups.containsKey(day)) ...[
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 11),
                                    child: UmaLabel(day,
                                        style: t.textTheme.labelLarge?.copyWith(
                                            fontWeight: FontWeight.w800))),
                                for (final n in groups[day]!)
                                  event(c, n, items),
                              ]
                          ],
                        ]
                      ])))
        ]);
      });
}
