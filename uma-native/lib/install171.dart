part of 'main.dart';

/// Only a privileged action in My account may choose the Studio route.
/// Query parameters, account roles and the latest GitHub release never select
/// Studio implicitly. WordPress authenticates every administrative download.
Uri studioCentre171({String? lang, TargetPlatform? platform}) =>
    _centreUri171('studio', lang, platform);
bool publicInstallRoute171(String path)=>const {
  '/descargas','/descargar','/aplicacion','/aplicaciones','/instalar-aplicacion',
  '/nuestras-aplicaciones','/centro-de-descargas','/descargar-aplicacion',
  '/uma-estudio/descargas','/uma-studio/descargas',
}.contains(path.toLowerCase().replaceFirst(RegExp(r'/+$'),''));

class InstallChoice171 {
  final int until;
  final bool tester,installed;
  const InstallChoice171({this.until=0,this.tester=false,this.installed=false});
  factory InstallChoice171.parse(String? raw){
    if(raw==null||raw.length>256)return const InstallChoice171();
    try{
      final v=jsonDecode(raw);
      if(v is Map){
        final until=v['until'];
        return InstallChoice171(until:until is int&&until>=0&&until<=8640000000000000?until:0,
          tester:v['tester']==true,installed:v['installed']==true);
      }
    }catch(_){}
    return const InstallChoice171();
  }
  String encode()=>jsonEncode({'until':until,'tester':tester,'installed':installed});
  InstallChoice171 decide(String action,int days,int now)=>InstallChoice171(
    until:now+Duration(days:days).inMilliseconds,
    tester:tester||action=='tester',installed:installed||action=='installed');
}

class InstallPolicy171 {
  final bool install,testers,updates,join;
  final String play,audience;
  final int days,delay;
  final UmaRelease? apk;
  const InstallPolicy171({this.install=false,this.testers=false,this.updates=true,
    this.join=false,this.play='none',this.audience='all',this.days=7,this.delay=0,this.apk});
  factory InstallPolicy171.parse(Object? data) {
    if(data is! Map||data['schema']!=1||data['prompts'] is! Map)return const InstallPolicy171();
    final p=data['prompts'] as Map;
    final days=p['days'],delay=p['delay'],audience=p['audience']??'all';
    if(!const {'all','visitors','members','testers','untested'}.contains(audience))return const InstallPolicy171();
    final play=const {'production','closed','open'}.contains(p['play'])?p['play'] as String:'none';
    UmaRelease? direct;
    var ambiguous=false;
    final rows=data['releases'];
    if(rows is List&&rows.length<=24){
      for(final row in rows){
        if(row is! Map||row['app']!='uma'||row['availability']!='public'||
            row['package']!='com.unmillondeanuncios.app'||row['format']!='apk'||
            row['channel']!='direct'||row['platform']!='android'||row['signer']!=_publicSigner171)continue;
        try{
          final release=UmaRelease.parse({'schema':1,'releases':[
            {for(final k in ['status','platform','version','code','date','size','url','sha256','signer','notes'])k:row[k]},
          ]}).single;
          if (direct == null || release.code > direct.code) {
            direct = release;
            ambiguous = false;
          } else if (release.code == direct.code &&
              (release.url != direct.url || release.size != direct.size ||
               release.sha256 != direct.sha256)) {
            // Conflicting artifacts must not be resolved by list order.
            ambiguous = true;
          }
        }catch(_){/* Never follow the URL from a malformed release. */}
      }
    }
    return InstallPolicy171(install:p['install']==true,testers:p['testers']==true,
      updates:p['updates']!=false,join:p['join']==true&&_testingTrack(play),play:play,
      audience:audience as String,days:days is int&&days>=1&&days<=365?days:7,
      delay:delay is int&&delay>=0&&delay<=365?delay:0,apk:ambiguous?null:direct);
  }
  bool matches(InstallChoice171 choice,bool member)=>switch(audience){
    'all'=>true,'members'=>member,'visitors'=>!member,
    'testers'=>choice.tester,'untested'=>!choice.tester,_=>false,
  };
  static bool _testingTrack(String play)=>play=='closed'||play=='open';
  bool canJoin(InstallChoice171 c)=>_testingTrack(play)&&testers&&join&&!c.tester&&!c.installed;
  String offer(InstallChoice171 c,{required bool browser,required bool android,required bool member,required int now}){
    if(!browser||c.installed||c.tester||now<c.until||!matches(c,member))return 'none';
    if(android&&canJoin(c))return 'join';
    if(!install)return 'none';
    return android&&play=='production'?'play':'downloads';
  }
}

