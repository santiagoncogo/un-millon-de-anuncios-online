part of 'main.dart';

// Only local code chooses a destination or an action. Public copy from the
// Studio cannot launch an arbitrary URL, open admin pages or change sessions.
const _topics169 = <String, (IconData, String, String)>{
  'welcome': (Icons.waving_hand_outlined, '', '/sobre-nosotros/'),
  'market': (Icons.shopping_bag_outlined, 'categories', '/categorias/'),
  'publish': (Icons.post_add, 'publish', '/publicar/'),
  'sell': (Icons.inventory_2_outlined, '', '/perfil/'),
  'transport': (Icons.directions_car_outlined, 'transport', '/transporte/'),
  'jobs': (Icons.work_outline, 'jobs', '/empleos/'),
  'business': (Icons.storefront_outlined, 'directories', '/directorios/'),
  'advertising': (Icons.campaign_outlined, 'marketing', '/planes-publicidad/'),
  'plans': (Icons.article_outlined, '', '/planes-publicacion/'),
  'provinces': (Icons.location_on_outlined, '', '/categorias/'),
  'safety': (Icons.shield_outlined, '', '/seguridad/'),
  'notifications': (Icons.notifications_outlined, '', '/notificaciones/'),
  'updates': (Icons.system_update_alt, '', '/perfil/'),
  'platforms': (Icons.devices_outlined, '', '/aplicacion/'),
  'faq': (Icons.help_outline, '', '/centro-de-informacion/'),
  'support': (Icons.support_agent, '', '/contacto/'),
  'testers': (Icons.science_outlined, '', ''),
  ..._indexOnly175,
};

// Keep the initial tour short. These additional help topics are accessible
// from the index, including on the first visit without connectivity.
const _indexOnly175 = <String, (IconData, String, String)>{
  'gallery': (Icons.photo_library_outlined, '', '/'),
  'expiry': (Icons.event_available_outlined, '', '/perfil/'),
  'saved': (Icons.favorite_border, '', '/perfil/'),
  'drafts': (Icons.edit_note_outlined, '', '/publicar/'),
  'channels': (Icons.download_outlined, '', '/aplicacion/'),
  'connection': (Icons.wifi_outlined, '', '/centro-de-informacion/'),
};

class WelcomeSlide169 {
  final String id, title, description, image;
  final int order;
  const WelcomeSlide169(this.id, this.title, this.description, this.image, this.order);
  IconData get icon => _topics169[id]?.$1 ?? Icons.info_outline;
  String get path => _topics169[id]?.$3 ?? '';
  String indexTitle(String lang) => _topics169.containsKey(id) ? _copy169(lang, id) : title;
}

final _umaUpload169 = RegExp(
  r'^https://unmillondeanuncios\.online/wp-content/uploads/(?:[a-zA-Z0-9_-]+/)*[a-zA-Z0-9_.-]+\.(?:webp|png|jpe?g|avif)$',
  caseSensitive: false,
);
bool _safeImage169(Object? value) =>
    value is String && value.length <= 460 && _umaUpload169.hasMatch(value);

/// The guide is always available offline. Studio can publish a shorter tour;
/// the index keeps separate local help articles for topics absent from it.
({List<WelcomeSlide169> tour, List<WelcomeSlide169> index}) welcome169(
    String lang, {Object? data, bool allowTesting = false}) {
  if (!_guideLanguages169.contains(lang)) lang = 'es';
  final local = [
    for (final id in _topics169.keys)
      if (id != 'testers')
        WelcomeSlide169(id, _copy169(lang, '$id.title'), _copy169(lang, '$id.text'), '', 0)
  ];
  ({List<WelcomeSlide169> tour, List<WelcomeSlide169> index}) offline() => (
    tour: local.where((slide) => !_indexOnly175.containsKey(slide.id)).toList(),
    index: local,
  );
  if (data is! Map || data['schema'] != 1 || data['slides'] is! List) {
    return offline();
  }
  final rows = data['slides'] as List;
  if (rows.length > 24) return offline();
  final disabled = data['disabled'];
  if (disabled is List && disabled.length <= 24) {
    local.removeWhere((e) => disabled.contains(e.id));
  }
  String plain(Object? value, int limit) {
    if (value is! String || value.runes.length > limit ||
        RegExp(r'[<>\x00-\x08\x0b\x0c\x0e-\x1f\x7f\u202a-\u202e\u2066-\u2069]').hasMatch(value)) {
      return '';
    }
    return value.trim();
  }
  final ids = <String>{};
  final live = <WelcomeSlide169>[];
  for (final row in rows) {
    if (row is! Map || row['enabled'] != true || row['lang'] != lang) continue;
    final id = row['id'], order = row['order'], image = row['image'];
    if (id is! String || !RegExp(r'^[a-z0-9-]{1,48}$').hasMatch(id) ||
        (id == 'testers' && !allowTesting) || ids.contains(id) ||
        (disabled is List && disabled.contains(id)) ||
        order is! int || order < 1 || order > 999) continue;
    final title = plain(row['title'], 140), body = plain(row['description'], 550);
    if (title.isEmpty || body.isEmpty) continue;
    ids.add(id);
    final slide = WelcomeSlide169(id, title, body, _safeImage169(image) ? image as String : '', order);
    final after = live.indexWhere((s) => s.order > order);
    live.insert(after == -1 ? live.length : after, slide);
  }
  if (live.isEmpty) return offline();
  return (tour: live, index: [...live, ...local.where((s) => !ids.contains(s.id))]);
}

