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
import 'model.dart';
import 'account.dart';
import 'platform_picture.dart';
import 'dart:convert';
import 'web_context.dart';
part 'localization.dart';
part 'jobs.dart';
part 'reactions.dart';
part 'extensions.dart';
part 'directory.dart';

const green=Color(0xff08703e), navy=Color(0xff102e4c), bg=Color(0xfff1f6f2);
const mint=Color(0xffe4f3e8);
void main()=>runApp(UmaApp(store:UmaStore()));
class UmaApp extends StatefulWidget{final UmaStore store;const UmaApp({super.key,required this.store});@override State<UmaApp> createState()=>_UmaAppState();}
class _UmaAppState extends State<UmaApp> with WidgetsBindingObserver{
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);unawaited(widget.store.init());}
 @override void didChangeAppLifecycleState(AppLifecycleState s){widget.store.background=s==AppLifecycleState.paused||s==AppLifecycleState.hidden||s==AppLifecycleState.detached;if(s==AppLifecycleState.resumed&&widget.store.ready)unawaited(widget.store.refresh(force:true));}
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);widget.store.dispose();super.dispose();}
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:widget.store,builder:(c,_)=>MaterialApp(builder:(context,child)=>UmaLocaleScope(lang:widget.store.lang,child:child!),initialRoute:'/',debugShowCheckedModeBanner:false,title:'Un Millón de Anuncios',locale:Locale(widget.store.lang),supportedLocales:const [Locale('es'),Locale('fr'),Locale('en'),Locale('pt'),Locale('zh'),Locale('ar')],localizationsDelegates:GlobalMaterialLocalizations.delegates,theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:green,primary:green,surface:Colors.white),scaffoldBackgroundColor:bg,useMaterial3:true,filledButtonTheme:FilledButtonThemeData(style:FilledButton.styleFrom(minimumSize:const Size(48,48),backgroundColor:green,foregroundColor:Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)))),inputDecorationTheme:const InputDecorationTheme(border:OutlineInputBorder(),filled:true)),darkTheme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:green,brightness:Brightness.dark),useMaterial3:true),themeMode:widget.store.dark?ThemeMode.dark:ThemeMode.light,home:Shell(store:widget.store)));
}

Future<void> openLink(BuildContext context,Uri uri)async{try{if(!await launchUrl(uri,mode:LaunchMode.externalApplication))throw StateError('open');}catch(_){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:UmaLabel('No se pudo abrir el enlace. Comprueba la conexión.')));}}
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
 bool _permissionShown=false; bool didOpen=false;
 final history=<int>[]; int active=0;String publishCategory='';Map<String,String> rideParams={};String search='',filter='',transportFilter='';int transportJump=0;final ctrl=TextEditingController();final visited=<int>{0};final key=GlobalKey<ScaffoldState>();final contentNav=GlobalKey<NavigatorState>();final revision=ValueNotifier<int>(0);
 UmaStore get s=>widget.store;
 @override void initState(){super.initState();_internalRoute=route;}
 void select(int i){contentNav.currentState?.popUntil((r)=>r.isFirst);setState((){if(i!=active){history.add(active);if(history.length>40)history.removeAt(0);}active=i;visited.add(i);revision.value++;});}
 void goBack(){if(contentNav.currentState?.canPop()??false){contentNav.currentState!.pop();return;}setState((){active=history.isEmpty?0:history.removeLast();visited.add(active);revision.value++;});}
 void category(String id){contentNav.currentState?.popUntil((r)=>r.isFirst);setState((){if(active!=1)history.add(active);search='';filter=id;active=1;visited.add(1);revision.value++;});}
 void query(String q){contentNav.currentState?.popUntil((r)=>r.isFirst);setState((){if(active!=1)history.add(active);search=q;filter='';active=1;visited.add(1);revision.value++;});}
 void route(String p){final u=Uri.tryParse(p);final path=u?.path??p;
 if(!permittedRoute(p))return;
 void push(Widget w){contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>w));}
 final params=u?.queryParameters??const <String,String>{};
 if(isJobRoute(p)){push(JobRoute(s:s,path:p,route:route,detail:detail));return;}
 if(path=='/crear-directorio/'||path=='/publica-tu-negocio/'){push(DirectoryFormPage(s:s,initialType:params['tipo']??'local'));return;}
 if(path=='/editar-anuncio/'&&validRecordId(params['id'])){push(ListingEditor(s:s,id:params['id']!));return;}
 if(path=='/panel-admin-publicaciones/'){push(ModerationQueue(s:s));return;}
 if(path=='/app-recordatorios/'){route('/notificaciones/');return;}
 if(const {'/directorio-empresarial/','/empresas/','/catalogos/'}.contains(path)){select(2);return;}
 if(const {'/clinicas/','/directorios-clinicas/','/farmacias/','/directorios-farmacias/'}.contains(path)){route('/directorios/?sector='+ (path.contains('clinicas')?'clínica':'farmacia'));return;}
 if(path=='/canales-y-redes/'){select(3);return;}
 if(const {'/contactar-publicidad/','/solicitud-publicidad/'}.contains(path)){unawaited(showWhatsApp(context));return;}
 if(const {'/planes-de-pago/','/publicidad/','/espacios-publicitarios/','/tarifas-comerciales/'}.contains(path)){route('/planes/');return;}
 if(path=='/app-almacenamiento/'){push(StorageView(s:s));return;}
 if(path.startsWith('/vincular-')&&path.endsWith('-whatsapp/')){push(CommunityStart(s:s,group:path.contains('grupo')));return;}
 if(path=='/anuncios/'&&validRecordId(params['id'])){push(LiveListingPage(s:s,id:params['id']!,transport:params['type']=='transport'));return;}
 if(path.startsWith('/category/')){final terms=u!.pathSegments.where((a)=>a.isNotEmpty).toList();if(terms.length>1&&RegExp(r'^[a-z0-9-]+$').hasMatch(terms.last)){category(terms.last);return;}}
 if(path=='/categorias/'&&validRecordId(params['id'])){category(params['id']!);return;}
 if(path=='/buscar/'||params['s']!=null){query(params['s']??params['q']??'');return;}
 if(path=='/mi-cuenta/'||path=='/mis-anuncios/'||path=='/acceder/'){select(7);return;}
 if(path=='/publicar-anuncio/'||path=='/publicacion/'){select(4);return;}
 if(path=='/publicar/'&&validRecordId(params['categoria'])){publishCategory=params['categoria']!;select(4);return;}
 if(path=='/directorios/'&&params['sector']!=null){push(Scaffold(appBar:AppBar(title:const UmaLabel('Directorios')),body:ListView(padding:const EdgeInsets.all(16),children:[NativePublicModule(s:s,kind:'directories',route:route,initialFilter:params['sector']!)])));return;}
 
 if(const {'/publicar-transporte/','/vincular-transporte/','/registrar-conductor-transporte/','/registrar-empresa-transporte/'}.contains(path)){final kind=path=='/registrar-conductor-transporte/'?'driver':path=='/registrar-empresa-transporte/'?'company':'vehicle';contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>TransportRegistrationPage(s:s,kind:kind)));return;}
 if(path=='/solicitar-transporte/'){contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>TransportRequestPage(s:s)));return;}
 if(path=='/canales-de-whatsapp/'||path=='/grupos-de-whatsapp/'||path=='/vincular-canal-whatsapp/'||path=='/vincular-grupo-whatsapp/'){select(3);return;}
if(path=='/solicitar-publicidad/'){unawaited(showWhatsApp(context));return;}
 final transportTypes={'/transporte-para-eventos/':'','/buscar-taxi/':'Taxi','/buscar-autobus/':'Autobús','/buscar-mudanzas/':'Mudanzas','/transporte-mercancias/':'Mercancías','/empresas-de-transporte/':'','/buscar-transporte/':'','/buscar-transporte-avanzado/':'','/explorar-transportes/':'','/transporte-cerca-de-mi/':'','/comparar-transportes/':''};
 if(transportTypes.containsKey(path)||(path=='/transporte/'&&params.isNotEmpty)){contentNav.currentState?.popUntil((r)=>r.isFirst);setState((){if(active!=5)history.add(active);rideParams=params;transportFilter={'taxi':'Taxi','bus':'Autobús','cargo':'Mercancías','moving':'Mudanzas'}[u?.queryParameters['tipo']]??transportTypes[path]??'';active=5;visited.add(5);transportJump++;revision.value++;});return;}
 if(path=='/rutas-de-transporte/'){contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>Scaffold(appBar:AppBar(title:const UmaLabel('Rutas y horarios')),body:ListView(padding:const EdgeInsets.all(16),children:[TransportRoutes(s:s)]))));return;}

 final idx=const {'/':0,'/categorias/':1,'/directorios/':2,'/comunidad-whatsapp/':3,'/publicar/':4,'/transporte/':5,'/empleos/':6,'/perfil/':7}.containsKey(path)?const {'/':0,'/categorias/':1,'/directorios/':2,'/comunidad-whatsapp/':3,'/publicar/':4,'/transporte/':5,'/empleos/':6,'/perfil/':7}[path]:null;if(idx!=null){contentNav.currentState?.popUntil((r)=>r.isFirst);select(idx);return;}if(path=='/registro/'||path=='/recuperar-cuenta/'){contentNav.currentState?.popUntil((r)=>r.isFirst);select(7);return;}if(path=='/notificaciones/'){if(s.account.connected)unawaited(s.account.refreshNotices());contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>Notices(s:s)));return;}if(path=='/video-stock/'){contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>Scaffold(appBar:AppBar(title:const UmaLabel('Vídeos y Stories')),body:ListView(padding:const EdgeInsets.all(16),children:[ListingGrid(items:s.listings.where((l)=>l.videos.isNotEmpty).toList(),onTap:detail,s:s)]))));return;}if(path=='/anuncios/'){contentNav.currentState?.popUntil((r)=>r.isFirst);query('');return;}if(path=='/planes/'||path=='/planes-publicacion/'){contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>Scaffold(appBar:AppBar(title:const UmaLabel('Planes de publicación')),body:ListView(padding:const EdgeInsets.all(16),children:[NativePublicModule(s:s,kind:'plans',route:route)]))));return;}if(path=='/inmobiliarias/'){category('12');return;}if(path=='/educacion/'){category('82');return;}if(path=='/tiendas-productos/'){category('');return;}final available=s.allListings.where((l)=>Uri.tryParse(l.url)?.path==path);if(available.isNotEmpty){detail(available.first);return;}if(!permittedRoute(p))return;contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>RouteScreen(s:s,path:p)));}
 void detail(Listing l)=>contentNav.currentState?.push(MaterialPageRoute(builder:(_)=>Detail(s:s,item:l)));
 @override void dispose(){_internalRoute=null;ctrl.dispose();revision.dispose();super.dispose();}
 @override Widget build(BuildContext c){final w=MediaQuery.sizeOf(c).width;final wide=w>=950;if(s.ready&&!didOpen){didOpen=true;final p=initialUmaRoute();if(p!='/'&&permittedRoute(p)){WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)route(p);});}}if(isAndroid&&s.ready&&!_permissionShown){_permissionShown=true;WidgetsBinding.instance.addPostFrameCallback((_)async{try{if(mounted&&s.prefs.getBool('uma.permissions.151')!=true){await permissions(context);await s.prefs.setBool('uma.permissions.151',true);}}catch(_){}});}return Scaffold(key:key,drawer:Drawer(child:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[assetPicture('assets/logo.webp',height:60),gap(),for(var i=0;i<primary.length;i++)ListTile(leading:Icon(primary[i].icon),title:Text(s.label(primaryKeys[i],primary[i].label)),selected:i==active,onTap:(){Navigator.pop(c);select(i);}),const Divider(),ListTile(leading:const Icon(Icons.more_horiz),title:const UmaLabel('Más opciones'),onTap:(){Navigator.pop(c);menu();})]))),body:SafeArea(child:Column(children:[
 StatusRibbon(s:s),
 Material(color:Theme.of(c).colorScheme.surface,elevation:1,child:Column(children:[
 Padding(padding:EdgeInsets.symmetric(horizontal:wide?14:3,vertical:wide?6:4),child:Row(children:[
   HeaderAction(label:'Abrir menú',icon:Icons.menu,wide:false,onTap:()=>key.currentState!.openDrawer()),
   Expanded(child:InkWell(onTap:()=>select(0),child:Align(alignment:Alignment.centerLeft,child:ConstrainedBox(constraints:BoxConstraints(maxWidth:wide?235:155),child:Container(color:Colors.transparent,padding:const EdgeInsets.symmetric(horizontal:4,vertical:3),child:assetPicture('assets/logo.webp',height:wide?44:30,fit:BoxFit.contain,alignment:Alignment.centerLeft,semanticLabel:'Un Millón de Anuncios')))))),
   if(wide)Expanded(flex:2,child:Text(s.label('slogan','Publica lo que vendes y encuentra lo que buscas'),textAlign:TextAlign.center,style:const TextStyle(color:green,fontWeight:FontWeight.w700,fontSize:13),maxLines:1,overflow:TextOverflow.ellipsis)),
   HeaderAction(label:'Volver atrás',icon:Icons.arrow_back,wide:false,onTap:goBack),
   HeaderAction(label:'Buscar anuncios',icon:Icons.search,wide:wide,short:s.label('search','Buscar'),onTap:searchDialog),
   if(wide)HeaderAction(label:'Actualizar',icon:Icons.refresh,wide:true,onTap:()=>s.refresh(force:true)),
   if(w>=365)HeaderAction(label:'WhatsApp',icon:Icons.chat_outlined,wide:wide,custom:const WhatsAppMark(),onTap:()=>showWhatsApp(c)),
   HeaderAction(label:'Notificaciones',icon:Icons.notifications_outlined,wide:wide,count:s.account.notices.where((n)=>n['read']!=true).length,onTap:()=>route('/notificaciones/')),
   HeaderAction(label:'Idiomas',icon:Icons.language,wide:wide,short:wide&&(!isAndroid)?null:s.lang.toUpperCase(),custom:LanguageBadge(s.lang),onTap:languages),
   HeaderAction(label:'Más opciones',icon:Icons.more_vert,wide:false,onTap:menu),
 ])),
 if(wide)DesktopNav(active:active,select:select,s:s),
 ])),
 gap(5),AdvertisingStrip(s:s,onTap:route),gap(5),
 Expanded(child:NavigatorPopHandler<Object?>(onPopWithResult:(result){if(contentNav.currentState?.canPop()??false)contentNav.currentState!.pop(result);},child:Navigator(key:contentNav,onGenerateRoute:(settings)=>MaterialPageRoute(settings:settings,builder:(_)=>ListenableBuilder(listenable:Listenable.merge([s,revision]),builder:(_,__)=>!s.ready?const Center(child:UmaLabel('Un Millón de Anuncios')):IndexedStack(index:active,children:List.generate(primary.length,(i)=>visited.contains(i)?TickerMode(enabled:i==active,child:screen(i)):const SizedBox.shrink()))))))),
 if(!wide)MobileBar(active:active,select:select,s:s)
 ])));}
 Widget page(Widget child,String id)=>RefreshIndicator(onRefresh:()=>s.refresh(force:true),child:ListView(key:PageStorageKey(id),padding:EdgeInsets.all(MediaQuery.sizeOf(context).width<480?10:16),physics:const AlwaysScrollableScrollPhysics(),children:[Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1160),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[child,gap(22),UmaFooter(route:route)])))]));
 Widget screen(int i){switch(i){
 case 0:return page(Home(s:s,route:route,category:category,detail:detail,query:query),'home');
 case 1:return page(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[SectionPromo(online:s.online,kind:'categories',route:route),gap(10),Categories(s:s,filter:filter,search:search,onFilter:category,detail:detail,onClear:()=>query(''))]),'categories');
 case 2:return page(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[SectionPromo(online:s.online,kind:'directories',route:route),gap(10),NativePublicModule(s:s,kind:'directories',route:route),gap(),Services(s:s,title:'Gestionar directorio',routes:const [('/crear-directorio/','Crear mi directorio')],route:route)]),'dirs');
 case 3:return page(CommunityPage(s:s,route:route),'community');
 case 4:return Publication(key:ValueKey('publication-${s.account.profile['id']??'guest'}-$publishCategory'),s:s,initialCategory:publishCategory);
 case 5:return page(Transport(key:ValueKey('transport-$transportJump'),s:s,route:route,detail:detail,initialType:transportFilter,initialParams:rideParams),'transport');
 case 6:return page(JobsHub(s:s,route:route,detail:detail),'jobs');
 default:return page(Account(s:s,detail:detail,route:route),'account');}}
 void searchDialog(){showDialog<void>(context:context,builder:(c)=>AlertDialog(title:const UmaLabel('Buscar anuncios'),content:TextField(controller:ctrl,autofocus:true,textInputAction:TextInputAction.search,onSubmitted:(v){Navigator.pop(c);query(v.trim());},decoration:InputDecoration(labelText:umaLocalize(c,'Buscar'),hintText:umaLocalize(c,'Producto, servicio, categoría o ubicación'),isDense:true,contentPadding:EdgeInsets.symmetric(horizontal:12,vertical:9))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const UmaLabel('Cancelar')),FilledButton(onPressed:(){Navigator.pop(c);query(ctrl.text.trim());},child:const UmaLabel('Buscar'))]));}
 void menu(){showModalBottomSheet(context:context,isScrollControlled:true,showDragHandle:true,builder:(c)=>SafeArea(child:ConstrainedBox(constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(c).height*.8),child:ListView(shrinkWrap:true,padding:const EdgeInsets.fromLTRB(16,0,16,20),children:[heading('Más opciones'),gap(),ListTile(leading:const Icon(Icons.refresh,color:green),title:const UmaLabel('Actualizar contenidos'),onTap:(){Navigator.pop(c);s.refresh(force:true);}),ListTile(leading:const WhatsAppMark(),title:const UmaLabel('Contactar por WhatsApp'),onTap:(){Navigator.pop(c);showWhatsApp(context);}),ListTile(leading:const Icon(Icons.science_outlined,color:green),title:const UmaLabel('¿Quieres ser tester?'),onTap:(){Navigator.pop(c);openLink(context,Uri.parse('https://play.google.com/apps/testing/com.unmillondeanuncios.app'));}),ListTile(leading:const Icon(Icons.shop_outlined,color:green),title:const UmaLabel('Instalar desde Google Play'),onTap:(){Navigator.pop(c);openLink(context,Uri.parse('https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app'));}),for(final a in [(Icons.storefront_outlined,'Directorios','/directorios/'),(Icons.work_outline,'Empleos','/empleos/'),(Icons.chat_bubble_outline,'Canales y grupos','/comunidad-whatsapp/'),(Icons.apps,'Nuestras aplicaciones','/aplicacion/'),(Icons.campaign_outlined,'Publicidad y planes','/planes/'),(Icons.support_agent,'Centro de ayuda','/centro-de-informacion/'),(Icons.contact_support_outlined,'Contacto','/contacto/'),(Icons.privacy_tip_outlined,'Privacidad','/privacidad/'),(Icons.description_outlined,'Términos','/terminos/')])ListTile(leading:CircleAvatar(backgroundColor:green.withAlpha(23),foregroundColor:green,child:Icon(a.$1)),title:UmaLabel(a.$2),onTap:(){Navigator.pop(c);route(a.$3);}),SwitchListTile(secondary:const Icon(Icons.dark_mode_outlined),title:const UmaLabel('Modo noche'),value:s.dark,onChanged:(_){s.theme();Navigator.pop(c);}),const Divider(),ListTile(leading:const Icon(Icons.security_outlined,color:green),title:const UmaLabel('Permisos de la aplicación'),onTap:(){Navigator.pop(c);permissions(context);}),ListTile(leading:const Icon(Icons.language,color:green),title:const UmaLabel('Idiomas'),subtitle:Text(s.lang.toUpperCase()),onTap:(){Navigator.pop(c);languages();})]))));}
 void languages(){showModalBottomSheet(context:context,showDragHandle:true,builder:(c)=>SafeArea(child:ListView(shrinkWrap:true,children:[for(final x in [('es','Español'),('fr','Français'),('en','English'),('pt','Português'),('zh','中文'),('ar','العربية')])ListTile(title:Text(x.$2),leading:LanguageBadge(x.$1),trailing:s.lang==x.$1?const Icon(Icons.check_circle,color:green):null,onTap:(){s.language(x.$1);Navigator.pop(c);})])));}
}
class Promo extends StatefulWidget{final List<Obj> items;final void Function(String) tap;final double height;const Promo({super.key,required this.items,required this.tap,required this.height});@override State<Promo> createState()=>_PromoState();}
class _PromoState extends State<Promo>{final p=PageController();Timer? t;int current=0;@override void initState(){super.initState();t=Timer.periodic(const Duration(seconds:6),(_){if(p.hasClients&&widget.items.length>1&&TickerMode.of(context)){p.animateToPage((current+1)%widget.items.length,duration:const Duration(milliseconds:250),curve:Curves.easeOut);}});}@override void dispose(){t?.cancel();p.dispose();super.dispose();}
 @override Widget build(BuildContext c){if(widget.items.isEmpty)return const SizedBox.shrink();return Column(children:[SizedBox(height:widget.height,child:ClipRRect(borderRadius:BorderRadius.circular(16),child:PageView(controller:p,onPageChanged:(i)=>setState(()=>current=i),children:[for(final a in widget.items)Semantics(button:true,label:txt(a['title']),child:InkWell(onTap:()=>widget.tap(txt(a['path'])),child:txt(a['kind'])=='hero'&&!txt(a['image']).endsWith('hero-4.webp')?Container(color:mint,child:Row(children:[Expanded(flex:5,child:assetPicture(txt(a['image']),fit:BoxFit.contain)),Expanded(flex:5,child:Padding(padding:const EdgeInsets.all(14),child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[Text(txt(a['title']),maxLines:4,overflow:TextOverflow.ellipsis,style:const TextStyle(color:navy,fontSize:16,fontWeight:FontWeight.w800)),gap(8),const UmaLabel('Ver anuncio →',style:TextStyle(color:green,fontWeight:FontWeight.w700))])))])):ColoredBox(color:mint,child:assetPicture(txt(a['image']),fit:BoxFit.contain,alignment:Alignment.center)))) ]))),gap(7),Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(tooltip:umaLocalize(c,'Anterior'),onPressed:()=>p.animateToPage((current-1+widget.items.length)%widget.items.length,duration:const Duration(milliseconds:180),curve:Curves.easeOut),icon:const Icon(Icons.chevron_left)),Flexible(child:Wrap(alignment:WrapAlignment.center,children:[for(var i=0;i<widget.items.length;i++)Container(width:current==i?18:7,height:7,margin:const EdgeInsets.all(3),decoration:BoxDecoration(color:current==i?green:green.withAlpha(60),borderRadius:BorderRadius.circular(10)))])),IconButton(tooltip:umaLocalize(c,'Siguiente'),onPressed:()=>p.animateToPage((current+1)%widget.items.length,duration:const Duration(milliseconds:180),curve:Curves.easeOut),icon:const Icon(Icons.chevron_right))])]);}}
