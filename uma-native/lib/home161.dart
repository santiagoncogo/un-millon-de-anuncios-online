part of 'main.dart';

bool playBanner165(String notice){
  final text=notice.toLowerCase();
  return text.contains('google play') && (text.contains('actualiz') ||
    text.contains('nueva versión') || text.contains('ya está en') || text.contains('prueba cerrada'));
}

// Only UMA release notices change the layout. Never take a URL from the notice.
final _releaseTitle = RegExp(
  r'^UMA\s+(\d+(?:\.\d+){1,3})(?:\s*\(\d+\))?\s+(ya está en la prueba cerrada de Google Play|para Android ya está en Google Play)(?:[. ]|$)',
  caseSensitive: false,
);
({String version, bool alpha})? _releaseFromNotice(String notice) {
  final clean = notice.trim().replaceAll(RegExp(r'\s+'), ' ');
  final match = _releaseTitle.firstMatch(clean);
  if (match != null) {
    return (version: match[1]!, alpha: match[2]!.toLowerCase().contains('prueba cerrada'));
  }
  if (clean.startsWith('¿Ya participas en la prueba de UMA? Abre Google Play')) {
    return (version: '', alpha: true);
  }
  return null;
}

// The expanded instructions are optional. Both links always work in one tap.
class _MobilePlay extends StatefulWidget {
  final String version;
  final bool alpha;
  final bool narrow;
  const _MobilePlay({required this.version, required this.alpha, required this.narrow, super.key});
  @override
  State<_MobilePlay> createState() => _MobilePlayState();
}

class _MobilePlayState extends State<_MobilePlay> {
  bool expanded = false;

  Widget action(BuildContext context, bool join) {
    final color = join ? Colors.white : const Color(0xff940b23);
    return FilledButton(
      key: ValueKey(join ? 'play-tester-join' : 'play-store-update'),
      onPressed: () => openLink(context, Uri.parse(join ? joinUrl163 : installUrl163)),
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 44),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        backgroundColor: join ? const Color(0xff006638) : Colors.white,
        foregroundColor: color,
        side: join ? const BorderSide(color: Color(0xbbffffff)) : BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (widget.alpha) ...[
          UmaLabel(join ? '¿Aún no eres tester?' : '¿Ya eres tester?',
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11, height: 1.12),
            textAlign: TextAlign.center),
          const SizedBox(height: 2),
        ],
        if (widget.alpha && widget.narrow && !join)
          const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.shop_rounded, size: 15),
            SizedBox(width: 4),
            Flexible(child: UmaLabel('Actualizar', semanticsLabel: 'Actualizar en Google Play',
              textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, height: 1.12))),
          ])
        else UmaLabel(join ? 'Quiero ser tester' : 'Actualizar en Google Play',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: widget.alpha ? 12.5 : 14, height: 1.12),
          textAlign: TextAlign.center),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.version.isEmpty ? 'Prueba UMA en Google Play' : 'Actualización disponible en Google Play';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        key: const ValueKey('play-mobile-card'),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xffd6142d), Color(0xffa20925)])),
        child: Material(color: Colors.transparent, child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 6, 9, 8),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white, height: 1.1),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(button: true, expanded: expanded, child: InkWell(
                key: const ValueKey('play-instructions'),
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => expanded = !expanded),
                child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 44),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Wrap(spacing: 7, runSpacing: 3,
                          crossAxisAlignment: WrapCrossAlignment.center, children: [
                        Text(widget.version.isEmpty ? 'UMA' : 'UMA ${widget.version}',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: .3)),
                        if (widget.alpha) DecoratedBox(
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
                          child: const Padding(padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            child: UmaLabel('Prueba cerrada', style: TextStyle(
                              color: Color(0xff9f0c24), fontSize: 10.5, fontWeight: FontWeight.w700)))),
                      ])),
                      const SizedBox(width: 4),
                      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 83),
                        child: UmaLabel(expanded ? 'Ver menos' : 'Ver más', textAlign: TextAlign.end,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5))),
                      Icon(expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: Colors.white, size: 18),
                    ]),
                    const SizedBox(height: 3),
                    Semantics(header: true, child: UmaLabel(title,
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: widget.narrow ? 13 : 14.5, height: 1.1))),
                  ])),
              )),
              if (expanded) Padding(
                padding: const EdgeInsets.fromLTRB(0, 5, 0, 6),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (widget.alpha) ...[
                    const UmaLabel('¿Aún no eres tester?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 3),
                    const UmaLabel('Acepta la prueba con la cuenta de Google invitada. Después, instala UMA en Google Play.',
                      style: TextStyle(fontSize: 13, height: 1.35)),
                    const SizedBox(height: 8),
                    const UmaLabel('¿Ya eres tester?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 3),
                  ],
                  UmaLabel(widget.alpha ? 'Usa la misma cuenta y pulsa «Actualizar» si aparece. No desinstales UMA.'
                    : 'Abre Google Play y pulsa «Actualizar» si aparece. No desinstales UMA.',
                    style: const TextStyle(fontSize: 13, height: 1.35)),
                ])),
              const SizedBox(height: 4),
              if (!widget.alpha) action(context, false)
              else IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(flex: widget.narrow ? 50 : 45, child: action(context, true)),
                const SizedBox(width: 7),
                Expanded(flex: widget.narrow ? 50 : 55, child: action(context, false)),
              ])),
            ]),
          ),
        )),
      ),
    );
  }
}

