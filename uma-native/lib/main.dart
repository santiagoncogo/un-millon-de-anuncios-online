import 'package:crypto/crypto.dart' as crypto;
import 'package:video_player/video_player.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geolocator/geolocator.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'model.dart';
import 'package:http/http.dart' as umaHttp;
import 'package:country_flags/country_flags.dart' as flags163;
import 'account.dart';
import 'platform_picture.dart';
import 'dart:convert';
import 'web_context.dart';
import 'install_storage171_stub.dart' if (dart.library.js_interop) 'install_storage171_web.dart';
import 'transfer169_stub.dart' if (dart.library.io) 'transfer169_io.dart';
part 'localization.dart';
part 'jobs.dart';
part 'reactions.dart';
part 'extensions.dart';
part 'directory.dart';
part 'responsive.dart';
part 'my_account.dart';
part 'mobility.dart';
part 'inbox157.dart';
part 'android159.dart';
part 'campaign159.dart';
part 'carousel159.dart';
part 'visits160.dart';
part 'home161.dart';
part 'mobile164.dart';
part 'releases168.dart';
part 'release_tools172.dart';
part 'manual173.dart';
part 'checks174.dart';
part 'release_copy171.dart';
part 'news171.dart';
part 'install171.dart';
part 'plans162.dart';
part 'navigation162.dart';
part 'welcome169.dart';
part 'welcome169_copy.dart';
part 'search170.dart';
part 'compare170.dart';
part 'comercio170.dart';

const green=Color(0xff08703e), navy=Color(0xff102e4c), bg=Color(0xfff1f6f2);
const mint=Color(0xffe4f3e8);
void main()=>runApp(UmaApp(store:UmaStore()));
Color accent163(HybridHome home)=>switch(home.accent){'blue'=>_blue,'teal'=>const Color(0xff006465),_=>green};
class UmaApp extends StatefulWidget{final UmaStore store;const UmaApp({super.key,required this.store});@override State<UmaApp> createState()=>_UmaAppState();}
class _UmaAppState extends State<UmaApp> with WidgetsBindingObserver{
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);unawaited(widget.store.init());unawaited(comercio170.refresh());}
 @override void didChangeAppLifecycleState(AppLifecycleState s){widget.store.background=s==AppLifecycleState.paused||s==AppLifecycleState.hidden||s==AppLifecycleState.detached;if(s==AppLifecycleState.resumed&&widget.store.ready){unawaited(widget.store.refresh(force:true));unawaited(comercio170.refresh());}}
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);widget.store.dispose();super.dispose();}
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:Listenable.merge([widget.store,comercio170]),builder:(c,_)=>MaterialApp(builder:(context,child)=>UmaLocaleScope(lang:widget.store.lang,child:child!),initialRoute:'/',debugShowCheckedModeBanner:false,title:umaPageTitle163(),locale:Locale(widget.store.lang),supportedLocales:const [Locale('es'),Locale('fr'),Locale('en'),Locale('pt'),Locale('zh'),Locale('ar')],localizationsDelegates:GlobalMaterialLocalizations.delegates,theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:accent163(widget.store.home),primary:accent163(widget.store.home),surface:Colors.white),scaffoldBackgroundColor:bg,useMaterial3:true,filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(minimumSize:const Size(48,48),backgroundColor:accent163(widget.store.home),foregroundColor:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(widget.store.home.radius.toDouble())))),inputDecorationTheme:const InputDecorationTheme(fillColor:Color(0xfff7faf8),contentPadding:EdgeInsets.symmetric(horizontal:15,vertical:15),border:OutlineInputBorder(borderRadius:BorderRadius.all(Radius.circular(14))),enabledBorder:OutlineInputBorder(borderSide:BorderSide(color:Color(0xffb5cbc2)),borderRadius:BorderRadius.all(Radius.circular(14))),filled:true)),darkTheme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:accent163(widget.store.home),brightness:Brightness.dark),useMaterial3:true),themeMode:widget.store.dark?ThemeMode.dark:ThemeMode.light,home:Shell(store:widget.store)));
}

Future<void> openLink(BuildContext context, Uri uri) async {
  if (isAndroid && uri.toString() == installUrl163) {
    try {
      // The Android entry point only accepts the fixed UMA Play listing.
      if (await const MethodChannel('uma/push').invokeMethod<bool>('openPlayStore') == true) return;
    } on PlatformException {
      // Fall back to the same HTTPS link in an external app.
    } on MissingPluginException {
      // Older shells and widget tests may not include the native handler.
    }
  }
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) throw StateError('open');
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: UmaLabel('No se pudo abrir el enlace. Comprueba la conexión.')));
  }
}
void Function(String)? _internalRoute;
void openSite(BuildContext c,String path){if(permittedRoute(path)){_internalRoute?.call(path);}}






Widget heading(String title,{String? subtitle,Widget? trailing})=>Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[UmaLabel(title,style:const TextStyle(fontSize:23,fontWeight:FontWeight.w800)),if(subtitle!=null)Padding(padding:const EdgeInsets.only(top:4),child:UmaLabel(subtitle,style:const TextStyle(fontSize:14)))])),if(trailing!=null)trailing]);
Widget panel(Widget child)=>Card(elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),side:const BorderSide(color:Color(0x2008703e))),margin:EdgeInsets.zero,child:Padding(padding:const EdgeInsets.all(16),child:child));
Widget gap([double height=16])=>SizedBox(height:height);
Widget empty(String text,{IconData icon=Icons.inventory_2_outlined})=>panel(Column(mainAxisSize:MainAxisSize.min,children:[Icon(icon,size:38,color:green),gap(8),UmaLabel(text,textAlign:TextAlign.center)]));

class PageItem{final String label;final IconData icon;const PageItem(this.label,this.icon);}
const primary=[PageItem('Inicio',Icons.home_outlined),PageItem('Categorías',Icons.grid_view_rounded),PageItem('Directorios',Icons.storefront_outlined),PageItem('Canales',Icons.chat_bubble_outline),PageItem('Publicar',Icons.add_circle_outline),PageItem('Transporte',Icons.directions_car_outlined),PageItem('Empleos',Icons.work_outline),PageItem('Mi cuenta',Icons.person_outline)];
const primaryKeys=['home','categories','directories','community','publish','transport','jobs','account'];

class Shell extends StatefulWidget{final UmaStore store;const Shell({super.key,required this.store});@override State<Shell> createState()=>_ShellState();}
class _ShellState extends State<Shell>{
 final _updater=GlobalKey<_UmaUpdatesState>();
 bool _permissionShown=false; bool didOpen=false;
 final history=<int>[]; int active=0;String publishCategory='';Map<String,String> rideParams={};String search='',filter='',transportFilter='';int transportJump=0;final ctrl=TextEditingController();final visited=<int>{0};final key=GlobalKey<ScaffoldState>();final contentNav=GlobalKey<NavigatorState>();final revision=ValueNotifier<int>(0);
 UmaStore get s=>widget.store;
 @override void initState(){super.initState();_internalRoute=route;if(isAndroid)attachShare159(this);
 if(isAndroid){_noticeBridge.setMethodCallHandler((call)async{if(call.method=='noticeOpened')await openNotice();return null;});}}
 static const _noticeBridge=MethodChannel('uma/push');
 Future<void> openNotice()async{
 if(!isAndroid||!s.ready||!mounted)return;
 try{
 final target=await _noticeBridge.invokeMethod<String>('takeOpened');
 if(!mounted||target==null)return;
 if(target==installUrl163){await openLink(context,Uri.parse(installUrl163));return;}
 final path=umaNotificationPath(target,s.allListings);
 route(path);unawaited(s.refresh(force:true));
 }catch(_){}
 }
 void select(int i)async{if(!await umaLeaveForm157()||!mounted)return;contentNav.currentState?.popUntil((r)=>r.isFirst);setState((){if(i!=active){history.add(active);if(history.length>40)history.removeAt(0);}active=i;visited.add(i);revision.value++;});}
 void goBack()async{if(!await umaLeaveForm157()||!mounted)return;if(contentNav.currentState?.canPop()??false){contentNav.currentState!.pop();return;}setState((){active=history.isEmpty?0:history.removeLast();visited.add(active);revision.value++;});}
 void category(String id)async{if(!await umaLeaveForm157()||!mounted)return;contentNav.currentState?.popUntil((r)=>r.isFirst);setState((){if(active!=1)history.add(active);search='';filter=id;active=1;visited.add(1);revision.value++;});}
 void query(String q)async{if(!await umaLeaveForm157()||!mounted)return;contentNav.currentState?.popUntil((r)=>r.isFirst);setState((){if(active!=1)history.add(active);search=q;filter='';active=1;visited.add(1);revision.value++;});}
 void route(String p)async{if(!await umaLeaveForm157()||!mounted)return;final u=Uri.tryParse(p);final path=u?.path??p;
 if(!permittedRoute(p))return;
 if(publicInstallRoute171(path)){await openLink(context,_publicDownloads171(context));return;}
 void push(Widget w){contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>w));}
 final params=u?.queryParameters??const <String,String>{};
 if(isPlansRoute162(path)){push(Plans162(s:s,path:p,route:route));return;}
 if(officialPages162.containsKey(path)){push(RouteScreen(s:s,path:p));return;}
 if(path=='/buscar-directorios/'){select(2);return;}
 if(path.startsWith('/directorios/')&&path.split('/').length==4){route('/directorios/?sector='+Uri.encodeQueryComponent(path.split('/')[2]));return;}
 if(path=='/importadores/'||path=='/importadores-vendedores/'){query('importación');return;}
 if(isJobRoute(p)){push(JobRoute(s:s,path:p,route:route,detail:detail));return;}
 if(path=='/crear-directorio/'||path=='/publica-tu-negocio/'){push(DirectoryFormPage(s:s,initialType:params['tipo']??'local'));return;}
 if(path=='/editar-anuncio/'&&validRecordId(params['id'])){push(ListingEditor(s:s,id:params['id']!));return;}
 if(path=='/panel-admin-publicaciones/'){push(ModerationQueue(s:s));return;}
 if(path=='/app-recordatorios/'){route('/notificaciones/');return;}
 if(const {'/directorio-empresarial/','/empresas/','/catalogos/'}.contains(path)){select(2);return;}
 if(const {'/clinicas/','/directorios-clinicas/','/farmacias/','/directorios-farmacias/'}.contains(path)){route('/directorios/?sector='+ (path.contains('clinicas')?'clínica':'farmacia'));return;}
 if(path=='/canales-y-redes/'){select(3);return;}
 if(path=='/contactar-publicidad/'){unawaited(showWhatsApp(context));return;}
 if(path=='/app-almacenamiento/'){push(StorageView(s:s));return;}
 if(path.startsWith('/vincular-')&&path.endsWith('-whatsapp/')){push(CommunityStart(s:s,group:path.contains('grupo')));return;}
 if(path=='/anuncios/'&&validRecordId(params['id'])){push(LiveListingPage(s:s,id:params['id']!,transport:params['type']=='transport'));return;}
 if(path.startsWith('/category/')){final terms=u!.pathSegments.where((a)=>a.isNotEmpty).toList();if(terms.length>1&&RegExp(r'^[a-z0-9-]+$').hasMatch(terms.last)){category(terms.last);return;}}
 if(path=='/categorias/'&&validRecordId(params['id'])){category(params['id']!);return;}
 if(path=='/buscar/'||params['s']!=null){query(params['s']??params['q']??'');return;}
 if(path=='/mi-cuenta/'||path=='/mis-anuncios/'||path=='/acceder/'){select(7);return;}
 if(path=='/publicar-anuncio/'){select(4);return;}
 if(path=='/publicar/'&&validRecordId(params['categoria'])){publishCategory=params['categoria']!;select(4);return;}
 if(path=='/directorios/'&&params['sector']!=null){push(Scaffold(appBar:AppBar(title:const UmaLabel('Directorios')),body:ListView(padding:const EdgeInsets.all(16),children:[NativePublicModule(s:s,kind:'directories',route:route,initialFilter:params['sector']!)])));return;}
 
 if(path=='/vincular-transporte/'){push(TransportLink159(s:s,companyFirst:params['tipo']=='empresa',route:route));return;}
 if(const {'/publicar-transporte/','/registrar-conductor-transporte/','/registrar-empresa-transporte/'}.contains(path)){final kind=path=='/registrar-conductor-transporte/'?'driver':path=='/registrar-empresa-transporte/'?'company':'vehicle';contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>TransportRegistrationPage(s:s,kind:kind)));return;}
 if(path=='/solicitar-transporte/'){contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>TransportRequestPage(s:s)));return;}
 if(path=='/canales-de-whatsapp/'||path=='/grupos-de-whatsapp/'||path=='/vincular-canal-whatsapp/'||path=='/vincular-grupo-whatsapp/'){select(3);return;}

 final transportTypes={'/transporte-para-eventos/':'Eventos','/buscar-taxi/':'Taxi','/buscar-autobus/':'Autobús','/buscar-mudanzas/':'Mudanzas','/transporte-mercancias/':'Mercancías','/empresas-de-transporte/':'Empresa','/buscar-transporte/':'','/buscar-transporte-avanzado/':'','/explorar-transportes/':'','/transporte-cerca-de-mi/':'','/comparar-transportes/':''};
 if(transportTypes.containsKey(path)||(path=='/transporte/'&&params.isNotEmpty)){contentNav.currentState?.popUntil((r)=>r.isFirst);setState((){if(active!=5)history.add(active);rideParams=params;transportFilter={'taxi':'Taxi','bus':'Autobús','cargo':'Mercancías','moving':'Mudanzas'}[u?.queryParameters['tipo']]??transportTypes[path]??'';active=5;visited.add(5);transportJump++;revision.value++;});return;}
 if(path=='/rutas-de-transporte/'){contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>Scaffold(appBar:AppBar(title:const UmaLabel('Rutas y horarios')),body:ListView(padding:const EdgeInsets.all(16),children:[TransportRoutes(s:s)]))));return;}

 final idx=const {'/':0,'/categorias/':1,'/directorios/':2,'/comunidad-whatsapp/':3,'/publicar/':4,'/transporte/':5,'/empleos/':6,'/perfil/':7}.containsKey(path)?const {'/':0,'/categorias/':1,'/directorios/':2,'/comunidad-whatsapp/':3,'/publicar/':4,'/transporte/':5,'/empleos/':6,'/perfil/':7}[path]:null;if(idx!=null){contentNav.currentState?.popUntil((r)=>r.isFirst);select(idx);return;}if(path=='/registro/'||path=='/recuperar-cuenta/'){contentNav.currentState?.popUntil((r)=>r.isFirst);select(7);return;}if(path=='/notificaciones/'){unawaited(showInbox157(context,s,route));return;}if(path=='/video-stock/'){contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>Scaffold(appBar:AppBar(title:const UmaLabel('Vídeos y Stories')),body:ListView(padding:const EdgeInsets.all(16),children:[ListingGrid(items:s.listings.where((l)=>l.videos.isNotEmpty).toList(),onTap:detail,s:s)]))));return;}if(path=='/anuncios/'){contentNav.currentState?.popUntil((r)=>r.isFirst);query('');return;}if(path=='/inmobiliarias/'){category('12');return;}if(path=='/educacion/'){category('82');return;}if(path=='/tiendas-productos/'){category('');return;}final available=s.allListings.where((l)=>Uri.tryParse(l.url)?.path==path);if(available.isNotEmpty){detail(available.first);return;}if(!permittedRoute(p))return;contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>RouteScreen(s:s,path:p)));}
 void detail(Listing l)=>contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>Detail(s:s,item:l)));
 @override void dispose(){if(isAndroid)detachShare159();_internalRoute=null;if(isAndroid)_noticeBridge.setMethodCallHandler(null);ctrl.dispose();revision.dispose();super.dispose();}
 @override Widget build(BuildContext c){final w=MediaQuery.sizeOf(c).width;final wide=w>=950;if(s.ready&&!didOpen){didOpen=true;if(isAndroid)WidgetsBinding.instance.addPostFrameCallback((_){unawaited(openNotice());unawaited(receiveShare159(this));});final p=initialUmaRoute();if(p!='/'&&permittedRoute(p)){WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)route(p);});}}if(isAndroid&&s.ready&&!_permissionShown){_permissionShown=true;WidgetsBinding.instance.addPostFrameCallback((_)async{try{if(mounted&&s.prefs.getBool('uma.permissions.151')!=true){await permissions(context);await s.prefs.setBool('uma.permissions.151',true);
      await s.prefs.setBool('uma.push.invite.167',true);
    } else if(mounted && s.prefs.getBool('uma.push.invite.167') != true) {
      // Older releases asked for Android permission but never subscribed to publications.
      final info=await _noticeBridge.invokeMapMethod<String,dynamic>('diagnostics')??{};
      if(mounted && info['choiceMade']==false && info['permission']==true){
        await permissions(context,publicOnly:true);
      }
      await s.prefs.setBool('uma.push.invite.167',true);
    }}catch(_){}});}return Directionality(textDirection:TextDirection.ltr,child:Scaffold(key:key,
 drawer:Directionality(textDirection:Directionality.of(c),child:Drawer(width:MediaQuery.sizeOf(c).width>=740?380:304,child:SafeArea(child:ListView(padding:const EdgeInsets.all(10),children:[
 InkWell(onTap:(){key.currentState?.closeDrawer();select(0);},child:IgnorePointer(child:assetPicture('assets/logo.webp',height:48))),gap(5),for(final i in const [0,1,2,5,3,6,4,7])ListTile(dense:true,visualDensity:VisualDensity.compact,minVerticalPadding:3,selectedTileColor:mint,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12)),leading:i==3?const WhatsAppMark():Icon(primary[i].icon,color:green),title:UmaLabel(primary[i].label),selected:i==active,onTap:(){key.currentState?.closeDrawer();select(i);}),const Divider(),ListTile(leading:const WhatsAppMark(),title:const UmaLabel('Contáctanos por WhatsApp'),onTap:(){key.currentState?.closeDrawer();showWhatsApp(context);}),
 ListTile(dense:true,visualDensity:VisualDensity.compact,leading:const Icon(Icons.more_horiz),title:const UmaLabel('Más opciones'),onTap:(){key.currentState?.closeDrawer();menu();}),
 _guideEntry169(c,s,close:()=>key.currentState?.closeDrawer()),
 if(isAndroid)mobileWeb164(s,()=>key.currentState?.closeDrawer()),
 noticeEntry162(s,(){key.currentState?.closeDrawer();route('/notificaciones/');},primary:true),
 ...menuEntries162(s,(path){key.currentState?.closeDrawer();route(path);},primary:true),
 const Divider(),const UmaLabel('Nuestras redes sociales',style:TextStyle(fontWeight:FontWeight.bold)),socialBar157(c)])))),
 endDrawer:Directionality(textDirection:Directionality.of(c),child:Builder(builder:moreSheet)),
 body:Directionality(textDirection:Directionality.of(c),child:SafeArea(child:Column(children:[
 StatusRibbon(s:s),AdaptiveHeader(shell:this,wide:wide),
 _UmaUpdates(s,key:_updater,home:active==0),
 if(isWindows)WindowsNotices168(account:s.account,openInbox:()=>route('/notificaciones/')),
 if(MediaQuery.sizeOf(c).height>410)AdvertisingStrip(s:s,onTap:route),
 Expanded(child:NavigatorPopHandler<Object?>(onPopWithResult:(result){if(contentNav.currentState?.canPop()??false)unawaited(contentNav.currentState!.maybePop(result));},child:Navigator(key:contentNav,onGenerateRoute:(settings)=>MaterialPageRoute(settings:settings,builder:(_)=>ListenableBuilder(listenable:Listenable.merge([s,revision]),builder:(_,__)=>!s.ready?const Center(child:UmaLabel('Un Millón de Anuncios')):IndexedStack(index:active,children:List.generate(primary.length,(i)=>visited.contains(i)?TickerMode(enabled:i==active,child:screen(i)):const SizedBox.shrink()))))))),
 if(!wide)MobileBar(active:active,select:select,s:s)
 ])))));}
 Widget page(Widget child,String id)=>RefreshIndicator(onRefresh:()=>s.refresh(force:true),child:ListView(key:PageStorageKey(id),physics:const AlwaysScrollableScrollPhysics(),children:[
 Padding(padding:EdgeInsets.symmetric(horizontal:(MediaQuery.sizeOf(context).width*.022).clamp(10.0,62.0).toDouble(),vertical:12),child:child),
 // Lazy sibling: opening Home does not fetch statistics or decode the map.
 if(id=='home')Padding(padding:EdgeInsets.symmetric(horizontal:(MediaQuery.sizeOf(context).width*.022).clamp(10.0,62.0).toDouble(),vertical:12),
   child:CountryVisits160(api:s.api,lang:s.lang,online:s.online,revision:s.metrics)),
 if(id!='account')gap(12),SizedBox(width:double.infinity,child:UmaFooter(route:route))]));
 Widget screen(int i){switch(i){
 case 0:return LayoutBuilder(builder:(c,box)=>HomeViewport162(height:box.maxHeight,child:page(Home(s:s,route:route,category:category,detail:detail,query:query),'home')));
 case 1:return page(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[SectionPromo(online:s.online,kind:'categories',route:route),gap(10),Categories(s:s,filter:filter,search:search,onFilter:category,detail:detail,onClear:()=>query(''))]),'categories');
 case 2:return page(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[SectionPromo(online:s.online,kind:'directories',route:route),gap(10),NativePublicModule(s:s,kind:'directories',route:route)]),'dirs');
 case 3:return page(CommunityPage(s:s,route:route),'community');
 case 4:if(s.readingDraft175)return const Center(child:CircularProgressIndicator());
 if(s.draftUnavailable)return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(
   mainAxisSize:MainAxisSize.min,children:[Text(releaseLabel171(s.lang,'draft173')),gap(),
   OutlinedButton(onPressed:s.retryDraft173,child:Text(releaseLabel171(s.lang,'retry')))])));
 return Publication(key:ValueKey('publication-${s.account.profile['id']??'guest'}-$publishCategory'),s:s,initialCategory:publishCategory);
 case 5:return page(Transport(key:ValueKey('transport-$transportJump'),s:s,route:route,detail:detail,initialType:transportFilter,initialParams:rideParams),'transport');
 case 6:return page(JobsHub(s:s,route:route,detail:detail),'jobs');
 default:return page(Account(s:s,detail:detail,route:route),'account');}}
 void searchDialog(){showDialog<void>(context:context,builder:(c)=>AlertDialog(title:const UmaLabel('Buscar anuncios'),content:TextField(controller:ctrl,autofocus:true,textInputAction:TextInputAction.search,onSubmitted:(v){Navigator.pop(c);query(v.trim());},decoration:InputDecoration(labelText:umaLocalize(c,'Buscar'),hintText:umaLocalize(c,'Producto, servicio, categoría o ubicación'),isDense:true,contentPadding:EdgeInsets.symmetric(horizontal:12,vertical:9))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const UmaLabel('Cancelar')),FilledButton(onPressed:(){Navigator.pop(c);query(ctrl.text.trim());},child:const UmaLabel('Buscar'))]));}
 void menu(){key.currentState?.openEndDrawer();}
 Widget moreSheet(BuildContext c){
 final wide=MediaQuery.sizeOf(c).width>=740;
 final width=wide?380.0:304.0;
 final children=<Widget>[heading('Más opciones',trailing:IconButton(icon:const Icon(Icons.close),onPressed:()=>key.currentState?.closeEndDrawer())),gap(6),if(isAndroid)mobileWeb164(s,()=>key.currentState?.closeEndDrawer()),ListTile(key:const ValueKey('uma-downloads171'),leading:const Icon(Icons.download_outlined,color:green),title:Text(releaseLabel171(s.lang,'downloads')),onTap:(){key.currentState?.closeEndDrawer();unawaited(openLink(context,_publicDownloads171(context)));}),if(_standalone173)localUpdateEntry173(s,close:()=>key.currentState?.closeEndDrawer()),ListTile(key:const ValueKey('uma-updates'),leading:const Icon(Icons.system_update_alt,color:green),title:Text(_copy169(s.lang,'accountUpdates')),onTap:(){key.currentState?.closeEndDrawer();_updater.currentState?.manual();}),_guideEntry169(context,s,close:()=>key.currentState?.closeEndDrawer()),noticeEntry162(s,(){key.currentState?.closeEndDrawer();route('/notificaciones/');}),ListTile(leading:const Icon(Icons.refresh,color:green),title:const UmaLabel('Actualizar contenidos'),onTap:(){key.currentState?.closeEndDrawer();s.refresh(force:true);}),ListTile(leading:const WhatsAppMark(),title:const UmaLabel('Contactar por WhatsApp'),onTap:(){key.currentState?.closeEndDrawer();showWhatsApp(context);}),installMenu171(s,()=>key.currentState?.closeEndDrawer()),...menuEntries162(s,(path){key.currentState?.closeEndDrawer();route(path);}),SwitchListTile(secondary:const Icon(Icons.dark_mode_outlined),title:const UmaLabel('Modo noche'),value:s.dark,onChanged:(_){s.theme();key.currentState?.closeEndDrawer();}),const Divider(),ListTile(leading:const Icon(Icons.security_outlined,color:green),title:const UmaLabel('Permisos de la aplicación'),onTap:(){key.currentState?.closeEndDrawer();permissions(context);}),ListTile(leading:const Icon(Icons.language,color:green),title:const UmaLabel('Idiomas'),subtitle:Text(s.lang.toUpperCase()),onTap:(){key.currentState?.closeEndDrawer();languages();})];
 return Drawer(width:width,child:SafeArea(child:Column(children:[Padding(padding:const EdgeInsets.symmetric(horizontal:16,vertical:8),child:children.first),Expanded(child:SingleChildScrollView(padding:const EdgeInsets.all(10),child:ListTileTheme(dense:true,minVerticalPadding:3,child:LayoutBuilder(builder:(c,b)=>Wrap(runSpacing:0,children:[for(final w in children.skip(2))if(w is! Divider)SizedBox(width:b.maxWidth,child:w)])))))])));
 }
 void languages(){showDialog<void>(context:context,builder:(c)=>AlertDialog(title:const UmaLabel('Idiomas'),content:SizedBox(width:310,child:Column(mainAxisSize:MainAxisSize.min,children:[for(final x in [('es','Español'),('fr','Français'),('en','English'),('pt','Português'),('zh','中文'),('ar','العربية')])ListTile(title:Text(x.$2),leading:LanguageBadge(x.$1),trailing:s.lang==x.$1?const Icon(Icons.check_circle,color:green):null,onTap:(){s.language(x.$1);Navigator.pop(c);})]))));}
}
class Promo extends StatefulWidget{final List<Obj> items;final void Function(String) tap;final double height;const Promo({super.key,required this.items,required this.tap,required this.height});@override State<Promo> createState()=>_PromoState();}
class _PromoState extends State<Promo>{final p=PageController();Timer? t;int current=0;@override void initState(){super.initState();t=Timer.periodic(const Duration(seconds:6),(_){if(p.hasClients&&widget.items.length>1&&TickerMode.of(context)){p.animateToPage((current+1)%widget.items.length,duration:const Duration(milliseconds:250),curve:Curves.easeOut);}});}@override void dispose(){t?.cancel();p.dispose();super.dispose();}
 @override Widget build(BuildContext c){if(widget.items.isEmpty)return const SizedBox.shrink();return Column(children:[SizedBox(height:widget.height,child:ClipRRect(borderRadius:BorderRadius.circular(16),child:PageView(controller:p,onPageChanged:(i)=>setState(()=>current=i),children:[for(final a in widget.items)Semantics(button:true,label:txt(a['title']),child:InkWell(onTap:()=>widget.tap(txt(a['path'])),child:txt(a['kind'])=='hero'&&!txt(a['image']).endsWith('hero-4.webp')?Container(color:mint,child:Row(children:[Expanded(flex:5,child:assetPicture(txt(a['image']),fit:BoxFit.contain)),Expanded(flex:5,child:Padding(padding:const EdgeInsets.all(14),child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(txt(a['title']),maxLines:4,overflow:TextOverflow.ellipsis,style:const TextStyle(color:navy,fontSize:16,fontWeight:FontWeight.w800)),gap(8),const UmaLabel('Ver anuncio →',style:TextStyle(color:green,fontWeight:FontWeight.w700))])))])):ColoredBox(color:mint,child:assetPicture(txt(a['image']),fit:BoxFit.contain,alignment:Alignment.center)))) ]))),gap(7),Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(tooltip:umaLocalize(c,'Anterior'),onPressed:()=>p.animateToPage((current-1+widget.items.length)%widget.items.length,duration:const Duration(milliseconds:180),curve:Curves.easeOut),icon:const Icon(Icons.chevron_left)),Flexible(child:Wrap(alignment:WrapAlignment.center,children:[for(var i=0;i<widget.items.length;i++)Container(width:current==i?18:7,height:7,margin:const EdgeInsets.all(3),decoration:BoxDecoration(color:current==i?green:green.withAlpha(60),borderRadius:BorderRadius.circular(10)))])),IconButton(tooltip:umaLocalize(c,'Siguiente'),onPressed:()=>p.animateToPage((current+1)%widget.items.length,duration:const Duration(milliseconds:180),curve:Curves.easeOut),icon:const Icon(Icons.chevron_right))])]);}}