class Home extends StatelessWidget{
 final UmaStore s; final void Function(String) route,category,query; final void Function(Listing) detail;
 const Home({super.key,required this.s,required this.route,required this.category,required this.detail,required this.query});
 @override Widget build(BuildContext c)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  LatestCarousel(items:s.listings.take(20).toList(),detail:detail),gap(10),PublicMetrics(s:s),gap(12),
  LayoutBuilder(builder:(c,co){
   final wide=co.maxWidth>=720;
   final welcome=Container(width:double.infinity,padding:const EdgeInsets.all(20),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[navy,green])),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text(s.label('welcome','Bienvenido a Un Millón de Anuncios'),style:const TextStyle(color:Colors.white,fontSize:26,fontWeight:FontWeight.w800,height:1.15)),gap(8),
     Text(s.label('slogan','Publica lo que vendes y encuentra lo que buscas'),style:const TextStyle(color:Colors.white,fontSize:15)),gap(12),
     Wrap(spacing:8,runSpacing:6,children:[FilledButton(style:FilledButton.styleFrom(backgroundColor:Colors.white,foregroundColor:green),onPressed:()=>route('/publicar/'),child:Text(s.label('free_publish','Publicar gratis'))),OutlinedButton(style:OutlinedButton.styleFrom(foregroundColor:Colors.white,side:const BorderSide(color:Colors.white)),onPressed:()=>query(''),child:Text(s.label('explore','Explorar')))])
   ]));
   final small=ClassicCampaignGrid(route:route,online:s.online);
   if(wide)return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(flex:7,child:Column(children:[welcome,gap(12),small])),const SizedBox(width:16),Expanded(flex:4,child:panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[heading('Vídeos y Stories'),gap(8),VideoStories(s:s,detail:detail,route:route),TextButton.icon(onPressed:()=>route('/video-stock/'),icon:const Icon(Icons.play_circle_outline),label:const UmaLabel('Video Stock'))]))) ]);
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[welcome,gap(14),small]);
  }),gap(),
  heading('Servicios principales'),gap(8),
  LayoutBuilder(builder:(c,co)=>GridView.count(crossAxisCount:co.maxWidth>=720?4:2,childAspectRatio:(co.maxWidth-(co.maxWidth>=720?24:8))/(co.maxWidth>=720?4:2)/72,crossAxisSpacing:8,mainAxisSpacing:8,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),children:[
   for(final a in [(Icons.directions_car_outlined,'Transporte','/transporte/'),(Icons.storefront_outlined,'Directorios','/directorios/'),(Icons.work_outline,'Empleos','/empleos/'),(Icons.chat_bubble_outline,'Canales y grupos','/comunidad-whatsapp/'),(Icons.local_shipping_outlined,'Importación','/importadores/'),(Icons.video_library_outlined,'Video Stock','/video-stock/'),(Icons.campaign_outlined,'Planes','/planes/'),(Icons.school_outlined,'Educación','/educacion/')])
    Material(color:Theme.of(c).colorScheme.surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),side:BorderSide(color:green.withAlpha(34))),child:InkWell(borderRadius:BorderRadius.circular(14),onTap:()=>route(a.$3),child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[CircleAvatar(backgroundColor:mint,foregroundColor:green,child:Icon(a.$1)),const SizedBox(width:8),Expanded(child:UmaLabel(a.$2,style:const TextStyle(fontWeight:FontWeight.w700),maxLines:2))]))))
  ])),gap(),heading('Anuncios recientes',trailing:TextButton(onPressed:()=>query(''),child:const UmaLabel('Ver todos'))),gap(8),ListingGrid(items:s.listings.take(20).toList(),onTap:detail,s:s),
  gap(),heading('Destacados'),gap(8),ListingGrid(items:s.listings.where((x)=>x.raw['featured']==true||x.raw['featured']==1).take(8).toList(),onTap:detail,s:s),gap(),heading('Más vistos'),gap(8),ListingGrid(items:(s.listings.where((x)=>(num.tryParse(txt(x.raw['views']))??0)>0).toList()..sort((a,b)=>(num.tryParse(txt(b.raw['views']))??0).compareTo(num.tryParse(txt(a.raw['views']))??0))).take(8).toList(),onTap:detail,s:s),
  gap(),heading('Explora por categoría',trailing:TextButton(onPressed:()=>category(''),child:const UmaLabel('Ver todas'))),gap(8),CategoryTiles(items:s.categories.toList(),onTap:category),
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
  gap(),CompactSocial(s:s),gap(10),WhatsAppCard(s:s)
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
 @override Widget build(BuildContext c)=>Container(width:25,height:25,decoration:const BoxDecoration(color:Color(0xff25D366),shape:BoxShape.circle),child:const Stack(alignment:Alignment.center,children:[Icon(Icons.chat_bubble_outline_rounded,size:23,color:Colors.white),Padding(padding:EdgeInsets.only(bottom:2),child:Icon(Icons.call_rounded,size:13,color:Colors.white))]));
}
class SocialMark extends StatelessWidget{
 final String name;final IconData icon;final Color color;const SocialMark({super.key,required this.name,required this.icon,required this.color});
 @override Widget build(BuildContext c)=>Container(width:27,height:27,decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(7),gradient:name=='Instagram'?const LinearGradient(colors:[Color(0xff833ab4),Color(0xfffd1d1d),Color(0xfffcb045)],begin:Alignment.topLeft,end:Alignment.bottomRight):null),child:Icon(icon,color:Colors.white,size:18));
}
const themeCampaigns=[
 ('Nuestras aplicaciones','https://unmillondeanuncios.online/wp-content/themes/uma2268/assets/uma-apps43/diciembre/aplicaciones-panorama.webp','/aplicacion/'),
 ('Impulsa tu negocio','https://unmillondeanuncios.online/wp-content/themes/uma2268/assets/uma-apps43/diciembre/dic-publicita-mov.webp','/planes-publicacion/'),
 ('Encuentra empleo','https://unmillondeanuncios.online/wp-content/themes/uma2268/assets/images/uma-campaign-mobile-05.webp?v=23.51.21','/empleos/'),
 ('Opciones de transporte','https://unmillondeanuncios.online/wp-content/themes/uma2268/assets/images/uma-campaign-mobile-08.webp?v=23.51.21','/transporte/'),
 ('Impulsa tu tienda','https://unmillondeanuncios.online/wp-content/themes/uma2268/assets/images/uma-campaign-mobile-06.webp?v=23.51.21','/tiendas-productos/'),
];
class SectionPromo extends StatelessWidget{
 final String kind;final void Function(String) route;final bool online;const SectionPromo({super.key,required this.kind,required this.route,required this.online});
 @override Widget build(BuildContext c){final a=switch(kind){'transport'=>themeCampaigns[3],'jobs'=>('Nuevas oportunidades laborales','https://unmillondeanuncios.online/wp-content/themes/uma2268/assets/images/uma-employment-work-promo.webp','/empleos/'),'directories'=>themeCampaigns[1],'community'=>('Comunidad UMA','https://unmillondeanuncios.online/wp-content/themes/uma2268/assets/uma-apps43/campanas/atencion-guinea-comunidad.webp','/aplicacion/'),_=>themeCampaigns[4]};return ClipRRect(borderRadius:BorderRadius.circular(14),child:Semantics(label:a.$1,button:true,child:InkWell(onTap:()=>route(a.$3),child:ColoredBox(color:mint,child:!online?LocalPromotion(a.$1,switch(kind){'jobs'=>Icons.work_outline,'transport'=>Icons.directions_car_outlined,'community'=>Icons.chat_bubble_outline,_=>Icons.storefront_outlined},height:130):assetPicture(a.$2,height:130,width:double.infinity,fit:BoxFit.contain,semanticLabel:a.$1)))));}
}
Future<void> showWhatsApp(BuildContext c)async{
 final mode=await showModalBottomSheet<String>(context:c,showDragHandle:true,builder:(d)=>SafeArea(child:Padding(padding:const EdgeInsets.all(16),child:Column(mainAxisSize:MainAxisSize.min,children:[heading('WhatsApp · Atención UMA'),gap(),ListTile(leading:const WhatsAppMark(),title:const UmaLabel('Contactar con UMA'),onTap:()=>Navigator.pop(d,'contact')),ListTile(leading:const Icon(Icons.campaign_outlined,color:green),title:const UmaLabel('Solicitar publicación o publicidad'),subtitle:const UmaLabel('WhatsApp, Google Ads, Meta Ads y más'),onTap:()=>Navigator.pop(d,'promotion'))]))));
 if(mode==null||!c.mounted)return;
 final name=TextEditingController(),phone=TextEditingController(),message=TextEditingController();final fields=GlobalKey<FormState>();final selected=<String>{};String? payload;
 try{
  if(mode=='promotion'){
   payload=await showDialog<String>(context:c,builder:(d)=>StatefulBuilder(builder:(d,set)=>AlertDialog(title:const UmaLabel('Solicitar publicidad'),content:SingleChildScrollView(child:Form(key:fields,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    TextFormField(controller:name,maxLength:100,decoration:const InputDecoration(label:UmaLabel('Nombre o empresa')),validator:(v)=>(v??'').trim().isEmpty?'Indica tu nombre o empresa':null),gap(8),
    TextFormField(controller:phone,maxLength:80,decoration:const InputDecoration(label:UmaLabel('Teléfono o correo de contacto')),validator:(v)=>(v??'').trim().isEmpty?'Indica cómo podemos contactarte':null),gap(8),
    TextFormField(controller:message,maxLines:4,maxLength:600,decoration:const InputDecoration(label:UmaLabel('¿Qué deseas promocionar?')),validator:(v)=>(v??'').trim().isEmpty?'Describe tu solicitud':null),gap(8),
    const UmaLabel('¿Dónde quieres promocionarlo?'),Wrap(spacing:6,runSpacing:4,children:[for(final item in ['WhatsApp','Google Ads','Meta Ads','Web UMA','Otras redes'])FilterChip(label:Text(item),selected:selected.contains(item),onSelected:(v)=>set((){if(v){selected.add(item);}else{selected.remove(item);}}))]),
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
 @override Widget build(BuildContext c)=>Card(margin:EdgeInsets.zero,elevation:0,child:Padding(padding:const EdgeInsets.all(9),child:Row(children:[Text(s.label('follow','Síguenos'),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:12)),const SizedBox(width:4),Expanded(child:Wrap(alignment:WrapAlignment.end,spacing:2,runSpacing:2,children:[for(final a in socialLinks.where((x)=>x.$2!='WhatsApp'))Tooltip(message:a.$2,child:InkWell(onTap:()=>openLink(c,Uri.parse(a.$3)),borderRadius:BorderRadius.circular(7),child:SizedBox(width:30,height:34,child:SocialMark(name:a.$2,icon:a.$1,color:a.$4))))]))])));
}
IconData catIcon(String id)=>switch(id){'2'=>Icons.directions_car,'12'=>Icons.home_work_outlined,'26'=>Icons.work_outline,'82'=>Icons.school_outlined,'406'=>Icons.local_taxi_outlined,'19'=>Icons.devices,'32'=>Icons.storefront,'70'=>Icons.health_and_safety_outlined,_=>Icons.category_outlined};
class CategoryTiles extends StatelessWidget{final List<Obj> items;final void Function(String) onTap;const CategoryTiles({super.key,required this.items,required this.onTap});@override Widget build(BuildContext c)=>LayoutBuilder(builder:(c,co){final count=co.maxWidth>=650?4:2;return GridView.builder(physics:const NeverScrollableScrollPhysics(),shrinkWrap:true,itemCount:items.length,gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:count,mainAxisExtent:73,crossAxisSpacing:8,mainAxisSpacing:8),itemBuilder:(c,i){final a=items[i];return Card(margin:EdgeInsets.zero,elevation:0,child:InkWell(borderRadius:BorderRadius.circular(12),onTap:()=>onTap(txt(a['value'])),child:Padding(padding:const EdgeInsets.all(9),child:Row(children:[Icon(catIcon(txt(a['value'])),color:green,size:27),const SizedBox(width:8),Expanded(child:UmaLabel(txt(a['label']),style:const TextStyle(fontWeight:FontWeight.w600),maxLines:2,overflow:TextOverflow.ellipsis))]))));});});}
class Categories extends StatelessWidget{
 final UmaStore s;final String filter,search;final void Function(String) onFilter;final void Function() onClear;final void Function(Listing) detail;
 const Categories({super.key,required this.s,required this.filter,required this.search,required this.onFilter,required this.onClear,required this.detail});
 @override Widget build(BuildContext c){
  final result=s.listings.where((x)=>x.matches(search,filter)).toList();
  final terms=classicCategoryTerms(s.catalog);
  final selected=filter.isEmpty?null:maybeFirst(s.categories.where((t)=>txt(t['value'])==filter));
  final parentSlug=selected==null?filter:fold(txt(selected['label'])).replaceAll(RegExp(r'[^a-z0-9]+'),'-').replaceAll(RegExp(r'^-|-$'),'');
  final subset=terms.where((t)=>search.isNotEmpty?fold(txt(t['label'])).contains(fold(search)):filter.isNotEmpty?txt(t['parent'])==parentSlug:false).toList();
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   heading('Categorías',subtitle:'Productos, servicios y oportunidades'),gap(),
   if(filter.isEmpty&&search.isEmpty)CategoryTiles(items:s.categories,onTap:onFilter),
   if(filter.isNotEmpty||search.isNotEmpty)OutlinedButton.icon(onPressed:onClear,icon:const Icon(Icons.clear),label:const UmaLabel('Limpiar filtro')),
   if(subset.isNotEmpty)...[gap(),heading('Subcategorías'),gap(7),CategoryTiles(items:subset,onTap:onFilter)],
   if(filter.isEmpty&&search.isEmpty)...[gap(),ExpansionTile(title:UmaLabel('Todas las subcategorías ('+terms.length.toString()+')'),children:[CategoryTiles(items:terms,onTap:onFilter)])],
   gap(),heading(search.isNotEmpty?'Resultados: '+search:'Anuncios disponibles',subtitle:result.length.toString()+' en el catálogo disponible'),gap(8),ListingGrid(items:result,onTap:detail,s:s)
  ]);
 }
}
Widget assetPicture(String path,{double? height,double? width,BoxFit fit=BoxFit.contain,String? semanticLabel,Alignment alignment=Alignment.center})=>validSite(path)?(kIsWeb?browserPicture(path,height:height,width:width,fit:fit,label:semanticLabel,alignment:alignment):CachedNetworkImage(imageUrl:path,height:height,width:width,fit:fit,alignment:alignment,memCacheWidth:900,placeholder:(_,__)=>const ColoredBox(color:mint),errorWidget:(_,__,___)=>const Center(child:Icon(Icons.image_outlined,color:green)))):kIsWeb?browserPicture(path,height:height,width:width,asset:true,fit:fit,label:semanticLabel,alignment:alignment):Image.asset(path,height:height,width:width,fit:fit,semanticLabel:semanticLabel,alignment:alignment);
Widget listingImage(Listing x,{int width=450,String? url}){final u=url??(x.images.isNotEmpty?x.imageUrl(x.images.first):'');if(!validSite(u))return const ColoredBox(color:Color(0xffe3eee7),child:Center(child:Icon(Icons.image_outlined,color:green,size:36)));if(kIsWeb)return browserPicture(u,fit:BoxFit.cover,label:x.title);return CachedNetworkImage(imageUrl:u,fit:BoxFit.cover,memCacheWidth:width,maxWidthDiskCache:900,placeholder:(_,__)=>const ColoredBox(color:Color(0xffe3eee7)),errorWidget:(_,__,___)=>const Center(child:Icon(Icons.image_not_supported_outlined,color:green)));}
class ListingGrid extends StatelessWidget{final List<Listing> items;final void Function(Listing) onTap;final UmaStore s;const ListingGrid({super.key,required this.items,required this.onTap,required this.s});@override Widget build(BuildContext c){if(items.isEmpty)return empty(s.loading?'Cargando anuncios…':s.online?'No hay anuncios que coincidan.':'No hay anuncios guardados. Conéctate y actualiza.');return LayoutBuilder(builder:(c,co)=>GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:items.length,gridDelegate:SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:co.maxWidth>900?4:co.maxWidth>600?3:2,mainAxisExtent:350,crossAxisSpacing:10,mainAxisSpacing:10),itemBuilder:(c,i){final x=items[i];return Card(elevation:0,margin:EdgeInsets.zero,clipBehavior:Clip.antiAlias,child:InkWell(onTap:()=>onTap(x),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[SizedBox(height:136,width:double.infinity,child:Stack(fit:StackFit.expand,children:[listingImage(x),if(!x.transportService)Positioned(top:5,right:5,child:IconButton.filledTonal(tooltip:umaLocalize(c,'Guardar favorito'),onPressed:()=>s.favorite(x.id),icon:Icon(s.favorites.contains(x.id)?Icons.favorite:Icons.favorite_border,color:green)))])),Expanded(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(x.price,style:const TextStyle(color:green,fontWeight:FontWeight.w800,fontSize:15),maxLines:1,overflow:TextOverflow.ellipsis),gap(3),Text(x.title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),gap(4),Text(x.excerpt.isNotEmpty?x.excerpt:x.description,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12)),const Spacer(),Text(x.city.isEmpty?'Ubicación no indicada':x.city,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12,color:green)),Text(clean(x.author['name']),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11)),Text(txt(x.raw['published_at']??x.raw['created_at']).split('T').first,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11))])))])));}));}}
class Detail extends StatefulWidget{
 final UmaStore s;final Listing item;const Detail({super.key,required this.s,required this.item});
 @override State<Detail> createState()=>_DetailState();
}
class _DetailState extends State<Detail>{
 Listing? fresh;bool busy=true,withdrawn=false;int serial=0;
 @override void initState(){super.initState();unawaited(load());}
 Future<void> load()async{
  final id=widget.item.id;if(!RegExp(r'^\d+$').hasMatch(id))return;
  final n=++serial;if(mounted)setState(()=>busy=true);
  Future<void> section(String endpoint,void Function(Obj) accept,{Map<String,String>? query})async{
   try{final data=await widget.s.api.get('/wp-json/uma/v1/$endpoint',query:query);if(mounted&&n==serial)setState(()=>accept(obj(data['data'])));}catch(_){}
  }
  if(widget.item.transportService){
   try{final r=await widget.s.api.get('/wp-json/uma-flutter/v1/transport/services/$id');final l=Listing(obj(r['data']));if(mounted&&n==serial&&l.id==id&&l.transportService&&l.live)setState(()=>fresh=l);}catch(_){}
   if(mounted&&n==serial)setState(()=>busy=false);return;
  }
  await Future.wait([
   section('listings/$id',(d){final l=Listing(d);if(l.id==id){if(l.live)fresh=l;else withdrawn=true;}}),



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
  final x=fresh??match??widget.item;final contact=x.contact;final wa=txt(contact['whatsapp']).replaceAll(RegExp(r'[^0-9]'),'');final phone=txt(contact['phone']).replaceAll(RegExp(r'[^0-9+]'),'');final email=txt(contact['email']);final directions=listingDirections(x);
  final names=[clean(contact['name']),clean(x.author['name'])].where((a)=>a.isNotEmpty).toSet().join(' · ');
  return Scaffold(body:Column(children:[Expanded(child:RefreshIndicator(onRefresh:()async{await s.refresh();await load();},child:ListView(padding:const EdgeInsets.fromLTRB(16,16,16,28),physics:const AlwaysScrollableScrollPhysics(),children:[Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:900),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),child:ClipRRect(borderRadius:BorderRadius.circular(16),child:AspectRatio(aspectRatio:1,child:x.images.isEmpty?listingImage(x):PageView(children:[for(final im in x.images)SharpPhoto(url:x.imageUrl(im))]))))),
    if(busy)const LinearProgressIndicator(),
    if(x.images.length>1)Text('${x.images.length} fotos · Desliza para ver todas'),
    gap(),heading(x.title),if(x.transportService&&clean(x.raw['vehicle']).isNotEmpty)Text(clean(x.raw['vehicle'])),if(x.transportService&&clean(x.raw['availability']).isNotEmpty)Text(clean(x.raw['availability'])),gap(6),Text(jobPrice(x,obj(widget.item.raw['job'])),style:const TextStyle(fontWeight:FontWeight.w800,color:green,fontSize:27)),
    Wrap(spacing:7,runSpacing:5,children:[Chip(avatar:Icon(x.live?Icons.check_circle:Icons.info_outline,color:green,size:18),label:UmaLabel(x.live?'Publicado':'No disponible')),if(x.raw['featured']==true)const Chip(label:UmaLabel('Destacado')),if(x.raw['negotiable']==true)const Chip(label:UmaLabel('Negociable'))]),
    if(!s.online)const UmaLabel('Copia guardada. Comprueba la vigencia al conectarte.'),
    gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Información del anuncio'),gap(8),
     for(final row in [('Categoría',x.category),('Ubicación',[x.city,x.country,clean(x.location['region']),clean(x.location['address'])].where((a)=>a.isNotEmpty).toSet().join(' · ')),('Publicado',txt(x.raw['created_at']).isEmpty?txt(x.raw['published_at']??x.raw['published_relative']):'${txt(x.raw['created_at']).replaceFirst('T',' ').split('+').first} · ${txt(x.raw['published_relative'])}'),('Publicado por',clean(x.author['name'])),('Estado',clean(x.raw['condition'])),('Tipo de anuncio',clean(x.raw['ad_type'])),('Visitas',txt(x.raw['views'])),('Favoritos',txt(x.raw['favorites']))])if(row.$2.isNotEmpty)Padding(padding:const EdgeInsets.only(bottom:7),child:Text('${umaLocalize(c,row.$1)}: ${row.$2}')),
     if(directions!=null)FilledButton.icon(onPressed:()=>openLink(c,directions),icon:const Icon(Icons.directions),label:const UmaLabel('Cómo llegar · Google Maps')),
    ])),
    gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Descripción'),gap(8),SelectableText(x.description.isNotEmpty?x.description:'El anunciante no indicó descripción.')])),
    if(obj(widget.item.raw['job']).isNotEmpty)...[gap(),JobFacts(job:obj(widget.item.raw['job']))],
    gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Información del anunciante'),gap(8),Text(names.isEmpty?'No se indicó el nombre del anunciante.':names,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
     if(txt(x.author['registered_at']).isNotEmpty)Text('Miembro desde: ${txt(x.author['registered_at']).split('T').first}'),
     if(phone.length>=6)SelectableText('Teléfono: $phone'),if(RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email))SelectableText('Correo: $email'),
     gap(10),Wrap(spacing:8,runSpacing:8,children:[if(phone.length>=6)FilledButton.icon(onPressed:()=>openLink(c,Uri(scheme:'tel',path:phone)),icon:const Icon(Icons.call),label:const UmaLabel('Llamar')),if(wa.length>=6)FilledButton.icon(onPressed:()=>openLink(c,Uri.https('wa.me','/$wa',{'text':'Hola. Me interesa tu anuncio: ${x.title}\n${x.url}'})),icon:const Icon(Icons.chat),label:const UmaLabel('Enviar mensaje por WhatsApp')),if(RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email))FilledButton.icon(onPressed:()=>openLink(c,Uri(scheme:'mailto',path:email,queryParameters:{'subject':x.title})),icon:const Icon(Icons.email_outlined),label:const UmaLabel('Enviar correo'))]) ])),
    gap(),Wrap(spacing:8,runSpacing:8,children:[if(!x.transportService)FilledButton.icon(onPressed:()=>s.favorite(x.id),icon:Icon(s.favorites.contains(x.id)?Icons.favorite:Icons.favorite_border),label:UmaLabel(s.favorites.contains(x.id)?'Guardado':'Guardar favorito')),OutlinedButton.icon(onPressed:()=>share(c,x.url),icon:const Icon(Icons.share),label:const UmaLabel('Compartir')),OutlinedButton.icon(onPressed:()async{await Clipboard.setData(ClipboardData(text:x.url));if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content:UmaLabel('Enlace copiado')));},icon:const Icon(Icons.copy),label:const UmaLabel('Copiar enlace'))]),
    gap(),if(!x.transportService)ListingReactions(s:s,listingId:x.id,refresh:serial),
    gap(),if(x.transportService)FilledButton.icon(onPressed:()=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>TransportRequestPage(s:widget.s,transportId:int.tryParse(x.id)??0,origin:clean(obj(x.raw['route'])['origin']),destination:clean(obj(x.raw['route'])['destination'])))),icon:const Icon(Icons.assignment_outlined),label:const UmaLabel('Solicitar este transporte')),

    if(x.videos.isNotEmpty)...[gap(),heading('Vídeos del anuncio'),for(final v in x.videos)if(validSite(txt(v['url'])))OutlinedButton.icon(onPressed:()=>openLink(c,Uri.parse(txt(v['url']))),icon:const Icon(Icons.play_circle_outline),label:const UmaLabel('Reproducir vídeo'))],
    gap(),heading('Anuncios relacionados'),gap(8),ListingGrid(items:s.related(x),onTap:(l)=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>Detail(s:s,item:l))),s:s),
    gap(24),UmaFooter(route:(p)=>openSite(c,p))
   ])))])))
  ]));
 });
}

