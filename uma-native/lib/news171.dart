part of 'main.dart';

Uri downloadCentre171({String? lang, TargetPlatform? platform}) =>
    _centreUri171('uma', lang, platform);

// Only the two fixed destinations use this builder. Browser/PWA downloads
// rely on the centre's own detection, even when Flutter reports Android.
Uri _centreUri171(String app, String? lang, TargetPlatform? platform) =>
    Uri.https(host, '/descargas/', {
      'app': app,
      if (lang != null && const {'es','fr','en','pt','zh','ar'}.contains(lang))
        'mv_lang': lang,
      if (umaWindowsDesktop172)
        'platform': 'windows'
      else if (!kIsWeb && platform != null &&
          (platform == TargetPlatform.android || platform == TargetPlatform.windows))
        'platform': platform.name,
    });

Uri _publicDownloads171(BuildContext context) => downloadCentre171(
  lang: context.getInheritedWidgetOfExactType<UmaLocaleScope>()?.lang ??
      Localizations.maybeLocaleOf(context)?.languageCode,
  platform: defaultTargetPlatform,
);

class UmaNews171 {
  final String id, title, body, route, image, type, button;
  final int revision, order;
  const UmaNews171(this.id,this.title,this.body,this.route,
      {this.image='',this.type='app',this.button='',this.revision=1,this.order=0});
  String get identity => '$type.$id.$revision';
}

List<UmaNews171> installedNews171(String lang) => [
  UmaNews171('updates', _copy169(lang,'accountUpdates'), releaseLabel171(lang,'how'), 'updates'),
  UmaNews171('network', releaseLabel171(lang,'net'), releaseLabel171(lang,'netHow'), '/'),
];

List<UmaNews171> parseNews171(Object? data,{required String lang,required String platform,required String channel}) {
  if(data is! Map || data['schema']!=1 || data['slides'] is! List || (data['slides'] as List).length>24)return [];
  const routes={'','/','/categorias/','/buscar/','/publicar/','/mi-cuenta/','/transporte/','/empleos/','/directorios/','/notificaciones/','/descargas/'};
  String plain(Object? text,int max) => text is String && text.runes.length<=max &&
      !RegExp(r'[<>\x00-\x08\x0b\x0c\x0e-\x1f\x7f\u202a-\u202e\u2066-\u2069]').hasMatch(text)?text.trim():'';
  final seen=<String>{}, result=<UmaNews171>[];
  for(final row in data['slides'] as List){
    if(row is! Map || !{lang,'es'}.contains(row['lang']) ||
        row['platform']!=platform || !{channel,'all'}.contains(row['channel']) ||
        !const {'app','content'}.contains(row['type']) || !routes.contains(row['route']))continue;
    final id=row['id'],rev=row['revision'],order=row['order'],min=row['minCode'],max=row['maxCode'];
    if(id is! String || !RegExp(r'^[a-z0-9_-]{1,64}$').hasMatch(id) ||
        rev is! int || rev<1 || order is! int || min is! int || max is! int ||
        min<0 || min>umaClientBuild || (max!=0&&max<umaClientBuild) ||
        row['type']=='app' && row['code']!=umaClientBuild)continue;
    final title=plain(row['title'],160), body=plain(row['description'],1000);
    if(title.isEmpty || body.isEmpty || !seen.add(id))continue;
    result.add(UmaNews171(id,title,body,row['route'] as String,
      image:_safeImage169(row['image'])?row['image'] as String:'',
      revision:rev,order:order,type:row['type'] as String,button:plain(row['button'],70)));
  }
  return result..sort((a,b)=>a.order.compareTo(b.order));
}

class NewsTour171 extends StatefulWidget {
  final String lang;
  final List<UmaNews171> pages;
  NewsTour171({super.key,required this.lang,required this.pages}):assert(pages.length>0);
  @override State<NewsTour171> createState()=>_NewsTourState171();
}
class _NewsTourState171 extends State<NewsTour171> {
  int index=0;
  @override Widget build(BuildContext c){
    final p=widget.pages[index], n=widget.pages.length;
    String l(String key)=>releaseLabel171(widget.lang,key);
    void go(String route)=>Navigator.pop(c,route);
    return Scaffold(
      appBar:AppBar(leading:const CloseButton(),title:Text(l('discover'),style:const TextStyle(fontSize:17))),
      body:SafeArea(child:Align(alignment:Alignment.topCenter,child:ConstrainedBox(
        constraints:const BoxConstraints(maxWidth:680),
        child:SingleChildScrollView(key:ValueKey(p.identity),padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          LinearProgressIndicator(value:(index+1)/n),
          gap(12),Text('${l(p.type)} · ${index+1} / $n'),
          gap(),_WelcomeArt169(key:ValueKey(p.image),slide:WelcomeSlide169(
            p.image.isEmpty?'welcome':'feature',p.title,p.body,p.image,index)),
          gap(),Semantics(header:true,liveRegion:true,child:Text(p.title,style:Theme.of(c).textTheme.headlineSmall)),
          gap(10),Text(p.body,style:Theme.of(c).textTheme.bodyLarge),
          if(p.route.isNotEmpty)...[gap(),OutlinedButton(onPressed:()=>go(p.route),child:Text(p.button.isEmpty?l('try'):p.button))],
          gap(),Wrap(spacing:12,runSpacing:8,children:[
            if(index>0)TextButton(onPressed:()=>setState(()=>index--),child:Text(_copy169(widget.lang,'back'))),
            FilledButton(onPressed:index+1<n?()=>setState(()=>index++):()=>go(''),
              child:Text(index+1<n?_copy169(widget.lang,'next'):l('finish'))),
            TextButton(onPressed:()=>go('guide'),child:Text(l('more'))),
            TextButton(onPressed:()=>go(''),child:Text(_copy169(widget.lang,'skip'))),
          ])
        ])),
      ))),
    );
  }
}

void openNews171(BuildContext c){
  final shell=c is StatefulElement&&c.state is _ShellState?c.state as _ShellState:c.findAncestorStateOfType<_ShellState>();
  final state=shell?._updater.currentState;
  if(state!=null)unawaited(state.tour());
}

class UmaUpdateTitle171 extends StatelessWidget {
  final String lang;
  final bool automatic;
  const UmaUpdateTitle171({super.key,required this.lang,required this.automatic});
  @override Widget build(BuildContext c)=>Column(mainAxisSize:MainAxisSize.min,children:[
    SizedBox(height:46,child:Image.asset('assets/logo.webp',fit:BoxFit.contain,
        errorBuilder:(_,__,___)=>const Icon(Icons.system_update_alt))),
    gap(8),Text(automatic?releaseLabel171(lang,'title'):_copy169(lang,'accountUpdates'),
        style:Theme.of(c).textTheme.titleLarge,textAlign:TextAlign.center),
  ]);
}