class Home extends StatelessWidget{
 final UmaStore s; final void Function(String) route,category,query; final void Function(Listing) detail;
 const Home({super.key,required this.s,required this.route,required this.category,required this.detail,required this.query});
 @override Widget build(BuildContext c)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[

  LayoutBuilder(builder:(c,co){
   final viewport=HomeViewport162.of(c);
   final art=homeArt159(s.squareAds);final desktop=co.maxWidth>=870;
   final populated=s.listings.any(ListingBatches173.eligible);
   final carousel=LatestCarousel(items:s.listings,detail:detail);
   final welcome=WelcomePanel(s:s,route:route,query:query,desktop:desktop);
   if(desktop){
    const gutter=12.0;
    final controls=art.length>1?30.0:0.0;
    final layout=homeLead162(co.maxWidth,viewport,populated:populated,controls:controls);
    final side=layout.side;
    final panelHeight=layout.panel;
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     SizedBox(key:const Key('home-lead160'),
      height:side+controls+(populated?panelHeight+gutter:0.0),
      child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       Expanded(child:populated?carousel:welcome),const SizedBox(width:gutter),
       SizedBox(width:side,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(populated)...[SizedBox(height:panelHeight,child:welcome),gap(gutter)],
        _Rotator(key:const ValueKey('welcome-square159'),s:s,items:art,count:1,
         square:true,route:route,interval:9,flush:true)
       ]))
      ])),gap(10),_startGuide169(c,s),gap(10),InstallOffer171(s),HybridPages(home:s.home),PublicMetrics(s:s),
     if(s.squareAds.isNotEmpty||s.wideAds.isNotEmpty)...[gap(12),CampaignGroups(s:s,route:route)]
    ]);
   }
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     if(populated)...[SizedBox(height:mobileHeroHeight162(co.maxWidth,viewport),child:carousel),gap(10)],InstallOffer171(s),HybridPages(home:s.home),PublicMetrics(s:s),
     if(s.wideAds.isNotEmpty)...[gap(10),_Rotator(key:const ValueKey('panoramas'),s:s,items:s.wideAds,count:1,square:false,route:route)],
     gap(10),welcome,gap(10),_startGuide169(c,s),
     gap(10),Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:460),child:_Rotator(key:const ValueKey('squares'),s:s,items:art,count:1,square:true,route:route,interval:9))),
     gap(8),CompactSocial(s:s)
   ]);
  }),gap(10),const ContactStrip157(),gap(),
  heading('Servicios principales'),gap(8),
  LayoutBuilder(builder:(c,co){
   final n=co.maxWidth>=860?4:co.maxWidth>=590?3:2;
   final options=[(Icons.directions_car_outlined,'Transporte','/transporte/','transport'),(Icons.storefront_outlined,'Directorios','/directorios/','directories'),(Icons.work_outline,'Empleos','/empleos/','jobs'),(Icons.chat_bubble_outline,'Canales y grupos','/comunidad-whatsapp/','community'),(Icons.local_shipping_outlined,'Importación','/importadores/','fleet'),(Icons.video_library_outlined,'Video Stock','/video-stock/','publish'),(Icons.campaign_outlined,'Planes','/planes/','marketing'),(Icons.school_outlined,'Educación','/educacion/','education')];
   final links=[for(final id in s.home.services)options.firstWhere((item)=>item.$4==id)];
   final h=(co.maxWidth/n*.43).clamp(96.0,122.0).toDouble();
   return GridView.builder(gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:n,mainAxisExtent:h,crossAxisSpacing:8,mainAxisSpacing:8),shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:links.length,itemBuilder:(c,i){
    final a=links[i];return PromoTile158(label:a.$2,icon:a.$1,scene:a.$4,height:h,onTap:()=>route(a.$3));
   });
  }),gap(),heading('Anuncios recientes',trailing:TextButton(onPressed:()=>query(''),child:const UmaLabel('Ver todos'))),gap(8),ListingGrid(items:s.listings.take(s.home.recent).toList(),onTap:detail,s:s),
  gap(),heading('Destacados'),gap(8),ListingGrid(items:s.listings.where((x)=>x.raw['featured']==true||x.raw['featured']==1).take(s.home.featured).toList(),onTap:detail,s:s),gap(),heading('Más vistos'),gap(8),ListingGrid(items:(s.listings.where((x)=>(num.tryParse(txt(x.raw['views']))??0)>0).toList()..sort((a,b)=>(num.tryParse(txt(b.raw['views']))??0).compareTo(num.tryParse(txt(a.raw['views']))??0))).take(s.home.viewed).toList(),onTap:detail,s:s),
  gap(),heading('Explora por categoría',trailing:TextButton(onPressed:()=>category(''),child:const UmaLabel('Ver todas'))),gap(8),CategoryTiles(online:s.online,items:s.categories.toList(),onTap:category),
  gap(),heading('Explorar anuncios por sector'),gap(8),
  for(final a in [('Empresas','empresas'),('Pymes','pymes'),('Vehículos','vehiculos'),('Inmobiliaria','inmobiliaria'),('Deporte y ocio','deporte y ocio'),('Servicios','servicios'),('Educación','educacion')])...[
    heading(a.$1,trailing:TextButton(onPressed:()=>query(a.$2),child:const UmaLabel('Ver todos'))),gap(6),
    ListingGrid(items:s.listings.where((l)=>l.matches('',const {'empresas':'32','pymes':'33','vehiculos':'2','inmobiliaria':'12','deporte y ocio':'86','servicios':'63','educacion':'82'}[a.$2]??'')||fold(l.category).contains(a.$2)||(a.$2=='deporte y ocio'&&RegExp(r'deport|gimnas|fitness').hasMatch(fold(l.category)))).take(4).toList(),onTap:detail,s:s),gap(12)
  ],
  gap(),heading('Nuevas tiendas y productos',trailing:TextButton(onPressed:()=>route('/tiendas-productos/'),child:const UmaLabel('Ver todo'))),gap(8),
  ListingGrid(items:s.listings.where((l)=>fold(l.category).contains('tienda')||fold(l.category).contains('producto')).take(6).toList(),onTap:detail,s:s),
  gap(),heading('Vídeos y Stories',trailing:TextButton(onPressed:()=>route('/video-stock/'),child:const UmaLabel('Video Stock'))),gap(8),
  VideoStories(s:s,detail:detail,route:route),
  gap(),heading('Nuevas oportunidades laborales',trailing:TextButton(onPressed:()=>route('/empleos/'),child:const UmaLabel('Ver todo'))),gap(8),
  ListingGrid(items:s.listings.where((l)=>l.matches('','26')).take(6).toList(),onTap:detail,s:s),
  gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[heading('Haz destacar tu anuncio'),gap(8),const UmaLabel('Publica tu producto, servicio o negocio en Un Millón de Anuncios.'),gap(10),FilledButton.icon(onPressed:()=>route('/publicar/'),icon:const Icon(Icons.add_circle_outline),label:const UmaLabel('Publicar mi anuncio')),OutlinedButton.icon(onPressed:()=>route('/planes-publicacion/'),icon:const Icon(Icons.campaign_outlined),label:const UmaLabel('Contratar publicidad'))])),
 ]);}