class Services extends StatelessWidget{final UmaStore s;final String title,intro;final List<(String,String)> routes;final void Function(String) route;const Services({super.key,required this.s,required this.title,this.intro='',required this.routes,required this.route});@override Widget build(BuildContext c)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading(title,subtitle:intro.isEmpty?null:intro),gap(12),for(final a in routes)if(permittedRoute(a.$1))Padding(padding:const EdgeInsets.only(bottom:8),child:panel(ListTile(contentPadding:EdgeInsets.zero,leading:CircleAvatar(backgroundColor:green.withAlpha(25),foregroundColor:green,child:const Icon(Icons.arrow_forward)),title:UmaLabel(a.$2,style:const TextStyle(fontWeight:FontWeight.w700)),onTap:()=>route(a.$1))))]);}

class Transport extends StatefulWidget{final UmaStore s;final void Function(String) route;final void Function(Listing) detail;final String initialType;final Map<String,String> initialParams;const Transport({super.key,required this.s,required this.route,required this.detail,this.initialType='',this.initialParams=const {}});@override State<Transport> createState()=>_TransportState();}
class _TransportState extends State<Transport>{final from=TextEditingController(),to=TextEditingController();String query='',origin='',destination='',gpsMessage='';Position? current;bool locating=false,nearBusy=false;int passengers=1;double radius=5;List<Obj> nearItems=[];String nearStatus='';int nearGeneration=0;bool filterRadius=false;final resultsKey=GlobalKey();
 @override void initState(){super.initState();query=widget.initialType;
 final values=widget.initialParams;
 from.text=origin=txt(values['origen']);to.text=destination=txt(values['destino']);
 final n=int.tryParse(txt(values['pasajeros']));
 if(n!=null&&[1,2,3,4,5,6,7,8,10,15,20].contains(n))passengers=n;
 }
 @override void dispose(){from.dispose();to.dispose();super.dispose();}
 Future<void> locate()async{setState(()=>locating=true);try{if(!await Geolocator.isLocationServiceEnabled())throw StateError('Activa la ubicación en el dispositivo.');var p=await Geolocator.checkPermission();if(p==LocationPermission.denied)p=await Geolocator.requestPermission();if(p==LocationPermission.denied||p==LocationPermission.deniedForever)throw StateError('Permiso de ubicación no concedido.');final pos=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.medium,timeLimit:Duration(seconds:12)));if(mounted)setState((){current=pos;nearGeneration++;nearBusy=false;nearItems=[];nearStatus='';gpsMessage='Ubicación obtenida. Puedes buscar taxis con GPS activo o activar el filtro de distancia.';});}catch(_){if(mounted)setState(()=>gpsMessage='No se pudo obtener ubicación. Comprueba el permiso y el GPS.');}finally{if(mounted)setState(()=>locating=false);}}
 Future<void> nearby()async{
  final pos=current;if(pos==null||nearBusy)return;
  if(pos.accuracy>radius*1000){setState(()=>nearStatus='Amplía el radio: la precisión GPS es insuficiente.');return;}
  final gen=++nearGeneration;final km=radius;
  setState((){nearBusy=true;nearItems=[];nearStatus='Consultando taxis con GPS activo…';});
  try{
   final res=await widget.s.api.get('/wp-json/uma/v1/transport/gps/nearby',query:{'latitude':pos.latitude.toString(),'longitude':pos.longitude.toString(),'radius':km.toString(),'category':'taxi'});
   if(res['items'] is! List)throw const FormatException('Respuesta no válida');
   final results=objs(res['items']).where((x){final d=double.tryParse(txt(x['distance_km']));return d!=null&&d.isFinite&&d>=0&&d<=km;}).take(50).toList();
   if(mounted&&gen==nearGeneration)setState((){nearItems=results;nearStatus=results.isEmpty?'No hay taxis con GPS activo en el radio elegido.':'Taxis con GPS activo cerca de ti';});
  }catch(_){if(mounted&&gen==nearGeneration)setState(()=>nearStatus='No se pudo consultar el servicio GPS. Comprueba la conexión.');}
  finally{if(mounted&&gen==nearGeneration)setState(()=>nearBusy=false);}
 }
 @override Widget build(BuildContext c){final choices=widget.s.allListings.where((x)=>transportMatches(x,query,origin,destination)).where((x){final seats=int.tryParse(txt(x.raw['seats']));return seats==null||seats<=0||seats>=passengers;}).where((x){if(current==null||!filterRadius)return true;final lat=double.tryParse(txt(x.location['latitude'])),lon=double.tryParse(txt(x.location['longitude']));return lat!=null&&lon!=null&&lat.isFinite&&lon.isFinite&&lat.abs()<=90&&lon.abs()<=180&&(lat!=0||lon!=0)&&Geolocator.distanceBetween(current!.latitude,current!.longitude,lat,lon)<=radius*1000;}).toList();return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[SectionPromo(online:widget.s.online,kind:'transport',route:widget.route),gap(10),heading('Transporte y movilidad',subtitle:'Encuentra una ruta o un vehículo cerca de ti.'),gap(),Services(s:widget.s,title:'Transporte público y servicios',routes:const [('/buscar-taxi/','Taxis'),('/buscar-autobus/','Autobuses'),('/rutas-de-transporte/','Rutas y horarios'),('/empresas-de-transporte/','Empresas de transporte'),('/buscar-mudanzas/','Camionetas y mudanzas')],route:widget.route),gap(),if(widget.s.account.connected)...[FleetPanel(key:ValueKey('fleet-${widget.s.account.profile['id']}'),s:widget.s),gap()],panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Busca tu transporte'),gap(12),TextField(controller:from,decoration:const InputDecoration(label:UmaLabel('Origen (ciudad o barrio)'),prefixIcon:Icon(Icons.place_outlined))),gap(10),TextField(controller:to,decoration:const InputDecoration(label:UmaLabel('Destino'),prefixIcon:Icon(Icons.flag_outlined))),gap(10),DropdownButtonFormField<int>(initialValue:passengers,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Pasajeros'),prefixIcon:Icon(Icons.people_outline)),items:[for(final n in [1,2,3,4,5,6,7,8,10,15,20])DropdownMenuItem(value:n,child:Text('$n'))],onChanged:(n)=>setState(()=>passengers=n??1)),gap(),FilledButton.icon(onPressed:(){setState((){origin=from.text.trim();destination=to.text.trim();});WidgetsBinding.instance.addPostFrameCallback((_) {final target=resultsKey.currentContext;if(target!=null)Scrollable.ensureVisible(target,duration:const Duration(milliseconds:260),alignment:0.05);});},icon:const Icon(Icons.search),label:const UmaLabel('Buscar por origen y destino')),gap(8),OutlinedButton.icon(onPressed:()=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>TransportRequestPage(s:widget.s,origin:from.text,destination:to.text,passengers:passengers))),icon:const Icon(Icons.assignment_outlined),label:const UmaLabel('Solicitar transporte'))])),gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Vehículos cercanos'),gap(8),FilledButton.icon(onPressed:locating?null:locate,icon:const Icon(Icons.my_location),label:UmaLabel(locating?'Obteniendo ubicación…':'Actualizar mi ubicación')),if(gpsMessage.isNotEmpty)UmaLabel(gpsMessage),if(current!=null)Column(children:[Text('Radio: ${radius.toStringAsFixed(1)} km'),Slider(value:radius,min:.1,max:5,divisions:49,onChanged:(v)=>setState((){radius=v;nearGeneration++;nearBusy=false;nearItems=[];nearStatus='';})),FilledButton.icon(onPressed:nearBusy?null:nearby,icon:const Icon(Icons.local_taxi_outlined),label:const UmaLabel('Taxis cercanos')),const UmaLabel('Al consultar, se envía tu ubicación únicamente al servicio UMA para buscar taxis. No se guarda en el dispositivo.'),if(nearStatus.isNotEmpty)UmaLabel(nearStatus),SwitchListTile(contentPadding:EdgeInsets.zero,title:const UmaLabel('Filtrar anuncios por distancia'),subtitle:const UmaLabel('Solo los que tienen coordenadas públicas.'),value:filterRadius,onChanged:(v)=>setState(()=>filterRadius=v)),for(final x in nearItems)ListTile(contentPadding:EdgeInsets.zero,title:Text(clean(x['title']??x['name']??'Taxi')),subtitle:Text('${txt(x['distance_km'])} km'),onTap:validSite(txt(x['url']??x['permalink']))?()=>widget.route(Uri.parse(txt(x['url']??x['permalink'])).path):null),TextButton(onPressed:()=>setState((){current=null;filterRadius=false;gpsMessage='';nearGeneration++;nearBusy=false;nearItems=[];nearStatus='';}),child:const UmaLabel('Mostrar todos'))]),TextButton(onPressed:()=>widget.s.refresh(force:true),child:const UmaLabel('Actualizar servicio GPS y catálogo'))])),gap(),Wrap(spacing:8,runSpacing:6,children:[for(final x in ['','Taxi','Autobús','Camioneta','Mercancías'])ChoiceChip(label:UmaLabel(x.isEmpty?'Todos':x),selected:query==x,onSelected:(_)=>setState(()=>query=x))]),gap(),NativePublicModule(s:widget.s,kind:'live',route:widget.route),gap(),TransportRoutes(s:widget.s),gap(),KeyedSubtree(key:resultsKey,child:heading('Anuncios de transporte',subtitle:current!=null&&filterRadius?'Distancia sobre coordenadas públicas, no posición en tiempo real.':'Consulta el catálogo de vehículos y servicios.')),gap(8),if(!widget.s.transportAvailable)const UmaLabel('Catálogo de movilidad: esperando actualización del servidor.'),ListingGrid(items:choices,onTap:widget.detail,s:widget.s),gap(),Services(s:widget.s,title:'Gestiona tu transporte',routes:const [('/vincular-transporte/','Vincular vehículo o empresa'),('/registrar-conductor-transporte/','Registrar conductor'),('/registrar-empresa-transporte/','Registrar empresa'),('/publicar-transporte/','Publicar transporte'),('/ayuda-transporte/','Ayuda de transporte')],route:widget.route)]);}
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
    if(txt(row['schedule']??row['hours']).isNotEmpty)Text('Horario: ${clean(row['schedule']??row['hours'])}'),
    if(txt(row['description']).isNotEmpty)Text(clean(row['description'])),
   ])))]
 ]));
}

