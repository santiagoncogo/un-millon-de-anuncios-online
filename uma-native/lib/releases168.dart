part of 'main.dart';

// Keep these values synchronized with pubspec.yaml. Verified before building.
const umaClientBuild = 174;
const umaClientVersion = '2.0.31';
const _publicSigner171 = '02c951bc19508a76dbb8aedb0828f84ff055906492d1ce63e73f9ad82cd2f918';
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

// Download indicators use measured byte counters only.
class UmaDownload169 {
  final String state;
  final int done,total,code;
  final DateTime stamp;
  final double? speed;
  UmaDownload169._(this.state,this.done,this.total,this.code,this.stamp,this.speed);
  factory UmaDownload169.from(dynamic data,{UmaDownload169? previous,DateTime? at}){
    int size(String key)=>data is Map && data[key] is int && (data[key] as int)>=0 ? data[key] as int:0;
    final state=data is Map&&data['state'] is String?data['state'] as String:'unknown';
    final done=size('done'),total=size('total'),now=at??DateTime.now();
    double? speed;
    if(previous!=null&&total>0&&total==previous.total&&done>previous.done&&done<=total&&state=='downloading'){
      final ms=now.difference(previous.stamp).inMilliseconds;
      if(ms>0&&ms<45000)speed=(done-previous.done)*1000/ms;
    }
    return UmaDownload169._(state,done,total,size('code'),now,speed);
  }
  double? get progress=>total>0&&done<=total?done/total:null;
  bool get busy=>const {'pending','downloading','installing'}.contains(state);
  String get caption {
    if(state=='pending')return 'Esperando a Google Play';
    if(state=='ready')return 'Descarga lista para instalar';
    if(state=='installing')return 'Instalando la actualización';
    if(state=='failed')return 'No se pudo completar la actualización';
    if(state=='canceled')return 'Descarga cancelada';
    if(state=='downloading'){
      final r=progress;
      if(r==null)return 'Descarga en curso';
      final rate=speed;
      final suffix=rate==null?'':' · ${(rate/1024).toStringAsFixed(0)} KB/s · ≈ ${((total-done)/rate).ceil()} s';
      return '${(r*100).floor()} % · ${(done/1048576).toStringAsFixed(1)} de ${(total/1048576).toStringAsFixed(1)} MB$suffix';
    }
    return '';
  }
}

class _UmaUpdates extends StatefulWidget {
  final UmaStore store;
  final bool home;
  final Future<Object?> Function(Uri)? loadNews;
  const _UmaUpdates(this.store,{super.key,required this.home,this.loadNews});
  @override State<_UmaUpdates> createState()=>_UmaUpdatesState();
}

@visibleForTesting
Widget testUpdateController171(UmaStore store, {required bool home,required Future<Object?> Function(Uri) loadNews})=>
    _UmaUpdates(store,home:home,loadNews:loadNews);