const socialLinks=[
 (Icons.facebook,'Facebook','https://www.facebook.com/profile.php?id=61594425004016',Color(0xff1877f2)),
 (Icons.camera_alt_outlined,'Instagram','https://www.instagram.com/deanunciosunmillon/',Color(0xffc13584)),
 (Icons.music_note,'TikTok','https://www.tiktok.com/@unmillondeanunciosonline',Color(0xff202020)),
 (Icons.business_center,'LinkedIn','https://www.linkedin.com/in/un-mill%C3%B3n-de-anuncios-42739b431/',Color(0xff0a66c2)),
 (Icons.play_circle_outline,'YouTube','https://www.youtube.com/@Unmill%C3%B3ndeanuncios',Color(0xffc5221f)),
 (Icons.alternate_email,'X','https://x.com/unmillondeanunc',Color(0xff202020)),
 (Icons.chat_outlined,'WhatsApp','https://wa.me/240555777442',Color(0xff08703e))
];
class HeaderAction extends StatelessWidget{
 final String label;final IconData icon;final bool wide;final int count;final String? short;final Widget? custom;final VoidCallback onTap;
 const HeaderAction({super.key,required this.label,required this.icon,required this.wide,required this.onTap,this.count=0,this.short,this.custom});
 @override Widget build(BuildContext c)=>Tooltip(message:umaLocalize(c,label),child:Semantics(button:true,label:umaLocalize(c,label),child:InkWell(onTap:onTap,borderRadius:BorderRadius.circular(9),child:SizedBox(width:wide?null:36,height:40,child:Padding(padding:EdgeInsets.symmetric(horizontal:wide?8:2),child:Row(mainAxisSize:MainAxisSize.min,mainAxisAlignment:MainAxisAlignment.center,children:[Badge(isLabelVisible:count>0,label:Text(count>99?'99+':'$count'),child:custom==null?Icon(icon,color:green,size:wide?22:20):SizedBox(width:23,height:23,child:FittedBox(fit:BoxFit.scaleDown,child:custom!))),if(wide)...[const SizedBox(width:5),UmaLabel(short??label,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w700))]]))))));
}
String languageFlag(String code)=>const {'es':'🇪🇸','fr':'🇫🇷','en':'🇺🇸','pt':'🇵🇹','zh':'🇨🇳','ar':'🇸🇦'}[code]??'🌐';
class WhatsAppMark extends StatelessWidget{
 const WhatsAppMark({super.key});
 @override Widget build(BuildContext c)=>Container(width:25,height:25,decoration:const BoxDecoration(color:Color(0xff25D366),shape:BoxShape.circle),child:const Center(child:FaIcon(FontAwesomeIcons.whatsapp,size:19,color:Colors.white)));
}
class SocialMark extends StatelessWidget{
 final String name;final IconData icon;final Color color;const SocialMark({super.key,required this.name,required this.icon,required this.color});
 @override Widget build(BuildContext c)=>Container(width:27,height:27,decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(7),gradient:name=='Instagram'?const LinearGradient(colors:[Color(0xff833ab4),Color(0xfffd1d1d),Color(0xfffcb045)],begin:Alignment.topLeft,end:Alignment.bottomRight):null),child:Center(child:FaIcon(switch(name){'Facebook'=>FontAwesomeIcons.facebookF,'Instagram'=>FontAwesomeIcons.instagram,'TikTok'=>FontAwesomeIcons.tiktok,'LinkedIn'=>FontAwesomeIcons.linkedinIn,'YouTube'=>FontAwesomeIcons.youtube,'X'=>FontAwesomeIcons.xTwitter,_=>FontAwesomeIcons.link},color:Colors.white,size:16)));
}
class ContactStrip157 extends StatelessWidget{
 const ContactStrip157({super.key});
 @override Widget build(BuildContext c)=>Card(elevation:0,child:ListTile(title:const UmaLabel('Contáctanos por WhatsApp'),subtitle:const UmaLabel('Malabo · Bata · España'),trailing:IconButton(onPressed:()=>showWhatsApp(c),icon:const WhatsAppMark()),onTap:()=>showWhatsApp(c)));
}
Future<void> showWhatsApp(BuildContext c)async{
 final selection=await showModalBottomSheet<String>(context:c,showDragHandle:true,isScrollControlled:true,useSafeArea:true,constraints:const BoxConstraints(maxWidth:500),builder:(d)=>SafeArea(child:ListView(shrinkWrap:true,padding:const EdgeInsets.fromLTRB(18,0,18,18),children:[
  heading('Contáctanos por WhatsApp'),gap(10),
  for(final x in [('Malabo','+240 555 777 442'),('Bata','+240 222 554 541'),('España','+34 631 86 64 73')])
   Card(elevation:0,child:ListTile(leading:const WhatsAppMark(),title:UmaLabel(x.$1),subtitle:Text(x.$2,textDirection:TextDirection.ltr),trailing:const Icon(Icons.arrow_outward,color:green),onTap:()=>Navigator.pop(d,x.$2.replaceAll(RegExp(r'[^0-9]'),'')))),
  const Divider(),ListTile(leading:const Icon(Icons.campaign_outlined,color:green),title:const UmaLabel('Solicitar publicación o publicidad'),subtitle:const UmaLabel('WhatsApp, Google Ads, Meta Ads y más'),onTap:()=>Navigator.pop(d,'promotion'))
 ])));
 if(!c.mounted||selection==null)return;
 if(selection=='promotion'){await showPromotion157(c);return;}
 await openLink(c,Uri.https('wa.me','/$selection'));
}
Future<void> showPromotion157(BuildContext c)async{
 const mode='promotion';
 final name=TextEditingController(),phone=TextEditingController(),message=TextEditingController();final fields=GlobalKey<FormState>();final selected=<String>{};String? payload;
 try{
  if(mode=='promotion'){
   payload=await showDialog<String>(context:c,builder:(d)=>StatefulBuilder(builder:(d,set)=>AlertDialog(title:const UmaLabel('Solicitar publicidad'),content:SingleChildScrollView(child:Form(key:fields,autovalidateMode:AutovalidateMode.onUserInteraction,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    TextFormField(controller:name,maxLength:100,decoration:const InputDecoration(label:UmaLabel('Nombre o empresa')),validator:(v)=>(v??'').trim().isEmpty?umaValidation(d,'Indica tu nombre o empresa'):null),gap(8),
    TextFormField(controller:phone,maxLength:80,decoration:const InputDecoration(label:UmaLabel('Teléfono o correo de contacto')),validator:(v)=>(v??'').trim().isEmpty?umaValidation(d,'Indica cómo podemos contactarte'):null),gap(8),
    TextFormField(controller:message,maxLines:4,maxLength:600,decoration:const InputDecoration(label:UmaLabel('¿Qué deseas promocionar?')),validator:(v)=>(v??'').trim().isEmpty?umaValidation(d,'Describe tu solicitud'):null),gap(8),
    const UmaLabel('¿Dónde quieres promocionarlo?'),Wrap(spacing:6,runSpacing:4,children:[for(final item in ['WhatsApp','Facebook','Instagram','TikTok','Google Ads','Meta Ads','Web UMA','Otras redes'])FilterChip(label:UmaLabel(item),selected:selected.contains(item),onSelected:(v)=>set((){if(v){selected.add(item);}else{selected.remove(item);}}))]),
   ]))),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const UmaLabel('Cancelar')),FilledButton(onPressed:(){if(fields.currentState?.validate()!=true)return;Navigator.pop(d,'Solicitud de publicidad UMA\nNombre/empresa: ${name.text.trim()}\nContacto: ${phone.text.trim()}\nMedios: ${selected.isEmpty?'Consultar':selected.join(', ')}\nDetalles: ${message.text.trim()}');},child:const UmaLabel('Elegir oficina'))])));
  }else{payload='Hola, quiero información sobre Un Millón de Anuncios.';}
  if(payload==null||!c.mounted)return;
  final contact=await showModalBottomSheet<String>(context:c,showDragHandle:true,builder:(d)=>SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:Column(mainAxisSize:MainAxisSize.min,children:[heading('Elige una oficina'),const UmaLabel('WhatsApp preparará el mensaje. Tú decides si lo envías.'),gap(8),for(final x in [('Malabo · +240 555 777 442','240555777442'),('Bata · +240 222 554 541','240222554541'),('España · +34 631 86 64 73','34631866473')])ListTile(leading:const WhatsAppMark(),title:Text(x.$1),onTap:()=>Navigator.pop(d,x.$2))]))));
  if(contact!=null&&c.mounted)await openLink(c,Uri.https('wa.me','/$contact',{'text':payload}));
 }finally{name.dispose();phone.dispose();message.dispose();}
}
class WhatsAppCard extends StatelessWidget{final UmaStore s;const WhatsAppCard({super.key,required this.s});
 @override Widget build(BuildContext c)=>Container(width:double.infinity,padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:mint,borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const UmaLabel('Publica también por WhatsApp',style:TextStyle(color:navy,fontWeight:FontWeight.w800,fontSize:17)),gap(5),const UmaLabel('Envía tu información al equipo de UMA desde Guinea Ecuatorial o el extranjero.',style:TextStyle(color:navy)),gap(10),FilledButton.icon(onPressed:()=>showWhatsApp(c),icon:const WhatsAppMark(),label:const UmaLabel('Contactar por WhatsApp'))
 ]));
}
class CompactSocial extends StatelessWidget{final UmaStore s;const CompactSocial({super.key,required this.s});
 @override Widget build(BuildContext c)=>Card(margin:EdgeInsets.zero,elevation:0,child:Padding(padding:const EdgeInsets.symmetric(horizontal:10,vertical:4),child:LayoutBuilder(builder:(c,b){
   const label=UmaLabel('Nuestras redes sociales',style:TextStyle(fontSize:12,fontWeight:FontWeight.w800));
   if(b.maxWidth<500)return Column(crossAxisAlignment:CrossAxisAlignment.center,children:[label,socialBar157(c)]);
   return Row(children:[label,const SizedBox(width:12),Expanded(child:Align(alignment:AlignmentDirectional.centerEnd,child:socialBar157(c)))]);
 })));
}
IconData catIcon(String id)=>switch(id){'2'=>Icons.directions_car,'12'=>Icons.home_work_outlined,'26'=>Icons.work_outline,'82'=>Icons.school_outlined,'406'=>Icons.local_taxi_outlined,'19'=>Icons.devices,'32'=>Icons.storefront,'70'=>Icons.health_and_safety_outlined,_=>Icons.category_outlined};
class CategoryTiles extends StatelessWidget{
 final List<Obj> items;final void Function(String) onTap;
 final bool online; const CategoryTiles({super.key,required this.items,required this.onTap,this.online=false});
 @override Widget build(BuildContext c)=>LayoutBuilder(builder:(c,co){
  final count=co.maxWidth<560?2:(co.maxWidth/260).floor().clamp(2,5).toInt();
  final height=(co.maxWidth/count*.50).clamp(112.0,152.0).toDouble();
  return GridView.builder(physics:const NeverScrollableScrollPhysics(),shrinkWrap:true,itemCount:items.length,
   gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:count,mainAxisExtent:height,crossAxisSpacing:10,mainAxisSpacing:10),
   itemBuilder:(c,i){
    final a=items[i];final id=txt(a['value']);
    return PromoTile158(label:txt(a['label']),icon:catIcon(id),scene:categoryScene158(a),description:categoryDescription159(categoryScene158(a)),height:height,onTap:()=>onTap(id));
   });
 });
}
class Categories extends StatelessWidget{
 final UmaStore s;final String filter,search;final void Function(String) onFilter;final void Function() onClear;final void Function(Listing) detail;
 const Categories({super.key,required this.s,required this.filter,required this.search,required this.onFilter,required this.onClear,required this.detail});
 @override Widget build(BuildContext c){
  if(comercio170.search)return _Catalog170(this);
  final result=s.listings.where((x)=>x.matches(search,filter)).toList();
  final terms=classicCategoryTerms(s.catalog);
  final selected=filter.isEmpty?null:maybeFirst(s.categories.where((t)=>txt(t['value'])==filter));
  final parentSlug=selected==null?filter:fold(txt(selected['label'])).replaceAll(RegExp(r'[^a-z0-9]+'),'-').replaceAll(RegExp(r'^-|-$'),'');
  final subset=terms.where((t)=>search.isNotEmpty?fold(txt(t['label'])).contains(fold(search)):filter.isNotEmpty?txt(t['parent'])==parentSlug:false).toList();
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   heading('Categorías',subtitle:'Productos, servicios y oportunidades'),gap(),
   if(filter.isEmpty&&search.isEmpty)CategoryTiles(online:s.online,items:s.categories,onTap:onFilter),
   if(filter.isNotEmpty||search.isNotEmpty)OutlinedButton.icon(onPressed:onClear,icon:const Icon(Icons.clear),label:const UmaLabel('Limpiar filtro')),
   if(subset.isNotEmpty)...[gap(),heading('Subcategorías'),gap(7),CategoryTiles(online:s.online,items:subset,onTap:onFilter)],
   if(filter.isEmpty&&search.isEmpty)...[gap(),ExpansionTile(title:UmaLabel('Todas las subcategorías ('+terms.length.toString()+')'),children:[CategoryTiles(online:s.online,items:terms,onTap:onFilter)])],
   gap(),heading(search.isNotEmpty?'Resultados: '+search:'Anuncios disponibles',subtitle:result.length.toString()+' en el catálogo disponible'),gap(8),ListingGrid(items:result,onTap:detail,s:s)
  ]);
 }
}
Widget assetPicture(String path,{double? height,double? width,BoxFit fit=BoxFit.contain,String? semanticLabel,Alignment alignment=Alignment.center})=>validSite(path)?(kIsWeb?browserPicture(path,height:height,width:width,fit:fit,label:semanticLabel,alignment:alignment):CachedNetworkImage(imageUrl:path,height:height,width:width,fit:fit,alignment:alignment,memCacheWidth:900,placeholder:(_,__)=>const ColoredBox(color:mint),errorWidget:(_,__,___)=>const Center(child:Icon(Icons.image_outlined,color:green)))):kIsWeb?browserPicture(path,height:height,width:width,asset:true,fit:fit,label:semanticLabel,alignment:alignment):Image.asset(path,height:height,width:width,fit:fit,semanticLabel:semanticLabel,alignment:alignment);
Widget listingImage(Listing x,{int width=450,String? url}){final u=url??(x.images.isNotEmpty?x.imageUrl(x.images.first):'');if(!validSite(u))return const ColoredBox(color:Color(0xffe3eee7),child:Center(child:Icon(Icons.image_outlined,color:green,size:36)));if(kIsWeb)return Image.network(u,fit:BoxFit.cover,semanticLabel:x.title,
    errorBuilder:(_,__,___)=>browserPicture(u,fit:BoxFit.cover,label:x.title));return CachedNetworkImage(imageUrl:u,fit:BoxFit.cover,memCacheWidth:width,maxWidthDiskCache:900,placeholder:(_,__)=>const ColoredBox(color:Color(0xffe3eee7)),errorWidget:(_,__,___)=>const Center(child:Icon(Icons.image_not_supported_outlined,color:green)));}
String favoriteAction159(bool saved) => saved ? 'Quitar de favoritos' : 'Guardar favorito';
class ListingGrid extends StatelessWidget{final List<Listing> items;final void Function(Listing) onTap;final UmaStore s;const ListingGrid({super.key,required this.items,required this.onTap,required this.s});@override Widget build(BuildContext c){if(items.isEmpty)return empty(s.loading?'Cargando anuncios…':s.online?'No hay anuncios que coincidan.':'No hay anuncios guardados. Conéctate y actualiza.');return LayoutBuilder(builder:(c,co)=>GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:items.length,gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:co.maxWidth>1000?(co.maxWidth/255).floor().clamp(4,10).toInt():co.maxWidth>800?4:co.maxWidth>600?3:2,mainAxisExtent:350,crossAxisSpacing:10,mainAxisSpacing:10),itemBuilder:(c,i){final x=items[i];return Card(elevation:0,margin:EdgeInsets.zero,clipBehavior:Clip.antiAlias,child:InkWell(onTap:()=>onTap(x),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[SizedBox(height:136,width:double.infinity,child:Stack(fit:StackFit.expand,children:[IgnorePointer(child:listingImage(x)),if(!x.transportService)Positioned(top:5,right:5,child:IconButton.filledTonal(tooltip:umaLocalize(c,favoriteAction159(s.favorites.contains(x.id))),onPressed:()=>s.favorite(x.id),icon:Icon(s.favorites.contains(x.id)?Icons.favorite:Icons.favorite_border,color:green)))])),Expanded(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[UmaLabel(x.price,style:const TextStyle(color:green,fontWeight:FontWeight.w800,fontSize:15),maxLines:1,overflow:TextOverflow.ellipsis),gap(3),Text(x.title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),gap(4),Text(x.excerpt.isNotEmpty?x.excerpt:x.description,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12)),const Spacer(),Text(x.city.isEmpty?'Ubicación no indicada':x.city,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12,color:green)),Text(clean(x.author['name']),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11)),Text(txt(x.raw['published_at']??x.raw['created_at']).split('T').first,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11))])))])));}));}}
/// Account membership is optimistic. The total belongs to the public listing,
/// not to the account ledger, so never count the user's ids or add a local delta.
class FavoriteTotal159 extends StatefulWidget {
  final UmaStore store;
  final Listing listing;
  const FavoriteTotal159({super.key, required this.store, required this.listing});

  @override
  State<FavoriteTotal159> createState() => _FavoriteTotal159State();
}

class _FavoriteTotal159State extends State<FavoriteTotal159> {
  (String, int)? _session;
  bool _selected = false, _dirty = false;
  int _version = 0;
  int? _total;
  Timer? _retry;