class Account extends StatefulWidget{final UmaStore s;final void Function(Listing) detail;final void Function(String) route;const Account({super.key,required this.s,required this.detail,required this.route});@override State<Account> createState()=>_AccountState();}
class _AccountState extends State<Account>{String q='';@override Widget build(BuildContext c)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Mi cuenta',subtitle:'Gestiona tus anuncios, preferencias y servicios.'),gap(),SessionPanel(s:widget.s,route:widget.route),gap(),if(widget.s.account.connected)...[FleetPanel(key:ValueKey('account-fleet-${widget.s.account.profile['id']}'),s:widget.s),gap(),TransportRequestsPanel(key:ValueKey('account-requests-${widget.s.account.profile['id']}'),s:widget.s),gap()],gap(),heading('Anuncios favoritos',subtitle:widget.s.account.connected?widget.s.account.favoriteStatus:'En este dispositivo · conecta la cuenta para sincronizar'),if(widget.s.account.favoritePending>0)Text('${widget.s.account.favoritePending} cambios pendientes'),gap(8),ListingGrid(items:widget.s.listings.where((l)=>widget.s.favorites.contains(l.id)).toList(),onTap:widget.detail,s:widget.s),gap(),Services(s:widget.s,title:'Gestión y servicios',routes:const [('/publicar/','Publicar o preparar borrador'),('/notificaciones/','Notificaciones'),('/vincular-transporte/','Mi transporte'),('/crear-directorio/','Mi directorio'),('/publicar-empleo/','Mis ofertas de empleo'),('/comunidad-whatsapp/','Mis canales y grupos'),('/app-recordatorios/','Recordatorios'),('/app-almacenamiento/','Almacenamiento'),('/contacto/','Contactar con UMA')],route:(p){if(p=='/perfil/'){openSite(c,p);}else{widget.route(p);}}),gap(),heading('Explorar todas las páginas'),gap(8),TextField(onChanged:(v)=>setState(()=>q=v),decoration:const InputDecoration(label:UmaLabel('Buscar página'),prefixIcon:Icon(Icons.search))),gap(8),if(q.isNotEmpty)for(final r in widget.s.routes.where((r)=>fold('${txt(r['title'])} ${txt(r['path'])}').contains(fold(q))).take(35))ListTile(title:UmaLabel(txt(r['title'])),subtitle:Text(txt(r['path']),maxLines:1,overflow:TextOverflow.ellipsis),trailing:const Icon(Icons.chevron_right),onTap:()=>widget.route(txt(r['path']))) ]);}
class Publication extends StatefulWidget{final UmaStore s;final String initialCategory;const Publication({super.key,required this.s,this.initialCategory=''});@override State<Publication> createState()=>_PublicationState();}
class _PublicationState extends State<Publication>{final form=GlobalKey<FormState>();late Obj values;final Map<String,List<MediaAttachment>> attachments={};bool saving=false;String status='';@override void initState(){super.initState();values=Map.of(widget.s.draft);if(widget.initialCategory.isNotEmpty&&values.isEmpty){values['category_id']=widget.initialCategory;}unawaited(loadCategories());}
 List<Obj> tree=[];
 Future<void> loadCategories()async{
  const name='uma.categories.v156';tree=publicationTree(widget.s.catalog);
  try{final cached=widget.s.prefs.getString(name);if(cached!=null){final saved=objs(jsonDecode(cached));if(saved.isNotEmpty)tree=saved;}}catch(_){}
  try{final data=await widget.s.api.get('/wp-json/uma-flutter/v1/publication/categories');final list=objs(data['items']);if(!mounted||list.isEmpty)return;setState(()=>tree=list);await widget.s.prefs.setString(name,jsonEncode(list));}catch(_){}
 }
 
