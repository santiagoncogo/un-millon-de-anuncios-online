part of 'main.dart';

// Keep these values synchronized with pubspec.yaml. Verified before building.
const umaClientBuild = 170;
const umaClientVersion = '2.0.27';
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

class UmaUpdateBar169 extends StatelessWidget {
  final String label;
  final String action;
  final bool busy,available;
  final double? fraction;
  final VoidCallback open;
  const UmaUpdateBar169({super.key,required this.label,required this.action,
    required this.busy,required this.available,required this.open,this.fraction});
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
        if(busy||fraction!=null)LinearProgressIndicator(minHeight:4,value:fraction),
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
  String get _transferText=>switch(tx?.phase){
    'downloading'=>_bytes?.caption??'Descargando…','paused'=>'Descarga en pausa',
    'checking'=>'Comprobando la firma y el archivo…','ready'=>'Instalador comprobado',
    'opening'=>'Abriendo el instalador…','opened'=>'Instalador abierto',
    'error'=>'Descarga interrumpida. Puedes reintentar.',
    'rejected'=>'Archivo rechazado. Comprueba la versión de nuevo.',_=>''
  };
  Widget _transferDetails(UmaTransfer169 t,BuildContext dialog)=>ListenableBuilder(listenable:t,builder:(c,_){
    final state=t.phase;
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(state!='idle')...[
        gap(8),LinearProgressIndicator(value:state=='checking'?null:t.received/t.size),
        gap(6),Text(_transferText),
      ],
      if(state=='downloading')TextButton(onPressed:t.pause,child:const Text('Pausar descarga')),
      if(const {'idle','paused','error'}.contains(state))FilledButton(
        onPressed:()=>Navigator.pop(dialog,'transfer'),
        child:Text(state=='idle'?'Descargar':state=='paused'?'Continuar':'Reintentar')),
      if(state=='ready')FilledButton(onPressed:()=>Navigator.pop(dialog,'install'),
        child:const Text('Abrir instalador')),
      const Text('Puedes seguir usando UMA mientras se descarga el instalador.'),
    ]);
  });
  static const _android169=MethodChannel('uma/updates169');
  UmaDownload169 android=UmaDownload169.from(null);
  final ValueNotifier<UmaDownload169?> _stream=ValueNotifier(null);
  bool get direct=>isAndroid&&android.state=='direct';
  void _progress(dynamic raw){
    if(!mounted||disposed)return;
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
  String? get platform=>switch(defaultTargetPlatform){
    TargetPlatform.android=>'android',TargetPlatform.windows=>'windows',_=>null};
  String get channel=>kIsWeb?'web':isWindows?'windows':'android';
  String get alertKey=>'uma.$channel.updates';
  String? get offer{
    if(kIsWeb&&webVersion?.newer==true)return webVersion!.version;
    if((isWindows||direct)&&item?.newer==true)return item!.version;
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
    if(isAndroid){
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
    if(!visible){timer?.cancel();timer=null;}else{_observe();_schedulePrompt();}
  }
  void _observe(){
    if(!active||!widget.store.ready||!widget.store.online||(!kIsWeb&&!isWindows&&!isAndroid))return;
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
    if(isAndroid)_android169.setMethodCallHandler(null);
    _clearPackage();
    _stream.dispose();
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
        await _play('query');
        if(!mounted)return;
        if(!direct){
          status=switch(android.state){
            'current'=>'Google Play no ofrece otra versión para esta cuenta.',
            'available'=>'Google Play ofrece la compilación ${android.code}.',
            'unknown'||'failed'=>'No se pudo comprobar el canal. Consulta Google Play.',
            _=>android.caption,
          };
          return;
        }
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
          _match(item);
        }catch(_){if(!kIsWeb)rethrow;}
      }
      if(kIsWeb){
        webVersion=UmaWebRelease169.parse(data.first);
        status=webVersion!.newer?'Versión web disponible · ${webVersion!.version}':
          webVersion!.code==umaClientBuild&&webVersion!.version==umaClientVersion?
             'La web está actualizada.':'No hay una versión web posterior confirmada.';
      }else{
        status=item==null?'Sin instalador directo disponible.':
          item!.newer?'Nueva versión para ${direct?"Android":"Windows"} · ${item!.version}':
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
    final canDownload=r!=null&&(kIsWeb||direct&&r.newer);
    final transfer=tx;
    final current=transfer!=null&&_package?.samePackage(r)==true;
    bool alerts=s.ready&&s.prefs.getBool(alertKey)!=false;
    final stamp=checked==null?'':TimeOfDay.fromDateTime(checked!).format(context);
    String? choice;
    try{
      choice=await showDialog<String>(context:context,builder:(dialog)=>StatefulBuilder(builder:(c,set)=>AlertDialog(
        title:Text(automatic?'¡Nueva actualización disponible!':'Actualizaciones de la aplicación'),
        content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('${kIsWeb?"Web":"Aplicación"} · $umaClientVersion · $umaClientBuild'),
          Text(kIsWeb?'Canal web':isWindows?'Windows · Instalador UMA':direct?'Android · Instalación directa':android.state=='unknown'?'Android · Canal por confirmar':'Android · Google Play'),
          gap(8),Text(status,style:const TextStyle(fontWeight:FontWeight.bold)),
          if(isAndroid&&!direct)ValueListenableBuilder<UmaDownload169?>(valueListenable:_stream,builder:(c,progress,_){
            final p=progress??android;
            return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              if(p.busy)...[gap(10),LinearProgressIndicator(value:p.state=='downloading'?p.progress:null)],
              if(p.caption.isNotEmpty&&p.caption!=status)Text(p.caption),
              if(p.state=='ready')FilledButton(onPressed:()=>Navigator.pop(dialog,'complete'),child:const Text('Instalar y reiniciar')),
              if(p.state=='available')FilledButton(onPressed:()=>Navigator.pop(dialog,'start'),child:const Text('Actualizar ahora')),
            ]);
          }),
          if(kIsWeb&&web?.newer==true)...[gap(6),const Text('Guarda los cambios antes de recargar esta página.')],
          if(r!=null)...[gap(12),Text('${r.platform=="windows"?"Windows":"Android"} · ${r.version}',style:const TextStyle(fontWeight:FontWeight.w600)),
            Text(r.notes),gap(6),Text('${r.date} · ${(r.size/1048576).toStringAsFixed(1)} MB'),
            if(current&&transfer.supported)_transferDetails(transfer,dialog),
            if(current&&!transfer.supported)const Text('El firmante aún no se ha verificado para esta instalación.'),
            if(canDownload||current)ExpansionTile(title:const Text('SHA-256 del archivo'),children:[SelectableText(r.sha256)]),
            if(canDownload)const Text('El navegador mostrará el progreso de descarga. Abre el archivo y confirma la instalación en el dispositivo.')],
          if(platform=='android'&&!direct)const Text('Si usas Google Play, actualiza allí sin desinstalar. La tienda te mostrará el progreso.'),
          if((isWindows||kIsWeb||direct)&&s.ready)SwitchListTile(contentPadding:EdgeInsets.zero,title:const UmaLabel('Avisos de nuevas versiones'),value:alerts,
            onChanged:(b){set(()=>alerts=b);unawaited(s.prefs.setBool(alertKey,b));}),
          if(stamp.isNotEmpty)Text('Última consulta · $stamp'),
        ])),actions:[
          if(!automatic)TextButton(onPressed:()=>Navigator.pop(dialog,'retry'),child:const Text('Comprobar de nuevo')),
          TextButton(onPressed:()=>Navigator.pop(dialog,'later'),child:Text(offer!=null?'Más tarde · 24 h':'Cerrar')),
          if(platform=='android'&&!direct)TextButton(onPressed:()=>Navigator.pop(dialog,'play'),child:const Text('Abrir Google Play')),
          if(canDownload)OutlinedButton(onPressed:()=>Navigator.pop(dialog,'direct'),child:Text(isWindows?'Descargar e instalar':r.platform=='windows'?'Descargar para Windows':'Descargar APK')),
          if(kIsWeb&&web?.newer==true)FilledButton(onPressed:()=>Navigator.pop(dialog,'reload'),child:const Text('Actualizar la web')),
        ])));
    }finally{presenting=false;}
    if(!mounted)return;
    setState((){});
    if(choice=='later'||choice==null){await _later();return;}
    if(!active)return;
    if((choice=='start'||choice=='complete')&&isAndroid&&!direct){
      if(choice=='complete'&&!await umaLeaveForm157())return;
      if(active)await _play(choice);
      return;
    }
    if(choice=='retry'){await manual();return;}
    if(choice=='play'&&platform=='android'){await openLink(context,Uri.parse(installUrl163));return;}
    if((choice=='transfer'||choice=='install')&&current&&transfer.supported&&r!=null){
      if(choice=='install'&&!await umaLeaveForm157())return;
      if(!active)return;
      await refresh(manual:true);
      if(!active)return;
      if(!r.samePackage(item)||!identical(tx,transfer)){_changed();return;}
      if(choice=='install'){if(transfer.phase=='ready')await transfer.open();}
      else {unawaited(transfer.start());}
      return;
    }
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
    if(tx?.phase=='downloading'&&item!=null){await show();return;}
    await refresh(manual:true);
    if(active)await show();
  }
  @override Widget build(BuildContext context){
    final media=MediaQuery.of(context);
    if(!widget.store.ready||!widget.home||media.size.height<560||media.viewInsets.bottom>0||
       (!kIsWeb&&!isWindows&&!isAndroid))return const SizedBox.shrink();
    final security=!kIsWeb&&widget.store.home.securityBuild>umaClientBuild;
    final available=announce&&widget.store.online;
    final live=isAndroid&&(android.busy||android.state=='ready');
    final inFlight=isWindows&&_transferText.isNotEmpty;
    final label=inFlight?_transferText:live?android.caption:pending?'Comprobando versiones…':available?'UMA $offer disponible':
      security?'Revisar actualización de seguridad':'UMA $umaClientVersion · $umaClientBuild';
    return UmaUpdateBar169(label:label,action:inFlight?'Ver descarga':live?(android.busy?'Google Play':'Instalar'):pending?'Espera…':available?'Ver novedades':
        isAndroid&&!direct?'Google Play':failed?'Reintentar':'Actualizaciones',
      busy:pending||android.busy,fraction:inFlight?_bytes?.progress:android.state=='downloading'?android.progress:null,available:available||security||live,open:()=>unawaited(manual()));
  }
}
