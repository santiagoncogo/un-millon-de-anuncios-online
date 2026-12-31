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

// Historical Play text is neither evidence of publication nor an invitation.
// The server policy controls InstallOffer171, and only Play Core can offer
// an update to an installed Play build.
class HybridPages extends StatelessWidget {
  final HybridHome home;
  const HybridPages({super.key,required this.home});
  @visibleForTesting
  const HybridPages.preview({super.key,required this.home,required bool inBrowser});
  @override Widget build(BuildContext c) {
    final show=home.notice.isNotEmpty&&_releaseFromNotice(home.notice)==null&&!playBanner165(home.notice);
    if(!show&&home.pages.isEmpty)return const SizedBox.shrink();
    return Padding(padding:const EdgeInsets.only(bottom:12),child:panel(Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(show)Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Icon(Icons.campaign_outlined,color:green),const SizedBox(width:10),
          Expanded(child:Text(home.notice,style:const TextStyle(fontWeight:FontWeight.w600)))
        ]),
        for (final page in home.pages) ListTile(
          key:ValueKey('wordpress-${page.id}'),contentPadding:EdgeInsets.zero,
          title:Text(page.title),trailing:const Icon(Icons.open_in_new,size:19),
          onTap:()async{
            if(RegExp(r'^(?:instalar aplicacion|descargar aplicacion|nuestras aplicaciones|centro de descargas|descargas|ir a la aplicacion|abrir aplicacion)$')
                .hasMatch(fold(page.title))){
              await openLink(c,_publicDownloads171(c));return;
            }
            final uri=Uri.https(host,'/',{'page_id':page.id.toString()});
            if(isAndroid){
              try{if(await launchUrl(uri,mode:LaunchMode.inAppBrowserView))return;}catch(_){}
            }
            if(c.mounted)await openLink(c,uri);
          })
      ])));
  }
}