 Future<void> save()async{if(saving)return;setState(()=>saving=true);form.currentState?.save();try{await widget.s.saveDraft(values);if(mounted)setState(()=>status='Borrador guardado localmente. No enviado al servidor.');}catch(_){if(mounted)setState(()=>status='El almacenamiento protegido no está disponible. Conserva el formulario abierto.');}finally{if(mounted)setState(()=>saving=false);}}
 Future<void> send() async {
  if(saving)return;
  if(!widget.s.account.connected){setState(()=>status='Conecta tu cuenta desde Mi cuenta.');return;}
  if(txt(values['subcategory_id']).isNotEmpty&&!validCategoryPair(tree,txt(values['category_id']),txt(values['subcategory_id']))){setState(()=>status='Comprueba la categoría y la subcategoría antes de enviar.');return;}
   form.currentState?.save();
  for(final f in objs(widget.s.catalog['publicationForm'])){
   if(f['required']!=true)continue;
   final n=txt(f['name']),type=txt(f['type']);
   final ok=type=='file'?(attachments[n]?.isNotEmpty??false):type=='checkbox'?values[n]==true:txt(values[n]).isNotEmpty;
   if(!ok){setState(()=>status='Completa: ${txt(f['label'])}');return;}
  }
  final confirmed=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const UmaLabel('Enviar anuncio a UMA'),content:const UmaLabel('Se enviará al servidor con tu cuenta y se aplicará la moderación y las condiciones vigentes.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const UmaLabel('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const UmaLabel('Enviar'))]));
  if(confirmed!=true||!mounted)return;
  setState(()=>saving=true);
  try{
   final fields=<String,dynamic>{};
   for(final f in objs(widget.s.catalog['publicationForm'])){final n=txt(f['name']);if(txt(f['type'])=='file'||!values.containsKey(n))continue;final v=values[n];if(v is bool){if(v)fields[n]='1';}else if(v is String||v is num){fields[n]=v;}}
   await widget.s.saveDraft(values);
   final r=await widget.s.account.submit(fields,attachments);
   if(mounted)setState(()=>status='Estado del servidor: ${txt(r['state'])}. ${clean(r['message'])}');
   await widget.s.account.refresh();
  }catch(_){if(mounted)setState(()=>status='No se confirmó el envío. Consulta el recibo antes de repetir. Tu borrador permanece guardado.');}
  finally{if(mounted)setState(()=>saving=false);}
 }
 Widget field(Obj f){final n=txt(f['name']),label=txt(f['label']),type=txt(f['type']);if(type=='select'){final isChild=n=='subcategory_id',isParent=n=='category_id';
 final current=maybeFirst(tree.where((t)=>txt(t['id'])==txt(values['category_id'])));
 final rows=isChild?objs(current?['children']):tree;
 final options=(isChild||isParent)&&tree.isNotEmpty?[for(final r in rows){'value':txt(r['id']),'label':clean(r['name'])}]:objs(f['options']);
 if(isChild&&!options.any((o)=>txt(o['value']).isNotEmpty)){return ListTile(contentPadding:EdgeInsets.zero,title:UmaLabel(label),subtitle:Text(tree.isEmpty?'No se pudieron cargar las subcategorías.':current==null?'Selecciona primero una categoría':'Sin subcategorías'),trailing:tree.isEmpty?IconButton(onPressed:loadCategories,icon:const Icon(Icons.refresh)):null);}
 if(options.isEmpty)return TextFormField(initialValue:txt(values[n]),decoration:InputDecoration(label:UmaLabel(label)),onChanged:(v)=>values[n]=v);final opts=options.where((x)=>txt(x['value']).isNotEmpty).toList();final allowed=opts.any((x)=>txt(x['value'])==txt(values[n]));return DropdownButtonFormField<String>(key:ValueKey([n,if(isChild)values['category_id'],options.length].join(':')),isExpanded:true,initialValue:allowed?txt(values[n]):null,decoration:InputDecoration(label:UmaLabel(label)),items:opts.map((x)=>DropdownMenuItem(value:txt(x['value']),child:UmaLabel(txt(x['label']),overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState((){if(isParent&&values[n]!=v)values.remove('subcategory_id');values[n]=v??'';}));}
 if(type=='checkbox')return CheckboxListTile(value:values[n]==true,title:UmaLabel(label),onChanged:(v)=>setState(()=>values[n]=v??false),contentPadding:EdgeInsets.zero);
 if(type=='file')return OutlinedButton.icon(onPressed:()async{try{final r=await FilePicker.platform.pickFiles(allowMultiple:n.contains('[]'),type:n.contains('video')?FileType.video:FileType.image,withData:kIsWeb);if(r!=null&&mounted)setState((){attachments[n]=r.files.where((f)=>f.bytes!=null||(!kIsWeb&&f.path!=null)).map((f)=>MediaAttachment(name:f.name,size:f.size,path:kIsWeb?null:f.path,bytes:f.bytes)).toList();values[n]=r.files.map((f)=>f.name).toList();});}catch(_){if(mounted)setState(()=>status='No se pudo abrir el selector.');}},icon:const Icon(Icons.attach_file),label:Text('$label${values[n] is List?' · ${(values[n] as List).length} seleccionados':''}'));
 return TextFormField(initialValue:txt(values[n]),decoration:InputDecoration(label:UmaLabel(label)),maxLines:type=='textarea'?4:1,keyboardType:type=='tel'?TextInputType.phone:type=='email'?TextInputType.emailAddress:TextInputType.text,onChanged:(v)=>values[n]=v,onSaved:(v)=>values[n]=v??'');}
 @override Widget build(BuildContext c)=>ListView(padding:const EdgeInsets.all(16),key:const PageStorageKey('publish'),children:[Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:850),child:Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[heading('Publicar anuncio',subtitle:'Prepara tu publicación incluso sin conexión.'),gap(),panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const UmaLabel('Guarda el borrador sin conexión. Adjunta tus archivos antes de enviar; el recibo se registra con un identificador único y no se reenvía automáticamente.'),ReceiptPanel(s:widget.s),gap(),for(final f in objs(widget.s.catalog['publicationForm']))Padding(padding:const EdgeInsets.only(bottom:12),child:field(f)),FilledButton.icon(onPressed:saving?null:send,icon:const Icon(Icons.cloud_upload_outlined),label:const UmaLabel('Enviar anuncio a UMA')),gap(8),FilledButton.icon(onPressed:saving?null:save,icon:const Icon(Icons.save_outlined),label:UmaLabel(saving?'Guardando…':'Guardar borrador')),gap(8),if(status.isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:UmaLabel(status))])),gap(22),UmaFooter(route:(p)=>openSite(c,p))]))))]);}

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
  final items=objs(current['items']).where((i)=>directorySearch.isEmpty||i.values.join(' ').toLowerCase().contains(directorySearch.toLowerCase())).toList(); final plans=obj(current['plans']);
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   heading(title,trailing:IconButton(tooltip:'Actualizar $title',onPressed:busy?null:load,icon:const Icon(Icons.refresh))),
 if(widget.kind=='directories')TextFormField(initialValue:directorySearch,decoration:const InputDecoration(prefixIcon:Icon(Icons.search),label:UmaLabel('Buscar por nombre, actividad o ciudad')),onChanged:(v)=>setState(()=>directorySearch=v.trim())),
   if(busy)const LinearProgressIndicator(),
   if(failed)const UmaLabel('No se pudo consultar el servidor. Pulsa actualizar para reintentar.'),
   if(widget.kind=='directories')...[
    if(!busy&&!failed&&items.isEmpty)empty('No hay directorios disponibles.'),
    for(final x in items)Padding(padding:const EdgeInsets.only(bottom:9),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(validSite(txt(x['image'])))ClipRRect(borderRadius:BorderRadius.circular(12),child:kIsWeb?browserPicture(txt(x['image']),height:114,width:double.infinity,fit:BoxFit.cover):CachedNetworkImage(imageUrl:txt(x['image']),height:114,width:double.infinity,fit:BoxFit.cover,errorWidget:(_,__,___)=>const SizedBox.shrink())),
      heading(clean(x['name'])),gap(5),Text(clean(x['description'])),gap(6),Text([clean(x['city']),clean(x['zone'])].where((a)=>a.isNotEmpty).join(' · ')),
      FilledButton.icon(onPressed:()=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>DirectoryDetail(item:x))),icon:const Icon(Icons.storefront_outlined),label:const UmaLabel('Ver empresa'))
    ])))
   ],
   if(widget.kind=='plans')...[
    for(final p in plans.values)Padding(padding:const EdgeInsets.only(bottom:8),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading(clean(obj(p)['label'])),gap(6),Text('${txt(obj(p)['price30'])} ${txt(current['currency'])} / 30 días',style:const TextStyle(color:green,fontSize:20,fontWeight:FontWeight.w800)),gap(4),Text(clean(obj(p)['exposure']))]))),
    if(plans.isNotEmpty)Text('Duraciones: ${obj(current['durations']).values.map(txt).join(' · ')}'),
    gap(6),OutlinedButton(onPressed:()=>widget.route('/contacto/'),child:const UmaLabel('Consultar contratación con UMA'))
   ],
   if(widget.kind=='live')...[
    if(!busy&&!failed)panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${items.length} vehículos con ubicación compartida reciente',style:const TextStyle(fontWeight:FontWeight.w700)),gap(6),const UmaLabel('Solo aparecen vehículos que mantienen su GPS activo y lo han autorizado.'),for(final x in items)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.directions_car,color:green),title:Text(clean(x['title']??x['name']??'Vehículo')),subtitle:Text(clean(x['city']??x['zone'])),trailing:const Icon(Icons.location_on_outlined))]))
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
    if(isAndroid||kIsWeb)FilledButton.icon(onPressed:a.busy?null:()=>kIsWeb?a.googleWeb(s.lang):a.google(),icon:const Icon(Icons.account_circle_outlined),label:const UmaLabel('Continuar con Google')),
    if(a.hasWebSession)OutlinedButton.icon(onPressed:a.busy?null:()=>a.connectWeb(),icon:const Icon(Icons.person_outline),label:const UmaLabel('Conectar mi sesión web')),
    if(kIsWeb&&a.busy)TextButton(onPressed:a.cancelGoogleWeb,child:const UmaLabel('Cancelar acceso')),
    gap(10),AccountAccessForm(s:s),
    if(!kIsWeb)TextButton(onPressed:a.busy?null:()async{final u=await a.startPair();if(u!=null&&c.mounted)await openLink(c,u);},child:const UmaLabel('Acceso seguro alternativo (también Google)')),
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
    if(a.profile['moderation'] is Map)...[gap(12),Text('Pendientes de moderación: ${txt(obj(a.profile['moderation'])['pending'])}'),OutlinedButton(onPressed:()=>openSite(c,'/panel-admin-publicaciones/'),child:const UmaLabel('Gestionar moderación'))],
    gap(12),heading('Mis avisos'),
    if(a.notices.isEmpty)const UmaLabel('No hay avisos disponibles.'),
    for(final n in a.notices.reversed.take(30))ListTile(contentPadding:EdgeInsets.zero,leading:Icon(n['read']==true?Icons.done:Icons.notifications_active_outlined,color:green),title:Text(clean(n['title'])),subtitle:Text(clean(n['body'])),trailing:n['read']==true?null:IconButton(tooltip:umaLocalize(c,'Marcar leído'),onPressed:()=>a.noticeRead(txt(n['id'])),icon:const Icon(Icons.mark_email_read_outlined))),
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
 String? requiredValue(String? v)=>v==null||v.trim().isEmpty?'Campo obligatorio':null;
 void change(int next){pass.clear();confirm.clear();setState(()=>mode=next);}
 Future<void> submit()async{
  if(!(form.currentState?.validate()??false))return;
  final a=widget.s.account;
  if(mode==2){await a.recover(user.text);return;}
  if(mode==1&&!consent){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:UmaLabel('Acepta las condiciones de registro.')));return;}
  final ok=await a.passwordAccess(user.text.trim(),pass.text,name:mode==1?name.text.trim():null,phone:phone.text.trim(),email:email.text.trim(),consent:consent);
  if(ok&&mounted){pass.clear();confirm.clear();}
 }
 @override Widget build(BuildContext c){final a=widget.s.account;return Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  Wrap(spacing:6,runSpacing:4,children:[ChoiceChip(label:const UmaLabel('Entrar'),selected:mode==0,onSelected:a.busy?null:(_)=>change(0)),ChoiceChip(label:const UmaLabel('Crear cuenta'),selected:mode==1,onSelected:a.busy?null:(_)=>change(1)),ChoiceChip(label:const UmaLabel('Recuperar acceso'),selected:mode==2,onSelected:a.busy?null:(_)=>change(2))]),gap(12),
  if(mode==1)...[
   TextFormField(controller:name,validator:requiredValue,decoration:const InputDecoration(label:UmaLabel('Nombre completo')),textCapitalization:TextCapitalization.words),gap(9),
   TextFormField(controller:phone,validator:(v)=>RegExp(r'^\+?[0-9 ()-]{6,24}$').hasMatch(v??'')?null:'Introduce tu teléfono con prefijo internacional',keyboardType:TextInputType.phone,decoration:const InputDecoration(label:UmaLabel('Teléfono · ej. +240…'))),gap(9),
   TextFormField(controller:email,validator:(v)=>v==null||v.trim().isEmpty||RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim())?null:'Correo no válido',keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(label:UmaLabel('Correo (opcional)'))),gap(9),
  ]else...[TextFormField(controller:user,validator:requiredValue,decoration:const InputDecoration(label:UmaLabel('Teléfono, correo o usuario')),autofillHints:const [AutofillHints.username]),gap(9)],
  if(mode!=2)...[TextFormField(controller:pass,validator:(v)=>mode==1?(v??'').length>=8?null:'Utiliza al menos 8 caracteres':requiredValue(v),obscureText:!showPass,autofillHints:[mode==1?AutofillHints.newPassword:AutofillHints.password],decoration:InputDecoration(label:UmaLabel('Contraseña'),suffixIcon:IconButton(onPressed:()=>setState(()=>showPass=!showPass),icon:Icon(showPass?Icons.visibility_off:Icons.visibility)))),gap(9)],
  if(mode==1)...[TextFormField(controller:confirm,validator:(v)=>v==pass.text?null:'Las contraseñas no coinciden',obscureText:!showPass,decoration:const InputDecoration(label:UmaLabel('Repite la contraseña'))),gap(6),
   CheckboxListTile(contentPadding:EdgeInsets.zero,value:consent,onChanged:a.busy?null:(v)=>setState(()=>consent=v??false),title:const UmaLabel('Acepto las condiciones y la política de privacidad de UMA.')),
   Wrap(children:[TextButton(onPressed:()=>openSite(c,'/terminos/'),child:const UmaLabel('Términos')),TextButton(onPressed:()=>openSite(c,'/privacidad/'),child:const UmaLabel('Privacidad'))])],
  if(mode==2)const Padding(padding:EdgeInsets.only(bottom:9),child:UmaLabel('Si tu cuenta dispone de correo, recibirás el enlace de recuperación.')),
  FilledButton.icon(onPressed:a.busy?null:submit,icon:Icon(mode==0?Icons.login:mode==1?Icons.person_add_outlined:Icons.mail_outline),label:UmaLabel(a.busy?'Un momento…':mode==0?'Iniciar sesión':mode==1?'Crear mi cuenta':'Enviar recuperación'))
 ]));}
}
class ReceiptPanel extends StatelessWidget{
 final UmaStore s;const ReceiptPanel({super.key,required this.s});
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:s.account,builder:(c,_){final a=s.account,p=a.pending;if(!a.connected||p.isEmpty)return const SizedBox.shrink();
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[gap(8),Text('Último envío: ${txt(p['state'])}',style:const TextStyle(fontWeight:FontWeight.bold)),if(txt(p['message']).isNotEmpty)Text(clean(p['message'])),if(p['post_id']!=null)Text('Identificador: ${txt(p['post_id'])}'),Wrap(spacing:8,children:[TextButton(onPressed:a.checkReceipt,child:const UmaLabel('Consultar estado')),if(p['state']=='unseen')TextButton(onPressed:()async{final ok=await showDialog<bool>(context:c,builder:(d)=>AlertDialog(title:const UmaLabel('Descartar solicitud sin registro'),content:const UmaLabel('El servidor no encuentra este identificador. Confirma antes de preparar otro envío.'),actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const UmaLabel('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(d,true),child:const UmaLabel('Descartar'))]));if(ok==true)await a.discardUnseen();},child:const UmaLabel('Descartar solicitud'))])]);
 });
}
class FleetPanel extends StatefulWidget{
 final UmaStore s;const FleetPanel({super.key,required this.s});
 @override State<FleetPanel> createState()=>_FleetPanelState();
}
class _FleetPanelState extends State<FleetPanel>{
 List<Json> fleet=[],proposals=[];bool busy=false;String message='Consulta los vehículos y propuestas de tu cuenta.';
 @override void initState(){super.initState();unawaited(load());}
 Future<void> load()async{
  if(busy)return;setState(()=>busy=true);try{
   var successes=0;
   await Future.wait([()async{try{final a=await widget.s.account.call('GET','$native/transport/fleet');if(mounted){setState(()=>fleet=mapList(a['items']??a['fleet']??mapOf(a['data'])['items']));successes++;}}catch(_){} }(),()async{try{final b=await widget.s.account.call('GET','$native/transport/proposals');if(mounted){setState(()=>proposals=mapList(b['items']??b['proposals']??mapOf(b['data'])['items']));successes++;}}catch(_){} }()]);
   if(mounted)setState(()=>message=successes==2?'Datos de transporte sincronizados · ${fleet.length} vehículos · ${proposals.length} propuestas':successes==1?'Actualización parcial. Reintenta para completar la consulta.':'No se pudo conectar al transporte. Reintenta.');
  }catch(_){if(mounted)setState(()=>message='No se pudieron cargar tus vehículos. Comprueba tu sesión y vuelve a intentarlo.');}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> location(Json row,bool active)async{
  if(busy)return;final id=int.tryParse(txt(row['id']??row['transport_id']));if(id==null||id<=0)return;
  final confirm=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:UmaLabel(active?'Compartir una posición actual':'Detener ubicación compartida'),content:UmaLabel(active?'Se enviará tu posición actual al servicio de transporte de UMA, para este vehículo. No se activa seguimiento en segundo plano.':'Se solicitará al servidor detener la posición compartida.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const UmaLabel('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const UmaLabel('Confirmar'))]));if(confirm!=true||!mounted)return;
  setState(()=>busy=true);
  try{
   Json body={'transport_id':id,'active':active,'consent':active};
   if(active){if(!await Geolocator.isLocationServiceEnabled())throw StateError('GPS');var permission=await Geolocator.checkPermission();if(permission==LocationPermission.denied)permission=await Geolocator.requestPermission();if(permission!=LocationPermission.always&&permission!=LocationPermission.whileInUse)throw StateError('Permission');final pos=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.high,timeLimit:Duration(seconds:15)));body.addAll({'latitude':pos.latitude,'longitude':pos.longitude,'accuracy':pos.accuracy});}
   final r=await widget.s.account.call('POST','$native/transport/gps',body:body);
   if(r['success']==false)throw StateError('GPS');if(mounted)setState(()=>message=active?'Posición enviada al servidor':'Ubicación detenida según respuesta del servidor');unawaited(widget.s.refreshTransport());
  }catch(_){if(mounted)setState(()=>message='No se confirmó la operación GPS. Comprueba los permisos de ubicación e inténtalo de nuevo.');}finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext c)=>panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  heading('Mi transporte',subtitle:message,trailing:IconButton(tooltip:umaLocalize(c,'Actualizar mi transporte'),onPressed:busy?null:load,icon:const Icon(Icons.refresh))),if(busy)const LinearProgressIndicator(),
  for(final x in fleet)...[gap(8),Text(clean(x['title']??x['name']??x['vehicle']),style:const TextStyle(fontWeight:FontWeight.bold)),Text(clean(x['status']??x['state'])),Wrap(spacing:8,runSpacing:8,children:[OutlinedButton(onPressed:busy?null:()=>location(x,true),child:const UmaLabel('Compartir ubicación')),TextButton(onPressed:busy?null:()=>location(x,false),child:const UmaLabel('Detener'))])],
  if(!busy&&fleet.isEmpty)const Padding(padding:EdgeInsets.all(8),child:UmaLabel('No hay vehículos registrados en esta cuenta.')),
  if(!busy&&proposals.isEmpty)const Padding(padding:EdgeInsets.all(8),child:UmaLabel('No hay propuestas disponibles.')),
  for(final x in proposals)Padding(padding:const EdgeInsets.only(bottom:8),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(clean(x['title']??x['name']??'Propuesta'),style:const TextStyle(fontWeight:FontWeight.bold)),gap(5),Text(clean(x['description']??x['message']??'')),if(txt(x['status']).isNotEmpty)Text('Estado: ${clean(x['status'])}')]))),
  OutlinedButton.icon(onPressed:()=>openSite(c,'/perfil/'),icon:const Icon(Icons.manage_accounts_outlined),label:const UmaLabel('Gestionar registros y solicitudes en mi cuenta'))
 ]));
}