class _PlayRelease extends StatelessWidget {
  const _PlayRelease({required this.version, required this.alpha, super.key});
  final String version;
  final bool alpha;

  Widget _headline(bool wide) {
    return Row(children: [
      ExcludeSemantics(child: Container(
        width: wide ? 60 : 48, height: wide ? 60 : 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle, color: const Color(0x23ffffff),
          border: Border.all(color: const Color(0x55ffffff))),
        child: Icon(Icons.system_update_rounded, size: wide ? 36 : 29, color: Colors.white),
      )),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 5, children: [
          Text(version.isEmpty ? 'UMA' : 'UMA $version',
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: .45)),
          if (alpha) DecoratedBox(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
            child: const Padding(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: UmaLabel('Prueba cerrada',
                style: TextStyle(color: Color(0xffa00d27), fontSize: 12, fontWeight: FontWeight.w800)))),
        ]),
        const SizedBox(height: 7),
        Semantics(header: true, child: UmaLabel(version.isEmpty
            ? 'Prueba UMA en Google Play'
            : 'Actualización disponible en Google Play',
          style: TextStyle(fontSize: wide ? 24 : 21, fontWeight: FontWeight.w800, height: 1.13))),
      ])),
    ]);
  }

  Widget _action(BuildContext context, {required bool join, required bool horizontal}) {
    final foreground = join ? Colors.white : const Color(0xff9f0c24);
    return Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UmaLabel(join ? '¿Aún no eres tester?' : alpha ? '¿Ya eres tester?' : 'Actualiza UMA',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        UmaLabel(join ? 'Acepta la prueba con la cuenta de Google invitada. Después, instala UMA en Google Play.'
          : alpha ? 'Usa la misma cuenta y pulsa «Actualizar» si aparece. No desinstales UMA.'
          : 'Abre Google Play y pulsa «Actualizar» si aparece. No desinstales UMA.',
          style: const TextStyle(fontSize: 14, height: 1.34)),
        if (horizontal) const Spacer(),
        const SizedBox(height: 12),
        FilledButton(
          key: ValueKey(join ? 'play-tester-join' : 'play-store-update'),
          style: FilledButton.styleFrom(
            backgroundColor: join ? const Color(0xff006638) : Colors.white,
            foregroundColor: foreground, minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            side: join ? const BorderSide(color: Color(0xbaffffff)) : BorderSide.none,
            padding: const EdgeInsets.all(12)),
          onPressed: () => openLink(context, Uri.parse(join ? joinUrl163 : installUrl163)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(join ? Icons.person_add_alt_1_rounded : Icons.shop_rounded, size: 20, color: foreground),
            const SizedBox(width: 8),
            Flexible(child: UmaLabel(join ? 'Quiero ser tester' : 'Actualizar en Google Play',
              textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
          ]),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final width = constraints.maxWidth / MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    if (constraints.maxWidth < 640) {
      return _MobilePlay(key: ValueKey((version, alpha)), version: version, alpha: alpha, narrow: constraints.maxWidth < 352);
    }
    final wide = width >= (alpha ? 980 : 680);
    final horizontal = alpha && width >= 640;
    const separator = Divider(height: 30, thickness: 1, color: Color(0x52ffffff));
    final actions = horizontal
      ? IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: _action(context, join: true, horizontal: true)),
          const VerticalDivider(width: 38, thickness: 1, color: Color(0x52ffffff)),
          Expanded(child: _action(context, join: false, horizontal: true)),
        ]))
      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (alpha) ...[_action(context, join: true, horizontal: false), separator],
          _action(context, join: false, horizontal: false),
        ]);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.all(wide ? 24 : 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xffdf142e), Color(0xffb00925), Color(0xff940b23)]),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white, height: 1.2),
        child: wide ? Row(children: [
          Expanded(flex: alpha ? 9 : 10, child: _headline(true)),
          const SizedBox(width: 28),
          Expanded(flex: alpha ? 17 : 10, child: actions),
        ]) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _headline(false), separator, actions,
        ]),
      ),
    );
  });
}