  static int? _parse(dynamic raw) {
    final value = txt(raw);
    if (!RegExp(r'^\d{1,15}$').hasMatch(value)) return null;
    return int.tryParse(value);
  }

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_observe);
    _observe();
  }

  @override
  void didUpdateWidget(FavoriteTotal159 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store || oldWidget.listing.id != widget.listing.id) {
      oldWidget.store.removeListener(_observe);
      _invalidate();
      _session = null;
      _total = null;
      widget.store.addListener(_observe);
      _observe();
    }
  }

  void _invalidate() {
    _version++;
    _retry?.cancel();
    _retry = null;
  }

  @override
  void dispose() {
    widget.store.removeListener(_observe);
    _invalidate();
    super.dispose();
  }

  void _observe() {
    final s = widget.store;
    final account = s.account;
    final owner = stringOf(account.profile['id']);
    final id = widget.listing.id;
    if (widget.listing.transportService || !account.favoritesKnown || !FavoriteLedger.validId(id) ||
        !FavoriteLedger.validId(owner)) {
      _invalidate();
      _session = null;
      _dirty = false;
      return;
    }
    final current = (owner, account.sessionRevision);
    final selected = account.remoteFavorites.contains(id);
    if (current != _session) {
      _invalidate();
      _session = current;
      // A restored operation may already be visible when opening the listing.
      _dirty = account.favoritePending > 0;
    } else if (selected != _selected) {
      _invalidate();
      _dirty = true;
    }
    _selected = selected;
    // Both an accepted operation and a revision conflict drain the queue.
    // Either outcome requires a fresh server value, with no optimistic math.
    if (!_dirty || account.favoritePending != 0 || !s.online || s.background) return;
    _dirty = false;
    unawaited(_read(_version, current, id));
  }

  Future<void> _read(int version, (String, int) session, String id, {bool retry = true}) async {
    final s = widget.store;
    bool valid() => mounted && version == _version &&
        s.account.sameSession(session.$2, session.$1) && s.account.favoritesKnown;
    if (!valid()) return;
    if (s.background || !s.online || s.account.favoritePending > 0) {
      _dirty = true;
      return;
    }
    final before = _total ?? _parse(widget.listing.raw['favorites']);
    try {
      final response = await s.api.get('/wp-json/uma/v1/listings/$id',
          query: {'_uma_refresh': DateTime.now().millisecondsSinceEpoch.toString()});
      if (!valid()) return;
      final listing = Listing(obj(response['data']));
      if (listing.id != id || !listing.live || listing.transportService) return;
      final next = _parse(listing.raw['favorites']);
      if (next == null) return;
      if (_total != next) setState(() => _total = next);
      if (next != before) return;
    } catch (_) {
      // Preserve the last confirmed total if the endpoint is unavailable.
    }
    // A cache or aggregate update can trail an acknowledgement. Retry once,
    // without repeating a write or polling unrelated store changes.
    if (retry && valid()) {
      _retry = Timer(const Duration(seconds: 2),
          () => unawaited(_read(version, session, id, retry: false)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _total ?? _parse(widget.listing.raw['favorites']);
    if (total == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text('${umaLocalize(context, 'Favoritos')}: $total'),
    );
  }
}

class Detail extends StatefulWidget{
 final UmaStore s;final Listing item;const Detail({super.key,required this.s,required this.item});
 @override State<Detail> createState()=>_DetailState();
}
class _DetailState extends State<Detail>{
 Listing? fresh;bool busy=true,withdrawn=false;int serial=0;
 late final List<Listing> initialCatalog;
 @override void initState(){super.initState();initialCatalog=widget.s.listings;unawaited(seenListing157(widget.s,widget.item));unawaited(load());}
 Future<void> load()async{
  final id=widget.item.id;if(!RegExp(r'^\d+$').hasMatch(id)){busy=false;return;}
  final n=++serial;if(mounted)setState(()=>busy=true);
  Future<void> section(String endpoint,void Function(Obj) accept,{Map<String,String>? query})async{
   try{final data=await widget.s.api.get('/wp-json/uma/v1/$endpoint',query:query);if(mounted&&n==serial)setState(()=>accept(obj(data['data'])));}
   on UmaHttpFailure171 catch(e){
    if(mounted&&n==serial&&const {403,404,410}.contains(e.code))setState(()=>withdrawn=true);
   }catch(_){}
  }
  if(widget.item.transportService){
   try{final r=await widget.s.api.get('/wp-json/uma-flutter/v1/transport/services/$id');final l=Listing(obj(r['data']));if(mounted&&n==serial&&l.id==id&&l.transportService)setState((){withdrawn=!l.live;if(l.live)fresh=l;});}catch(_){}
   if(mounted&&n==serial)setState(()=>busy=false);return;
  }
  await Future.wait([
   section('listings/$id',(d){final l=Listing(d);if(l.id==id){withdrawn=!l.live;if(l.live)fresh=l;}}),



  ]);
  if(mounted&&n==serial)setState(()=>busy=false);
 }
 Future<void> share(BuildContext c,String url)async{
  if(!validSite(url))return;
  try{await Share.share(url);}catch(_){await Clipboard.setData(ClipboardData(text:url));if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:UmaLabel('Enlace copiado para compartir')));}
 }
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:widget.s,builder:(c,_){
  final s=widget.s;final match=maybeFirst(s.allListings.where((l)=>l.id==widget.item.id));
  if(withdrawn||((widget.item.transportService?s.transportAvailable:s.online)&&match==null&&fresh?.live!=true&&!busy))return Scaffold(body:const Center(child:UmaLabel('Este anuncio ya no está disponible.')));
  // A previous detail response cannot bring back a photo removed by the
  // latest feed, even if that response arrived after synchronization.
  final updated=!widget.item.transportService&&!identical(initialCatalog,s.listings);
  if(updated&&match==null&&s.online)return Scaffold(body:const Center(child:UmaLabel('Este anuncio ya no está disponible.')));
  final x=((updated?match:fresh)??match??widget.item).withCover173(widget.item.cover173);
  if(widget.item.cover173!=null&&(!x.live||match!=null&&!match.live))return Scaffold(body:const Center(child:UmaLabel('Este anuncio ya no está disponible.')));
  final contact=x.contact;final wa=txt(contact['whatsapp']).replaceAll(RegExp(r'[^0-9]'),'');final phone=txt(contact['phone']).replaceAll(RegExp(r'[^0-9+]'),'');final email=txt(contact['email']);final showLocation=x.location['public']!=false&&x.location['visible']!=false&&x.raw['show_location']!=false;final directions=showLocation?listingDirections(x):null;
  final names=[clean(contact['name']),clean(x.author['name'])].where((a)=>a.isNotEmpty).toSet().join(' · ');

  final related=s.related(x);
  final author=txt(x.author['id']);
  final others=author.isEmpty||author=='0'?<Listing>[]:s.allListings.where((l)=>l.live&&l.id!=x.id&&txt(l.author['id'])==author&&!related.any((r)=>r.id==l.id)).take(8).toList();
  final gallery=ListingGallery157(key:ValueKey((x.id,x.images.map(x.imageUrl).join('|'),x.videos.map((v)=>v['url']).join('|'))),item:x);
  final details=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    heading(x.title),if(x.transportService&&clean(x.raw['vehicle']).isNotEmpty)Text(clean(x.raw['vehicle'])),if(x.transportService)for(final k in ['service_kind','service_zone','schedule'])if(clean(x.raw[k]).isNotEmpty)Text(clean(x.raw[k])),if(x.transportService&&clean(x.raw['availability']).isNotEmpty)Text(clean(x.raw['availability'])),gap(6),Text(jobPrice(x,obj(widget.item.raw['job'])),style:const TextStyle(fontWeight:FontWeight.w800,color:green,fontSize:27)),
    Wrap(spacing:7,runSpacing:5,children:[Chip(avatar:Icon(x.live?Icons.check_circle:Icons.info_outline,color:green,size:18),label:UmaLabel(x.live?'Publicado':'No disponible')),if(x.raw['featured']==true)const Chip(label:UmaLabel('Destacado')),if(x.raw['negotiable']==true)const Chip(label:UmaLabel('Negociable'))]),
    if(!s.online)const UmaLabel('Copia guardada. Comprueba la vigencia al conectarte.'),
    gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Descripción'),gap(8),SelectableText(x.description.isNotEmpty?x.description:umaLocalize(c,'El anunciante no indicó descripción.'))])),
    gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Información del anunciante'),gap(8),Text(names.isEmpty?umaLocalize(c,'No se indicó el nombre del anunciante.'):names,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
     if(x.author['verified']==true)const Chip(avatar:Icon(Icons.verified,color:green),label:UmaLabel('Verificado')),if(txt(x.author['registered_at']).isNotEmpty)UmaLabel('Miembro desde: ${txt(x.author['registered_at']).split('T').first}'),
     if(phone.length>=6)SelectableText('${umaLocalize(c,'Teléfono')}: $phone'),if(RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email))SelectableText('${umaLocalize(c,'Correo')}: $email'),
     gap(10),Wrap(spacing:8,runSpacing:8,children:[if(phone.length>=6)FilledButton.icon(onPressed:()=>openLink(c,Uri(scheme:'tel',path:phone)),icon:const Icon(Icons.call),label:const UmaLabel('Llamar')),if(wa.length>=6)FilledButton.icon(onPressed:()=>openLink(c,Uri.https('wa.me','/$wa',{'text':'Hola. Me interesa tu anuncio: ${x.title}\n${x.url}'})),icon:const Icon(Icons.chat),label:const UmaLabel('Enviar mensaje por WhatsApp')),if(RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email))FilledButton.icon(onPressed:()=>openLink(c,Uri(scheme:'mailto',path:email,queryParameters:{'subject':x.title})),icon:const Icon(Icons.email_outlined),label:const UmaLabel('Enviar correo'))]) ])),
    gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Información del anuncio'),gap(8),
     for(final row in [('Categoría',x.category),('Subcategoría',clean(x.raw['subcategory_name'])),if(showLocation)('Ubicación',[x.city,x.country,clean(x.location['region']),clean(x.location['address'])].where((a)=>a.isNotEmpty).toSet().join(' · ')),('Publicado',txt(x.raw['created_at']).isEmpty?txt(x.raw['published_at']??x.raw['published_relative']):'${txt(x.raw['created_at']).replaceFirst('T',' ').split('+').first} · ${txt(x.raw['published_relative'])}'),('Publicado por',clean(x.author['name'])),('Estado',clean(x.raw['condition'])),('Tipo de anuncio',clean(x.raw['ad_type'])),('Visitas',txt(x.raw['views']))])if(row.$2.isNotEmpty)Padding(padding:const EdgeInsets.only(bottom:7),child:Text('${umaLocalize(c,row.$1)}: ${row.$2}')),
     FavoriteTotal159(key: ValueKey((x.id, serial)), store: s, listing: x),

    ])),
    gap(),Wrap(spacing:8,runSpacing:8,children:[if(comercio170.compare)compareButton170(c,s,x),if(!x.transportService)FilledButton.icon(onPressed:()=>s.favorite(x.id),icon:Icon(s.favorites.contains(x.id)?Icons.favorite:Icons.favorite_border),label:UmaLabel(favoriteAction159(s.favorites.contains(x.id)))),OutlinedButton.icon(onPressed:()=>share(c,x.url),icon:const Icon(Icons.share),label:const UmaLabel('Compartir')),OutlinedButton.icon(onPressed:()async{await Clipboard.setData(ClipboardData(text:x.url));if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:UmaLabel('Enlace copiado')));},icon:const Icon(Icons.copy),label:const UmaLabel('Copiar enlace'))]),
    gap(),if(x.transportService)FilledButton.icon(onPressed:()=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>TransportRequestPage(s:widget.s,category:serviceRequestCategory(x),transportId:int.tryParse(x.id)??0,origin:clean(obj(x.raw['route'])['origin']),destination:clean(obj(x.raw['route'])['destination'])))),icon:const Icon(Icons.assignment_outlined),label:const UmaLabel('Solicitar este transporte')),


  ]);
  return Scaffold(body:SafeArea(child:RefreshIndicator(onRefresh:()async{await s.refresh(force:true);if(mounted)await load();},child:ListView(padding:EdgeInsets.zero,physics:const AlwaysScrollableScrollPhysics(),children:[Padding(padding:const EdgeInsets.fromLTRB(14,14,14,24),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1660),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(busy)const LinearProgressIndicator(),
    LayoutBuilder(builder:(c,co)=>co.maxWidth>=890?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(flex:59,child:gallery),const SizedBox(width:24),Expanded(flex:41,child:details)
    ]):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[gallery,gap(),details])),
    if(obj(widget.item.raw['job']).isNotEmpty)...[gap(),JobFacts(job:obj(widget.item.raw['job']))],

    if(directions!=null)...[gap(),Align(alignment:AlignmentDirectional.centerStart,child:FilledButton.icon(onPressed:()=>openLink(c,directions),icon:const Icon(Icons.directions),label:const UmaLabel('Cómo llegar · Google Maps')))],
    if(!x.transportService)...[gap(),ListingReactions(s:s,listingId:x.id,refresh:serial)],
    gap(),Align(alignment:AlignmentDirectional.centerStart,child:OutlinedButton.icon(onPressed:()=>openLink(c,Uri(scheme:'mailto',path:'info@unmillondeanuncios.online',queryParameters:{'subject':umaLocalize(c,'Denunciar publicación'),'body':x.url})),icon:const Icon(Icons.flag_outlined),label:const UmaLabel('Denunciar publicación'))),
    if(related.isNotEmpty)...[gap(),heading('Anuncios relacionados'),gap(8),ListingGrid(items:related,onTap:(l)=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>Detail(s:s,item:l))),s:s)],
    if(others.isNotEmpty)...[gap(),heading('Más del anunciante'),gap(8),ListingGrid(items:others,onTap:(l)=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>Detail(s:s,item:l))),s:s)],
  ])))),UmaFooter(route:(p)=>openSite(c,p))]))));
 });
}

class ListingGallery157 extends StatefulWidget{
 final Listing item;
 const ListingGallery157({super.key,required this.item});
 @override State<ListingGallery157> createState()=>_Gallery157State();
}
class _Gallery157State extends State<ListingGallery157>{
 final pager=PageController();
 final thumbs=ScrollController();
 int index=0;
 @override void dispose(){pager.dispose();thumbs.dispose();super.dispose();}
 Future<void> enlarge(String url)async{
  final photos=widget.item.images.map(widget.item.imageUrl).toList();
  final start=photos.indexOf(url);
  if(start<0)return;
  int current=start;
  await showDialog<void>(context:context,builder:(c)=>StatefulBuilder(builder:(c,paint){
   void go(int by){
    final next=current+by;
    if(next>=0&&next<photos.length)paint(()=>current=next);
   }
   final labels=MaterialLocalizations.of(c);
   return Dialog.fullscreen(backgroundColor:Colors.black,child:SafeArea(child:CallbackShortcuts(
    bindings:<ShortcutActivator,VoidCallback>{
     const SingleActivator(LogicalKeyboardKey.arrowLeft):()=>go(-1),
     const SingleActivator(LogicalKeyboardKey.arrowRight):()=>go(1),
    },child:Focus(autofocus:true,child:Stack(fit:StackFit.expand,children:[
     InteractiveViewer(key:ValueKey(current),maxScale:6,child:Semantics(
      label:'${widget.item.title} · ${current+1} / ${photos.length}',image:true,child:IgnorePointer(child:SharpPhoto(url:photos[current])))),
     Align(alignment:AlignmentDirectional.topEnd,child:IconButton.filled(tooltip:labels.closeButtonTooltip,onPressed:()=>Navigator.pop(c),icon:const Icon(Icons.close))),
     if(photos.length>1)Align(alignment:Alignment.bottomCenter,child:Material(color:Colors.black87,borderRadius:BorderRadius.circular(24),child:Row(
      mainAxisSize:MainAxisSize.min,children:[
       IconButton(tooltip:labels.previousPageTooltip,disabledColor:Colors.white38,color:Colors.white,onPressed:current>0?()=>go(-1):null,icon:const Icon(Icons.chevron_left)),
       Text('${current+1} / ${photos.length}',style:const TextStyle(color:Colors.white)),
       IconButton(tooltip:labels.nextPageTooltip,disabledColor:Colors.white38,color:Colors.white,onPressed:current+1<photos.length?()=>go(1):null,icon:const Icon(Icons.chevron_right))
     ]))),
    ]))
   )));
  }));
  if(mounted&&pager.hasClients&&current!=start)pager.jumpToPage(current);
 }
 @override Widget build(BuildContext c){
  final x=widget.item;
  final photos=x.images.map(x.imageUrl).toList();
  final media=[...photos,...x.videos.map((v)=>txt(v['url'])).where(validSite)];
  final n=media.length;
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   LayoutBuilder(builder:(c,co)=>SizedBox(height:co.maxWidth.clamp(190.0,706.0).toDouble(),child:ClipRRect(borderRadius:BorderRadius.circular(18),child:Stack(fit:StackFit.expand,children:[
    if(n==0)listingImage(x)else PageView.builder(controller:pager,itemCount:n,onPageChanged:(i){
     setState(()=>index=i);
     if(thumbs.hasClients)thumbs.animateTo((i*80.0-thumbs.position.viewportDimension/2+40).clamp(0.0,thumbs.position.maxScrollExtent).toDouble(),duration:const Duration(milliseconds:180),curve:Curves.easeOut);
    },itemBuilder:(c,i)=>i>=photos.length?(index==i?_Clip157(url:media[i]):const ColoredBox(color:Colors.black)):GestureDetector(behavior:HitTestBehavior.opaque,onTap:()=>enlarge(media[i]),child:IgnorePointer(child:SharpPhoto(url:media[i])))),
    if(n>0)PositionedDirectional(top:10,start:10,child:Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:Color(0xa6000000),borderRadius:BorderRadius.circular(12)),child:Row(children:[
      const Icon(Icons.photo_library_outlined,size:17,color:Colors.white),Text(' ${photos.length}   ',style:const TextStyle(color:Colors.white)),
      if(n>photos.length)...[const Icon(Icons.videocam_outlined,size:17,color:Colors.white),Text(' ${n-photos.length}  ',style:const TextStyle(color:Colors.white))],
      Text('·  ${index+1}/$n',style:const TextStyle(color:Colors.white))
    ]))),
    if(index<photos.length)PositionedDirectional(top:6,end:6,child:IconButton.filled(tooltip:umaLocalize(c,'Ampliar imagen'),icon:const Icon(Icons.fullscreen),onPressed:()=>enlarge(media[index]))),
    if(n>1)for(final dir in [-1,1])Align(alignment:dir<0?AlignmentDirectional.centerStart:AlignmentDirectional.centerEnd,child:IconButton.filled(tooltip:umaLocalize(c,dir<0?'Anterior':'Siguiente'),icon:Icon(dir<0?Icons.chevron_left:Icons.chevron_right),onPressed:()=>pager.jumpToPage((index+dir)%n)))
   ])))),
   if(n>1)...[gap(10),SizedBox(height:76,child:ListView.builder(controller:thumbs,scrollDirection:Axis.horizontal,itemCount:n,itemExtent:80,itemBuilder:(c,i)=>Padding(padding:const EdgeInsetsDirectional.only(end:5),child:InkWell(onTap:()=>pager.jumpToPage(i),child:Container(padding:const EdgeInsets.all(3),decoration:BoxDecoration(border:Border.all(color:index==i?green:Colors.black12,width:2),borderRadius:BorderRadius.circular(12)),child:ClipRRect(borderRadius:BorderRadius.circular(8),child:IgnorePointer(child:i<photos.length?listingImage(x,width:164,url:media[i]):const Icon(Icons.play_circle,size:35,color:green))))))))]
  ]);
 }
}
class _Clip157 extends StatefulWidget{
 final String url;
 const _Clip157({required this.url});
 @override State<_Clip157> createState()=>_Clip157State();
}
class _Clip157State extends State<_Clip157>{
 VideoPlayerController? video;
 bool failed=false;
 @override void dispose(){video?.dispose();super.dispose();}
 Future<void> play()async{
  if(failed||(!kIsWeb&&defaultTargetPlatform!=TargetPlatform.android&&defaultTargetPlatform!=TargetPlatform.iOS&&defaultTargetPlatform!=TargetPlatform.macOS)){await openLink(context,Uri.parse(widget.url));return;}
  final v=VideoPlayerController.networkUrl(Uri.parse(widget.url));setState(()=>video=v);
  try{await v.initialize().timeout(const Duration(seconds:16));if(mounted){setState((){});await v.play();}}
  catch(_){if(mounted){setState((){failed=true;video=null;});await v.dispose();}}
 }
 @override Widget build(BuildContext c){
  final v=video;
  if(v==null)return Center(child:FilledButton.icon(icon:const Icon(Icons.play_circle_outline),label:const UmaLabel('Reproducir vídeo'),onPressed:play));
  if(!v.value.isInitialized)return const Center(child:CircularProgressIndicator());
  return ColoredBox(color:Colors.black,child:Column(children:[
   Expanded(child:Center(child:AspectRatio(aspectRatio:v.value.aspectRatio,child:VideoPlayer(v)))),
   Row(children:[
    ValueListenableBuilder<VideoPlayerValue>(valueListenable:v,builder:(c,state,_)=>IconButton(color:Colors.white,onPressed:state.isPlaying?v.pause:v.play,icon:Icon(state.isPlaying?Icons.pause:Icons.play_arrow))),
    Expanded(child:VideoProgressIndicator(v,allowScrubbing:true,padding:const EdgeInsets.symmetric(vertical:18))),
    IconButton(color:Colors.white,onPressed:()async{await v.pause();if(c.mounted)await openLink(c,Uri.parse(widget.url));},icon:const Icon(Icons.open_in_new))
   ])
  ]));
 }
}
class Services extends StatelessWidget{
 final UmaStore s;final String title,intro;final List<(String,String)> routes;final void Function(String) route;
 const Services({super.key,required this.s,required this.title,this.intro='',required this.routes,required this.route});
 @override Widget build(BuildContext c)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 heading(title,subtitle:intro.isEmpty?null:intro),gap(12),
 LayoutBuilder(builder:(c,b){final columns=b.maxWidth>=800?3:b.maxWidth>=360?2:1;return Wrap(spacing:9,runSpacing:9,children:[for(final a in routes)if(permittedRoute(a.$1))SizedBox(width:(b.maxWidth-9*(columns-1))/columns,child:PromoTile158(label:a.$2,icon:switch(a.$1){
  '/registrar-conductor-transporte/'=>Icons.person_outline,
  '/registrar-empresa-transporte/'=>Icons.business_outlined,
  '/vincular-transporte/'||'/publicar-transporte/'=>Icons.directions_car_outlined,
  '/crear-directorio/'=>Icons.storefront_outlined,
  _=>Icons.arrow_forward
 },scene:switch(a.$1){
  '/registrar-conductor-transporte/'=>'transport',
  '/registrar-empresa-transporte/'=>'fleet',
  '/vincular-transporte/'||'/publicar-transporte/'=>'vehicles',
  '/crear-directorio/'=>'directories',
  _=>categoryScene158({'label':a.$2})
 },height:130,description:serviceDescription159(a.$1),onTap:()=>route(a.$1)))]);})
 ]);
}

class TransportRoutes extends StatefulWidget {
 final UmaStore s;const TransportRoutes({super.key,required this.s});
 @override State<TransportRoutes> createState()=>_TransportRoutesState();
}
class _TransportRoutesState extends State<TransportRoutes> {
 List<Obj> routes=[];bool busy=false,failed=false;String filter='';
 @override void initState(){super.initState();unawaited(load());}
 Future<void> load()async{
  if(busy)return;setState(()=>busy=true);
  try{final r=await widget.s.api.get('/wp-json/uma/v2/transport/routes');
   final raw=r['items']??r['routes']??obj(r['data'])['items']??r['data'];
   if(raw is! List)throw const FormatException('Rutas no válidas');
   if(mounted)setState((){routes=objs(raw);failed=false;});
  }catch(_){if(mounted)setState(()=>failed=true);}finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext c)=>panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  heading('Rutas y horarios',trailing:IconButton(tooltip:umaLocalize(c,'Actualizar rutas'),onPressed:busy?null:load,icon:const Icon(Icons.refresh))),
  if(busy)const LinearProgressIndicator(),
  if(failed)const UmaLabel('No se pudieron cargar las rutas. Vuelve a actualizar cuando tengas conexión.'),
  if(!busy&&!failed&&routes.isEmpty)const UmaLabel('No hay rutas publicadas en este momento.'),
  if(routes.isNotEmpty)...[gap(8),TextField(onChanged:(v)=>setState(()=>filter=v),decoration:const InputDecoration(label:UmaLabel('Filtrar por origen, destino o nombre'),prefixIcon:Icon(Icons.search))),
   for(final row in routes.where((r)=>fold(r.values.map(txt).join(' ')).contains(fold(filter))).take(50))Padding(padding:const EdgeInsets.symmetric(vertical:6),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Text(clean(row['title']??row['name']??'Ruta de transporte'),style:const TextStyle(fontWeight:FontWeight.w800)),
    if(txt(row['origin']).isNotEmpty||txt(row['destination']).isNotEmpty)Text('${clean(row['origin'])} → ${clean(row['destination'])}'),
    if(txt(row['schedule']??row['hours']).isNotEmpty)UmaLabel('Horario: ${clean(row['schedule']??row['hours'])}'),
    if(txt(row['description']).isNotEmpty)Text(clean(row['description'])),
   ])))]
 ]));
}

bool validDraftCategory(List<Obj> tree,Obj values){
 final parent=txt(values['category_id']),child=txt(values['subcategory_id']);
 return validRecordId(parent)&&tree.any((item)=>txt(item['id'])==parent)&&(child.isEmpty||validCategoryPair(tree,parent,child));
}