// All eight destinations stay visible; no horizontal clipping.
class MobileBar extends StatelessWidget {
 final int active;final void Function(int) select;final UmaStore s;
 const MobileBar({super.key,required this.active,required this.select,required this.s});
 @override Widget build(BuildContext c)=>Material(color:green,child:SizedBox(height:62,child:Row(children:[
  for(var i=0;i<8;i++)Expanded(child:Semantics(button:true,selected:active==i,label:umaLocalize(c,primary[i].label),child:Tooltip(message:s.label(primaryKeys[i],primary[i].label),child:InkWell(key:ValueKey('nav-${primaryKeys[i]}'),onTap:()=>select(i),child:Container(margin:const EdgeInsets.symmetric(horizontal:1,vertical:3),decoration:BoxDecoration(color:i==4?const Color(0xffb51f3b):active==i?Colors.white.withAlpha(45):Colors.transparent,borderRadius:BorderRadius.circular(9)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[if(i==3)const SizedBox(height:21,width:21,child:FittedBox(child:WhatsAppMark()))else Icon(primary[i].icon,color:Colors.white,size:21),const SizedBox(height:4),Padding(padding:const EdgeInsets.symmetric(horizontal:1),child:FittedBox(fit:BoxFit.scaleDown,child:UmaLabel(s.lang=='es'?const ['Inicio','Categorías','Directorios','Canales','Publicar','Transporte','Empleos','Cuenta'][i]:i==3?primary[i].label:s.label(primaryKeys[i],primary[i].label),maxLines:1,softWrap:false,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:10,height:1.05))))]))))))
 ])));
}

class DesktopNav extends StatelessWidget{
 final int active;final void Function(int) select;final UmaStore s;const DesktopNav({super.key,required this.active,required this.select,required this.s});
 @override Widget build(BuildContext c)=>Material(color:green,child:SizedBox(height:42,child:Row(children:[for(var i=0;i<primary.length;i++)Expanded(child:InkWell(key:ValueKey('desktop-nav-'+primaryKeys[i]),onTap:()=>select(i),child:Container(color:active==i?Colors.white24:Colors.transparent,padding:const EdgeInsets.symmetric(horizontal:5),child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(primary[i].icon,color:Colors.white,size:19),const SizedBox(width:6),Text(s.label(primaryKeys[i],primary[i].label),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:12))])))))])));
}
















class AdvertisingStrip extends StatefulWidget{
 final UmaStore s;final void Function(String) onTap;
 const AdvertisingStrip({super.key,required this.s,required this.onTap});
 @override State<AdvertisingStrip> createState()=>_AdvertisingStripState();
}
class _AdvertisingStripState extends State<AdvertisingStrip>{
 int i=0;Timer? timer;
 @override void initState(){super.initState();timer=Timer.periodic(const Duration(seconds:7),(_){if(mounted&&TickerMode.of(context)&&!MediaQuery.disableAnimationsOf(context))setState(()=>i++);});}
 @override void dispose(){timer?.cancel();super.dispose();}
 @override Widget build(BuildContext c)=>LayoutBuilder(builder:(c,co){
  final ads=widget.s.activeAds,ad=ads.isEmpty?null:ads[i%ads.length];final link=txt(ad?['link']);final url=Uri.tryParse(link);final route=validSite(link)&&url!=null?url.path+(url.hasQuery?'?${url.query}':''):link;
  final allowed=permittedRoute(route);final height=(co.maxWidth/7.2).clamp(52.0,104.0).toDouble();
  return Material(color:mint,child:Container(key:const ValueKey('static-ad-slot'),height:height,width:double.infinity,alignment:Alignment.center,child:ad==null?InkWell(onTap:()=>widget.onTap('/planes-publicacion/'),child:const Row(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(Icons.campaign_outlined,color:green,size:18),SizedBox(width:7),Flexible(child:UmaLabel('Espacio publicitario · Contratar',style:TextStyle(color:green,fontSize:12,fontWeight:FontWeight.w700),maxLines:2))])):InkWell(onTap:allowed?()=>widget.onTap(route):null,child:Semantics(label:'Publicidad: ${txt(ad['title'])}',image:true,child:kIsWeb?browserPicture(txt(ad['image']),height:height,width:double.infinity,label:txt(ad['title'])):CachedNetworkImage(imageUrl:txt(ad['image']),width:double.infinity,height:height,fit:BoxFit.contain,maxWidthDiskCache:1200,memCacheWidth:1200,placeholder:(_,__)=>const Center(child:UmaLabel('Publicidad')),errorWidget:(_,__,___)=>Center(child:Text(txt(ad['title']))))))));
 });
}
class PublicMetrics extends StatelessWidget{
 final UmaStore s;const PublicMetrics({super.key,required this.s});
 String value(String key)=>txt(s.metrics[key]).isEmpty?'—':txt(s.metrics[key]);
 @override Widget build(BuildContext c)=>Card(elevation:0,margin:EdgeInsets.zero,child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:9),child:Row(children:[
  for(final a in [('Desde el inicio','views-all','ads-all'),('Últimas 24 horas','views-24h','ads-24h')])Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[UmaLabel(a.$1,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:green)),gap(4),Text(value(a.$2)+' visitas',style:const TextStyle(fontSize:14,fontWeight:FontWeight.w800)),Text(value(a.$3)+' anuncios',style:const TextStyle(fontSize:11))]))
 ])));
}
class ClassicCampaignGrid extends StatelessWidget{
 final void Function(String) route;final bool online;const ClassicCampaignGrid({super.key,required this.route,required this.online});
 @override Widget build(BuildContext c)=>LayoutBuilder(builder:(c,co){
  const entries=[('Publica tu servicio','servicios'),('Muebles y electrodomésticos','hogar'),('Impulsa tu negocio','profesional')];
  final wide=MediaQuery.sizeOf(c).width>=950;
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Campañas y oportunidades'),gap(7),GridView.count(crossAxisCount:3,childAspectRatio:wide?3:1,crossAxisSpacing:7,mainAxisSpacing:7,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),children:[
   for(final a in entries)ClipRRect(borderRadius:BorderRadius.circular(10),child:InkWell(onTap:()=>route('/planes-publicacion/'),child:Semantics(button:true,label:a.$1,child:!online?LocalPromotion(a.$1,switch(a.$2){'servicios'=>Icons.campaign_outlined,'hogar'=>Icons.chair_outlined,_=>Icons.storefront_outlined}):assetPicture('https://unmillondeanuncios.online/wp-content/themes/uma2268/assets/uma-apps43/diciembre/dic-'+a.$2+'-'+(wide?'desk':'mov')+'.webp',fit:BoxFit.contain,semanticLabel:a.$1))))
  ])]);
 });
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
class UmaFooter extends StatelessWidget{
 final void Function(String) route;const UmaFooter({super.key,required this.route});
 @override Widget build(BuildContext c)=>Container(width:double.infinity,decoration:BoxDecoration(color:navy,borderRadius:BorderRadius.circular(20)),padding:const EdgeInsets.all(16),child:DefaultTextStyle.merge(style:const TextStyle(color:Colors.white,fontSize:13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  Container(width:double.infinity,padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:Colors.transparent,borderRadius:BorderRadius.circular(12)),child:assetPicture('assets/logo.webp',height:55,fit:BoxFit.contain,semanticLabel:'Un Millón de Anuncios')),gap(12),
  const UmaLabel('Publica lo que vendes y encuentra lo que buscas',style:TextStyle(fontWeight:FontWeight.w700,fontSize:15)),
  gap(4),const UmaLabel('MULTISERVICIOS VERO, S.L. · Malabo y Bata, Guinea Ecuatorial'),gap(14),
  const UmaLabel('Contactos y departamentos',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800)),gap(8),
  for(final a in [('Gerencia','msvgerencia@unmillondeanuncios.online','Dirección general y coordinación empresarial'),('Comercial','info@unmillondeanuncios.online','Publicidad, ventas, anuncios y promociones'),('Finanzas','msvfinanzas@unmillondeanuncios.online','Pagos, facturación y comprobantes')])Padding(padding:const EdgeInsets.only(bottom:8),child:InkWell(onTap:()=>openLink(c,Uri(scheme:'mailto',path:a.$2)),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.mail_outline,color:Colors.white70,size:19),const SizedBox(width:9),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[UmaLabel(a.$1,style:const TextStyle(fontWeight:FontWeight.bold)),UmaLabel(a.$2,style:const TextStyle(color:Colors.white70)),Text(a.$3,style:const TextStyle(color:Colors.white70,fontSize:12))]))]))),
  gap(6),Wrap(spacing:6,runSpacing:6,children:[for(final a in [('Malabo: 555 777 442','+240555777442'),('Bata: 222 554 541','+240222554541'),('España: +34 631 86 64 73','+34631866473')])ActionChip(avatar:const Icon(Icons.call,color:green,size:17),label:UmaLabel(a.$1),onPressed:()=>openLink(c,Uri(scheme:'tel',path:a.$2)))]),
  gap(10),FilledButton.icon(onPressed:()=>showWhatsApp(c),icon:const WhatsAppMark(),label:const UmaLabel('Contactar por WhatsApp')),
  const Divider(color:Colors.white24),Wrap(spacing:3,runSpacing:1,children:[for(final a in [('Inicio','/'),('Todos los anuncios','/anuncios/'),('Inmobiliarias','/inmobiliarias/'),('Categorías','/categorias/'),('Publicar','/publicar/'),('Mi cuenta','/perfil/'),('Contacto','/contacto/'),('Información legal y registro','/aviso-legal/'),('Términos','/terminos/'),('Privacidad','/privacidad/'),('Cookies','/cookies/')])TextButton(style:TextButton.styleFrom(foregroundColor:Colors.white,padding:const EdgeInsets.symmetric(horizontal:6,vertical:4)),onPressed:()=>route(a.$2),child:UmaLabel(a.$1,style:const TextStyle(fontSize:12)))]),

  Wrap(spacing:7,runSpacing:5,children:[for(final a in socialLinks)InkWell(onTap:()=>openLink(c,Uri.parse(a.$3)),child:Row(mainAxisSize:MainAxisSize.min,children:[SocialMark(name:a.$2,icon:a.$1,color:a.$4),const SizedBox(width:4),UmaLabel(a.$2,style:const TextStyle(color:Colors.white,fontSize:11))]))]),
  gap(8),const UmaLabel('Empresa registrada en Guinea Ecuatorial · MULTISERVICIOS VERO, S.L. · R.I. 64093',style:TextStyle(color:Colors.white70,fontSize:11)),
  const Divider(color:Colors.white24),Row(children:[const Icon(Icons.verified_user_outlined,color:Colors.white70,size:18),const SizedBox(width:7),Expanded(child:Text('© Un Millón de Anuncios ${DateTime.now().year} · Todos los derechos reservados.',style:const TextStyle(fontSize:11,color:Colors.white70)))])
 ])));
}