class InstallController171 extends ChangeNotifier {
  InstallChoice171 choice=InstallChoice171.parse(readInstall171());
  InstallPolicy171 policy=const InstallPolicy171();
  bool legacyOptOut=false;
  bool _sessionOnly=false;
  void read(){
    final value=readInstall171();
    if(value==null||_sessionOnly||value==choice.encode())return;
    choice=InstallChoice171.parse(value);
    notifyListeners();
  }
  void accept(Object? data,UmaStore s){
    read();
    policy=InstallPolicy171.parse(data);
    int first=0;
    final now=DateTime.now().millisecondsSinceEpoch;
    if(umaDirectBrowser()&&s.hasPreferences171){
      legacyOptOut=s.prefs.getBool('uma.play.skip.159')==true;
      first=s.prefs.getInt('uma.install.first.171')??now;
      if(first==now)unawaited(s.prefs.setInt('uma.install.first.171',now));
      final next=s.prefs.getInt('uma.play.after.159')??0;
      final start=first+Duration(days:policy.delay).inMilliseconds;
      final limit=start>next?start:next;
      if(choice.until<limit&&limit>now)_store(InstallChoice171(until:limit,tester:choice.tester,installed:choice.installed));
    }
    notifyListeners();
  }
  void _store(InstallChoice171 next){
    choice=next;
    final value=choice.encode();
    writeInstall171(value);
    _sessionOnly=readInstall171()!=value;
  }
  void decide(String action){
    read();
    _store(choice.decide(action,policy.days,DateTime.now().millisecondsSinceEpoch));
    notifyListeners();
  }
  bool get android=>defaultTargetPlatform==TargetPlatform.android;
  bool canJoin(UmaStore s)=>umaDirectBrowser()&&android&&s.home.invitations&&!legacyOptOut&&
      policy.matches(choice,s.account.connected)&&policy.canJoin(choice)&&DateTime.now().millisecondsSinceEpoch>=choice.until;
}
final install171=InstallController171();

/// Included in the home feed, never a fixed footer. If dismissed the entire
/// subtree, including its margin, collapses to zero height.
class InstallOffer171 extends StatelessWidget {
  final UmaStore store;
  final InstallController171? controller;
  final bool? browser,android;
  const InstallOffer171(this.store,{super.key}):controller=null,browser=null,android=null;
  @visibleForTesting
  const InstallOffer171.preview(this.store,{super.key,required this.controller,this.browser=true,this.android=true});
  @override Widget build(BuildContext context){
    final state=controller??install171;
    return ListenableBuilder(listenable:state,builder:(c,_){
      final policy=state.policy;
      final mode=policy.offer(state.choice,browser:browser??umaDirectBrowser(),android:android??state.android,
        member:store.account.connected,now:DateTime.now().millisecondsSinceEpoch);
      if(mode=='none'||!store.home.invitations||state.legacyOptOut||!store.online)return const SizedBox.shrink();
      String l(String key)=>releaseLabel171(store.lang,key);
      final join=mode=='join';
      void select(String action,[Uri? uri]){
        state.decide(action);
        if(uri!=null)unawaited(openLink(c,uri));
      }
      final primary=join?Uri.parse(joinUrl163):mode=='play'?Uri.parse(installUrl163):downloadCentre171(lang:store.lang);
      final apk=policy.apk;
      return Padding(padding:const EdgeInsets.only(bottom:12),child:Material(
        key:const ValueKey('install-card171'),color:const Color(0xffa70e27),
        borderRadius:BorderRadius.circular(15),child:Padding(
          padding:const EdgeInsetsDirectional.fromSTEB(16,8,10,12),child:Column(
            mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
              Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Expanded(child:Padding(padding:const EdgeInsets.only(top:10),child:Text(l(join?'invite':'getApp'),
                  style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:16)))),
                IconButton(key:const ValueKey('install-close171'),tooltip:l('close'),icon:const Icon(Icons.close,color:Colors.white),
                  onPressed:()=>select('later')),
              ]),
              if(join)Text(l('explain'),style:const TextStyle(color:Colors.white)),
              gap(8),Wrap(spacing:8,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
                FilledButton(key:const ValueKey('install-action171'),
                  onPressed:()=>select('open',primary),
                  child:Text(join?_copy169(store.lang,'join'):l(mode=='play'?'playInstall':'downloads'))),
                if(join&&apk!=null)FilledButton.tonal(onPressed:()=>select('open',Uri.parse(apk.url)),child:Text(l('apk'))),
                for(final action in ['later','installed',if(join)'tester'])
                  TextButton(key:ValueKey('install-$action-171'),style:TextButton.styleFrom(foregroundColor:Colors.white),
                    onPressed:()=>select(action),child:Text(l(switch(action){'tester'=>'iTest','installed'=>'iHave',_=>'later'}))),
              ]),
            ],
          ),
        ),
      ));
    });
  }
}

Widget installMenu171(UmaStore s,VoidCallback close)=>ListenableBuilder(listenable:install171,builder:(c,_){
  final policy=install171.policy;
  if(!umaDirectBrowser()||!install171.android||policy.play=='none')return const SizedBox.shrink();
  final chosen=install171.choice;
  final open=chosen.tester||chosen.installed;
  return Column(mainAxisSize:MainAxisSize.min,children:[
    if(open||policy.play=='production')ListTile(leading:const Icon(Icons.shop_outlined,color:green),
      title:Text(releaseLabel171(s.lang,open?'playOpen':'playInstall')),
      onTap:(){close();unawaited(openLink(c,Uri.parse(installUrl163)));}),
    if(install171.canJoin(s))ListTile(leading:const Icon(Icons.science_outlined,color:green),
      title:Text(_copy169(s.lang,'join')),onTap:(){close();install171.decide('open');unawaited(openLink(c,Uri.parse(joinUrl163)));}),
  ]);
});
