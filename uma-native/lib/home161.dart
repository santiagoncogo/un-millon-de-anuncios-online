part of 'main.dart';

bool playBanner165(String notice){
  final text=notice.toLowerCase();
  return text.contains('google play') && (text.contains('actualiz') ||
    text.contains('nueva versión') || text.contains('ya está en') || text.contains('prueba cerrada'));
}

class HybridPages extends StatelessWidget {
  final HybridHome home;
  const HybridPages({super.key,required this.home});
  @override Widget build(BuildContext c) {
    if (home.notice.isEmpty && home.pages.isEmpty) return const SizedBox.shrink();
    return Padding(padding:const EdgeInsets.only(bottom:12),child:panel(Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(playBanner165(home.notice)) ListTile(
          key:const ValueKey('play-update-165'),contentPadding:EdgeInsets.zero,
          leading:const Icon(Icons.system_update_outlined,color:green),
          title:Text(home.notice,style:const TextStyle(fontWeight:FontWeight.w600)),
          subtitle:const UmaLabel('Abrir Google Play',style:TextStyle(color:green,fontWeight:FontWeight.bold)),
          trailing:const Icon(Icons.open_in_new,size:19,color:green),
          onTap:()=>openLink(c,Uri.parse(installUrl163)),
        ) else if(home.notice.isNotEmpty) Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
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
      ])));
  }
}