/// Shared by Web, Windows and Android. No cropped or downsampled foreground.
class SharpPhoto extends StatelessWidget{
 final String url;const SharpPhoto({super.key,required this.url});
 @override Widget build(BuildContext c){
  if(!validSite(url))return const ColoredBox(color:mint,child:Center(child:Icon(Icons.image_not_supported_outlined)));
  if(kIsWeb)return browserPicture(url,blurFill:true,label:'Fotografía del anuncio');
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
class _LatestCarouselState extends State<LatestCarousel>{
 final pages=PageController();int current=0;Timer? timer;
 @override void initState(){super.initState();timer=Timer.periodic(const Duration(seconds:8),(_){if(mounted&&pages.hasClients&&widget.items.length>1&&TickerMode.of(context)&&!MediaQuery.disableAnimationsOf(context)){go((current+1)%widget.items.length);}});}
 @override void dispose(){timer?.cancel();pages.dispose();super.dispose();}
 void _warm(int index){final items=widget.items;if(items.isEmpty)return;for(final offset in [1,2]){final item=items[(index+offset)%items.length];if(item.images.isEmpty)continue;final url=item.imageUrl(item.images.first);if(kIsWeb){prefetchBrowserPicture(url);}else if(mounted){unawaited(precacheImage(CachedNetworkImageProvider(url),context,onError:(_,__){}));}}}
 @override void didUpdateWidget(covariant LatestCarousel old){super.didUpdateWidget(old);if(old.items.map((e)=>e.id).join(',')!=widget.items.map((e)=>e.id).join(',')){current=0;WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted&&pages.hasClients){pages.jumpToPage(0);_warm(0);}});}}
 void go(int i){if(pages.hasClients)pages.animateToPage(i,duration:const Duration(milliseconds:280),curve:Curves.easeOut);}
 @override Widget build(BuildContext c){
  final items=widget.items;if(items.isEmpty)return const SizedBox.shrink();
  if(current==0)WidgetsBinding.instance.addPostFrameCallback((_) {if(mounted)_warm(0);});
  return Card(margin:EdgeInsets.zero,elevation:0,clipBehavior:Clip.antiAlias,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Padding(padding:const EdgeInsets.fromLTRB(14,10,14,4),child:heading('Últimas publicaciones',trailing:Text('${(current%items.length)+1} / ${items.length}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)))),
   LayoutBuilder(builder:(c,co)=>SizedBox(height:co.maxWidth>640?350:470,child:PageView.builder(controller:pages,itemCount:items.length,onPageChanged:(i){setState(()=>current=i);_warm(i);},itemBuilder:(c,i){final x=items[i];final image=ColoredBox(color:mint,child:x.images.isEmpty?listingImage(x):SharpPhoto(url:x.imageUrl(x.images.first)));final content=Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[Text(x.price,style:const TextStyle(color:green,fontWeight:FontWeight.w800,fontSize:17)),Text(x.title,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:17)),gap(4),Text(x.excerpt.isEmpty?x.description:x.excerpt,maxLines:2,overflow:TextOverflow.ellipsis),gap(5),Text(x.city,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:green))]));return InkWell(onTap:()=>widget.detail(x),child:co.maxWidth>640?Row(children:[Expanded(flex:5,child:image),Expanded(flex:4,child:content)]):Column(children:[Expanded(child:SizedBox(width:double.infinity,child:image)),SizedBox(height:190,width:double.infinity,child:SingleChildScrollView(physics:const NeverScrollableScrollPhysics(),child:content))]));}))),
   Row(mainAxisAlignment:MainAxisAlignment.center,children:[IconButton(tooltip:umaLocalize(c,'Publicación anterior'),onPressed:()=>go((current-1+items.length)%items.length),icon:const Icon(Icons.chevron_left)),Flexible(child:Wrap(spacing:3,runSpacing:3,children:[for(int j=0;j<items.length;j++)Container(width:j==current?12:5,height:5,decoration:BoxDecoration(color:j==current?green:green.withAlpha(65),borderRadius:BorderRadius.circular(4)))])),IconButton(tooltip:umaLocalize(c,'Publicación siguiente'),onPressed:()=>go((current+1)%items.length),icon:const Icon(Icons.chevron_right))])
  ]));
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
 const PublicPushSettings({super.key});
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
 Future<void> toggle()async{if(busy)return;setState(()=>busy=true);
  try{
   if(!enabled){final granted=await const MethodChannel('uma/permissions').invokeMethod<bool>('notifications')??false;if(!granted){if(mounted)setState(()=>message='Permiso de notificaciones no concedido.');return;}}
   final wasEnabled=enabled;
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
  heading('Avisos en el teléfono',subtitle:'Nuevas publicaciones públicas mediante Firebase. Se activa únicamente si lo eliges.'),
  gap(8),FilledButton.icon(onPressed:busy?null:toggle,icon:Icon(enabled?Icons.notifications_off_outlined:Icons.notifications_active_outlined),label:UmaLabel(busy?'Configurando…':enabled?'Desactivar avisos públicos':'Activar avisos públicos')),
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
class Notices extends StatefulWidget{
 final UmaStore s;const Notices({super.key,required this.s});
 @override State<Notices> createState()=>_NoticesState();
}
class _NoticesState extends State<Notices>{
 bool loading=false;
 @override void initState(){super.initState();if(widget.s.account.connected)unawaited(reload());}
 Future<void> reload()async{if(loading)return;setState(()=>loading=true);await widget.s.account.refreshNotices();if(mounted)setState(()=>loading=false);}
 @override Widget build(BuildContext c){final a=widget.s.account;return Scaffold(appBar:AppBar(title:const UmaLabel('Notificaciones'),actions:[IconButton(tooltip:umaLocalize(c,'Actualizar avisos'),onPressed:loading?null:reload,icon:const Icon(Icons.refresh))]),body:ListenableBuilder(listenable:a,builder:(c,_)=>RefreshIndicator(onRefresh:reload,child:ListView(padding:const EdgeInsets.fromLTRB(16,16,16,24),physics:const AlwaysScrollableScrollPhysics(),children:[
   if(loading)const LinearProgressIndicator(),
   if(!a.connected)panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[heading('Tus notificaciones'),gap(8),const UmaLabel('Conecta tu cuenta para consultar los avisos reales de tus anuncios, solicitudes y servicios.'),gap(10),FilledButton.icon(onPressed:()=>openSite(c,'/perfil/'),icon:const Icon(Icons.person_outline),label:const UmaLabel('Ir a Mi cuenta'))])),
   if(a.connected)...[Text('${a.notices.where((n)=>n['read']!=true).length} sin leer',style:const TextStyle(fontWeight:FontWeight.bold,color:green)),gap(8),if(!loading&&a.notices.isEmpty)empty('No hay avisos disponibles.',icon:Icons.notifications_none),if(a.noticeStatus.isNotEmpty)UmaLabel(a.noticeStatus)],
   if(isAndroid)...[const PublicPushSettings(),gap(12)],
   for(final n in a.notices.reversed)Padding(padding:const EdgeInsets.only(bottom:8),child:panel(ListTile(contentPadding:EdgeInsets.zero,leading:Icon(n['read']==true?Icons.notifications_none:Icons.notifications_active_outlined,color:green),title:Text(clean(n['title'])),subtitle:Text(clean(n['body'])),onTap:n['read']==true?null:()=>a.noticeRead(txt(n['id'])),trailing:n['read']==true?const Icon(Icons.done):IconButton(tooltip:umaLocalize(c,'Marcar leído'),onPressed:()=>a.noticeRead(txt(n['id'])),icon:const Icon(Icons.mark_email_read_outlined))))),
 ]))));}
}
class DirectoryDetail extends StatelessWidget{
 final Obj item;const DirectoryDetail({super.key,required this.item});
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:Text(clean(item['name']))),body:ListView(padding:const EdgeInsets.all(16),children:[if(validSite(txt(item['image'])))Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:AspectRatio(aspectRatio:1,child:SharpPhoto(url:txt(item['image']))))),gap(),heading(clean(item['name'])),gap(),Text(clean(item['description'])),gap(),for(final k in [('category','Sector'),('city','Ciudad'),('zone','Zona'),('address','Dirección'),('phone','Teléfono'),('email','Correo')])if(clean(item[k.$1]).isNotEmpty)ListTile(title:UmaLabel(k.$2),subtitle:SelectableText(clean(item[k.$1])),leading:const Icon(Icons.info_outline,color:green)),gap(),if(RegExp(r'^\+?[0-9 ()-]{6,24}$').hasMatch(txt(item['phone'])))FilledButton.icon(onPressed:()=>openLink(c,Uri(scheme:'tel',path:txt(item['phone']))),icon:const Icon(Icons.call),label:const UmaLabel('Llamar')),if(txt(item['email']).contains('@'))OutlinedButton(onPressed:()=>openLink(c,Uri(scheme:'mailto',path:txt(item['email']))),child:const UmaLabel('Enviar correo'))]));
}
Future<void> permissions(BuildContext context)async{
 final steps=<({String title,String explanation,IconData icon,Future<bool> Function() request})>[
  if(isAndroid)(title:'Notificaciones',explanation:'Recibe alertas durante el uso de UMA cuando haya avisos nuevos. Puedes consultar la campana también sin este permiso.',icon:Icons.notifications_active_outlined,request:()async=>await const MethodChannel('uma/permissions').invokeMethod<bool>('notifications')??false),
  (title:'Ubicación',explanation:'Encuentra transporte y anuncios cerca de ti. Comparte tu ubicación solo cuando utilices esta función.',icon:Icons.location_on_outlined,request:()async{final p=await Geolocator.requestPermission();return p==LocationPermission.always||p==LocationPermission.whileInUse;}),
  if(isAndroid)(title:'Cámara',explanation:'Toma fotos de los productos o servicios que quieras publicar. Puedes elegir imágenes existentes sin conceder acceso a la cámara.',icon:Icons.camera_alt_outlined,request:()async=>await const MethodChannel('uma/permissions').invokeMethod<bool>('camera')??false),
 ];
 var i=0;var requesting=false;var result='';
 await showDialog<void>(context:context,barrierDismissible:false,builder:(c)=>StatefulBuilder(builder:(c,setLocal){
  final step=steps[i];
  void next(){if(i+1>=steps.length){Navigator.pop(c);return;}setLocal((){i++;result='';});}
  return AlertDialog(scrollable:true,title:Text('Prepara UMA · ${i+1}/${steps.length}'),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Center(child:assetPicture('assets/logo.webp',height:50,fit:BoxFit.contain)),gap(15),Container(height:118,decoration:BoxDecoration(color:mint,borderRadius:BorderRadius.circular(24)),child:Icon(step.icon,size:76,color:green)),gap(14),UmaLabel(step.title,style:const TextStyle(fontSize:23,fontWeight:FontWeight.w800)),gap(8),UmaLabel(step.explanation),gap(8),const UmaLabel('Este permiso es opcional. Puedes cambiarlo después en los ajustes del dispositivo.'),if(result.isNotEmpty)...[gap(8),UmaLabel(result,style:const TextStyle(color:green,fontWeight:FontWeight.w700))],if(requesting)const LinearProgressIndicator()
  ]),actions:[TextButton(onPressed:requesting?null:next,child:UmaLabel(result.isEmpty?'Omitir':'Continuar')),FilledButton(onPressed:requesting?null:()async{if(result.isNotEmpty){next();return;}setLocal(()=>requesting=true);bool granted=false;try{granted=await step.request();}catch(_){}if(!c.mounted)return;setLocal((){requesting=false;result=granted?'Permiso concedido.':'Permiso no concedido. Puedes continuar.';});},child:UmaLabel(result.isEmpty?'Permitir':'Siguiente'))]);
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
 List<Obj> items=[],mine=[];List<String> categories=[];String search='',type='',category='',status='';bool busy=false;
 @override void initState(){super.initState();unawaited(load());}
 Future<void> load()async{if(busy)return;setState(()=>busy=true);
 try{final result=await widget.s.api.get(communityEndpoint);final rows=objs(result['items']).where((x)=>safeWhatsAppCommunity(txt(x['url']),txt(x['type']))).toList();final cats=result['categories'] is List?(result['categories'] as List).map(txt).where((x)=>x.isNotEmpty).toSet().toList():<String>[];
 if(mounted)setState((){items=rows;categories=cats;if(!cats.contains(category))category='';status='';});}catch(_){if(mounted)setState(()=>status='No se pudo consultar la comunidad. Actualiza para reintentar.');}
 if(widget.s.account.connected){try{final data=await widget.s.account.call('GET','$communityEndpoint/mine');if(mounted)setState(()=>mine=objs(data['items']));}catch(_){if(mounted)setState(()=>status='No se pudo consultar el estado de tus solicitudes.');}}else if(mounted){setState(()=>mine=[]);}
 if(mounted)setState(()=>busy=false);}
 Future<void> publish(String kind)async{
  if(!widget.s.account.connected){widget.route('/perfil/');return;}
  if(categories.isEmpty){setState(()=>status='Actualiza para cargar las categorías oficiales.');return;}
  await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>CommunityForm(s:widget.s,kind:kind,categories:categories)));if(mounted)await load();
 }
 @override Widget build(BuildContext c){final chosen=items.where((x)=>(type.isEmpty||x['type']==type)&&(category.isEmpty||x['category']==category)&&fold('${txt(x['title'])} ${txt(x['description'])}').contains(fold(search))).toList();
 return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 SectionPromo(online:widget.s.online,kind:'community',route:widget.route),gap(10),heading('Canales y grupos de WhatsApp',subtitle:'Explora comunidades publicadas y vincula la tuya.',trailing:IconButton(tooltip:umaLocalize(c,'Actualizar comunidad'),onPressed:busy?null:load,icon:const Icon(Icons.refresh))),gap(10),
 Wrap(spacing:8,runSpacing:8,children:[FilledButton.icon(onPressed:()=>publish('channel'),icon:const WhatsAppMark(),label:const UmaLabel('Publicar canal')),FilledButton.icon(onPressed:()=>publish('group'),icon:const WhatsAppMark(),label:const UmaLabel('Publicar grupo'))]),
 gap(),TextField(onChanged:(v)=>setState(()=>search=v),decoration:const InputDecoration(label:UmaLabel('Buscar comunidad'),prefixIcon:Icon(Icons.search))),gap(8),
 DropdownButtonFormField<String>(initialValue:category,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Categoría')),items:[const DropdownMenuItem(value:'',child:UmaLabel('Todas las categorías')),for(final a in categories)DropdownMenuItem(value:a,child:Text(a,overflow:TextOverflow.ellipsis))],onChanged:(v)=>setState(()=>category=v??'')),gap(8),
 Wrap(spacing:8,children:[for(final a in [('','Todos'),('channel','Canales'),('group','Grupos')])ChoiceChip(label:UmaLabel(a.$2),selected:type==a.$1,onSelected:(_)=>setState(()=>type=a.$1))]),
 if(busy)const LinearProgressIndicator(),if(status.isNotEmpty)UmaLabel(status),
 if(!busy&&chosen.isEmpty&&status.isEmpty)empty('No hay comunidades que coincidan.'),
 for(final x in chosen)Padding(padding:const EdgeInsets.only(top:8),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 if(validSite(txt(x['image'])))assetPicture(txt(x['image']),height:100,fit:BoxFit.contain),
 Row(children:[const WhatsAppMark(),const SizedBox(width:9),Expanded(child:Text(clean(x['title']),style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16)))]),gap(5),UmaLabel(clean(x['category'])),if(clean(x['description']).isNotEmpty)Text(clean(x['description'])),gap(8),FilledButton.icon(onPressed:()=>openLink(c,Uri.parse(txt(x['url']))),icon:const WhatsAppMark(),label:UmaLabel(x['type']=='group'?'Unirme al grupo':'Seguir el canal'))
 ]))),
 gap(),heading('Mis canales y grupos'),gap(8),if(!widget.s.account.connected)OutlinedButton(onPressed:()=>widget.route('/perfil/'),child:const UmaLabel('Conectar mi cuenta'))else...[if(mine.isEmpty&&!busy)const UmaLabel('No hay vínculos registrados o pendientes.'),for(final x in mine)ListTile(leading:const WhatsAppMark(),title:UmaLabel(x['type']=='group'?'Mi grupo':'Mi canal'),subtitle:UmaLabel(switch(x['status']){'pending'=>'Pendiente de revisión','approved'=>'Aprobado',_=>'Inactivo'}),onTap:x['status']=='approved'&&safeWhatsAppCommunity(txt(x['url']),txt(x['type']))?()=>openLink(c,Uri.parse(txt(x['url']))):null)]]);
 }
}
class CommunityForm extends StatefulWidget{
 final UmaStore s;final String kind;final List<String> categories;const CommunityForm({super.key,required this.s,required this.kind,required this.categories});
 @override State<CommunityForm> createState()=>_CommunityFormState();
}
class _CommunityFormState extends State<CommunityForm>{
 final form=GlobalKey<FormState>();final link=TextEditingController(),description=TextEditingController();String? category;String status='';bool busy=false,sent=false,consent=false;
 @override void dispose(){link.dispose();description.dispose();super.dispose();}
 Future<void> submit()async{if(busy||sent||!consent||form.currentState?.validate()!=true)return;setState(()=>busy=true);try{
 final r=await widget.s.account.call('POST','$communityEndpoint/submit',body:{'type':widget.kind,'url':link.text.trim(),'category':category,'description':description.text.trim()});if(r['status']!='pending')throw const FormatException('No confirmado');if(mounted)setState((){sent=true;status='Solicitud registrada. El equipo UMA revisará tu enlace antes de publicarlo.';});
 }on ApiFailure catch(e){if(mounted)setState(()=>status=e.status==409?'Ya tienes una solicitud pendiente. Consulta Mis canales y grupos.':'No se confirmó el envío. Comprueba tu sesión y conexión.');}catch(_){if(mounted)setState(()=>status='No se confirmó el envío. Reintenta o consulta Mis canales y grupos.');}finally{if(mounted)setState(()=>busy=false);}}
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:UmaLabel(widget.kind=='group'?'Publicar grupo':'Publicar canal')),body:ListView(padding:const EdgeInsets.all(16),children:[Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[heading('Vincula tu comunidad'),gap(),TextFormField(controller:link,enabled:!sent,keyboardType:TextInputType.url,decoration:InputDecoration(label:UmaLabel('Enlace de WhatsApp'),hintText:widget.kind=='group'?'https://chat.whatsapp.com/…':'https://whatsapp.com/channel/…'),validator:(v)=>safeWhatsAppCommunity(v?.trim()??'',widget.kind)?null:'Introduce un enlace válido de WhatsApp'),gap(10),DropdownButtonFormField<String>(initialValue:category,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Categoría')),items:[for(final cat in widget.categories)DropdownMenuItem(value:cat,child:UmaLabel(cat,overflow:TextOverflow.ellipsis))],onChanged:sent?null:(v)=>setState(()=>category=v),validator:(v)=>v==null?'Selecciona una categoría':null),gap(10),TextFormField(controller:description,enabled:!sent,maxLength:300,maxLines:3,decoration:const InputDecoration(label:UmaLabel('Descripción (opcional)'))),CheckboxListTile(contentPadding:EdgeInsets.zero,value:consent,onChanged:sent?null:(v)=>setState(()=>consent=v==true),title:const UmaLabel('Confirmo que tengo permiso para compartir este enlace públicamente.')),FilledButton(onPressed:busy||sent||!consent?null:submit,child:UmaLabel(busy?'Enviando…':'Enviar para revisión')),if(status.isNotEmpty)...[gap(10),UmaLabel(status)],if(sent)OutlinedButton(onPressed:()=>Navigator.pop(c),child:const UmaLabel('Volver a mis canales y grupos'))]))]));
}
class TransportRequestPage extends StatefulWidget{
 final UmaStore s;final String origin,destination;final int passengers,transportId;const TransportRequestPage({super.key,required this.s,this.origin='',this.destination='',this.passengers=1,this.transportId=0});
 @override State<TransportRequestPage> createState()=>_TransportRequestPageState();
}
class _TransportRequestPageState extends State<TransportRequestPage>{
 final form=GlobalKey<FormState>();final fields=<String,TextEditingController>{};String category='taxi',status='';bool consent=false,busy=false,sent=false;final uuid=uuid4();
 static const types={'taxi':'Taxis','bus':'Autobuses y minibuses','event':'Transporte para eventos','moving':'Camionetas y mudanzas','cargo':'Transporte de mercancías','other':'Otros transportes'};
 @override void initState(){super.initState();for(final k in ['name','phone','date','capacity','budget','origin','destination','description']){fields[k]=TextEditingController(text:switch(k){'origin'=>widget.origin,'destination'=>widget.destination,'capacity'=>'${widget.passengers}','name'=>clean(widget.s.account.profile['name']),_=>''});}}
 @override void dispose(){for(final f in fields.values)f.dispose();super.dispose();}
 Future<void> submit()async{
 if(busy||sent||!consent||form.currentState?.validate()!=true)return;
 if(!widget.s.account.connected){setState(()=>status='Conecta tu cuenta desde Mi cuenta para registrar la solicitud.');return;}
 setState(()=>busy=true);
 try{final r=await widget.s.account.call('POST','/wp-json/uma-flutter/v1/transport/request',body:{'uuid':uuid,'category':category,'consent':true,'transport_id':widget.transportId,for(final f in fields.entries)f.key:f.value.text.trim()});if((int.tryParse(txt(r['id']))??0)<=0||r['status']!='new')throw const FormatException('No confirmado');if(mounted)setState((){sent=true;status='Solicitud n.º ${txt(r['id'])} registrada en UMA. Consulta su estado en Mi cuenta.';});unawaited(widget.s.account.refresh());}
 catch(_){if(mounted)setState(()=>status='No se confirmó el registro. Conserva este formulario y reintenta; no se crea una segunda solicitud con el mismo identificador.');}finally{if(mounted)setState(()=>busy=false);}
 }
 Widget field(String k,String label,{bool required=false,int lines=1,int max=200,TextInputType? keyboard})=>TextFormField(controller:fields[k],enabled:!sent&&!busy,maxLength:max,maxLines:lines,keyboardType:keyboard,decoration:InputDecoration(label:UmaLabel(label)),validator:(v){if(required&&(v??'').trim().isEmpty)return 'Completa este campo';if(k=='phone'&&!RegExp(r'^[+0-9 ()-]{6,40}$').hasMatch(v??''))return 'Introduce un teléfono válido';return null;});
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const UmaLabel('Solicitar transporte')),body:ListView(padding:const EdgeInsets.all(16),children:[Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:680),child:Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 heading('Tu próximo trayecto',subtitle:'Describe el servicio. La solicitud quedará registrada de forma privada.'),gap(),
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
 @override Widget build(BuildContext c)=>panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[heading('Mis solicitudes de transporte',trailing:IconButton(tooltip:umaLocalize(c,'Actualizar solicitudes'),onPressed:busy?null:load,icon:const Icon(Icons.refresh))),if(busy)const LinearProgressIndicator(),if(status.isNotEmpty)UmaLabel(status),if(!busy&&items.isEmpty&&status.isEmpty)const UmaLabel('No hay solicitudes registradas.'),for(final x in items)...[gap(8),Text(clean(x['title']),style:const TextStyle(fontWeight:FontWeight.bold)),Text('Origen: ${clean(x['origin'])} · Destino: ${clean(x['destination'])}'),Text('Pasajeros/carga: ${clean(x['capacity'])}'),Text(clean(x['description'])),Text('Estado: ${x['status']=='new'?'Nueva · pendiente de gestión':clean(x['status'])}',style:const TextStyle(color:green)),const Divider()]]));
}

class TransportRegistrationPage extends StatefulWidget{
 final UmaStore s;final String kind;const TransportRegistrationPage({super.key,required this.s,required this.kind});
 @override State<TransportRegistrationPage> createState()=>_TransportRegistrationPageState();
}
class _TransportRegistrationPageState extends State<TransportRegistrationPage>{
 final form=GlobalKey<FormState>();final values=<String,String>{};final uuid=uuid4();final geoTypes=['region','province','district','municipality'];final geoLabels=['Región','Provincia','Distrito','Municipio'];final choices=<String,List<Obj>>{};final selected=<String,String>{};
 List<Obj> registrations=[];Map<String,String> cats=Map.of(_TransportRequestPageState.types);String category='taxi',companyType='Empresa de taxis',status='';bool busy=false,sent=false,consent=false,loading=false;MediaAttachment? photo;
 bool get vehicle=>widget.kind=='vehicle';bool get driver=>widget.kind=='driver';
 @override void initState(){super.initState();unawaited(initialize());}
 Future<void> initialize()async{
 if(widget.s.account.connected){try{final r=await widget.s.account.call('GET','/wp-json/uma-flutter/v1/transport/registrations');if(mounted)setState(()=>registrations=objs(r['items']));}catch(_){if(mounted)setState(()=>status='No se pudieron cargar los registros asociados.');}}
 if(vehicle)await loadGeo(0,'0');
 }
 Future<void> loadGeo(int index,String parent)async{
 if(index>=geoTypes.length)return;setState(()=>loading=true);
 try{final r=await widget.s.api.get('/wp-json/uma-flutter/v1/transport/options',query:{'parent':parent,'type':geoTypes[index]});final raw=obj(r['categories']);if(mounted)setState((){choices[geoTypes[index]]=objs(r['items']);if(raw.isNotEmpty){cats={for(final e in raw.entries)e.key:txt(e.value)};if(!cats.containsKey(category))category=cats.keys.first;}});}
 catch(_){if(mounted)setState(()=>status='No se pudo consultar la ubicación. Pulsa actualizar.');}
 finally{if(mounted)setState(()=>loading=false);}
 }
 Future<void> pick()async{try{final r=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['jpg','jpeg','png','webp'],withData:kIsWeb);if(r==null||r.files.isEmpty)return;final f=r.files.first;if(f.size>8*1024*1024){if(mounted)setState(()=>status='La foto debe pesar menos de 8 MB.');return;}if(mounted)setState(()=>photo=MediaAttachment(name:f.name,size:f.size,path:kIsWeb?null:f.path,bytes:f.bytes));}catch(_){if(mounted)setState(()=>status='No se pudo abrir el selector de fotografías.');}}
 Future<void> submit()async{
 if(busy||sent||!consent||form.currentState?.validate()!=true)return;if(!widget.s.account.connected){setState(()=>status='Conecta tu cuenta antes de registrar.');return;}
 if(vehicle&&(selected.length!=4||photo==null)){setState(()=>status='Selecciona las cuatro ubicaciones y adjunta una fotografía.');return;}
 setState(()=>busy=true);
 try{final r=await widget.s.account.call('POST','/wp-json/uma-flutter/v1/transport/register',body:{...values,'uuid':uuid,'kind':widget.kind,'consent':true,'category':category,'company_type':companyType,for(final e in selected.entries)'${e.key}_id':e.value},files:photo==null?null:{'transport_image':[photo!]});if((int.tryParse(txt(r['id']))??0)<=0||!['pending','publish','draft','private'].contains(r['status']))throw const FormatException('No confirmado');if(mounted)setState((){sent=true;status='Registro n.º ${txt(r['id'])} recibido. Estado: ${r['status']=='pending'?'pendiente de revisión':txt(r['status'])}.';});unawaited(widget.s.refreshTransport());}
 catch(_){if(mounted)setState(()=>status='No se confirmó el registro. Comprueba la sesión, los datos y la conexión.');}
 finally{if(mounted)setState(()=>busy=false);}
 }
 Widget field(String key,String label,{bool required=false,int lines=1,int max=150,TextInputType? keyboard,bool private=false})=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextFormField(initialValue:values[key]??'',enabled:!busy&&!sent,maxLines:lines,maxLength:max,keyboardType:keyboard,decoration:InputDecoration(label:UmaLabel(label),helperText:private?'Dato no publicado en el catálogo':null),onChanged:(v)=>values[key]=v.trim(),validator:(v)=>required&&(v??'').trim().isEmpty?'Completa este campo':null));
 Widget associate(String kind,String key,String label){final rows=registrations.where((x)=>x['kind']==kind).toList();return Padding(padding:const EdgeInsets.only(bottom:8),child:DropdownButtonFormField<String>(initialValue:values[key]??'',isExpanded:true,decoration:InputDecoration(label:UmaLabel(label)),items:[const DropdownMenuItem(value:'',child:UmaLabel('Sin asociar')),for(final x in rows)DropdownMenuItem(value:txt(x['id']),child:Text(clean(x['title']),overflow:TextOverflow.ellipsis))],onChanged:busy||sent?null:(v)=>setState(()=>values[key]=v??'')));}
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:UmaLabel(vehicle?'Publicar transporte':driver?'Registrar conductor':'Registrar empresa')),body:ListView(padding:const EdgeInsets.all(16),children:[Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:720),child:Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 heading(vehicle?'Nuevo vehículo o servicio':driver?'Nuevo conductor':'Nueva empresa de transporte',subtitle:'La información se registrará en UMA y quedará pendiente de validación.'),gap(12),if(!widget.s.account.connected)OutlinedButton(onPressed:()=>openSite(c,'/perfil/'),child:const UmaLabel('Conectar mi cuenta')),
 field('name',vehicle?'Título del servicio':driver?'Nombre del conductor':'Nombre comercial',required:true,max:140),
 if(vehicle)...[
 DropdownButtonFormField<String>(initialValue:category,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Tipo de transporte')),items:[for(final e in cats.entries)DropdownMenuItem(value:e.key,child:UmaLabel(e.value,overflow:TextOverflow.ellipsis))],onChanged:sent?null:(v)=>setState(()=>category=v??category)),gap(8),
 field('brand','Marca'),field('model','Modelo'),field('year','Año',keyboard:TextInputType.number),field('color','Color'),field('seats','Plazas',keyboard:TextInputType.number),field('load_capacity','Capacidad de carga'),field('plate','Matrícula',private:true),field('registration_number','N.º de registro',private:true),field('vehicle_identification_number','Identificación del vehículo',private:true),field('route_origin','Origen habitual'),field('route_destination','Destino habitual'),field('price','Precio XAF',keyboard:TextInputType.number),field('availability','Disponibilidad'),associate('company','company_id','Empresa asociada'),associate('driver','driver_id','Conductor asociado'),
 heading('Ubicación'),gap(8),if(loading)const LinearProgressIndicator(),for(var i=0;i<geoTypes.length;i++)Padding(padding:const EdgeInsets.only(bottom:8),child:DropdownButtonFormField<String>(key:ValueKey('${geoTypes[i]}-${i==0?'root':selected[geoTypes[i-1]]??''}'),initialValue:selected[geoTypes[i]],isExpanded:true,decoration:InputDecoration(label:UmaLabel(geoLabels[i])),items:[for(final row in choices[geoTypes[i]]??<Obj>[])DropdownMenuItem(value:txt(row['id']),child:Text(clean(row['name']),overflow:TextOverflow.ellipsis))],onChanged:loading||sent?null:(v){if(v==null)return;setState((){selected[geoTypes[i]]=v;for(var j=i+1;j<geoTypes.length;j++){selected.remove(geoTypes[j]);choices.remove(geoTypes[j]);}});unawaited(loadGeo(i+1,v));})),TextButton.icon(onPressed:loading||sent?null:()=>loadGeo(0,'0'),icon:const Icon(Icons.refresh),label:const UmaLabel('Actualizar ubicaciones')),
 ],
 if(!vehicle&&!driver)...[DropdownButtonFormField<String>(initialValue:companyType,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Tipo de empresa')),items:[for(final x in ['Empresa de taxis','Empresa de autobuses','Transporte turístico','Mudanzas','Transporte de mercancías','Alquiler de vehículos','Otros servicios'])DropdownMenuItem(value:x,child:UmaLabel(x,overflow:TextOverflow.ellipsis))],onChanged:sent?null:(v)=>setState(()=>companyType=v??companyType)),gap(8),field('website','Página web'),field('company_registration_number','N.º de registro mercantil',private:true),field('company_tax_id','Identificación fiscal',private:true)],
 if(driver)...[field('license','N.º de licencia',private:true),field('id_number','Documento de identidad',private:true),field('license_expiry','Caducidad de licencia (AAAA-MM-DD)',private:true),associate('company','company_id','Empresa asociada'),associate('vehicle','transport_id','Vehículo asociado')],
 field('phone','Teléfono',required:driver,keyboard:TextInputType.phone),field('whatsapp','WhatsApp',required:!driver&&!vehicle,keyboard:TextInputType.phone),if(!vehicle)field('email','Correo de contacto',keyboard:TextInputType.emailAddress),field('description','Descripción',required:!driver,lines:4,max:2500),
 OutlinedButton.icon(onPressed:sent||busy?null:pick,icon:const Icon(Icons.photo_library_outlined),label:Text(photo==null?(vehicle?'Añadir fotografía principal (obligatoria)':'Añadir fotografía (opcional)'):photo!.name,maxLines:1,overflow:TextOverflow.ellipsis)),
 CheckboxListTile(contentPadding:EdgeInsets.zero,value:consent,onChanged:sent||busy?null:(v)=>setState(()=>consent=v==true),title:UmaLabel(driver?'Confirmo que tengo autorización del conductor para facilitar estos datos.':'Autorizo el registro y publicación de los datos comerciales facilitados, tras revisión.')),gap(8),
 FilledButton(onPressed:busy||sent||!consent?null:submit,child:UmaLabel(busy?'Enviando…':'Enviar para revisión')),if(status.isNotEmpty)...[gap(10),UmaLabel(status)],if(sent)TextButton(onPressed:()=>Navigator.pop(c),child:const UmaLabel('Volver a Transporte'))
 ]))))]));
}