Future<Uint8List> _read169(Uri url, {required bool image}) async {
  final client = umaHttp.Client();
  Future<Uint8List> read() async {
    final limit = image ? 2097152 : 98304;
    final req = umaHttp.Request('GET', url)..followRedirects = false;
    req.headers['Accept'] = image ? 'image/webp,image/png,image/jpeg,image/avif' : 'application/json';
    final r = await client.send(req);
    final mime = r.headers['content-type']?.split(';').first.trim().toLowerCase();
    if (r.statusCode != 200 || (r.contentLength ?? 0) > limit ||
        (image ? !const {'image/webp','image/jpeg','image/png','image/avif'}.contains(mime)
               : mime != 'application/json')) {
      throw const FormatException();
    }
    final bytes = <int>[];
    await for (final chunk in r.stream) {
      if (bytes.length + chunk.length > limit) throw const FormatException();
      bytes.addAll(chunk);
    }
    return Uint8List.fromList(bytes);
  }
  try {
    return await read().timeout(const Duration(seconds: 4));
  } finally {
    client.close();
  }
}

Future<Object?> _publicTour169(String lang) async {
  if (!_guideLanguages169.contains(lang)) return null;
  try {
    final url = Uri.https(host, '/wp-json/uma-centro/v1/bienvenida', {'lang': lang});
    return jsonDecode(utf8.decode(await _read169(url, image: false)));
  } catch (_) {
    return null;
  }
}

void _openUpdates169(BuildContext context) {
  final shell = context is StatefulElement && context.state is _ShellState
      ? context.state as _ShellState : context.findAncestorStateOfType<_ShellState>();
  final updater = shell?._updater.currentState;
  if (updater != null && updater.active) {
    unawaited(updater.manual());
  } else {
    openSite(context, '/aplicacion/');
  }
}

Future<void> _openGuide169(BuildContext context, UmaStore s, {bool index = true}) async {
  final path = await Navigator.of(context, rootNavigator: true).push<String>(
    MaterialPageRoute(builder: (_) => WelcomeTour169(store: s, index: index)),
  );
  if (!context.mounted || path == null) return;
  if(path=='news'){openNews171(context);return;}
  if (path == 'updates') {
    _openUpdates169(context);
  } else if (path.isNotEmpty) {
    openSite(context, path);
  }
}

Widget _guideEntry169(BuildContext c, UmaStore s, {VoidCallback? close}) => ListTile(
  leading: const Icon(Icons.menu_book_outlined, color: green),
  title: Text(_copy169(s.lang, 'more')),
  onTap: () {
    close?.call();
    unawaited(_openGuide169(c, s));
  },
);

/// Start from Home without covering Android's permissions, inbound shares,
/// links from notifications, or the approved welcome and commercial panels.
Widget _startGuide169(BuildContext c, UmaStore s) => Center(
  child: OutlinedButton.icon(
    key: const ValueKey('start-guide169'),
    onPressed: () => unawaited(_openGuide169(c, s, index: false)),
    icon: const Icon(Icons.slideshow_outlined),
    label: Text(_copy169(s.lang, 'start')),
  ),
);

class WelcomeTour169 extends StatefulWidget {
  final UmaStore store;
  final bool index;
  final Object? data;
  const WelcomeTour169({super.key, required this.store, this.index = false, this.data});
  @override State<WelcomeTour169> createState() => _WelcomeTourState169();
}

