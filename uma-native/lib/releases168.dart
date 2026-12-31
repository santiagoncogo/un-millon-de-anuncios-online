part of 'main.dart';

// Keep these values synchronized with pubspec.yaml. Verified before building.
const umaClientBuild = 168;
const umaClientVersion = '2.0.25';
const _umaRepo = 'https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download';
const _umaManual = '/wp-json/uma-centro/v1/descargas';
class UmaRelease {
  final String platform, version, sha256, notes, url, date;
  final int code, size;
  const UmaRelease(this.platform,this.version,this.code,this.sha256,this.size,this.notes,this.url,this.date);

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
      result.add(UmaRelease(p,v,c,sha,size,n,url,d));
    }
    return result;
  }

  bool get newer {
    if (code<=umaClientBuild) return false;
    final a=version.split('.').map(int.parse).toList();
    final b=umaClientVersion.split('.').map(int.parse).toList();
    for(int i=0;i<3;i++){if(a[i]!=b[i])return a[i]>b[i];}
    return false;
  }
}

// Requests go to UMA only. No account identifier, bearer or external URL is accepted here.
Future<List<UmaRelease>> _fetchReleases() async {
  final client=umaHttp.Client();
  try {
    final req=umaHttp.Request('GET',Uri.https(host,_umaManual))
      ..followRedirects=false
      ..headers['Accept']='application/json';
    final rsp=await client.send(req).timeout(const Duration(seconds:9));
    if(rsp.statusCode!=200 || (rsp.contentLength??0)>16384) throw const FormatException();
    final bytes=<int>[];
    await for(final chunk in rsp.stream.timeout(const Duration(seconds:6))){
      if(bytes.length+chunk.length>16384)throw const FormatException();
      bytes.addAll(chunk);
    }
    return UmaRelease.parse(jsonDecode(utf8.decode(bytes)));
  } finally {client.close();}
}

class _UmaUpdates extends StatefulWidget {
  final UmaStore store;
  const _UmaUpdates(this.store,{super.key});
  @override State<_UmaUpdates> createState()=>_UmaUpdatesState();
}

class _UmaUpdatesState extends State<_UmaUpdates> with WidgetsBindingObserver {
  Timer? timer;
  bool pending=false;
  bool visible=true;
  bool disposed=false;
  DateTime? checked;
  UmaRelease? item;
  String status='Consultar versiones';
  String? get platform=>switch(defaultTargetPlatform){
    TargetPlatform.android=>'android',TargetPlatform.windows=>'windows',_=>null};
  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(_observe);
    _observe();
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    visible=state==AppLifecycleState.resumed;
    if(!visible){timer?.cancel();timer=null;}else{_observe();}
  }
  void _observe(){
    if(!visible||disposed||!widget.store.ready||widget.store.background||!widget.store.online||platform==null)return;
    timer??=Timer.periodic(const Duration(minutes:15),(_)=>_auto());
    if(checked==null||DateTime.now().difference(checked!)>=const Duration(minutes:15)){
      WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)_auto();});
    }
  }
  void _auto(){
    if(!visible||disposed||!widget.store.online||widget.store.background||pending)return;
    if(checked!=null&&DateTime.now().difference(checked!)<const Duration(minutes:14))return;
    unawaited(refresh());
  }
  @override void dispose(){
    disposed=true;widget.store.removeListener(_observe);WidgetsBinding.instance.removeObserver(this);timer?.cancel();super.dispose();
  }
  Future<void> refresh({bool manual=false})async {
    if(pending)return;
    checked=DateTime.now();
    setState((){pending=true;item=null;status='Comprobando versiones…';});
    try {
      if(!widget.store.online)throw const FormatException();
      final releases=await _fetchReleases();
      if(!mounted)return;
      final r=maybeFirst(releases.where((x)=>x.platform==platform));
      item=r;
      status=r==null?'Sin instalador directo verificado':kIsWeb?'Disponible en GitHub · ${r.version}':
        r.newer?'Nueva versión · ${r.version}':'Sin versión posterior en el catálogo';
      // Android already uses Play Core. A download on GitHub is not proof of eligibility in Play.
      if(!manual && isWindows && r!=null && r.newer && visible && !widget.store.background){
        final key='uma.windows.defer.${r.code}';
        final prefs=widget.store.prefs;
        if(prefs.getBool('uma.windows.updates')!=false && (prefs.getInt(key)??0)<DateTime.now().millisecondsSinceEpoch){
          await prefs.setInt(key,DateTime.now().add(const Duration(days:1)).millisecondsSinceEpoch);
          if(!mounted||!visible||widget.store.background)return;
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:Text('UMA ${r.version} · ${r.notes}',maxLines:3,overflow:TextOverflow.ellipsis),
            action:SnackBarAction(label:'Ver novedades',onPressed:(){if(mounted)show();})));
        }
      }
    }catch(_){if(mounted){item=null;status='No se pudo comprobar la versión.';}}
    finally{if(mounted)setState(()=>pending=false);}
  }
  Future<void> show()async {
    final s=widget.store;
    final r=item;
    final ctx=context;
    final canDownload=r!=null && (kIsWeb||isWindows&&r.newer);
    bool alerts=isWindows&&s.ready&&s.prefs.getBool('uma.windows.updates')!=false;
    final choice=await showDialog<String>(context:ctx,builder:(dialog)=>StatefulBuilder(builder:(context,set)=>AlertDialog(
      title:const UmaLabel('Aplicaciones y actualizaciones'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('UMA $umaClientVersion · $umaClientBuild'),
        gap(8),Text(status),
        if(r!=null)...[gap(12),Text(r.notes),gap(6),Text('${r.date} · ${(r.size/1048576).toStringAsFixed(1)} MB'),
          if(canDownload)ExpansionTile(title:const Text('SHA-256 del archivo'),children:[SelectableText(r.sha256)])],
        if(platform=='android')const Text('Si usas Google Play, actualiza allí sin desinstalar. La tienda comprueba tu acceso.'),
        if(isWindows&&s.ready)SwitchListTile(contentPadding:EdgeInsets.zero,title:const UmaLabel('Avisos de nuevas versiones'),value:alerts,
          onChanged:(b){set(()=>alerts=b);unawaited(s.prefs.setBool('uma.windows.updates',b));}),
      ])),actions:[
        TextButton(onPressed:()=>Navigator.pop(dialog),child:const UmaLabel('Más tarde')),
        if(platform=='android')FilledButton(onPressed:()=>Navigator.pop(dialog,'play'),child:const Text('Google Play')),
        if(canDownload)OutlinedButton(onPressed:()=>Navigator.pop(dialog,'direct'),child:Text(r.platform=='windows'?'Descargar para Windows':'Descargar APK')),
      ])));
    if(!mounted||choice==null)return;
    if(choice=='play'&&platform=='android'){await openLink(context,Uri.parse(installUrl163));return;}
    if(choice=='direct'&&canDownload){
      await refresh(manual:true);
      if(!mounted)return;
      if(item?.url!=r.url||item?.sha256!=r.sha256||item?.code!=r.code){
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('La descarga ha cambiado. Vuelve a comprobarla.')));return;
      }
      await openLink(context,Uri.parse(r.url));
    }
  }
  Future<void> manual() async {
    if (pending) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Comprobando versiones…')));
      return;
    }
    await refresh(manual:true);
    if(mounted)await show();
  }
  @override Widget build(BuildContext context)=>const SizedBox.shrink();
}