// Track only mounted forms. The shell checks this before switching sections.
final _openEditors157=<Future<bool> Function()>[];
Future<bool> umaLeaveForm157()async{
 for(final ask in _openEditors157.reversed.toList()){
  if(!await ask())return false;
 }
 return true;
}
mixin _DraftGuard157<T extends StatefulWidget> on State<T>{
 bool get working;
 bool get modified;
 bool _allowExit=false,_asking=false;
 bool get _blocked=>working||(!_allowExit&&modified);
 @override void initState(){super.initState();_openEditors157.add(confirmExit);}
 @override void dispose(){_openEditors157.remove(confirmExit);super.dispose();}
 Future<bool> confirmExit()async{
  if(!mounted||!_blocked)return true;
  if(working||_asking)return false;
  _asking=true;
  try{
   final leave=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
    title:const UmaLabel('¿Salir del formulario?'),
    content:const UmaLabel('Se perderán los cambios sin guardar y los archivos seleccionados.'),
    actions:[
     TextButton(onPressed:()=>Navigator.pop(c,false),child:const UmaLabel('Seguir editando')),
     FilledButton(onPressed:()=>Navigator.pop(c,true),child:const UmaLabel('Salir'))
    ]));
   if(!mounted||leave!=true||working)return false;
   setState(()=>_allowExit=true);
   await WidgetsBinding.instance.endOfFrame;
   return mounted;
  }finally{_asking=false;}
 }
 Widget guard157(Widget child)=>PopScope<Object?>(canPop:!_blocked,onPopInvokedWithResult:(didPop,result)async{
  if(didPop||!mounted)return;
  final route=ModalRoute.of(context);
  if(await confirmExit()&&mounted&&route?.isCurrent==true)Navigator.of(context).pop(result);
 },child:child);
 void changed157(){if(mounted)setState(()=>_allowExit=false);}
}
Widget _fields157(List<Widget> children,{Set<int> full=const {}})=>LayoutBuilder(builder:(c,co){
 final two=co.maxWidth>=680;
 return Wrap(spacing:16,runSpacing:10,children:[
  for(int i=0;i<children.length;i++)SizedBox(width:two&&!full.contains(i)?(co.maxWidth-16)/2:co.maxWidth,child:children[i])
 ]);
});
class Publication extends StatefulWidget{final UmaStore s;final String initialCategory;final ShareDraft159? shared;const Publication({super.key,required this.s,this.shared,this.initialCategory=''});@override State<Publication> createState()=>_PublicationState();}
class _PublicationState extends State<Publication> with _DraftGuard157<Publication>{
 @override bool get working=>saving;
 @override bool get modified=>attachments.values.any((a)=>a.isNotEmpty)||!mapEquals(values,widget.s.draft);
 final form=GlobalKey<FormState>();late Obj values;final Map<String,List<MediaAttachment>> attachments={};bool saving=false;String status='';@override void initState(){super.initState();values=widget.shared==null?Map.of(widget.s.draft):<String,dynamic>{};widget.shared?.fillAd(values,attachments);if(widget.initialCategory.isNotEmpty&&values.isEmpty){values['category_id']=widget.initialCategory;}unawaited(loadCategories());}
 List<Obj> tree=[];
 Future<void> loadCategories()async{
  const name='uma.categories.v156';tree=publicationTree(widget.s.catalog);
  try{final cached=widget.s.prefs.getString(name);if(cached!=null){final saved=objs(jsonDecode(cached));if(saved.isNotEmpty)tree=saved;}}catch(_){}
  try{final data=await widget.s.api.get('/wp-json/uma-flutter/v1/publication/categories');final list=objs(data['items']);if(!mounted||list.isEmpty)return;setState(()=>tree=list);await widget.s.prefs.setString(name,jsonEncode(list));}catch(_){}
 }
 
 Future<void> save()async{if(saving)return;setState(()=>saving=true);form.currentState?.save();try{if(widget.shared!=null&&(!await confirmDraft159(context,widget.s)||!mounted))return;await widget.s.saveDraft(values);if(mounted)setState(()=>status='Borrador guardado localmente. No enviado al servidor.');}catch(_){if(mounted)setState(()=>status='El almacenamiento protegido no está disponible. Conserva el formulario abierto.');}finally{if(mounted)setState(()=>saving=false);}}
 Future<void> send() async {
  if(saving||form.currentState?.validate()!=true)return;
  if(!widget.s.account.connected){setState(()=>status='Conecta tu cuenta desde Mi cuenta.');return;}
  if(!validDraftCategory(tree,values)){setState(()=>status='Comprueba la categoría y la subcategoría antes de enviar.');return;}
   form.currentState?.save();
  for(final f in objs(widget.s.catalog['publicationForm'])){
   if(f['required']!=true)continue;
   final n=txt(f['name']),type=txt(f['type']);
   final ok=type=='file'?(attachments[n]?.isNotEmpty??false):type=='checkbox'?values[n]==true:txt(values[n]).isNotEmpty;
   if(!ok){setState(()=>status='Completa: ${txt(f['label'])}');return;}
  }
  final submittingOwner=txt(widget.s.account.profile['id']),signIn=widget.s.account.sessionRevision;final confirmed=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const UmaLabel('Enviar anuncio a UMA'),content:const UmaLabel('Se enviará al servidor con tu cuenta y se aplicará la moderación y las condiciones vigentes.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const UmaLabel('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const UmaLabel('Enviar'))]));
  if(confirmed!=true||!mounted||!widget.s.account.sameSession(signIn,submittingOwner))return;
  if(!validDraftCategory(tree,values)){setState(()=>status='Comprueba la categoría y la subcategoría antes de enviar.');return;}
  setState(()=>saving=true);
  try{
   final fields=<String,dynamic>{};
   for(final f in objs(widget.s.catalog['publicationForm'])){final n=txt(f['name']);if(txt(f['type'])=='file'||!values.containsKey(n))continue;final v=values[n];if(v is bool){if(v)fields[n]='1';}else if(v is String||v is num){fields[n]=v;}}
   if(widget.shared!=null&&(!await confirmDraft159(context,widget.s)||!mounted))return;await widget.s.saveDraft(values);
   if(!mounted||!widget.s.account.sameSession(signIn,submittingOwner))return;
   if(!validDraftCategory(tree,fields)){setState(()=>status='Comprueba la categoría y la subcategoría antes de enviar.');return;}
   final r=await widget.s.account.submit(fields,attachments);
   if(!mounted||!widget.s.account.sameSession(signIn,submittingOwner))return;
   if(mounted)setState(()=>status='Estado del servidor: ${txt(r['state'])}. ${clean(r['message'])}');
   await widget.s.account.refresh();
  }catch(_){if(mounted)setState(()=>status='No se confirmó el envío. Consulta el recibo antes de repetir. Tu borrador permanece guardado.');}
  finally{if(mounted)setState(()=>saving=false);}
 }
 Widget field(Obj f){final n=txt(f['name']),label=txt(f['label']),type=txt(f['type']);if(type=='select'){final isChild=n=='subcategory_id',isParent=n=='category_id';
 final current=maybeFirst(tree.where((t)=>txt(t['id'])==txt(values['category_id'])));
 final rows=isChild?objs(current?['children']):tree;
 final options=(isChild||isParent)&&tree.isNotEmpty?[for(final r in rows){'value':txt(r['id']),'label':clean(r['name'])}]:objs(f['options']);
 if(isChild&&!options.any((o)=>txt(o['value']).isNotEmpty)){return ListTile(contentPadding:EdgeInsets.zero,title:UmaLabel(label),subtitle:UmaLabel(tree.isEmpty?'No se pudieron cargar las subcategorías.':current==null?'Selecciona primero una categoría':'Sin subcategorías'),trailing:tree.isEmpty?IconButton(onPressed:loadCategories,icon:const Icon(Icons.refresh)):null);}
 if(options.isEmpty)return TextFormField(autovalidateMode:AutovalidateMode.onUserInteraction,validator:(v){final error=umaFieldError(f,v??'');return error==null?null:umaLocalize(context,error);},initialValue:txt(values[n]),decoration:InputDecoration(label:UmaLabel(label),suffixText:f['required']==true?'*':null),onChanged:(v){values[n]=v;changed157();});final opts={for(final x in options)if(txt(x['value']).isNotEmpty)txt(x['value']):x}.values.toList();final allowed=opts.any((x)=>txt(x['value'])==txt(values[n]));return DropdownButtonFormField<String>(autovalidateMode:AutovalidateMode.onUserInteraction,validator:(v){final error=umaFieldError(f,v??'');return error==null?null:umaLocalize(context,error);},key:ValueKey([n,if(isChild)values['category_id'],options.length].join(':')),isExpanded:true,initialValue:allowed?txt(values[n]):null,decoration:InputDecoration(label:UmaLabel(label),suffixText:f['required']==true?'*':null),items:opts.map((x)=>DropdownMenuItem(value:txt(x['value']),child:UmaLabel(txt(x['label']),overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState((){if(isParent&&values[n]!=v)values.remove('subcategory_id');values[n]=v??'';}));}
 if(type=='checkbox')return CheckboxListTile(value:values[n]==true,title:UmaLabel(label),onChanged:(v)=>setState(()=>values[n]=v??false),contentPadding:EdgeInsets.zero);
 if(type=='file')return OutlinedButton.icon(onPressed:saving?null:()async{try{final r=await FilePicker.platform.pickFiles(allowMultiple:n.contains('[]'),type:n.contains('video')?FileType.video:FileType.image,withData:kIsWeb);if(r!=null&&mounted)setState((){attachments[n]=r.files.where((f)=>f.bytes!=null||(!kIsWeb&&f.path!=null)).map((f)=>MediaAttachment(name:f.name,size:f.size,path:kIsWeb?null:f.path,bytes:f.bytes)).toList();values.remove(n);});}catch(_){if(mounted)setState(()=>status='No se pudo abrir el selector.');}},icon:const Icon(Icons.attach_file),label:Text(umaLocalize(context,label)+(attachments[n]?.isNotEmpty==true?' · ${attachments[n]!.length} '+umaLocalize(context,'seleccionados'):'' )));
 return TextFormField(autovalidateMode:AutovalidateMode.onUserInteraction,key:ValueKey('publish-'+n),initialValue:txt(values[n]),validator:(input){
 final error=umaFieldError(f,input??'');
 return error==null?null:umaLocalize(context,error);
 },decoration:InputDecoration(label:UmaLabel(label),suffixText:f['required']==true?'*':null,errorMaxLines:2),maxLines:type=='textarea'?4:1,keyboardType:type=='tel'?TextInputType.phone:type=='email'?TextInputType.emailAddress:TextInputType.text,onChanged:(v){values[n]=v;changed157();},onSaved:(v)=>values[n]=v??'');}
 @override Widget build(BuildContext c){
 final fields=objs(widget.s.catalog['publicationForm']);
 final requiredFields=fields.where((f)=>f['required']==true).toList();
 final complete=requiredFields.where((f){
  final name=txt(f['name']);
  if(f['type']=='file')return attachments[name]?.isNotEmpty==true;
  if(f['type']=='checkbox')return values[name]==true;
  return umaFieldError(f,txt(values[name]))==null;
 }).length;
 return guard157(ListView(padding:EdgeInsets.zero,key:const PageStorageKey('publish'),children:[Padding(padding:const EdgeInsets.all(16),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1600),child:Form(key:form,autovalidateMode:AutovalidateMode.onUserInteraction,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[SectionPromo(online:widget.s.online,kind:'publish',route:(p)=>openSite(c,p)),gap(10),heading('Publicar anuncio',subtitle:'Prepara tu publicación incluso sin conexión.'),gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const UmaLabel('Guarda el borrador sin conexión. Adjunta tus archivos antes de enviar; el recibo se registra con un identificador único y no se reenvía automáticamente.'),ReceiptPanel(s:widget.s),gap(),if(requiredFields.isNotEmpty)...[LinearProgressIndicator(value:complete/requiredFields.length),gap(5),Text('$complete / ${requiredFields.length} *'),gap(12)],
 AbsorbPointer(absorbing:saving,child:_fields157([for(final f in fields)KeyedSubtree(key:ValueKey(txt(f['name'])),child:field(f))],full:{for(var i=0;i<fields.length;i++)if(['textarea','checkbox','file'].contains(fields[i]['type']))i})),gap(),
 FilledButton.icon(onPressed:saving?null:send,icon:const Icon(Icons.cloud_upload_outlined),label:const UmaLabel('Enviar anuncio a UMA')),gap(8),FilledButton.icon(onPressed:saving?null:save,icon:const Icon(Icons.save_outlined),label:UmaLabel(saving?'Guardando…':'Guardar borrador')),gap(8),if(status.isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:UmaLabel(status))]))]))))),UmaFooter(route:(p)=>openSite(c,p))]));}

}
class NativePublicModule extends StatefulWidget {
 final UmaStore s; final String kind; final void Function(String) route; final String initialFilter;
 const NativePublicModule({super.key,required this.s,required this.kind,required this.route,this.initialFilter=''});
 @override State<NativePublicModule> createState()=>_NativePublicModuleState();
}
class _NativePublicModuleState extends State<NativePublicModule> {
 Obj current={}; bool busy=true,failed=false; int serial=0; late String directorySearch;
 @override void initState(){super.initState();directorySearch=widget.initialFilter;unawaited(load());}
 Future<void> load()async{
  final generation=++serial;if(mounted)setState((){busy=true;failed=false;});
  final endpoint=switch(widget.kind){'directories'=>'directories','plans'=>'plans','live'=>'transport/live',_=>'public-metrics'};
  try{final r=await widget.s.api.get('/wp-json/uma/v1/$endpoint');final data=r['data'] is Map?obj(r['data']):r;if(mounted&&generation==serial)setState(()=>current=data);}
  catch(_){if(mounted&&generation==serial)setState(()=>failed=true);}
  finally{if(mounted&&generation==serial)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext c){
  final title=switch(widget.kind){'directories'=>'Directorios de empresas y servicios','plans'=>'Planes de publicación','live'=>'GPS de transporte en directo',_=>'Actividad del sitio'};
  final items=objs(current['items']).where((i)=>directorySearch.isEmpty||fold(i.values.join(' ')).contains(fold(directorySearch))).toList(); final plans=obj(current['plans']);
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   heading(title,trailing:IconButton(tooltip:'Actualizar $title',onPressed:busy?null:load,icon:const Icon(Icons.refresh))),
 if(widget.kind=='directories')...[
   FilledButton.icon(onPressed:()=>widget.route('/crear-directorio/'),icon:const Icon(Icons.add_business_outlined),label:const UmaLabel('Crear mi directorio')),gap(12)],
 if(widget.kind=='directories')TextFormField(initialValue:directorySearch,decoration:const InputDecoration(prefixIcon:Icon(Icons.search),label:UmaLabel('Buscar por nombre, actividad o ciudad')),onChanged:(v)=>setState(()=>directorySearch=v.trim())),
   if(busy)const LinearProgressIndicator(),
   if(failed)const UmaLabel('No se pudo consultar el servidor. Pulsa actualizar para reintentar.'),
   if(widget.kind=='directories')...[
    if(!busy&&!failed&&items.isEmpty)empty(directorySearch.isEmpty?'No hay directorios disponibles.':'No hay directorios que coincidan con la búsqueda.'),
    for(final x in items)Padding(padding:const EdgeInsets.only(bottom:9),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(validSite(txt(x['image'])))ClipRRect(borderRadius:BorderRadius.circular(12),child:kIsWeb?browserPicture(txt(x['image']),height:114,width:double.infinity,fit:BoxFit.cover):CachedNetworkImage(imageUrl:txt(x['image']),height:114,width:double.infinity,fit:BoxFit.cover,errorWidget:(_,__,___)=>const SizedBox.shrink())),
      heading(clean(x['name'])),gap(5),Text(clean(x['description'])),gap(6),Text([clean(x['city']),clean(x['zone'])].where((a)=>a.isNotEmpty).join(' · ')),
      FilledButton.icon(onPressed:()=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>DirectoryDetail(item:x))),icon:const Icon(Icons.storefront_outlined),label:const UmaLabel('Ver empresa'))
    ])))
   ],
   if(widget.kind=='plans')...[
    for(final p in plans.values)Padding(padding:const EdgeInsets.only(bottom:8),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading(clean(obj(p)['label'])),gap(6),Text('${txt(obj(p)['price30'])} ${txt(current['currency'])} / 30 días',style:const TextStyle(color:green,fontSize:20,fontWeight:FontWeight.w800)),gap(4),Text(clean(obj(p)['exposure']))]))),
    if(plans.isNotEmpty)UmaLabel('Duraciones: ${obj(current['durations']).values.map(txt).join(' · ')}'),
    gap(6),OutlinedButton(onPressed:()=>widget.route('/contacto/'),child:const UmaLabel('Consultar contratación con UMA'))
   ],
   if(widget.kind=='live')...[
    if(!busy&&!failed)panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[UmaLabel('${items.length} vehículos con ubicación compartida reciente',style:const TextStyle(fontWeight:FontWeight.w700)),gap(6),const UmaLabel('Solo aparecen vehículos que mantienen su GPS activo y lo han autorizado.'),for(final x in items)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.directions_car,color:green),title:Text(clean(x['title']??x['name']??'Vehículo')),subtitle:Text(clean(x['city']??x['zone'])),trailing:const Icon(Icons.location_on_outlined))]))
   ]
  ]);
 }
}