class _WelcomeTourState169 extends State<WelcomeTour169> {
  UmaStore get s => widget.store;
  late final String lang = s.lang;
  String label(String key) => _copy169(lang, key);
  late bool index = widget.index;
  bool browsing = false;
  int position = 0;
  bool loading = false;
  late var guide = welcome169(lang, data: widget.data, allowTesting: canInvite);
  bool get canInvite=>s.ready&&install171.canJoin(s);

  @override void initState() {
    super.initState();
    if (widget.data == null && s.online) {
      loading = true;
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final data = await _publicTour169(lang);
    if (!mounted || !loading) return;
    setState(() {
      guide = welcome169(lang, data: data, allowTesting: canInvite);
      loading = false;
    });
  }

  void showPage(int i, {bool article = false}) => setState(() {
    position = i;
    index = false;
    browsing = article;
    loading = false;
  });

  void showIndex() => setState(() {
    index = true;
    loading = false;
  });

  @override Widget build(BuildContext c) {
    final pages = browsing ? guide.index : guide.tour;
    final showList = index || pages.isEmpty;
    final current = showList ? null : pages[position];
    return Scaffold(
      appBar: AppBar(
        leading: CloseButton(onPressed: () => Navigator.pop(c)),
        title: Text(showList ? label('index') : 'Un Millón de Anuncios',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        actions: [
          if (!showList) IconButton(tooltip: label('index'),
            onPressed: showIndex, icon: const Icon(Icons.format_list_bulleted)),
        ],
      ),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(children: [
          if (loading) const LinearProgressIndicator(),
          if (current != null) LinearProgressIndicator(
            value: (position + 1) / pages.length, minHeight: 5,
            semanticsLabel: current.title,
          ),
          Expanded(child: SingleChildScrollView(
            key: ValueKey(showList ? 'guide-index169' : 'guide169-${current?.id}'),
            padding: const EdgeInsets.all(18),
            child: showList ? _contents(c) : _page(c, current!, pages.length),
          )),
        ]),
      ))),
    );
  }

  Widget _contents(BuildContext c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(label('more'), style: Theme.of(c).textTheme.headlineSmall),
    gap(),
    if (guide.tour.isNotEmpty)
      FilledButton.icon(onPressed: () => showPage(0), icon: const Icon(Icons.slideshow),
        label: Text(label('start'))),
    gap(10),
    ListTile(leading:const Icon(Icons.auto_awesome_outlined),title:Text(releaseLabel171(lang,'discover')),
        onTap:()=>Navigator.pop(c,'news')),
    for (var i = 0; i < guide.index.length; i++)
      ListTile(
        key: ValueKey('article169-${guide.index[i].id}'),
        leading: Icon(guide.index[i].icon, color: Theme.of(c).colorScheme.primary),
        title: Text(guide.index[i].indexTitle(lang)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showPage(i, article: true),
      ),
  ]);

  Widget _page(BuildContext c, WelcomeSlide169 slide, int count) {
    final id = slide.id;
    final theme = Theme.of(c);
    final primary = theme.colorScheme.primary;
    final categories = id == 'market'
        ? s.categories.map((x) => clean(x['label'] ?? x['name'])).where((x) => x.isNotEmpty).toSet().take(28)
        : const <String>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(slide.icon, color: primary), const SizedBox(width: 10),
        Expanded(child: Text(slide.indexTitle(lang), style: theme.textTheme.titleMedium)),
        const SizedBox(width: 8), Text('${position + 1} / $count', textDirection: TextDirection.ltr),
      ]),
      gap(),
      _WelcomeArt169(key: ValueKey(slide.image), slide: slide),
      gap(),
      Semantics(header: true, liveRegion: true, child: Text(slide.title,
        style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
      gap(10),
      Text(slide.description, style: theme.textTheme.bodyLarge?.copyWith(height: 1.45)),
      if (id == 'welcome') ...[
        gap(10), Text(umaTranslate(lang, 'Publica lo que vendes y encuentra lo que buscas'),
          style: theme.textTheme.titleMedium?.copyWith(color: primary)),
      ],
      if (id == 'provinces') ...[
        gap(10), const Text('Bioko Norte · Bioko Sur · Annobón · Litoral · Centro Sur · Kié-Ntem · Wele-Nzas · Djibloho'),
      ],
      if (categories.isNotEmpty) ...[
        gap(10), Text(categories.map((name) => umaTranslate(lang, name)).join(' · ')),
      ],
      gap(),
      if (id == 'testers' && canInvite)
        FilledButton.icon(icon: const Icon(Icons.open_in_new), label: Text(label('join')),
          onPressed: () {if(canInvite){install171.decide('open');unawaited(openLink(c, Uri.parse(joinUrl163)));}})
      else if (slide.path.isNotEmpty)
        OutlinedButton.icon(icon: const Icon(Icons.arrow_forward), label: Text(
          id == 'updates' ? label('accountUpdates') : '${label('open')} · ${_target169(slide.path, lang)}'),
          onPressed: () => Navigator.pop(c, id == 'updates' ? 'updates' : slide.path)),
      gap(),
      Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, runSpacing: 8, children: [
        OutlinedButton(onPressed: position > 0
            ? () => showPage(position - 1, article: browsing) : showIndex,
          child: Text(label(position > 0 ? 'back' : 'index'))),
        FilledButton(onPressed: position + 1 == count
            ? () => Navigator.pop(c)
            : () => showPage(position + 1, article: browsing),
          child: Text(label(position + 1 == count ? 'finish' : 'next'))),
      ]),
      gap(8),
      TextButton(onPressed: () => Navigator.pop(c), child: Text(label('skip'))),
    ]);
  }
}