class HybridPages extends StatelessWidget {
  final HybridHome home;
  final bool? _inBrowser;
  const HybridPages({super.key,required this.home}) : _inBrowser = null;
  @visibleForTesting
  const HybridPages.preview({super.key,required this.home, required bool inBrowser}) : _inBrowser = inBrowser;
  @override Widget build(BuildContext c) {
    // Also hide stale Play promotions from local cache when launched as an app.
    final release = _releaseFromNotice(home.notice);
    final hidePlay = !(_inBrowser ?? umaDirectBrowser()) && (release != null || playBanner165(home.notice));
    if ((home.notice.isEmpty || hidePlay) && home.pages.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!hidePlay && release != null)
        _PlayRelease(key: const ValueKey('play-update-165'), version: release.version, alpha: release.alpha),
      if (release == null || home.pages.isNotEmpty)
        Padding(padding:const EdgeInsets.only(bottom:12),child:panel(Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(!hidePlay && release == null && playBanner165(home.notice)) ListTile(
          key:const ValueKey('play-update-165'),contentPadding:EdgeInsets.zero,
          leading:const Icon(Icons.system_update_outlined,color:green),
          title:Text(home.notice,style:const TextStyle(fontWeight:FontWeight.w600)),
          subtitle:const UmaLabel('Abrir Google Play',style:TextStyle(color:green,fontWeight:FontWeight.bold)),
          trailing:const Icon(Icons.open_in_new,size:19,color:green),
          onTap:()=>openLink(c,Uri.parse(installUrl163)),
        ) else if(!hidePlay && release == null && home.notice.isNotEmpty) Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Icon(Icons.campaign_outlined,color:green),const SizedBox(width:10),
          Expanded(child:Text(home.notice,style:const TextStyle(fontWeight:FontWeight.w600)))
        ]),
        for (final page in home.pages) ListTile(
          key:ValueKey('wordpress-${page.id}'),contentPadding:EdgeInsets.zero,
          title:Text(page.title),trailing:const Icon(Icons.open_in_new,size:19),
          onTap:()async{
            final uri=Uri.https(host,'/',{'page_id':page.id.toString()});
            if(isAndroid){
              try{if(await launchUrl(uri,mode:LaunchMode.inAppBrowserView))return;}catch(_){}
            }
            if(c.mounted)await openLink(c,uri);
          })
      ]))),
    ]);
  }
}