class SessionPanel extends StatelessWidget{
 final UmaStore s;final void Function(String) route;
 const SessionPanel({super.key,required this.s,required this.route});
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:s.account,builder:(c,_){
  final a=s.account;return panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   heading(a.connected?'Tu cuenta conectada':'Conecta tu cuenta',subtitle:a.status,trailing:a.connected?IconButton(onPressed:a.refreshing?null:a.refresh,tooltip:umaLocalize(c,'Sincronizar cuenta'),icon:const Icon(Icons.sync)):null),
   if(a.busy||a.refreshing)const LinearProgressIndicator(),
   gap(8),
   if(!a.connected)...[
    if((isAndroid&&!umaIndependentAndroid172)||umaBrowser172)FilledButton.icon(onPressed:a.busy?null:()=>kIsWeb?a.googleWeb(s.lang):a.google(),icon:const Icon(Icons.account_circle_outlined),label:const UmaLabel('Continuar con Google')),
    if(a.hasWebSession)OutlinedButton.icon(onPressed:a.busy?null:()=>a.connectWeb(),icon:const Icon(Icons.person_outline),label:const UmaLabel('Conectar mi sesión web')),
    if(a.waitingForGoogle)TextButton(onPressed:a.cancelGoogleWeb,child:const UmaLabel('Cancelar acceso')),
    gap(10),AccountAccessForm(s:s),
    if(!umaBrowser172)TextButton(onPressed:a.busy?null:()async{final u=await a.startPair();if(u!=null&&c.mounted)await openLink(c,u);},child:const UmaLabel('Acceso seguro alternativo (también Google)')),
    if(a.verificationUri!=null)...[gap(8),SelectableText(a.code,style:const TextStyle(fontSize:27,fontWeight:FontWeight.bold,letterSpacing:2)),UmaLabel(a.pairingMessage),Wrap(spacing:8,children:[TextButton(onPressed:()=>openLink(c,a.verificationUri!),child:const UmaLabel('Abrir autorización')),TextButton(onPressed:a.cancelPair,child:const UmaLabel('Cancelar'))])],
   ]else...[
    Text(clean(a.profile['name']),style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
    if(a.profile['roles'] is List)Text((a.profile['roles'] as List).map((x)=>clean(x)).join(' · ')),
    gap(8),Wrap(spacing:8,runSpacing:8,children:[OutlinedButton(onPressed:a.refreshing?null:a.refresh,child:const UmaLabel('Actualizar mi cuenta')),TextButton(onPressed:a.busy?null:a.signOut,child:const UmaLabel('Cerrar sesión'))]),
    for(final section in [('listings','Mis anuncios'),('requests','Mis solicitudes'),('bookings','Mis reservas')])...[
     gap(14),UmaLabel(section.$2,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17)),
     if(a.profile[section.$1] is List&&mapList(a.profile[section.$1]).isEmpty)const UmaLabel('Sin registros'),
     for(final item in mapList(a.profile[section.$1]))ListTile(contentPadding:EdgeInsets.zero,title:Text(clean(item['title'])),subtitle:Text(clean(item['state'])),trailing:section.$1=='listings'&&RegExp(r'^[1-9][0-9]*$').hasMatch(txt(item['id']))?Row(mainAxisSize:MainAxisSize.min,children:[IconButton(tooltip:umaLocalize(c,'Editar anuncio'),icon:const Icon(Icons.edit_outlined),onPressed:()=>route('/editar-anuncio/?id=${item['id']}')),IconButton(tooltip:umaLocalize(c,'Eliminar mi anuncio'),icon:const Icon(Icons.delete_outline),onPressed:()async{final ok=await showDialog<bool>(context:c,builder:(d)=>AlertDialog(title:const UmaLabel('Retirar anuncio'),content:const UmaLabel('Se moverá a la papelera de WordPress y dejará de estar visible.'),actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const UmaLabel('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(d,true),child:const UmaLabel('Retirar'))]));if(ok!=true)return;try{await a.trashListing(txt(item['id']));await s.refresh();if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:UmaLabel('Anuncio retirado')));}catch(_){if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:UmaLabel('No se confirmó la retirada.')));}})]):const Icon(Icons.chevron_right),onTap:(){if(validSite(txt(item['url']))){route(Uri.parse(txt(item['url'])).path);}}),
    ],
    if(a.profile['moderation'] is Map)...[gap(12),UmaLabel('Pendientes de moderación: ${txt(obj(a.profile['moderation'])['pending'])}'),OutlinedButton(onPressed:()=>openSite(c,'/panel-admin-publicaciones/'),child:const UmaLabel('Gestionar moderación'))],
    gap(12),heading('Mis avisos'),
    if(a.notices.isEmpty)const UmaLabel('No hay avisos disponibles.'),
    for(final n in a.notices.reversed.take(30))ListTile(onTap:(){
      if(n['read']!=true)unawaited(a.noticeRead(txt(n['id'])));
      final dest=noticeTarget157(n,s.allListings);
      if(dest==installUrl163){unawaited(openLink(c,Uri.parse(installUrl163)));}else{route(dest);}
    },contentPadding:EdgeInsets.zero,leading:Icon(n['read']==true?Icons.done:Icons.notifications_active_outlined,color:green),title:Text(clean(n['title'])),subtitle:Text(clean(n['body'])),trailing:n['read']==true?null:IconButton(tooltip:umaLocalize(c,'Marcar leído'),onPressed:()=>a.noticeRead(txt(n['id'])),icon:const Icon(Icons.mark_email_read_outlined))),
    ReceiptPanel(s:s),
   ]
  ]));
 });
}
class AccountAccessForm extends StatefulWidget{
 final UmaStore s;const AccountAccessForm({super.key,required this.s});
 @override State<AccountAccessForm> createState()=>_AccountAccessFormState();
}
class _AccountAccessFormState extends State<AccountAccessForm>{
 final user=TextEditingController(),pass=TextEditingController(),name=TextEditingController(),phone=TextEditingController(),email=TextEditingController(),confirm=TextEditingController();
 final form=GlobalKey<FormState>();int mode=0;bool consent=false,showPass=false;
 @override void dispose(){for(final c in [user,pass,name,phone,email,confirm])c.dispose();super.dispose();}
 String? requiredValue(String? v)=>v==null||v.trim().isEmpty?umaValidation(context,'Campo obligatorio'):null;
 void change(int next){if(next==mode)return;pass.clear();confirm.clear();setState((){mode=next;showPass=false;consent=false;});}
 Future<void> submit()async{
  if(!(form.currentState?.validate()??false))return;
  final a=widget.s.account;
  if(mode==2){await a.recover(user.text);if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:UmaLabel(a.status)));return;}
  if(mode==1&&!consent){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:UmaLabel('Acepta las condiciones de registro.')));return;}
  final ok=await a.passwordAccess(user.text.trim(),pass.text,name:mode==1?name.text.trim():null,phone:phone.text.trim(),email:email.text.trim(),consent:consent);
  if(ok&&mounted){pass.clear();confirm.clear();}
 }
 @override Widget build(BuildContext c){final a=widget.s.account;return Form(key:form,autovalidateMode:AutovalidateMode.onUserInteraction,child:Column(key:ValueKey(mode),crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  Wrap(spacing:6,runSpacing:4,children:[ChoiceChip(label:const UmaLabel('Entrar'),selected:mode==0,onSelected:a.busy?null:(_)=>change(0)),ChoiceChip(label:const UmaLabel('Crear cuenta'),selected:mode==1,onSelected:a.busy?null:(_)=>change(1)),ChoiceChip(label:const UmaLabel('Recuperar acceso'),selected:mode==2,onSelected:a.busy?null:(_)=>change(2))]),gap(12),
  if(mode==1)...[
   TextFormField(controller:name,validator:requiredValue,decoration:const InputDecoration(label:UmaLabel('Nombre completo')),textCapitalization:TextCapitalization.words),gap(9),
   TextFormField(controller:phone,validator:(v)=>validAccountPhone(v??'')?null:umaValidation(context,'Introduce tu teléfono con prefijo internacional'),keyboardType:TextInputType.phone,decoration:const InputDecoration(label:UmaLabel('Teléfono · ej. +240…'))),gap(9),
   TextFormField(controller:email,validator:(v)=>v==null||v.trim().isEmpty||RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim())?null:umaValidation(context,'Correo no válido'),keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(label:UmaLabel('Correo (opcional)'))),gap(9),
  ]else...[TextFormField(controller:user,validator:requiredValue,decoration:const InputDecoration(label:UmaLabel('Teléfono, correo o usuario')),autofillHints:const [AutofillHints.username]),gap(9)],
  if(mode!=2)...[TextFormField(controller:pass,autocorrect:false,enableSuggestions:false,validator:(v)=>mode==1?(v??'').length>=8?null:umaValidation(context,'Utiliza al menos 8 caracteres'):requiredValue(v),obscureText:!showPass,autofillHints:[mode==1?AutofillHints.newPassword:AutofillHints.password],decoration:InputDecoration(label:UmaLabel('Contraseña'),suffixIcon:IconButton(onPressed:()=>setState(()=>showPass=!showPass),icon:Icon(showPass?Icons.visibility_off:Icons.visibility)))),gap(9)],
  if(mode==1)...[TextFormField(controller:confirm,autocorrect:false,enableSuggestions:false,validator:(v)=>v==pass.text?null:umaValidation(context,'Las contraseñas no coinciden'),obscureText:!showPass,decoration:const InputDecoration(label:UmaLabel('Repite la contraseña'))),gap(6),
   CheckboxListTile(contentPadding:EdgeInsets.zero,value:consent,onChanged:a.busy?null:(v)=>setState(()=>consent=v??false),title:const UmaLabel('Acepto las condiciones y la política de privacidad de UMA.')),
   Wrap(children:[TextButton(onPressed:()=>openSite(c,'/terminos/'),child:const UmaLabel('Términos')),TextButton(onPressed:()=>openSite(c,'/privacidad/'),child:const UmaLabel('Privacidad'))])],
  if(mode==2)const Padding(padding:EdgeInsets.only(bottom:9),child:UmaLabel('Usa el correo de tu cuenta. Si te registraste con Google, elige «Continuar con Google».')),
  FilledButton.icon(onPressed:a.busy?null:submit,icon:Icon(mode==0?Icons.login:mode==1?Icons.person_add_outlined:Icons.mail_outline),label:UmaLabel(a.busy?'Un momento…':mode==0?'Iniciar sesión':mode==1?'Crear mi cuenta':'Enviar recuperación'))
 ]));}
}
class ReceiptPanel extends StatelessWidget{
 final UmaStore s;const ReceiptPanel({super.key,required this.s});
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:s.account,builder:(c,_){final a=s.account,p=a.pending;if(!a.connected||p.isEmpty||txt(p['owner'])!=txt(a.profile['id']))return const SizedBox.shrink();
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[gap(8),UmaLabel('Último envío: ${txt(p['state'])}',style:const TextStyle(fontWeight:FontWeight.bold)),if(txt(p['message']).isNotEmpty)Text(clean(p['message'])),if(p['post_id']!=null)UmaLabel('Identificador: ${txt(p['post_id'])}'),Wrap(spacing:8,children:[TextButton(onPressed:a.checkReceipt,child:const UmaLabel('Consultar estado')),if(p['state']=='unseen')TextButton(onPressed:()async{final ok=await showDialog<bool>(context:c,builder:(d)=>AlertDialog(title:const UmaLabel('Descartar solicitud sin registro'),content:const UmaLabel('El servidor no encuentra este identificador. Confirma antes de preparar otro envío.'),actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const UmaLabel('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(d,true),child:const UmaLabel('Descartar'))]));if(ok==true)await a.discardUnseen();},child:const UmaLabel('Descartar solicitud'))])]);
 });
}
class MobileBar extends StatelessWidget {
 final int active;final void Function(int) select;final UmaStore s;
 const MobileBar({super.key,required this.active,required this.select,required this.s});
 @override Widget build(BuildContext c)=>Material(color:green,child:SizedBox(height:62,child:Row(children:[
  for(var i=0;i<8;i++)Expanded(child:Semantics(button:true,selected:active==i,label:umaLocalize(c,primary[i].label),child:Tooltip(message:s.label(primaryKeys[i],primary[i].label),child:InkWell(key:ValueKey('nav-${primaryKeys[i]}'),onTap:()=>select(i),child:Container(margin:const EdgeInsets.symmetric(horizontal:1,vertical:3),decoration:BoxDecoration(color:i==4?const Color(0xff04492d):active==i?Colors.white.withAlpha(45):Colors.transparent,borderRadius:BorderRadius.circular(9)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[if(i==3)const SizedBox(height:21,width:21,child:FittedBox(child:WhatsAppMark()))else Icon(primary[i].icon,color:Colors.white,size:21),const SizedBox(height:4),Padding(padding:const EdgeInsets.symmetric(horizontal:1),child:FittedBox(fit:BoxFit.scaleDown,child:UmaLabel(s.lang=='es'?const ['Inicio','Categorías','Directorios','Canales','Publicar','Transporte','Empleos','Cuenta'][i]:i==3?primary[i].label:s.label(primaryKeys[i],primary[i].label),maxLines:1,softWrap:false,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:10,height:1.05))))]))))))
 ])));
}

class AdvertisingStrip extends StatefulWidget{
 final UmaStore s;final void Function(String) onTap;
 const AdvertisingStrip({super.key,required this.s,required this.onTap});
 @override State<AdvertisingStrip> createState()=>_AdvertisingStripState();
}
class _AdvertisingStripState extends State<AdvertisingStrip>{
 int i=0;
 Timer? timer;
 bool held=false,hover=false;
 String _catalog='';
 final _buffer=CarouselBuffer159();
 String _signature(List<Obj> ads)=>jsonEncode([for(final ad in ads)[ad['image'],ad['link']]]);
 Future<bool> _prepare(int index) {
   final ads=widget.s.activeAds;
   if(index>=ads.length || _signature(ads)!=_catalog)return Future.value(false);
   return _stagePicture(context,txt(ads[index]['image']),_SlideKind.banner);
 }
 void _stage(){
   if(!mounted)return;
   final ads=widget.s.activeAds;
   if(ads.length>1&&TickerMode.of(context)&&!MediaQuery.disableAnimationsOf(context)){
     _buffer.stage(i,ads.length,_prepare);
   }
 }
 @override void initState(){
   super.initState();
   timer=Timer.periodic(const Duration(seconds:7),(_){
     if(!mounted||widget.s.background||!TickerMode.of(context))return;
     final ads=widget.s.activeAds;
     // Expired campaigns must disappear even when auto-rotation is paused.
     if(_signature(ads)!=_catalog){setState((){});return;}
     if(ads.length<2||held||hover||MediaQuery.disableAnimationsOf(context))return;
     final next=_buffer.advance(i,ads.length,_prepare);
     if(next==null)return;
     setState(()=>i=next);
     _stage();
   });
 }
 @override void dispose(){timer?.cancel();_buffer.clear();super.dispose();}
 @override Widget build(BuildContext c)=>LayoutBuilder(builder:(c,co){
  final ads=widget.s.activeAds;
  final key=_signature(ads);
  if(key!=_catalog){
    _catalog=key;i=0;_buffer.clear();
    WidgetsBinding.instance.addPostFrameCallback((_){if(mounted&&key==_catalog)_stage();});
  }
  final ad=ads.isEmpty?null:ads[i];final link=txt(ad?['link']);final url=Uri.tryParse(link);final route=validSite(link)&&url!=null?url.path+(url.hasQuery?'?${url.query}':''):link;
  final allowed=permittedRoute(route);
  final available=MediaQuery.sizeOf(c).height;
  final bannerLimit=co.maxWidth>=870?(available*.105).clamp(52.0,104.0).toDouble():82.0;
  final height=ad==null?48.0:(co.maxWidth/7.2).clamp(52.0,bannerLimit).toDouble();
  return Material(color:mint,child:Container(key:const ValueKey('static-ad-slot'),height:height,width:double.infinity,alignment:Alignment.center,child:ad==null?InkWell(onTap:()=>widget.onTap('/planes-publicidad/'),child:const Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.campaign_outlined,color:green,size:18),SizedBox(width:7),Flexible(child:UmaLabel('Espacio publicitario · Contratar',style:TextStyle(color:green,fontSize:12,fontWeight:FontWeight.w700),maxLines:2))])):MouseRegion(
    onEnter:(_)=>hover=true,onExit:(_)=>hover=false,
    child:Listener(onPointerDown:(_)=>held=true,onPointerUp:(_)=>held=false,onPointerCancel:(_)=>held=false,
      child:InkWell(key:ValueKey((txt(ad['image']),route)),onTap:allowed?()=>widget.onTap(route):null,
        child:Semantics(label:'Publicidad: ${txt(ad['title'])}',image:true,
          child:_slidePicture(txt(ad['image']),_SlideKind.banner,label:txt(ad['title']))))))));

 });
}
class PublicMetrics extends StatelessWidget{
 final UmaStore s;const PublicMetrics({super.key,required this.s});
 String value(String key)=>txt(s.metrics[key]).isEmpty?'—':txt(s.metrics[key]);
 @override Widget build(BuildContext c)=>Card(elevation:0,margin:EdgeInsets.zero,child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),child:Row(children:[
  for(final a in [('Desde el inicio','views-all','ads-all'),('Últimas 24 horas','views-24h','ads-24h')])Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[UmaLabel(a.$1,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:green)),gap(4),UmaLabel(value(a.$2)+' visitas',style:const TextStyle(fontSize:14,fontWeight:FontWeight.w800)),UmaLabel(value(a.$3)+' anuncios',style:const TextStyle(fontSize:11))]))
 ])));
}
class VideoStories extends StatelessWidget{
 final UmaStore s;final void Function(Listing) detail;final void Function(String) route;
 const VideoStories({super.key,required this.s,required this.detail,required this.route});
 @override Widget build(BuildContext c){
  final videos=s.listings.where((x)=>x.videos.any((v)=>validSite(txt(v['url'])))).take(12).toList();
  if(videos.isEmpty)return panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const UmaLabel('Descubre los vídeos publicados en Video Stock.'),TextButton.icon(onPressed:()=>route('/video-stock/'),icon:const Icon(Icons.play_circle_outline),label:const UmaLabel('Explorar vídeos'))]));
  return SizedBox(height:188,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:videos.length,separatorBuilder:(_,__)=>const SizedBox(width:10),itemBuilder:(c,i){final l=videos[i];return SizedBox(width:130,child:Card(clipBehavior:Clip.antiAlias,margin:EdgeInsets.zero,child:InkWell(onTap:()=>detail(l),child:Column(children:[Expanded(child:Stack(fit:StackFit.expand,children:[listingImage(l,width:280),const Center(child:CircleAvatar(backgroundColor:green,foregroundColor:Colors.white,child:Icon(Icons.play_arrow)))])),Padding(padding:const EdgeInsets.all(8),child:Text(l.title,maxLines:2,overflow:TextOverflow.ellipsis))]))));}));
 }
}
class SharpPhoto extends StatelessWidget{
 final String url;const SharpPhoto({super.key,required this.url});
 @override Widget build(BuildContext c){
  if(!validSite(url))return const ColoredBox(color:mint,child:Center(child:Icon(Icons.image_not_supported_outlined)));
  if(kIsWeb){
    // Paint the gallery in Flutter so the browser view cannot intercept taps or zoom.
    final provider=NetworkImage(url);
    return Stack(fit:StackFit.expand,children:[
      ClipRect(child:ImageFiltered(imageFilter:ui.ImageFilter.blur(sigmaX:18,sigmaY:18),child:Image(
        image:provider,fit:BoxFit.cover,excludeFromSemantics:true,filterQuality:FilterQuality.low,
        errorBuilder:(_,__,___)=>const ColoredBox(color:mint)))),
      Image(image:provider,fit:BoxFit.contain,semanticLabel:'Fotografía del anuncio',
        filterQuality:FilterQuality.high,errorBuilder:(_,__,___)=>browserPicture(url,blurFill:true,label:'Fotografía del anuncio')),
    ]);
  }
  return CachedNetworkImage(imageUrl:url,placeholder:(_,__)=>const ColoredBox(color:mint,child:Center(child:SizedBox(width:24,height:24,child:CircularProgressIndicator(strokeWidth:2)))),errorWidget:(_,__,___)=>const Center(child:Icon(Icons.image_not_supported_outlined)),imageBuilder:(c,provider)=>Stack(fit:StackFit.expand,children:[
    ClipRect(child:ImageFiltered(imageFilter:ui.ImageFilter.blur(sigmaX:18,sigmaY:18),child:Image(image:provider,fit:BoxFit.cover,filterQuality:FilterQuality.low))),
    Image(image:provider,fit:BoxFit.contain,filterQuality:FilterQuality.high,semanticLabel:'Fotografía del anuncio'),
  ]));
 }
}
class LatestCarousel extends StatefulWidget{
 final List<Listing> items;final void Function(Listing) detail;
 const LatestCarousel({super.key,required this.items,required this.detail});
 @override State<LatestCarousel> createState()=>_LatestCarouselState();
}
class _LatestCarouselState extends State<LatestCarousel> with WidgetsBindingObserver {
 final pages=PageController(keepPage:false);
 late final _webPhotos=kIsWeb?BrowserListingPhotos(pages):null;
 late final _batch=ListingBatches173(widget.items);
 Timer? _expiry;
 List<Listing> _slides=const [];
 int current=0;
 Timer? timer;
 bool held=false,rebasing=false;
 int _generation=0;
 int _attempts=0;
 bool _loading=false;
 String? _failed;

 String _source(Listing item)=>item.cover173!;

 void _syncSlides(){
   final next=_batch.following;
   _slides=[..._batch.current,if(next!=null)next];
   _scheduleExpiry();
 }

 // A lone photo, an active touch or reduced motion disables autoplay.
 // Expiry must still be enforced without waiting for another network sync.
 void _scheduleExpiry() {
   _expiry?.cancel();
   DateTime? earliest;
   for (final slide in _slides) {
     final raw = txt(slide.raw['expires_at']);
     if (raw.isEmpty) continue;
     final end = DateTime.tryParse(raw);
     if (end != null && (earliest == null || end.isBefore(earliest))) {
       earliest = end;
     }
   }
   if (earliest == null) return;
   // Limit one timer to a day so browser timers cannot wrap on long plans.
   final ms = earliest.difference(DateTime.now()).inMilliseconds + 1;
   _expiry = Timer(Duration(milliseconds: ms.clamp(1, 86400000).toInt()), () {
     if (!mounted) return;
     if (_slides.any((entry) => !entry.live)) {
       _refresh();
     } else {
       _scheduleExpiry();
     }
   });
 }

 @override void didChangeAppLifecycleState(AppLifecycleState state) {
   if (state != AppLifecycleState.resumed || !mounted) return;
   if (_slides.any((entry) => !entry.live)) {
     _refresh();
   } else {
     _scheduleExpiry();
   }
 }

