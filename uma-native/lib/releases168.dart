part of 'main.dart';

// Keep these values synchronized with pubspec.yaml. Verified before building.
const umaClientBuild = 169;
const umaClientVersion = '2.0.26';
const _umaRepo = 'https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download';
const _umaManual = '/wp-json/uma-centro/v1/descargas';
class UmaRelease {
  final String platform, version, sha256, notes, url, date, signer;
  final int code, size;
  const UmaRelease(this.platform,this.version,this.code,this.sha256,this.size,this.notes,this.url,this.date,this.signer);

  static List<UmaRelease> parse(dynamic raw) {
    const bad = FormatException('Catálogo incompatible');
    if (raw is! Map || raw.length!=2 || raw['schema'] is! int || raw['schema'] != 1 || raw['releases'] is! List || (raw['releases'] as List).length>2) throw bad;
    final found = <String>{};
    final result = <UmaRelease>[];
    final hex = RegExp(r'^[a-f0-9]{64}$');
    final semver = RegExp(r'^(?:0|[1-9][0-9]{0,5})(?:[.](?:0|[1-9][0-9]{0,5})){2}$');
    for(final f in raw['releases'] as List) {
      if(f is! Map || f.length!=10) throw bad;
      final p=f['platform'],v=f['version'],c=f['code'],d=f['date'],n=f['notes'];
      final size=f['size'],sha=f['sha256'],signer=f['signer'];
      if(p is! String || !const {'windows','android'}.contains(p) || !found.add(p) ||
         v is! String || !semver.hasMatch(v) || f['status']!='published' ||
         c is! int || c<1 || c>2147483647 || size is! int || size<1 || size>536870912 ||
         sha is! String || !hex.hasMatch(sha) || signer is! String || !hex.hasMatch(signer) ||
         n is! String || n.trim().isEmpty || n.trim()!=n || n.runes.length>400 || RegExp(r'[<>\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]').hasMatch(n) ||
         d is! String || !RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(d) ||
         DateTime.tryParse(d)?.toIso8601String().split('T').first!=d) { throw bad; }
      final suffix=p=='android'?'Android.apk':'Setup-x64.exe';
      final url='$_umaRepo/v$v/UMA-$v-$suffix';
      if(f['url']!=url) throw bad;
      result.add(UmaRelease(p,v,c,sha,size,n,url,d,signer));
    }
    return result;
  }

  bool get newer=>_isNewer169(version,code);
  bool samePackage(UmaRelease? other)=>other!=null&&other.platform==platform&&
    other.url==url&&other.code==code&&other.sha256==sha256&&other.size==size&&
    other.date==date&&other.version==version&&other.notes==notes&&other.signer==signer;
}

bool _isNewer169(String version,int code){
  if(code<=umaClientBuild)return false;
  final remote=version.split('.').map(int.parse).toList();
  final local=umaClientVersion.split('.').map(int.parse).toList();
  for(int i=0;i<3;i++){
    if(remote[i]!=local[i])return remote[i]>local[i];
  }
  return false;
}

// Version of Flutter actually hosted by the WordPress child theme.
// An app installer in the catalog is never evidence of a newer website.
class UmaWebRelease169 {
  final String version;
  final int code;
  const UmaWebRelease169._(this.version,this.code);
  bool get newer=>_isNewer169(version,code);
  static UmaWebRelease169 parse(dynamic json){
    const bad=FormatException('Versión web desconocida');
    if(json is! Map||json['package_name']!='uma_native'||json['app_name']!='uma_native')throw bad;
    final v=json['version'],raw=json['build_number'];
    if(v is! String||!RegExp(r'^(?:0|[1-9][0-9]{0,5})(?:[.](?:0|[1-9][0-9]{0,5})){2}$').hasMatch(v)||
        raw is! String||!RegExp(r'^[1-9][0-9]{0,9}$').hasMatch(raw)||int.parse(raw)>2147483647){
      throw bad;
    }
    return UmaWebRelease169._(v,int.parse(raw));
  }
}

