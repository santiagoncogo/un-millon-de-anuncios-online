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
  const HybridPages({super.key,required this.home});
  @override Widget build(BuildContext c) {
    if (home.notice.isEmpty && home.pages.isEmpty) return const SizedBox.shrink();
    final release = _releaseFromNotice(home.notice);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (release != null)
        _PlayRelease(key: const ValueKey('play-update-165'), version: release.version, alpha: release.alpha),
      if (release == null || home.pages.isNotEmpty)
        Padding(padding:const EdgeInsets.only(bottom:12),child:panel(Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(release == null && playBanner165(home.notice)) ListTile(
          key:const ValueKey('play-update-165'),contentPadding:EdgeInsets.zero,
          leading:const Icon(Icons.system_update_outlined,color:green),
          title:Text(home.notice,style:const TextStyle(fontWeight:FontWeight.w600)),
          subtitle:const UmaLabel('Abrir Google Play',style:TextStyle(color:green,fontWeight:FontWeight.bold)),
          trailing:const Icon(Icons.open_in_new,size:19,color:green),
          onTap:()=>openLink(c,Uri.parse(installUrl163)),
        ) else if(release == null && home.notice.isNotEmpty) Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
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