 void _warm(){
   if(!mounted||current+1>=_slides.length||!TickerMode.of(context)||
     MediaQuery.disableAnimationsOf(context))return;
   final index=current+1;
   final source=_source(_slides[index]);
   final generation=++_generation;
   _loading=true;
   _failed=null;
   Future<void> prepare()async{
     var loaded=false;
     try{
       loaded=await (kIsWeb?_webPhotos!.prepare(index,source):
         _stagePicture(context,source,_SlideKind.listing)).timeout(const Duration(seconds:14));
     }catch(_){/* The current photo stays visible if the next one is unavailable. */}
     if(!mounted||generation!=_generation||index!=current+1||index>=_slides.length||
        source!=_source(_slides[index]))return;
     _loading=false;
     _failed=loaded?null:source;
   }
   unawaited(prepare());
 }

 void _invalidate(){
   _generation++;
   _loading=false;
   _failed=null;
   _attempts=0;
 }

 void _arm(){
   timer?.cancel();
   if(_slides.length<2)return;
   timer=Timer.periodic(const Duration(seconds:8),(_){
     final lifecycle=WidgetsBinding.instance.lifecycleState;
     if(!mounted||held||rebasing||(lifecycle!=null&&lifecycle!=AppLifecycleState.resumed)||
       !pages.hasClients||pages.position.isScrollingNotifier.value||
       !TickerMode.of(context)||MediaQuery.disableAnimationsOf(context))return;
     if(_slides.any((x)=>!x.live)){
       _refresh();
       return;
     }
     if(current==_batch.current.length){_finish();return;}
     if(_loading)return;
     final failed=_failed;
     if(failed!=null){
       if(_attempts==0||_slides.length==2){
         _attempts++;
         _warm();
         return;
       }
       if(_batch.skipFailed174(failed)){
         _invalidate();
         setState(_syncSlides);
         _arm();
         WidgetsBinding.instance.addPostFrameCallback((_){_warm();});
       }
       return;
     }
     _moveSlide(pages,current,current+1,context);
   });
 }

 // One extra page bridges the end of a batch. Both automatic motion and a
 // manual swipe display it once, then rebase on the identical first photo.
 void _finish(){
   if(!mounted||rebasing||current!=_batch.current.length||current>=_slides.length)return;
   if(!_batch.next())return;
   _invalidate();
   rebasing=true;
   if(pages.hasClients)pages.jumpToPage(0);
   setState((){current=0;_syncSlides();});
   rebasing=false;
   _arm();
   WidgetsBinding.instance.addPostFrameCallback((_){_warm();});
 }

 void _refresh(){
   final previous=current<_slides.length?_source(_slides[current]):null;
   _invalidate();
   final position=_batch.refreshAt(widget.items, current);
   _syncSlides();
   final kept=position<_slides.length&&_source(_slides[position])==previous;
   setState(()=>current=position);
   if(timer==null||!timer!.isActive||!kept||_slides.length<2)_arm();
   WidgetsBinding.instance.addPostFrameCallback((_){
     if(!mounted||!pages.hasClients||_slides.isEmpty)return;
     if(pages.page?.round()!=current)pages.jumpToPage(current);
     _warm();
   });
 }

 @override void initState(){
   super.initState();
   WidgetsBinding.instance.addObserver(this);
   _syncSlides();
   _arm();
   WidgetsBinding.instance.addPostFrameCallback((_){_warm();});
 }
 @override void dispose(){
   WidgetsBinding.instance.removeObserver(this);
   _expiry?.cancel();
   timer?.cancel();
   _webPhotos?.dispose();
   pages.dispose();
   super.dispose();
 }
 @override void didUpdateWidget(covariant LatestCarousel old){
   super.didUpdateWidget(old);
   if(!identical(old.items,widget.items)||_slides.any((entry)=>!entry.live))_refresh();
 }
 @override Widget build(BuildContext c){
  final items=_slides;if(items.isEmpty)return const SizedBox.shrink();
  return LayoutBuilder(builder:(c,co){
   final wide=co.maxWidth>=550;
   return SizedBox(height:co.hasBoundedHeight?co.maxHeight:(co.maxWidth*.95).clamp(344.0,460.0).toDouble(),child:Listener(onPointerDown:(_)=>held=true,onPointerUp:(_){held=false;_arm();},onPointerCancel:(_)=>held=false,child:Card(margin:EdgeInsets.zero,elevation:0,clipBehavior:Clip.antiAlias,child:Stack(fit:StackFit.expand,children:[
    if(kIsWeb)IgnorePointer(child:_webPhotos!.build(items.map(_source).toList(),Directionality.of(c)==TextDirection.rtl)),
    NotificationListener<ScrollEndNotification>(onNotification:(notice){
      if(!rebasing&&notice.depth==0&&current==_batch.current.length){
        WidgetsBinding.instance.addPostFrameCallback((_){_finish();});
      }
      return false;
    },child:PageView.builder(controller:pages,itemCount:items.length,onPageChanged:(i){
      if(rebasing||i>=_slides.length)return;
      _invalidate();
      current=i;
      _arm();
      _warm();
    },itemBuilder:(c,i){
     final x=items[i];final loc=[x.city,x.country].where((n)=>n.isNotEmpty).join(' · ');
     return InkWell(key:ValueKey((i,x.id,x.cover173)),onTap:(){
       if(x.live&&x.images.any((photo)=>x.imageUrl(photo)==x.cover173)&&_slides.any((entry)=>entry.id==x.id&&entry.cover173==x.cover173)){
         widget.detail(x);
       }else{_refresh();}
     },child:Stack(fit:StackFit.expand,children:[
      if(!kIsWeb)IgnorePointer(child:_slidePicture(_source(x),_SlideKind.listing,label:x.title)),
      const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.transparent,Colors.transparent,Color(0xb500192b),Color(0xf500192b)],stops:[0,.4,.83,1]))),
      Positioned(left:16,right:16,bottom:16,top:16,child:Align(alignment:Alignment.bottomLeft,child:FittedBox(fit:BoxFit.scaleDown,child:SizedBox(width:co.maxWidth-32,child:DefaultTextStyle(style:const TextStyle(color:Colors.white,fontSize:14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
       Container(padding:const EdgeInsets.symmetric(vertical:4,horizontal:10),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(7)),child:UmaLabel(x.price,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:16))),
       gap(6),Text(x.title,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(fontWeight:FontWeight.w800,height:1.12,fontSize:wide?27:21)),
       if(x.excerpt.isNotEmpty||x.description.isNotEmpty)...[gap(5),Text(x.excerpt.isEmpty?x.description:x.excerpt,maxLines:2,overflow:TextOverflow.ellipsis)],
       if(loc.isNotEmpty)...[gap(5),Row(children:[const Icon(Icons.location_on_outlined,color:Colors.white,size:17),const SizedBox(width:3),Expanded(child:Text(loc,maxLines:1,overflow:TextOverflow.ellipsis))])]
      ])))))),
     ]));
    })),
   ]))));
  });
 }
}
class UmaClock extends StatefulWidget{
 const UmaClock({super.key});@override State<UmaClock> createState()=>_UmaClockState();
}
class _UmaClockState extends State<UmaClock>{
 Timer? clock;DateTime now=DateTime.now();@override void initState(){super.initState();clock=Timer.periodic(const Duration(seconds:1),(_){if(mounted&&TickerMode.of(context)&&(WidgetsBinding.instance.lifecycleState==null||WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed))setState(()=>now=DateTime.now());});}@override void dispose(){clock?.cancel();super.dispose();}
 @override Widget build(BuildContext c){final l=MaterialLocalizations.of(c);String pad(int v)=>v.toString().padLeft(2,'0');final date=l.formatFullDate(now);final time='${pad(now.hour)}:${pad(now.minute)}:${pad(now.second)}';return Text('$date · $time',style:const TextStyle(color:Colors.white,fontSize:14,fontWeight:FontWeight.w600,fontFeatures:[ui.FontFeature.tabularFigures()]),maxLines:1,softWrap:false,semanticsLabel:'${l.formatFullDate(now)} · $time');}
}
class CampaignRail extends StatelessWidget{
 final UmaStore s;final void Function(String) route;const CampaignRail({super.key,required this.s,required this.route});
 @override Widget build(BuildContext c)=>Material(color:Theme.of(c).colorScheme.surface,child:ListView(padding:const EdgeInsets.all(10),children:[const UmaLabel('Publicidad',style:TextStyle(fontWeight:FontWeight.w800,color:green)),gap(7),for(final a in s.campaigns.where((x)=>x['kind']=='campaigns').take(4))Padding(padding:const EdgeInsets.only(bottom:10),child:InkWell(onTap:()=>route(txt(a['path'])),child:ClipRRect(borderRadius:BorderRadius.circular(9),child:assetPicture(txt(a['image']),fit:BoxFit.contain)))),FilledButton(onPressed:()=>route('/planes/'),child:const UmaLabel('Promociona tu negocio'))]));
}
class PublicPushSettings extends StatefulWidget{
 final AccountSession account;
 const PublicPushSettings({super.key,required this.account});
 @override State<PublicPushSettings> createState()=>_PublicPushSettingsState();
}
class _PublicPushSettingsState extends State<PublicPushSettings> with WidgetsBindingObserver{
 static const channel=MethodChannel('uma/push');
 bool enabled=false,busy=false;String message='',pairCode='';
 Map<String,dynamic> diagnostics={};
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);unawaited(load());}
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);super.dispose();}
 @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed)unawaited(load());}
 Future<void> load()async{try{final state=await channel.invokeMapMethod<String,dynamic>('diagnostics')??{};if(mounted)setState((){diagnostics=state;enabled=state['enabled']==true;});}catch(_){}}
 Future<void> toggleAccount({bool disable=false})async{
   if(busy)return;
   final account=widget.account,g=account.sessionRevision,owner=txt(account.profile['id']);
   final enable=!disable&&(diagnostics['privateEnabled']!=true||diagnostics['privateRegistered']!=true);
   if(!account.sameSession(g,owner))return;
   setState((){busy=true;message='';});
   try{
     if(enable){
       final granted=await const MethodChannel('uma/permissions').invokeMethod<bool>('notifications')??false;
       if(!granted){if(mounted)setState(()=>message='Activa el permiso en Ajustes Android.');return;}
       await account.refreshNotices(afterCurrent:true);
     }
     if(!mounted||!account.sameSession(g,owner))return;
     final ok=await channel.invokeMethod<bool>('privateOptIn',enable)??false;
     await load();
     if(mounted)setState(()=>message=ok?(enable?'Avisos de cuenta activados.':'Avisos de cuenta desactivados.'):'No se confirmó el cambio. Comprueba tu conexión y vuelve a intentarlo.');
   }catch(_){if(mounted)setState(()=>message='No se pudo configurar este teléfono.');}
   finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> toggle({bool retry=false})async{if(busy)return;setState(()=>busy=true);
  try{
   if(!enabled||retry){final granted=await const MethodChannel('uma/permissions').invokeMethod<bool>('notifications')??false;if(!granted){if(mounted)setState(()=>message='Permiso de notificaciones no concedido.');return;}}
   final wasEnabled=enabled&&!retry;
   final ok=await channel.invokeMethod<bool>(wasEnabled?'disable':'enable')??false;
   await load();
   if(mounted)setState((){pairCode='';message=ok?(wasEnabled?'Avisos públicos desactivados.':'Registro de avisos confirmado por el servidor.'):'No se confirmó el cambio. Comprueba los permisos, el canal y la conexión.';});
  }catch(_){if(mounted)setState(()=>message='No se pudo configurar Firebase en esta instalación.');}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> action(String method)async{if(busy)return;setState(()=>busy=true);
  try{
   if(method=='pair'){
    final code=await channel.invokeMethod<String>('pair');if(mounted)setState((){pairCode=code??'';message=code==null?'No se pudo preparar la prueba dirigida. Comprueba conexión y permisos.':'Código válido durante 15 minutos, para una única prueba de este teléfono.';});
   }else{
    final ok=await channel.invokeMethod<bool>(method)??false;
    if(mounted)setState(()=>message=method=='testLocal'?(ok?'Aviso local solicitado a Android. Revisa la bandeja de notificaciones. No usa Firebase.':'Android no permitió mostrar el aviso local.'):(ok?'Revisa los ajustes de notificaciones de Android.':'No se pudieron abrir los ajustes.'));
   }
   await load();
  }catch(_){if(mounted)setState(()=>message='No se pudo completar la comprobación.');}finally{if(mounted)setState(()=>busy=false);}
 }
 String dateLabel(dynamic value){if(value is! int||value<=0)return 'Sin confirmar';final d=DateTime.fromMillisecondsSinceEpoch(value);return MaterialLocalizations.of(context).formatShortDate(d)+' '+MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(d));}
 String deliveryLabel(dynamic result)=>switch(result){'posted'=>'Aviso solicitado a Android','disabled'=>'Avisos desactivados','permission'=>'Permiso bloqueado','channel'=>'Canal bloqueado','failed'=>'Error al mostrar aviso',_=>'Sin comprobar'};
 @override Widget build(BuildContext c)=>panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  heading('Notificaciones de Firebase',subtitle:'Elige qué quieres recibir cuando UMA esté cerrada.'),
  if(widget.account.connected)...[
   gap(8),const UmaLabel('Los avisos de cuenta muestran el título y la descripción de tus novedades en este teléfono.'),
   gap(6),FilledButton.icon(onPressed:busy?null:()=>toggleAccount(),icon:const Icon(Icons.person_outline),
     label:UmaLabel(diagnostics['privateRegistered']==true&&diagnostics['privateEnabled']==true?'Desactivar avisos de mi cuenta':diagnostics['privateEnabled']==true?'Reintentar registro de mi cuenta':'Activar avisos de mi cuenta')),
   if(diagnostics['privateEnabled']==true&&diagnostics['privateRegistered']!=true)
     TextButton(onPressed:busy?null:()=>toggleAccount(disable:true),child:const UmaLabel('Desactivar avisos de mi cuenta')),
   const Divider(),
  ],
  const UmaLabel('Nuevas publicaciones públicas'),
  gap(8),FilledButton.icon(onPressed:busy?null:()=>toggle(),icon:Icon(enabled?Icons.notifications_off_outlined:Icons.notifications_active_outlined),label:UmaLabel(busy?'Configurando…':enabled?'Desactivar avisos públicos':'Activar avisos públicos')),
  if(enabled && (diagnostics['pending']==true || diagnostics['registered']==0)) ...[
    const UmaLabel('Falta confirmar la conexión con el servidor. UMA volverá a intentarlo cuando haya red.'),
    OutlinedButton.icon(onPressed:busy?null:()=>toggle(retry:true),icon:const Icon(Icons.refresh),label:const UmaLabel('Reintentar el registro')),
  ],
  if(diagnostics['high']==false || (diagnostics['privateEnabled']==true && diagnostics['privateHigh']==false)) ...[
    gap(8), const UmaLabel('Para ver el aviso arriba de la pantalla, activa las ventanas emergentes en el canal de Android.'),
    if(diagnostics['high']==false)
      TextButton(onPressed:busy?null:()=>action('publicChannel'),child:const UmaLabel('Ajustar publicaciones')),
    if(diagnostics['privateEnabled']==true && diagnostics['privateHigh']==false)
      TextButton(onPressed:busy?null:()=>action('accountChannel'),child:const UmaLabel('Ajustar avisos de cuenta')),
  ],
  gap(8),UmaLabel('Permiso Android: '+(diagnostics['permission']==true?'Permitido':'Sin permiso')),
  UmaLabel('Canal de avisos: '+(diagnostics['channel']==true?'Habilitado':'Bloqueado o pendiente')),
  UmaLabel('Último registro confirmado: '+dateLabel(diagnostics['registered'])),
  UmaLabel('Última recepción: '+dateLabel(diagnostics['lastReceived'])+' · '+deliveryLabel(diagnostics['lastResult'])),
  gap(8),Wrap(spacing:8,runSpacing:6,children:[
   OutlinedButton(onPressed:busy?null:()=>action('openSettings'),child:const UmaLabel('Ajustes Android')),
   OutlinedButton(onPressed:busy||!enabled?null:()=>action('testLocal'),child:const UmaLabel('Prueba local')),
   OutlinedButton(onPressed:busy||!enabled?null:()=>action('pair'),child:const UmaLabel('Prueba dirigida')),
   OutlinedButton(onPressed:busy?null:load,child:const UmaLabel('Comprobar')),
  ]),
  if(pairCode.isNotEmpty)...[gap(8),const UmaLabel('Código de prueba (solo para soporte UMA)'),SelectableText(pairCode,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:20))],
  if(message.isNotEmpty)...[gap(8),UmaLabel(message)],
 ]));
}
class DirectoryDetail extends StatelessWidget{
 final Obj item;const DirectoryDetail({super.key,required this.item});
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:Text(clean(item['name']))),body:ListView(padding:const EdgeInsets.all(16),children:[if(validSite(txt(item['image'])))Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:AspectRatio(aspectRatio:1,child:SharpPhoto(url:txt(item['image']))))),gap(),heading(clean(item['name'])),gap(),Text(clean(item['description'])),gap(),for(final k in [('category','Sector'),('city','Ciudad'),('zone','Zona'),('address','Dirección'),('phone','Teléfono'),('email','Correo')])if(clean(item[k.$1]).isNotEmpty)ListTile(title:UmaLabel(k.$2),subtitle:SelectableText(clean(item[k.$1])),leading:const Icon(Icons.info_outline,color:green)),gap(),if(RegExp(r'^\+?[0-9 ()-]{6,24}$').hasMatch(txt(item['phone'])))FilledButton.icon(onPressed:()=>openLink(c,Uri(scheme:'tel',path:txt(item['phone']))),icon:const Icon(Icons.call),label:const UmaLabel('Llamar')),if(txt(item['email']).contains('@'))OutlinedButton(onPressed:()=>openLink(c,Uri(scheme:'mailto',path:txt(item['email']))),child:const UmaLabel('Enviar correo'))]));
}
Future<void> permissions(BuildContext context,{bool publicOnly=false})async{
 String status='';
 Future<bool> activatePublic()async{
   final granted=await const MethodChannel('uma/permissions').invokeMethod<bool>('notifications')??false;
   if(!granted)return false;
   final linked=await const MethodChannel('uma/push').invokeMethod<bool>('enable')
       .timeout(const Duration(seconds:6),onTimeout:()=>false)??false;
   status=linked?'Ya estás suscrito a las nuevas publicaciones.':
       'El registro sigue sin confirmar. Revisa la campana y los ajustes de Android.';
   return true;
 }
 final steps=<({String title,String explanation,IconData icon,Future<bool> Function() request})>[
  if(isAndroid)(title:'Nuevas publicaciones',explanation:'Recibe un aviso de UMA cuando se publique un anuncio, incluso con la aplicación cerrada. Los avisos privados se activan por separado en la campana.',icon:Icons.notifications_active_outlined,request:activatePublic),
  if(!publicOnly)(title:'Ubicación',explanation:'Encuentra transporte y anuncios cerca de ti. Comparte tu ubicación solo cuando utilices esta función.',icon:Icons.location_on_outlined,request:()async{final p=await Geolocator.requestPermission();return p==LocationPermission.always||p==LocationPermission.whileInUse;}),
  if(isAndroid&&!publicOnly)(title:'Cámara',explanation:'Toma fotos de los productos o servicios que quieras publicar. Puedes elegir imágenes existentes sin conceder acceso a la cámara.',icon:Icons.camera_alt_outlined,request:()async=>await const MethodChannel('uma/permissions').invokeMethod<bool>('camera')??false),
 ];
 var i=0;var requesting=false;var result='';
 await showDialog<void>(context:context,barrierDismissible:false,builder:(c)=>StatefulBuilder(builder:(c,setLocal){
  final step=steps[i];
  void next(){status='';if(i+1>=steps.length){Navigator.pop(c);return;}setLocal((){i++;result='';});}
  return AlertDialog(scrollable:true,title:UmaLabel(publicOnly?'Avisos de UMA':'Prepara UMA · ${i+1}/${steps.length}'),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Center(child:assetPicture('assets/logo.webp',height:50,fit:BoxFit.contain)),gap(15),Container(height:118,decoration:BoxDecoration(color:mint,borderRadius:BorderRadius.circular(24)),child:Icon(step.icon,size:76,color:green)),gap(14),UmaLabel(step.title,style:const TextStyle(fontSize:23,fontWeight:FontWeight.w800)),gap(8),UmaLabel(step.explanation),gap(8),const UmaLabel('Este permiso es opcional. Puedes cambiarlo después en los ajustes del dispositivo.'),if(result.isNotEmpty)...[gap(8),UmaLabel(result,style:const TextStyle(color:green,fontWeight:FontWeight.w700))],if(requesting)const LinearProgressIndicator()
  ]),actions:[TextButton(onPressed:requesting?null:next,child:UmaLabel(result.isEmpty?'Omitir':'Continuar')),FilledButton(onPressed:requesting?null:()async{if(result.isNotEmpty){next();return;}setLocal(()=>requesting=true);bool granted=false;try{granted=await step.request();}catch(_){}if(!c.mounted)return;setLocal((){requesting=false;result=status.isNotEmpty?status:granted?'Permiso concedido.':'Permiso no concedido. Puedes continuar.';});},child:UmaLabel(result.isEmpty?(i==0&&isAndroid?'Activar avisos públicos':'Permitir'):(publicOnly?'Listo':'Siguiente')))]);
 }));
}