// Requests go to UMA only. No account identifier, bearer or external URL is accepted here.
Future<dynamic> _versionJson169({required bool web}) async {
  final client=umaHttp.Client();
  try {
    final uri=web?Uri.https(host,'/wp-content/themes/uma-flutter-2027-theme/app/version.json',
        {'v':DateTime.now().millisecondsSinceEpoch.toString()}):Uri.https(host,_umaManual);
    final req=umaHttp.Request('GET',uri)
      ..followRedirects=false
      ..headers['Accept']='application/json';
    final rsp=await client.send(req).timeout(const Duration(seconds:9));
    if(rsp.statusCode!=200 || (rsp.contentLength??0)>16384) throw const FormatException();
    final bytes=<int>[];
    await for(final chunk in rsp.stream.timeout(const Duration(seconds:6))){
      if(bytes.length+chunk.length>16384)throw const FormatException();
      bytes.addAll(chunk);
    }
    return jsonDecode(utf8.decode(bytes));
  } finally {client.close();}
}

// The compact strip also serves as a permanent entry point while on Home.
class UmaUpdateBar169 extends StatelessWidget {
  final String label;
  final String action;
  final bool busy,available;
  final VoidCallback open;
  const UmaUpdateBar169({super.key,required this.label,required this.action,
    required this.busy,required this.available,required this.open});
  @override Widget build(BuildContext context){
    final ink=available?Colors.white:navy;
    return Material(color:available?green:mint,child:InkWell(
      key:const ValueKey('uma-version-details'),onTap:busy?null:open,
      child:Column(mainAxisSize:MainAxisSize.min,children:[
        Padding(padding:const EdgeInsets.symmetric(horizontal:12),
          child:ConstrainedBox(constraints:const BoxConstraints(minHeight:44),child:Row(children:[
            Icon(available?Icons.system_update_alt:Icons.info_outline,size:19,color:ink),
            const SizedBox(width:8),
            Expanded(child:Text(label,maxLines:2,overflow:TextOverflow.ellipsis,
              style:TextStyle(fontWeight:FontWeight.w600,fontSize:13,color:ink))),
            const SizedBox(width:8),
            Flexible(fit:FlexFit.loose,child:Text(action,maxLines:2,overflow:TextOverflow.ellipsis,
              style:TextStyle(fontWeight:FontWeight.w700,fontSize:13,color:ink))),
            Icon(Icons.chevron_right,color:ink,size:18),
          ]))),
        if(busy)const LinearProgressIndicator(minHeight:3),
      ])));
  }
}

class _UmaUpdates extends StatefulWidget {
  final UmaStore store;
  final bool home;
  const _UmaUpdates(this.store,{super.key,required this.home});
  @override State<_UmaUpdates> createState()=>_UmaUpdatesState();
}