String _target169(String path, String lang) => umaTranslate(lang, officialPages162[path] ?? const {
  '/': 'Inicio', '/perfil/': 'Mi cuenta', '/categorias/': 'Categorías', '/transporte/': 'Transporte',
  '/publicar/': 'Publicar', '/empleos/': 'Empleos', '/directorios/': 'Directorios',
  '/planes-publicidad/': 'Planes de publicidad', '/planes-publicacion/': 'Planes de publicación',
  '/notificaciones/': 'Notificaciones',
}[path] ?? 'UMA');

class _WelcomeArt169 extends StatefulWidget {
  final WelcomeSlide169 slide;
  const _WelcomeArt169({super.key, required this.slide});
  @override State<_WelcomeArt169> createState()=>_Art177State();
}
class _Art177State extends State<_WelcomeArt169>{
  WelcomeSlide169 get slide=>widget.slide;
  late Future<Uint8List?> bytes=_image();
  @override void didUpdateWidget(covariant _WelcomeArt169 oldWidget){
    super.didUpdateWidget(oldWidget);
    if(slide.image!=oldWidget.slide.image)bytes=_image();
  }
  Future<Uint8List?> _image() async {
    if (!_safeImage169(slide.image)) return null;
    try {
      final data = await _read169(Uri.parse(slide.image), image: true);
      final buffer = await ui.ImmutableBuffer.fromUint8List(data);
      try {
        final desc = await ui.ImageDescriptor.encoded(buffer);
        try {
          if (desc.width * desc.height > 12000000 || desc.width > 8000 || desc.height > 8000) return null;
          return data;
        } finally {
          desc.dispose();
        }
      } finally {
        buffer.dispose();
      }
    } catch (_) {
      return null;
    }
  }

  @override Widget build(BuildContext c) {
    final id = slide.id;
    final asset = _topics169[id]?.$2 ?? '';
    final fallback = Center(child:Icon(slide.icon, color: green, size: 48,semanticLabel:slide.title));
    Widget frame(BuildContext c,Widget child,int? frame,bool immediate)=>immediate||frame!=null?child:fallback;
    final local = id == 'welcome' || asset.isNotEmpty
      ? Image.asset(id == 'welcome' ? 'assets/logo.webp' : 'assets/promo158-$asset.webp',
          fit: BoxFit.contain, frameBuilder:frame, errorBuilder: (_, __, ___) => fallback)
      : fallback;
    return ClipRRect(borderRadius: BorderRadius.circular(18), child: ColoredBox(
      color: id == 'welcome' ? Colors.white : mint,
      child: SizedBox(width:double.infinity,height: asset.isEmpty && slide.image.isEmpty ? 96 : 168,
        child: Padding(padding: const EdgeInsets.all(8),
          child: slide.image.isEmpty ? local : FutureBuilder<Uint8List?>(key:ValueKey(slide.image),future: bytes,
            builder: (_, snap) => snap.data == null ? local :
              Image.memory(snap.data!, fit: BoxFit.contain, frameBuilder:frame, errorBuilder: (_, __, ___) => local))),
      ),
    ));
  }
}