// The community directory and submissions use the theme's public and moderated data.
const communityEndpoint='/wp-json/uma-flutter/v1/community';
bool safeWhatsAppCommunity(String raw,String type){final u=Uri.tryParse(raw);return u!=null&&u.scheme=='https'&&u.userInfo.isEmpty&&(!u.hasPort||u.port==443)&&(type=='group'?u.host=='chat.whatsapp.com'&&RegExp(r'^/[A-Za-z0-9_-]{10,}/?$').hasMatch(u.path):type=='channel'&&['whatsapp.com','www.whatsapp.com'].contains(u.host)&&RegExp(r'^/channel/[A-Za-z0-9_-]+/?$').hasMatch(u.path));}
class CommunityPage extends StatefulWidget{
 final UmaStore s;final void Function(String) route;const CommunityPage({super.key,required this.s,required this.route});
 @override State<CommunityPage> createState()=>_CommunityPageState();
}
class _CommunityPageState extends State<CommunityPage>{
 String mineOwner='';List<Obj> items=[],mine=[];List<String> categories=[];String search='',type='',category='',status='';bool busy=false;
 @override void initState(){super.initState();unawaited(load());}
 Future<void> load()async{if(busy)return;setState(()=>busy=true);
 try{final result=await widget.s.api.get(communityEndpoint);final rows=objs(result['items']).where((x)=>safeWhatsAppCommunity(txt(x['url']),txt(x['type']))).toList();final cats=result['categories'] is List?(result['categories'] as List).map(txt).where((x)=>x.isNotEmpty).toSet().toList():<String>[];
 if(mounted)setState((){items=rows;categories=cats;if(!cats.contains(category))category='';status='';});}catch(_){if(mounted)setState(()=>status='No se pudo consultar la comunidad. Actualiza para reintentar.');}
 if(widget.s.account.connected){final owner=txt(widget.s.account.profile['id']);try{final data=await widget.s.account.call('GET','$communityEndpoint/mine');if(mounted&&widget.s.account.connected&&owner==txt(widget.s.account.profile['id']))setState((){mineOwner=owner;mine=objs(data['items']);});}catch(_){if(mounted)setState(()=>status='No se pudo consultar el estado de tus solicitudes.');}}else if(mounted){setState(()=>mine=[]);}
 if(mounted)setState(()=>busy=false);}
 Future<void> publish(String kind)async{
  if(!widget.s.account.connected){widget.route('/perfil/');return;}
  if(categories.isEmpty){setState(()=>status='Actualiza para cargar las categorías oficiales.');return;}
  await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>CommunityForm(s:widget.s,kind:kind,categories:categories)));if(mounted)await load();
 }
 @override Widget build(BuildContext c){final chosen=items.where((x)=>(type.isEmpty||x['type']==type)&&(category.isEmpty||x['category']==category)&&fold('${txt(x['title'])} ${txt(x['description'])}').contains(fold(search))).toList();
 return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 SectionPromo(online:widget.s.online,kind:'community',route:widget.route),gap(10),heading('Canales y grupos de WhatsApp',subtitle:'Explora comunidades publicadas y vincula la tuya.',trailing:IconButton(tooltip:umaLocalize(c,'Actualizar comunidad'),onPressed:busy?null:load,icon:const Icon(Icons.refresh))),gap(10),
 Wrap(spacing:8,runSpacing:6,children:[
 FilledButton.icon(onPressed:()=>publish('channel'),icon:const Icon(Icons.link),label:const UmaLabel('Vincular canal')),
 OutlinedButton.icon(onPressed:()=>publish('group'),icon:const Icon(Icons.group_add_outlined),label:const UmaLabel('Vincular grupo'))]),
 gap(),TextField(onChanged:(v)=>setState(()=>search=v),decoration:const InputDecoration(label:UmaLabel('Buscar comunidad'),prefixIcon:Icon(Icons.search))),gap(8),
 DropdownButtonFormField<String>(initialValue:category,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Categoría')),items:[const DropdownMenuItem(value:'',child:UmaLabel('Todas las categorías')),for(final a in categories)DropdownMenuItem(value:a,child:UmaLabel(a,overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState(()=>category=v??'')),gap(8),
 Wrap(spacing:8,children:[for(final a in [('','Todos'),('channel','Canales'),('group','Grupos')])ChoiceChip(label:UmaLabel(a.$2),selected:type==a.$1,onSelected:(_)=>setState(()=>type=a.$1))]),
 if(busy)const LinearProgressIndicator(),if(status.isNotEmpty)UmaLabel(status),
 if(!busy&&chosen.isEmpty&&status.isEmpty)empty('No hay comunidades que coincidan.'),

 if(chosen.isNotEmpty)LayoutBuilder(builder:(c,co){
  final columns=communityColumns157(co.maxWidth).clamp(1,3).toInt();
  return Wrap(spacing:12,runSpacing:12,children:[for(final x in chosen)SizedBox(width:(co.maxWidth-(columns-1)*12)/columns,child:CommunityCard157(item:x))]);
 }),
 gap(),heading('Mis canales y grupos'),gap(8),if(!widget.s.account.connected)OutlinedButton(onPressed:()=>widget.route('/perfil/'),child:const UmaLabel('Conectar mi cuenta'))else...[if(mine.isEmpty&&!busy)const UmaLabel('No hay vínculos registrados o pendientes.'),if(mineOwner.isNotEmpty&&mineOwner==txt(widget.s.account.profile['id']))for(final x in mine)ListTile(leading:const WhatsAppMark(),title:UmaLabel(x['type']=='group'?'Mi grupo':'Mi canal'),subtitle:UmaLabel(switch(x['status']){'pending'=>'Pendiente de revisión','approved'=>'Aprobado',_=>'Inactivo'}),onTap:x['status']=='approved'&&safeWhatsAppCommunity(txt(x['url']),txt(x['type']))?()=>openLink(c,Uri.parse(txt(x['url']))):null)]]);
 }
}

int communityColumns157(double width)=>width>=1260?4:width>=910?3:width>=630?2:1;
class CommunityCard157 extends StatelessWidget{
 final Obj item;
 const CommunityCard157({super.key,required this.item});
 @override Widget build(BuildContext c){
  final title=clean(item['title']),category=clean(item['category']),description=clean(item['description']),image=txt(item['image']),kind=txt(item['type']),url=txt(item['url']);
  if(!safeWhatsAppCommunity(url,kind))return const SizedBox.shrink();
  Widget action(BuildContext c)=>FilledButton.icon(style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:10)),onPressed:()=>openLink(c,Uri.parse(url)),icon:const WhatsAppMark(),label:UmaLabel(kind=='group'?'Unirme al grupo':'Seguir el canal'));
  void expand()=>showDialog<void>(context:c,builder:(c)=>AlertDialog(scrollable:true,title:Text(title),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
   if(validSite(image))assetPicture(image,height:150,fit:BoxFit.contain),gap(8),UmaLabel(category),gap(8),SelectableText(description)
  ]),actions:[IconButton(onPressed:()=>Navigator.pop(c),icon:const Icon(Icons.close)),action(c)]));
  return Card(elevation:0,margin:EdgeInsets.zero,clipBehavior:Clip.antiAlias,child:InkWell(onTap:expand,child:Padding(padding:const EdgeInsets.all(12),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
   ClipRRect(borderRadius:BorderRadius.circular(12),child:SizedBox.square(dimension:MediaQuery.sizeOf(c).width<700?66:96,child:ColoredBox(color:mint,child:IgnorePointer(child:validSite(image)?assetPicture(image,fit:BoxFit.contain):const Center(child:WhatsAppMark()))))),
   const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(title,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17),maxLines:2,overflow:TextOverflow.ellipsis),gap(4),
    UmaLabel(category,style:const TextStyle(fontWeight:FontWeight.w600,color:green)),gap(3),
    if(description.isNotEmpty)...[Text(description,maxLines:3,overflow:TextOverflow.ellipsis),TextButton(onPressed:expand,child:const UmaLabel('Ver detalles'))],
    action(c)
   ]))
  ]))));
 }
}
class CommunityForm extends StatefulWidget{
 final UmaStore s;final String kind;final List<String> categories;const CommunityForm({super.key,required this.s,required this.kind,required this.categories});
 @override State<CommunityForm> createState()=>_CommunityFormState();
}
class _CommunityFormState extends State<CommunityForm> with _DraftGuard157<CommunityForm>{
 @override bool get working=>busy;
 @override bool get modified=>!sent&&(link.text.isNotEmpty||description.text.isNotEmpty||category!=null||consent);
 final form=GlobalKey<FormState>();final link=TextEditingController(),description=TextEditingController();String? category;String status='';bool busy=false,sent=false,consent=false;
 @override void dispose(){link.dispose();description.dispose();super.dispose();}
 Future<void> submit()async{if(busy||sent||!consent||form.currentState?.validate()!=true)return;setState(()=>busy=true);try{
 final r=await widget.s.account.call('POST','$communityEndpoint/submit',body:{'type':widget.kind,'url':link.text.trim(),'category':category,'description':description.text.trim()});if(r['status']!='pending')throw const FormatException('No confirmado');if(mounted)setState((){sent=true;status='Solicitud registrada. El equipo UMA revisará tu enlace antes de publicarlo.';});
 }on ApiFailure catch(e){if(mounted)setState(()=>status=e.status==409?'Ya tienes una solicitud pendiente. Consulta Mis canales y grupos.':'No se confirmó el envío. Comprueba tu sesión y conexión.');}catch(_){if(mounted)setState(()=>status='No se confirmó el envío. Reintenta o consulta Mis canales y grupos.');}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext c)=>guard157(Scaffold(appBar:AppBar(title:UmaLabel(widget.kind=='group'?'Publicar grupo':'Publicar canal')),body:ListView(padding:const EdgeInsets.all(16),children:[Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:920),child:panel(Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[const PromoTile158(label:'Canales y grupos',scene:'header-community',icon:Icons.chat_outlined,height:115),gap(12),heading('Vincula tu comunidad'),gap(),_fields157([TextFormField(controller:link,enabled:!sent&&!busy,onChanged:(_)=>changed157(),autovalidateMode:AutovalidateMode.onUserInteraction,keyboardType:TextInputType.url,decoration:InputDecoration(prefixIcon:const Icon(Icons.link),errorMaxLines:3,label:const UmaLabel('Enlace de WhatsApp'),hintText:widget.kind=='group'?'https://chat.whatsapp.com/…':'https://whatsapp.com/channel/…'),validator:(v)=>safeWhatsAppCommunity(v?.trim()??'',widget.kind)?null:umaValidation(context,'Introduce un enlace válido de WhatsApp')),DropdownButtonFormField<String>(autovalidateMode:AutovalidateMode.onUserInteraction,initialValue:category,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Categoría')),items:[for(final cat in widget.categories)DropdownMenuItem(value:cat,child:UmaLabel(cat,overflow:TextOverflow.ellipsis))],onChanged:sent||busy?null:(v)=>setState(()=>category=v),validator:(v)=>v==null?umaValidation(context,'Selecciona una categoría'):null)]),gap(12),TextFormField(controller:description,enabled:!sent&&!busy,onChanged:(_)=>changed157(),autovalidateMode:AutovalidateMode.onUserInteraction,maxLength:300,maxLines:3,decoration:const InputDecoration(label:UmaLabel('Descripción (opcional)'))),CheckboxListTile(contentPadding:EdgeInsets.zero,value:consent,onChanged:sent||busy?null:(v)=>setState(()=>consent=v==true),title:const UmaLabel('Confirmo que tengo permiso para compartir este enlace públicamente.')),FilledButton(onPressed:busy||sent||!consent?null:submit,child:UmaLabel(busy?'Enviando…':'Enviar para revisión')),if(status.isNotEmpty)...[gap(10),UmaLabel(status)],if(sent)OutlinedButton(onPressed:()=>Navigator.pop(c),child:const UmaLabel('Volver a mis canales y grupos'))]))))) ])));
}
class TransportRequestPage extends StatefulWidget{
 final UmaStore s;final String origin,destination,category;final int passengers,transportId;const TransportRequestPage({super.key,this.category='taxi',required this.s,this.origin='',this.destination='',this.passengers=1,this.transportId=0});
 @override State<TransportRequestPage> createState()=>_TransportRequestPageState();
}
class _TransportRequestPageState extends State<TransportRequestPage>{
 final form=GlobalKey<FormState>();final fields=<String,TextEditingController>{};String category='taxi',status='';bool consent=false,busy=false,sent=false;final uuid=uuid4();
 static const types={'taxi':'Taxis','bus':'Autobuses y minibuses','event':'Transporte para eventos','moving':'Camionetas y mudanzas','cargo':'Transporte de mercancías','other':'Otros transportes'};
 @override void initState(){super.initState();if(types.containsKey(widget.category))category=widget.category;for(final k in ['name','phone','date','capacity','budget','origin','destination','description']){fields[k]=TextEditingController(text:switch(k){'origin'=>widget.origin,'destination'=>widget.destination,'capacity'=>'${widget.passengers}','name'=>clean(widget.s.account.profile['name']),_=>''});}}
 @override void dispose(){for(final f in fields.values)f.dispose();super.dispose();}
 Future<void> submit()async{
 if(busy||sent||!consent||form.currentState?.validate()!=true)return;
 if(!widget.s.account.connected){setState(()=>status='Conecta tu cuenta desde Mi cuenta para registrar la solicitud.');return;}
 setState(()=>busy=true);
 try{final r=await widget.s.account.call('POST','/wp-json/uma-flutter/v1/transport/request',body:{'uuid':uuid,'category':category,'consent':true,'transport_id':widget.transportId,for(final f in fields.entries)f.key:f.value.text.trim()});if((int.tryParse(txt(r['id']))??0)<=0||r['status']!='new')throw const FormatException('No confirmado');if(mounted)setState((){sent=true;status='Solicitud n.º ${txt(r['id'])} registrada en UMA. Consulta su estado en Mi cuenta.';});unawaited(widget.s.account.refresh());}
 catch(_){if(mounted)setState(()=>status='No se confirmó el registro. Conserva este formulario y reintenta; no se crea una segunda solicitud con el mismo identificador.');}finally{if(mounted)setState(()=>busy=false);}
 }
 Widget field(String k,String label,{bool required=false,int lines=1,int max=200,TextInputType? keyboard})=>TextFormField(controller:fields[k],enabled:!sent&&!busy,maxLength:max,maxLines:lines,keyboardType:keyboard,decoration:InputDecoration(label:UmaLabel(label)),validator:(v){if(required&&(v??'').trim().isEmpty)return umaValidation(context,'Completa este campo');if(k=='phone'&&!RegExp(r'^[+0-9 ()-]{6,40}$').hasMatch(v??''))return umaValidation(context,'Introduce un teléfono válido');return null;});
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const UmaLabel('Solicitar transporte')),body:ListView(padding:const EdgeInsets.all(16),children:[Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:680),child:Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 const PromoTile158(label:'Solicitar transporte',scene:'header-request',icon:Icons.directions_car_outlined,height:115),gap(12),heading('Tu próximo trayecto',subtitle:'Describe el servicio. La solicitud quedará registrada de forma privada.'),gap(),
 if(!widget.s.account.connected)OutlinedButton(onPressed:()=>openSite(c,'/perfil/'),child:const UmaLabel('Conectar mi cuenta')),
 DropdownButtonFormField<String>(initialValue:category,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Tipo de transporte')),items:[for(final e in types.entries)DropdownMenuItem(value:e.key,child:UmaLabel(e.value,overflow:TextOverflow.ellipsis))],onChanged:sent?null:(v)=>setState(()=>category=v??'taxi')),gap(10),
 field('origin','Origen / recogida'),gap(4),field('destination','Destino'),gap(4),field('capacity','Pasajeros o carga',max:80),gap(4),
 TextFormField(controller:fields['date'],readOnly:true,decoration:const InputDecoration(label:UmaLabel('Fecha del servicio (opcional)'),suffixIcon:Icon(Icons.calendar_month)),onTap:sent?null:()async{final n=DateTime.now();final d=await showDatePicker(context:c,initialDate:n,firstDate:DateTime(n.year,n.month,n.day),lastDate:DateTime(n.year+2));if(d!=null)fields['date']!.text=d.toIso8601String().split('T').first;}),gap(8),field('budget','Presupuesto orientativo (XAF)',max:80,keyboard:TextInputType.number),gap(4),field('name','Nombre',required:true,max:100),gap(4),field('phone','WhatsApp o teléfono',required:true,max:40,keyboard:TextInputType.phone),gap(4),field('description','Descripción de lo que necesitas',required:true,lines:4,max:2500),CheckboxListTile(contentPadding:EdgeInsets.zero,value:consent,onChanged:sent?null:(v)=>setState(()=>consent=v==true),title:const UmaLabel('Acepto el uso de estos datos para gestionar mi solicitud.')),FilledButton(onPressed:busy||sent||!consent?null:submit,child:UmaLabel(busy?'Enviando…':'Registrar solicitud')),if(status.isNotEmpty)...[gap(10),UmaLabel(status)],if(sent)TextButton(onPressed:()=>Navigator.pop(c),child:const UmaLabel('Volver a Transporte'))
 ]))))]));
}
class TransportRequestsPanel extends StatefulWidget{
 final UmaStore s;const TransportRequestsPanel({super.key,required this.s});
 @override State<TransportRequestsPanel> createState()=>_TransportRequestsPanelState();
}
class _TransportRequestsPanelState extends State<TransportRequestsPanel>{
 List<Obj> items=[];bool busy=false;String status='';
 @override void initState(){super.initState();unawaited(load());}
 Future<void> load()async{if(busy)return;setState(()=>busy=true);try{final r=await widget.s.account.call('GET','/wp-json/uma-flutter/v1/transport/requests/mine');if(mounted)setState((){items=objs(r['items']);status='';});}catch(_){if(mounted)setState(()=>status='No se pudo consultar tus solicitudes.');}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext c)=>panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[heading('Mis solicitudes de transporte',trailing:IconButton(tooltip:umaLocalize(c,'Actualizar solicitudes'),onPressed:busy?null:load,icon:const Icon(Icons.refresh))),if(busy)const LinearProgressIndicator(),if(status.isNotEmpty)UmaLabel(status),if(!busy&&items.isEmpty&&status.isEmpty)const UmaLabel('No hay solicitudes registradas.'),for(final x in items)...[gap(8),Text(clean(x['title']),style:const TextStyle(fontWeight:FontWeight.bold)),UmaLabel('Origen: ${clean(x['origin'])} · Destino: ${clean(x['destination'])}'),UmaLabel('Pasajeros/carga: ${clean(x['capacity'])}'),Text(clean(x['description'])),UmaLabel('Estado: ${x['status']=='new'?'Nueva · pendiente de gestión':clean(x['status'])}',style:const TextStyle(color:green)),const Divider()]]));
}