class _UmaUpdatesState extends State<_UmaUpdates> with WidgetsBindingObserver {
  Timer? timer;
  bool pending=false,visible=true,disposed=false,presenting=false;
  DateTime? checked;
  UmaRelease? item;
  UmaWebRelease169? webVersion;
  String? lastPrompt;
  DateTime? promptAfter;
  bool get alreadyPrompted=>offer==lastPrompt&&promptAfter!=null&&DateTime.now().isBefore(promptAfter!);
  void _rememberPrompt(){
    lastPrompt=offer;
    promptAfter=DateTime.now().add(const Duration(days:1));
  }
  String status='Comprobar versiones';
  bool failed=false;
  String? get platform=>switch(defaultTargetPlatform){
    TargetPlatform.android=>'android',TargetPlatform.windows=>'windows',_=>null};
  String get channel=>kIsWeb?'web':isWindows?'windows':'android';
  String get alertKey=>'uma.$channel.updates';
  String? get offer{
    if(kIsWeb&&webVersion?.newer==true)return webVersion!.version;
    if(isWindows&&item?.newer==true)return item!.version;
    return null;
  }
  String get deferKey=>'uma.$channel.defer.${kIsWeb?webVersion?.code:item?.code}';
  bool get announce=>offer!=null&&widget.store.ready&&
    widget.store.prefs.getBool(alertKey)!=false&&
    (widget.store.prefs.getInt(deferKey)??0)<=DateTime.now().millisecondsSinceEpoch;
  bool get active=>mounted&&!disposed&&visible&&!widget.store.background;

  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(_observe);
    _observe();
  }
  @override void didUpdateWidget(_UmaUpdates oldWidget){
    super.didUpdateWidget(oldWidget);
    if(!oldWidget.home&&widget.home)_schedulePrompt();
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    visible=state==AppLifecycleState.resumed;
    if(!visible){timer?.cancel();timer=null;}else{_observe();_schedulePrompt();}
  }
  void _observe(){
    if(!active||!widget.store.ready||!widget.store.online||(!kIsWeb&&!isWindows))return;
    timer??=Timer.periodic(const Duration(minutes:15),(_)=>_auto());
    if(checked==null||DateTime.now().difference(checked!)>=const Duration(minutes:15)){
      WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)_auto();});
    }
  }
  void _auto(){
    if(!active||!widget.store.online||pending||presenting)return;
    if(checked!=null&&DateTime.now().difference(checked!)<const Duration(minutes:14))return;
    unawaited(refresh());
  }
  void _schedulePrompt(){
    if(!active||!widget.home||pending||presenting||!announce||alreadyPrompted)return;
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!active||!widget.home||!widget.store.online||pending||presenting||
          !announce||alreadyPrompted||_openEditors157.isNotEmpty)return;
      final shell=Scaffold.maybeOf(context);
      if(ModalRoute.of(context)?.isCurrent!=true||shell?.isDrawerOpen==true||
         shell?.isEndDrawerOpen==true||MediaQuery.viewInsetsOf(context).bottom>0)return;
      _rememberPrompt();
      unawaited(show(automatic:true));
    });
  }
  @override void dispose(){
    disposed=true;widget.store.removeListener(_observe);
    WidgetsBinding.instance.removeObserver(this);timer?.cancel();super.dispose();
  }
  Future<void> refresh({bool manual=false})async{
    if(pending||!active)return;
    checked=DateTime.now();
    setState((){pending=true;item=null;webVersion=null;failed=false;status='Comprobando versiones…';});
    try{
      if(!widget.store.online)throw const FormatException();
      // Eligibility on Android comes exclusively from the existing native Play Core prompt.
      if(isAndroid){
        status='Google Play comprueba si tu cuenta tiene una actualización disponible.';
        return;
      }
      final data=await Future.wait<dynamic>([
        if(kIsWeb)_versionJson169(web:true).catchError((Object _)=>null),
        if(platform!=null)_versionJson169(web:false).catchError((Object _)=>null),
      ]);
      if(!mounted)return;
      if(platform!=null){
        try{
          final list=UmaRelease.parse(data.last);
          item=maybeFirst(list.where((x)=>x.platform==platform));
        }catch(_){if(!kIsWeb)rethrow;}
      }
      if(kIsWeb){
        webVersion=UmaWebRelease169.parse(data.first);
        status=webVersion!.newer?'Versión web disponible · ${webVersion!.version}':
          webVersion!.code==umaClientBuild&&webVersion!.version==umaClientVersion?
             'La web está actualizada.':'No hay una versión web posterior confirmada.';
      }else{
        status=item==null?'Sin instalador directo disponible.':
          item!.newer?'Nueva versión para Windows · ${item!.version}':
          'No hay una versión posterior en el catálogo.';
      }
    }catch(_){
      if(mounted){failed=true;status=widget.store.online?'No se pudo comprobar la versión.':'Sin conexión. Vuelve a comprobar cuando tengas Internet.';}
    }finally{
      if(mounted){
        setState(()=>pending=false);
        if(!manual)_schedulePrompt();
      }
    }
  }
  Future<void> _later()async{
    final s=widget.store;
    if(offer==null||!s.ready)return;
    _rememberPrompt();
    try{
      await s.prefs.setInt(deferKey,DateTime.now().add(const Duration(days:1)).millisecondsSinceEpoch);
    }catch(_){/* The in-memory prompt is still suppressed for this session. */}
    if(mounted)setState((){});
  }
  Future<void> show({bool automatic=false})async{
    if(!active||presenting||pending)return;
    presenting=true;
    final s=widget.store;
    final r=item;
    final web=webVersion;
    final canDownload=r!=null&&(kIsWeb||isWindows&&r.newer);
    bool alerts=s.ready&&s.prefs.getBool(alertKey)!=false;
    final stamp=checked==null?'':TimeOfDay.fromDateTime(checked!).format(context);
    String? choice;
    try{
      choice=await showDialog<String>(context:context,builder:(dialog)=>StatefulBuilder(builder:(c,set)=>AlertDialog(
        title:Text(automatic?'Nueva versión de UMA':'Aplicaciones y actualizaciones'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('${kIsWeb?"Web":"Aplicación"} · $umaClientVersion · $umaClientBuild'),
          gap(8),Text(status,style:const TextStyle(fontWeight:FontWeight.bold)),
          if(kIsWeb&&web?.newer==true)...[gap(6),const Text('Guarda los cambios antes de recargar esta página.')],
          if(r!=null)...[gap(12),Text('${r.platform=="windows"?"Windows":"Android"} · ${r.version}',style:const TextStyle(fontWeight:FontWeight.w600)),
            Text(r.notes),gap(6),Text('${r.date} · ${(r.size/1048576).toStringAsFixed(1)} MB'),
            if(canDownload)ExpansionTile(title:const Text('SHA-256 del archivo'),children:[SelectableText(r.sha256)]),
            if(canDownload)const Text('El navegador mostrará el progreso de descarga. Abre el archivo y confirma la instalación en el dispositivo.')],
          if(platform=='android')const Text('Si usas Google Play, actualiza allí sin desinstalar. La tienda te mostrará el progreso.'),
          if((isWindows||kIsWeb)&&s.ready)SwitchListTile(contentPadding:EdgeInsets.zero,title:const UmaLabel('Avisos de nuevas versiones'),value:alerts,
            onChanged:(b){set(()=>alerts=b);unawaited(s.prefs.setBool(alertKey,b));}),
          if(!isAndroid&&stamp.isNotEmpty)Text('Última consulta · $stamp'),
        ])),actions:[
          if(!automatic&&!isAndroid)TextButton(onPressed:()=>Navigator.pop(dialog,'retry'),child:const Text('Comprobar de nuevo')),
          TextButton(onPressed:()=>Navigator.pop(dialog,'later'),child:Text(offer!=null?'Más tarde · 24 h':'Cerrar')),
          if(platform=='android')FilledButton(onPressed:()=>Navigator.pop(dialog,'play'),child:const Text('Abrir Google Play')),
          if(canDownload)OutlinedButton(onPressed:()=>Navigator.pop(dialog,'direct'),child:Text(isWindows?'Descargar e instalar':r.platform=='windows'?'Descargar para Windows':'Descargar APK')),
          if(kIsWeb&&web?.newer==true)FilledButton(onPressed:()=>Navigator.pop(dialog,'reload'),child:const Text('Actualizar la web')),
        ])));
    }finally{presenting=false;}
    if(!mounted)return;
    setState((){});
    if(choice=='later'||choice==null){await _later();return;}
    if(!active)return;
    if(choice=='retry'){await manual();return;}
    if(choice=='play'&&platform=='android'){await openLink(context,Uri.parse(installUrl163));return;}
    if(choice=='direct'&&canDownload){
      await refresh(manual:true);
      if(!active)return;
      if(!r.samePackage(item)){_changed();return;}
      await openLink(context,Uri.parse(r.url));
    }
    if(choice=='reload'&&kIsWeb&&web!=null&&web.newer){
      if(!await umaLeaveForm157()||!active)return;
      await refresh(manual:true);
      if(!active)return;
      if(webVersion?.version!=web.version||webVersion?.code!=web.code){_changed();return;}
      reloadUmaWeb169();
    }
  }
  void _changed(){
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:
      Text('La versión cambió o dejó de estar disponible. Vuelve a comprobarla.')));
  }
  Future<void> manual()async{
    if(!active||pending||presenting)return;
    await refresh(manual:true);
    if(active)await show();
  }
  @override Widget build(BuildContext context){
    final media=MediaQuery.of(context);
    if(!widget.store.ready||!widget.home||media.size.height<560||media.viewInsets.bottom>0||
       (!kIsWeb&&!isWindows&&!isAndroid))return const SizedBox.shrink();
    final security=!kIsWeb&&widget.store.home.securityBuild>umaClientBuild;
    final available=announce&&widget.store.online;
    final label=pending?'Comprobando versiones…':available?'UMA $offer disponible':
      security?'Revisar actualización de seguridad':'UMA $umaClientVersion · $umaClientBuild';
    return UmaUpdateBar169(label:label,action:pending?'Espera…':available?'Ver novedades':
        isAndroid?'Google Play':failed?'Reintentar':'Actualizaciones',
      busy:pending,available:available||security,open:()=>unawaited(manual()));
  }
}