class _UmaUpdatesState extends State<_UmaUpdates> with WidgetsBindingObserver {
  Timer? timer;
  Completer<void>? _request;
  bool _manualWaiting=false;
  bool pending=false,visible=true,disposed=false,presenting=false;
  DateTime? checked;
  UmaRelease? item;
  UmaWebRelease169? webVersion;
  String? lastPrompt;
  DateTime? promptAfter;
  bool get alreadyPrompted=>offer==lastPrompt&&promptAfter!=null&&DateTime.now().isBefore(promptAfter!);
  void _rememberPrompt(){
    lastPrompt=offer;
    promptAfter=DateTime.now().add(Duration(hours:reminder));
  }
  String status='';
  bool failed=false;
  UmaTransfer169? tx;
  UmaRelease? _package;
  UmaDownload169? _bytes;
  void _track(){
    if(!mounted||disposed||tx==null)return;
    final t=tx!;
    setState((){
      _bytes=UmaDownload169.from({'state':'downloading','total':t.size,'done':t.received},previous:_bytes);
    });
  }
  void _clearPackage(){
    tx?.removeListener(_track);
    tx?.dispose();tx=null;_package=null;_bytes=null;
  }
  void _match(UmaRelease? r){
    if(!isWindows||_package?.samePackage(r)==true)return;
    _clearPackage();
    if(r==null||r.platform!='windows'||!r.newer)return;
    tx=UmaTransfer169(version:r.version,url:r.url,size:r.size,sha256:r.sha256,signer:r.signer)..addListener(_track);
    _package=r;
  }
  String l(String key)=>releaseLabel171(widget.store.lang,key);
  int get reminder=>(widget.store.prefs.getInt('uma.reminder.hours')??24).clamp(1,168).toInt();
  String summary(UmaDownload169 p){
    final rate=p.speed,progress=p.progress;
    if(p.state=='downloading'&&progress!=null){
      String mb(int n)=>(n/1048576).toStringAsFixed(1);
      final tail=rate==null?'':' · ${(rate/1024).toStringAsFixed(0)} KB/s · ≈ ${((p.total-p.done)/rate).ceil()} s';
      return '${(progress*100).floor()} % · ${mb(p.done)} / ${mb(p.total)} MB$tail';
    }
    return switch(p.state){
      'ready'=>l('install'),'failed'=>l('error'),
      'pending'||'downloading'||'installing'||'canceled'=>l(p.state),_=>'',
    };
  }
  Widget _transferDetails(UmaTransfer169 t,BuildContext dialog)=>ListenableBuilder(listenable:t,builder:(c,_){
    final state=t.phase;
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(state!='idle')...[
        gap(8),LinearProgressIndicator(value:state=='checking'?null:t.received/t.size),
        gap(6),Text(state=='downloading'&&_bytes!=null?summary(_bytes!):l(state=='checking'?'verifying':state=='ready'?'install':state)),
      ],
      if(state=='downloading')TextButton(onPressed:t.pause,child:Text(l('pause'))),
      if(const {'idle','paused','error'}.contains(state))FilledButton(
        onPressed:()=>Navigator.pop(dialog,'transfer'),
        child:Text(l(state=='idle'?'now':state=='paused'?'resume':'retry'))),
      if(const {'paused','downloading','error','ready'}.contains(state))
        TextButton(onPressed:()=>Navigator.pop(dialog,'cancel'),child:Text(l('cancel'))),
      if(state=='ready')FilledButton(onPressed:()=>Navigator.pop(dialog,'install'),child:Text(l('install'))),
    ]);
  });
  static const _android169=MethodChannel('uma/updates169');
  UmaDownload169 android=UmaDownload169.from(null);
  final ValueNotifier<UmaDownload169?> _stream=ValueNotifier(null);
  bool get independent=>isAndroid&&umaIndependentAndroid172;
  bool get direct=>isAndroid&&!independent&&android.state=='direct';
  bool get browserTransfer=>umaWindowsDesktop172||direct;
  String get localPin=>independent?_androidPin172:umaWindowsDesktop172?_desktopPins172:'';
  void _progress(dynamic raw){
    if(!mounted||disposed||independent)return;
    final next=UmaDownload169.from(raw,previous:android);
    if(next.state=='idle'&&const {'direct','available','current'}.contains(android.state))return;
    setState(()=>android=next);
    _stream.value=next;
  }
  Future<void> _play(String action)async{
    try{
      final response=await _android169.invokeMethod<dynamic>(action).timeout(const Duration(seconds:12));
      if(mounted)_progress(response);
    }catch(_){if(mounted)_progress({'state':'failed'});}
  }
  String? get platform=>umaWindowsDesktop172?'windows':switch(defaultTargetPlatform){
    TargetPlatform.android=>'android',TargetPlatform.windows=>'windows',_=>null};
  String get channel=>umaBrowser172?'web':isWindows||umaWindowsDesktop172?'windows':'android';
  String get alertKey=>'uma.$channel.updates';
  String? get offer{
    if(!failed&&isAndroid&&!direct&&!independent&&android.state=='available'&&android.code>umaClientBuild)return '#${android.code}';
    if(umaBrowser172&&webVersion?.newer==true)return webVersion!.version;
    if(((isWindows&&tx?.supported==true)||browserTransfer)&&item?.newer==true)return item!.version;
    return null;
  }
  String get distribution=>umaBrowser172?'web':isWindows||umaWindowsDesktop172||direct||independent?'direct':
      const {'current','available','pending','ready','downloading','installing','store','canceled'}.contains(android.state)?'play':'unknown';
  String get deferKey=>'uma.$channel.defer.${distribution=="play"?"play.${android.code}":umaBrowser172?webVersion?.code:item?.code}';
  bool get announce=>offer!=null&&widget.store.ready&&widget.store.hasPreferences171&&
    install171.policy.updates&&install171.policy.matches(install171.choice,widget.store.account.connected)&&
    widget.store.prefs.getBool(alertKey)!=false&&
    (widget.store.prefs.getInt(deferKey)??0)<=DateTime.now().millisecondsSinceEpoch;
  bool get active=>mounted&&!disposed&&visible&&!widget.store.background;

  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if(isAndroid&&!independent){
      _android169.setMethodCallHandler((call)async{if(call.method=='progress')_progress(call.arguments);return null;});
    }
    widget.store.addListener(_observe);
    _observe();
  }
  @override void didUpdateWidget(_UmaUpdates oldWidget){
    super.didUpdateWidget(oldWidget);
    if(!oldWidget.home&&widget.home)_schedulePrompt();
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    visible=state==AppLifecycleState.resumed;
    if(visible&&kIsWeb)install171.read();
    if(!visible){timer?.cancel();timer=null;}else{_observe();_schedulePrompt();}
  }
  int _connectivity=-1;
  bool _initialized=false, _pendingUpgrade=false, _shownNews=false;
  String get _prefix=>'uma.$channel.releases';
  List<UmaNews171> remote=[];
  String get _newsPlatform=>umaBrowser172?(umaDirectBrowser()?'web':'pwa'):channel;
  List<UmaNews171> get _pages=>[
    ...installedNews171(widget.store.lang),...remote.where((p)=>p.type=='app'),
  ];
  List<UmaNews171> get _content=>remote.where((p)=>p.type=='content').toList();
  void _initNews(){
    if(_initialized)return;
    _initialized=true;
    final prefs=widget.store.prefs;
    final key='$_prefix.build',old=prefs.getInt(key);
    final migration=old==null&&widget.store.lastSync!=null;
    // A local record of builds actually opened here, never of mere downloads.
    final history=prefs.getStringList('$_prefix.history')??[];
    if(!history.any((line)=>line.startsWith('$umaClientBuild|'))){
      final entry='$umaClientBuild|$umaClientVersion|${DateTime.now().toUtc().toIso8601String()}|${l("how")}';
      unawaited(prefs.setStringList('$_prefix.history',[entry,...history.take(19)]));
    }
    _pendingUpgrade=(migration||old!=null&&old<umaClientBuild||prefs.getInt('$_prefix.pending')==umaClientBuild)
        &&prefs.getInt('$_prefix.seen')!=umaClientBuild;
    if(_pendingUpgrade)unawaited(prefs.setInt('$_prefix.pending',umaClientBuild));
    if(old==null||old<umaClientBuild)unawaited(prefs.setInt(key,umaClientBuild));
    final prefix='uma.$channel.defer.';
    for(final k in prefs.getKeys().where((k)=>k.startsWith(prefix)).toList()){
      final code=int.tryParse(k.split('.').last);
      if(code!=null&&code<=umaClientBuild)unawaited(prefs.remove(k));
    }
  }
  Future<void> _fetchNews()async{
    final lang=widget.store.lang,target=_newsPlatform,dist=distribution;
    final endpoint=Uri.https(host,'/wp-json/uma-centro/v1/versiones',{
      'lang':lang,'code':'$umaClientBuild','platform':target,if(dist!='unknown')'channel':dist,
    });
    try{
      final fetch=widget.loadNews;
      final data=fetch==null?jsonDecode(utf8.decode(await _read169(endpoint,image:false))):await fetch(endpoint);
      if(!mounted||widget.store.lang!=lang||distribution!=dist)return;
      install171.accept(data,widget.store);
      remote=parseNews171(data,lang:lang,platform:target,channel:dist);
    }catch(_){remote=[];}
  }
  List<UmaNews171> get _freshContent{
    final seen=widget.store.prefs.getStringList('$_prefix.content')??[];
    return _content.where((p)=>!seen.contains(p.identity)).toList();
  }
  bool get _hasNews=>!_shownNews&&(_pendingUpgrade||_freshContent.isNotEmpty);
  Future<void> tour({bool contentOnly=false,bool automatic=false})async{
    if(!active||presenting||!widget.store.ready||!widget.store.hasPreferences171)return;
    final s=widget.store;
    final pages=<UmaNews171>[
      if(!contentOnly)..._pages,
      if(!automatic||contentOnly)...(automatic?_freshContent:_content),
    ];
    if(pages.isEmpty)return;
    presenting=true;
    _shownNews=true;
    String? path;
    try{
      path=await Navigator.of(context,rootNavigator:true).push<String>(MaterialPageRoute(
          builder:(_)=>NewsTour171(lang:s.lang,pages:pages)));
      if(!mounted)return;
      if(!contentOnly){
        _pendingUpgrade=false;
        await s.prefs.setInt('$_prefix.seen',umaClientBuild);
        await s.prefs.remove('$_prefix.pending');
      }
      final seen=s.prefs.getStringList('$_prefix.content')??[];
      final ids={...pages.where((p)=>p.type=='content').map((p)=>p.identity),...seen};
      await s.prefs.setStringList('$_prefix.content',ids.take(96).toList());
    }finally{presenting=false;}
    if(!mounted||!active||path==null||path.isEmpty)return;
    if(path=='updates'){await manual();}
    else if(path=='guide'){await _openGuide169(context,s);}
    else if(path=='/descargas/'){await openLink(context,_publicDownloads171(context));}
    else{openSite(context,path);}
  }
  void _observe(){
    if(!active||!widget.store.ready||!widget.store.hasPreferences171||(!kIsWeb&&!isWindows&&!isAndroid))return;
    _initNews();
    if(widget.store.connectivityRevision!=_connectivity){
      _connectivity=widget.store.connectivityRevision;
      checked=null;
    }
    if(!widget.store.online){if(!widget.store.loading&&_pendingUpgrade)_schedulePrompt();return;}
    timer??=Timer.periodic(const Duration(minutes:15),(_)=>_auto());
    if(checked==null||DateTime.now().difference(checked!)>=const Duration(minutes:15)){
      WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)_auto();});
    }
  }
  void _auto(){
    if(!active||!widget.store.online||pending||presenting||tx?.phase=='downloading')return;
    if(checked!=null&&DateTime.now().difference(checked!)<const Duration(minutes:14))return;
    unawaited(refresh());
  }
  void _schedulePrompt(){
    if(!active||!widget.store.ready||!widget.store.hasPreferences171||!widget.home||pending||presenting||
        (!_hasNews&&(!announce||alreadyPrompted))){return;}
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!active||!widget.home||pending||presenting||_openEditors157.isNotEmpty)return;
      if(context.findAncestorStateOfType<_ShellState>()?.contentNav.currentState?.canPop()==true)return;
      final shell=Scaffold.maybeOf(context);
      if(ModalRoute.of(context)?.isCurrent!=true||shell?.isDrawerOpen==true||
         shell?.isEndDrawerOpen==true||MediaQuery.viewInsetsOf(context).bottom>0){return;}
      if(_hasNews){unawaited(tour(contentOnly:!_pendingUpgrade,automatic:true));return;}
      if(!announce||alreadyPrompted||!widget.store.online)return;
      _rememberPrompt();
      unawaited(_later());
      unawaited(show(automatic:true));
    });
  }
  @override void dispose(){
    if(isAndroid&&!independent)_android169.setMethodCallHandler(null);
    _clearPackage();
    _stream.dispose();
    disposed=true;widget.store.removeListener(_observe);
    WidgetsBinding.instance.removeObserver(this);timer?.cancel();super.dispose();
  }
  Future<void> refresh({bool manual=false})async{
    if(pending||!active)return;
    final request=_request=Completer<void>();
    checked=DateTime.now();
    setState((){pending=true;item=null;webVersion=null;failed=false;status=l('checking');});
    try{
      if(!manual&&!widget.store.online)throw const FormatException();
      // Eligibility on Android comes exclusively from the existing native Play Core prompt.
      if(independent){
        // The public APK has a different package ID. Only content news apply.
        status=l('localUpdates');
        return;
      }
      if(isAndroid){
        await _play('query');
        if(!mounted)return;
        if(!direct){
          status=switch(android.state){
            'current'=>l('latest'),'available'=>l('play'),
            'unknown'||'failed'=>l('failed'),_=>summary(android),
          };
          return;
        }
      }
      final data=await _versionJson169(web:umaBrowser172).timeout(const Duration(seconds:15));
      if(!mounted)return;
      if(!umaBrowser172){
        final list=UmaRelease.parse(data);
        item=maybeFirst(list.where((x)=>x.platform==platform));
        if(item!=null&&!compatibleInstaller172(item!,platform:channel)){
          item=null;
          _match(null);
          status=l('foreign');
          return;
        }
        _match(item);
      }
      if(umaBrowser172){
        webVersion=UmaWebRelease169.parse(data);
        status=webVersion!.newer?l('reload'):
          webVersion!.code==umaClientBuild&&webVersion!.version==umaClientVersion?l('latest'):l('missing');
      }else{
        status=item?.newer==true?item!.notes:
          item==null?l('noCompatible'):
          item?.code==umaClientBuild&&item?.version==umaClientVersion?l('latest'):l('missing');
      }
    }catch(_){
      if(mounted){failed=true;item=null;webVersion=null;status=l('failed');}
    }finally{
      try {
        if(mounted&&widget.store.online)await _fetchNews();
      } finally {
        if(mounted){
          setState(()=>pending=false);
          if(!manual&&!_manualWaiting)_schedulePrompt();
        }
        _request=null;
        request.complete();
      }
    }
  }
  Future<void> _later()async{
    final s=widget.store;
    if(offer==null||!s.ready)return;
    _rememberPrompt();
    try{
      await s.prefs.setInt(deferKey,DateTime.now().add(Duration(hours:reminder)).millisecondsSinceEpoch);
    }catch(_){/* The in-memory prompt is still suppressed for this session. */}
    if(mounted)setState((){});
  }
  Future<void> show({bool automatic=false})async{
    if(!active||presenting||pending)return;
    presenting=true;
    final s=widget.store;
    final r=item;
    final web=webVersion;
    final canDownload=r!=null&&browserTransfer&&r.newer;
    final transfer=tx;
    final current=transfer!=null&&_package?.samePackage(r)==true;
    bool alerts=s.ready&&s.prefs.getBool(alertKey)!=false;
    int delay=reminder;
    String stamp(DateTime t)=>'${MaterialLocalizations.of(context).formatShortDate(t)} · ${TimeOfDay.fromDateTime(t).format(context)}';
    final channelName=independent?l('standalone'):distribution=='play'?'Google Play':distribution=='web'?'Web':l(distribution);
    String? choice;
    try{
      choice=await showDialog<String>(context:context,builder:(dialog)=>StatefulBuilder(builder:(c,set)=>AlertDialog(
        insetPadding:const EdgeInsets.symmetric(horizontal:14,vertical:20),
        scrollable:true,
        content:SizedBox(width:440,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Center(child:UmaUpdateTitle171(lang:s.lang,automatic:automatic)),
          gap(12),const Text('Un Millón de Anuncios'),if(automatic)Text(l('intro')),
          gap(8),Text('${l("installed")} · $umaClientVersion · $umaClientBuild'),
          if(offer!=null)Text('${l("available")} · $offer',style:const TextStyle(fontWeight:FontWeight.w700)),
          Text(umaBrowser172?'Web / PWA':'${isWindows||umaWindowsDesktop172?"Windows":"Android"} · $channelName'),
          gap(8),Text(status,style:const TextStyle(fontWeight:FontWeight.bold)),
          if(isAndroid&&!direct&&!independent)ValueListenableBuilder<UmaDownload169?>(valueListenable:_stream,builder:(c,progress,_){
            final p=progress??android;
            return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              if(p.busy)...[gap(10),LinearProgressIndicator(value:p.state=='downloading'?p.progress:null)],
              if(summary(p).isNotEmpty&&summary(p)!=status)Text(summary(p)),
              if(p.state=='ready')FilledButton(onPressed:()=>Navigator.pop(dialog,'complete'),child:Text(l('install'))),
              if(p.state=='available'&&p.code>umaClientBuild)FilledButton(onPressed:()=>Navigator.pop(dialog,'start'),child:Text(l('now'))),
            ]);
          }),
          if(r!=null)...[gap(12),Text('${r.version} · ${r.date} · ${(r.size/1048576).toStringAsFixed(1)} MB'),
            if(current&&transfer.supported)_transferDetails(transfer,dialog),
            if(current&&!transfer.supported)Text(l('rejected')),
            if(canDownload||current)ExpansionTile(tilePadding:EdgeInsets.zero,title:const Text('SHA-256'),children:[_Fingerprint172(s.lang,r.sha256)]),
            if(canDownload)...[Text(l('browser')),FilledButton(onPressed:()=>Navigator.pop(dialog,'direct'),child:Text(l('now')))]],
          if(umaBrowser172&&web?.newer==true)FilledButton(onPressed:()=>Navigator.pop(dialog,'reload'),child:Text(l('now'))),
          if(!automatic)...[
            if(checked!=null&&!independent)Text('${l("last")} · ${stamp(checked!)}'),
            if(s.lastSync!=null)Text('${l("sync")} · ${stamp(s.lastSync!)}'),
            Text('UMA · ${releaseLabel171(s.lang,s.connectionState)}'),
            if(s.connection.version!=null)Text('Web · ${s.connection.version}'),
            if(s.connection.deployed!=null)Text('${l("deployed")} · ${stamp(s.connection.deployed!)}'),
            if(_digest172.hasMatch(localPin))ExpansionTile(
              tilePadding:EdgeInsets.zero,title:Text(l('signer')),children:[_Fingerprint172(s.lang,localPin)]),
            if(_standalone173)FilledButton.tonalIcon(
              onPressed:()=>Navigator.pop(dialog,'local173'),icon:const Icon(Icons.folder_open),
              label:Text(l('manualFile'))),
            if(!_standalone173||canDownload)ExpansionTile(tilePadding:EdgeInsets.zero,title:Text(l('verifyFile')),
              children:[InstallerCheck172(s.lang,offer:canDownload||current?r:null)]),
            if(!independent)SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(l('alerts')),value:alerts,
              onChanged:(b){set(()=>alerts=b);unawaited(s.prefs.setBool(alertKey,b));}),
            if(!independent&&alerts)Wrap(crossAxisAlignment:WrapCrossAlignment.center,spacing:12,children:[
              Text(l('delay')),DropdownButton<int>(value:delay,items:[
                for(final h in <int>{6,12,24,48,72,delay})DropdownMenuItem(value:h,child:Text('$h h')),
              ],onChanged:(v){if(v!=null){set(()=>delay=v);unawaited(s.prefs.setInt('uma.reminder.hours',v));}}),
            ]),
            TextButton(onPressed:()=>Navigator.pop(dialog,'retry'),child:Text(l(independent?'newsRefresh':'check'))),
            TextButton(onPressed:()=>Navigator.pop(dialog,'history'),child:Text(l('history'))),
            TextButton(onPressed:()=>Navigator.pop(dialog,'downloads'),child:Text(l('downloads'))),
            if(distribution=='play')TextButton(onPressed:()=>Navigator.pop(dialog,'play'),child:const Text('Google Play')),
          ],
          Wrap(spacing:10,children:[
            TextButton(onPressed:()=>Navigator.pop(dialog,'news'),child:Text(l('news'))),
            OutlinedButton(onPressed:()=>Navigator.pop(dialog,'later'),child:Text(l(offer!=null?'later':'close'))),
          ]),
        ])),
      )));
    }finally{presenting=false;}
    if(!mounted)return;
    if(choice=='later'||choice==null){await _later();return;}
    if(!active)return;
    if(choice=='cancel'&&current){_clearPackage();_match(r);return;}
    if(choice=='local173'&&_standalone173){
      await Navigator.of(context,rootNavigator:true).push(MaterialPageRoute<void>(builder:(_)=>ManualUpdate173(s.lang)));
      return;
    }
    if(choice=='downloads'){await openLink(context,_publicDownloads171(context));return;}
    if(choice=='history'){
      final rows=(s.prefs.getStringList('$_prefix.history')??[]).take(20).map((row)=>row.split('|'));
      presenting=true;
      bool? replay;
      try{
        replay=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(scrollable:true,
          title:Text(l('history')),content:SizedBox(width:400,child:Column(mainAxisSize:MainAxisSize.min,children:[
            for(final row in rows)if(row.length==4&&DateTime.tryParse(row[2])!=null)
              ListTile(contentPadding:EdgeInsets.zero,title:Text('${row[1]} · ${row.first}'),
                subtitle:Text('${stamp(DateTime.parse(row[2]).toLocal())}\n${row.first=="$umaClientBuild"?l("how"):row[3]}')),
          ])),actions:[
            TextButton(onPressed:()=>Navigator.pop(c,false),child:Text(l('close'))),
            TextButton(onPressed:()=>Navigator.pop(c,true),child:Text(l('news'))),
          ]));
      }finally{presenting=false;}
      if(replay==true&&active)await tour();
      return;
    }
    if(choice=='news'){
      if(distribution=='play'&&offer!=null){await openLink(context,Uri.parse(installUrl163));return;}
      if(offer!=null&&r!=null){
        await showDialog<void>(context:context,builder:(c)=>AlertDialog(scrollable:true,
          title:Text('${l("available")} · ${r.version}'),content:Text(r.notes),actions:[
            TextButton(onPressed:()=>Navigator.pop(c),child:Text(l('close'))),
          ]));
        if(active)await show();
        return;
      }
      await tour();return;
    }
    if((choice=='start'||choice=='complete')&&isAndroid&&!direct&&!independent){
      if(choice=='complete'&&!await umaLeaveForm157())return;
      if(active)await _play(choice);
      return;
    }
    if(choice=='retry'){await manual();return;}
    if(choice=='play'&&distribution=='play'&&platform=='android'){await openLink(context,Uri.parse(installUrl163));return;}
    if((choice=='transfer'||choice=='install')&&current&&transfer.supported&&r!=null){
      if(choice=='install'&&!await umaLeaveForm157())return;
      if(!active)return;
      await refresh(manual:true);
      if(!active)return;
      if(!r.samePackage(item)||!identical(tx,transfer)){_changed();return;}
      if(choice=='install'){if(transfer.phase=='ready')await transfer.open();}
      else {unawaited(transfer.start());if(active)await show();}
      return;
    }
    if(choice=='direct'&&canDownload){
      await refresh(manual:true);
      if(!active)return;
      if(!r.samePackage(item)){_changed();return;}
      if(!mounted)return;
      await openLink(context,Uri.parse(r.url));
    }
    if(choice=='reload'&&umaBrowser172&&web!=null&&web.newer){
      if(!await umaLeaveForm157()||!active)return;
      await refresh(manual:true);
      if(!active)return;
      if(webVersion?.version!=web.version||webVersion?.code!=web.code){_changed();return;}
      reloadUmaWeb169(web.code);
    }
  }
  void _changed(){
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(l('changed'))));
  }
  Future<void> manual()async{
    if(!active||presenting||!widget.store.ready||!widget.store.hasPreferences171)return;
    if(!widget.store.online)unawaited(widget.store.refresh(force:true));
    if(_manualWaiting)return;
    if(tx?.phase=='downloading'&&item!=null){await show();return;}
    // Reuse the existing request when a user checks during background refresh.
    // Remove exactly our own progress route; never pop a newly opened editor.
    _manualWaiting=true;
    final nav=Navigator.of(context,rootNavigator:true);
    final route=DialogRoute<void>(context:context,builder:(c)=>AlertDialog(
      scrollable:true,
      title:Text(_copy169(widget.store.lang,'accountUpdates')),
      content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('UMA · $umaClientVersion · $umaClientBuild'),
        gap(),const LinearProgressIndicator(),gap(8),Text(l('checking')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(c),child:Text(l('close')))],
    ));
    try {
      final closed=nav.push(route);
      final request=_request?.future??refresh(manual:true);
      await Future.any([closed,request]);
      if(!route.isActive||!route.isCurrent)return;
      nav.removeRoute(route);
    }finally{
      if(route.isActive&&nav.mounted)nav.removeRoute(route);
      _manualWaiting=false;
    }
    if(active)await show();
  }
  // Background controller only. App updates stay accessible in My account and the menu.
  @override Widget build(BuildContext context)=>const SizedBox.shrink();
}
