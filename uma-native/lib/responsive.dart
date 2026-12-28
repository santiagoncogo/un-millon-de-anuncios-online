part of 'main.dart';

const _blue=Color(0xff083f78);
class StatusRibbon extends StatefulWidget{
 final UmaStore s;const StatusRibbon({super.key,required this.s});
 @override State<StatusRibbon> createState()=>_StatusRibbonState();
}
class _StatusRibbonState extends State<StatusRibbon> with WidgetsBindingObserver{
 Timer? clock;
 DateTime now=DateTime.now();
 @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);start();}
 void start(){clock?.cancel();clock=Timer.periodic(const Duration(seconds:1),(_){if(mounted)setState(()=>now=DateTime.now());});}
 @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed){setState(()=>now=DateTime.now());start();}else{clock?.cancel();}}
 @override void dispose(){WidgetsBinding.instance.removeObserver(this);clock?.cancel();super.dispose();}
 @override Widget build(BuildContext c){
  final s=widget.s;
  final loc=MaterialLocalizations.of(c);
  final date=loc.formatFullDate(now),time=[now.hour,now.minute,now.second].map((e)=>e.toString().padLeft(2,'0')).join(':');
  final connection=umaLocalize(c,s.online?'Conectado':s.loading?'Actualizando':'Sin conexión');
  final wifi=s.online?Icons.wifi:Icons.wifi_off;
  if(MediaQuery.sizeOf(c).width>=950){
   // Natural-sized icon/label pairs keep the clock and the connection next
   // to their respective symbols, including on ultrawide and RTL displays.
   Widget group(IconData icon,String label,{bool clock=false})=>Row(
    mainAxisSize:MainAxisSize.min,children:[
     Icon(icon,size:19,color:Colors.white),const SizedBox(width:7),
     Text(label,maxLines:1,softWrap:false,textDirection:clock?TextDirection.ltr:null,
      style:const TextStyle(color:Colors.white,fontSize:16,height:1.2,
       fontWeight:FontWeight.w600,fontFeatures:[ui.FontFeature.tabularFigures()]))
    ]);
   const divider=SizedBox(width:41,height:18,child:VerticalDivider(color:Colors.white54,thickness:1));
   return Material(key:const ValueKey('status-ribbon'),color:green,
    child:SizedBox(width:double.infinity,height:32,child:Padding(
     padding:const EdgeInsets.symmetric(horizontal:14,vertical:3),
     child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,children:[
      group(wifi,connection),divider,group(Icons.schedule,time,clock:true),divider,
      group(Icons.calendar_today_outlined,date)
     ]))
    )));
  }
  Widget item(IconData icon,String label,{VoidCallback? tap,String? tip})=>Tooltip(message:tip??label,child:InkWell(onTap:tap,child:Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:Row(children:[
   Icon(icon,size:13,color:Colors.white),const SizedBox(width:4),Expanded(child:FittedBox(fit:BoxFit.scaleDown,child:Text(label,maxLines:1,style:const TextStyle(color:Colors.white,fontSize:11.5,fontWeight:FontWeight.w600))))
  ]))));
  return Material(key:const ValueKey('status-ribbon'),color:green,child:SizedBox(height:27,child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1110),child:Row(children:[
   Tooltip(message:connection,child:Padding(padding:const EdgeInsetsDirectional.only(start:6,end:2),child:Icon(wifi,color:Colors.white,size:13))),
   Expanded(flex:24,child:item(Icons.schedule,time)),
   const VerticalDivider(color:Colors.white38,indent:5,endIndent:5,width:1),
   Expanded(flex:62,child:item(Icons.calendar_today_outlined,date))
  ])))));
 }
}
// Approximate offline lookup. No GPS coordinates leave this widget.
String? nearestTown157(double lat,double lon,double accuracy){
 if(!accuracy.isFinite||accuracy<0||accuracy>1500||!lat.isFinite||!lon.isFinite)return null;
 const towns=[('Malabo',3.752,8.774,6500),('Bata',1.864,9.765,6800),('Luba',3.457,8.554,2300),('Mongomo',1.627,11.313,2000),('Ebebiyín',2.151,11.335,1800),('Evinayong',1.436,10.551,2500),('Añisok',1.865,10.768,2000),('Riaba',3.384,8.763,1400),('San Antonio de Palé',-1.402,5.632,1000),('Mbini',1.583,9.614,1600),('Acurenam',1.032,10.649,1500)];
 for(final t in towns){
   if(Geolocator.distanceBetween(lat,lon,t.$2,t.$3)+accuracy<=t.$4)return '≈ ${t.$1}, Guinea Ecuatorial';
 }
 return null;
}
class LanguageBadge extends StatelessWidget{
 final String code;const LanguageBadge(this.code,{super.key});
 @override Widget build(BuildContext c)=>Semantics(label:code.toUpperCase(),child:ClipRRect(borderRadius:BorderRadius.circular(3),child:CustomPaint(size:const Size(27,18),painter:_Flag(code))));
}
class _Flag extends CustomPainter{
 final String code;_Flag(this.code);
 @override void paint(Canvas canvas,Size size){
 final p=Paint();void rect(int color,num x,num y,num w,num h)=>canvas.drawRect(Rect.fromLTWH(x.toDouble(),y.toDouble(),w.toDouble(),h.toDouble()),p..color=Color(color));
 canvas.scale(size.width/27,size.height/18);
 const red=0xffce1126,white=0xffffffff,yellow=0xffffcd00,blue=0xff123880;
 rect(red,0,0,27,18);
 switch(code){
 case 'fr':rect(blue,0,0,9,18);rect(white,9,0,9,18);break;
 case 'en':for(int i=1;i<13;i+=2){rect(white,0,i*18/13,27,18/13);}rect(blue,0,0,12,10);for(int i=1;i<=5;i++){for(int j=1;j<=4;j++){rect(white,i*2-0.4,j*2-0.4,.85,.85);}}break;
 case 'pt':rect(0xff006b37,0,0,11,18);canvas.drawCircle(const Offset(11,9),3,p..color=const Color(yellow));rect(white,9.5,7,3,3);break;
 case 'ar':rect(white,0,6,27,6);rect(0xff161616,0,12,27,6);rect(0xffd8a718,12,7,3,4);break;
 case 'zh':canvas.drawCircle(const Offset(5,5),2,p..color=const Color(yellow));for(final a in const [Offset(9,2),Offset(11,4),Offset(11,7),Offset(9,9)]){canvas.drawCircle(a,.65,p);}break;
 default:rect(yellow,0,4.5,27,9);rect(red,6,7,2.7,4);
 }
 }
 @override bool shouldRepaint(_Flag old)=>old.code!=code;
}

class DesktopNav extends StatelessWidget{
 final int active;final void Function(int) select;final UmaStore s;const DesktopNav({super.key,required this.active,required this.select,required this.s});
 @override Widget build(BuildContext c)=>Row(children:[
 for(final i in const [0,1,2,5,3,6,4,7])Expanded(flex:i==3?22:i==0?9:12,child:Semantics(selected:i==active,button:true,child:InkWell(key:ValueKey('desktop-nav-'+primaryKeys[i]),onTap:()=>select(i),child:Container(
 height:54,alignment:Alignment.center,padding:const EdgeInsets.symmetric(horizontal:4),decoration:BoxDecoration(color:i==0?_blue:i==4?green:i==7?mint:i==active?const Color(0xfff1f7fb):Colors.white,border:Border(bottom:BorderSide(color:i==active?green:Colors.transparent,width:3))),
 child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,children:[if(i==3)const WhatsAppMark() else Icon(primary[i].icon,color:i==0||i==4?Colors.white:green,size:19),const SizedBox(width:5),UmaLabel(i==3?'Comunidad de WhatsApp':primary[i].label,style:TextStyle(color:i==0||i==4?Colors.white:navy,fontSize:14,fontWeight:FontWeight.bold))]))))))
 ]);
}

class AdaptiveHeader extends StatelessWidget{
 final _ShellState shell;final bool wide;const AdaptiveHeader({super.key,required this.shell,required this.wide});
 @override Widget build(BuildContext c){
 final s=shell.s;
 final lang=Directionality.of(c);
 final more=IconButton(tooltip:umaLocalize(c,'Más opciones'),onPressed:shell.menu,icon:const Icon(Icons.more_vert),color:wide?Colors.white:navy);
 Widget action(String label,IconData icon,VoidCallback callback,{Widget? custom,bool count=false})=>TextButton.icon(style:TextButton.styleFrom(foregroundColor:Colors.white,padding:const EdgeInsets.symmetric(horizontal:10),minimumSize:const Size(44,40)),onPressed:callback,
 icon:Badge(isLabelVisible:count&&s.account.notices.any((n)=>n['read']!=true),child:custom??Icon(icon,size:19)),label:UmaLabel(label,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w600)));
 return Material(color:Colors.white,child:Directionality(textDirection:TextDirection.ltr,child:Column(children:[
 SizedBox(height:wide?62:51,child:Row(children:[
 IconButton(tooltip:umaLocalize(c,'Abrir menú'),icon:const Icon(Icons.menu,color:green),onPressed:()=>shell.key.currentState?.openDrawer()),
 Expanded(flex:2,child:InkWell(key:const Key('logo-home'),onTap:()=>shell.select(0),child:Padding(padding:const EdgeInsets.symmetric(horizontal:4,vertical:3),child:Center(child:IgnorePointer(child:assetPicture('assets/logo.webp',fit:BoxFit.contain,height:wide?48:43,semanticLabel:'Un Millón de Anuncios')))))),
 if(wide)Expanded(flex:10,child:DesktopNav(active:shell.active,select:shell.select,s:s))else ...[
 TextButton(onPressed:shell.languages,style:TextButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:3),minimumSize:const Size(48,42)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[LanguageBadge(s.lang),const UmaLabel('Idioma',style:TextStyle(fontSize:10,color:navy))])),more]
 ])),
 ColoredBox(color:_blue,child:Padding(padding:EdgeInsets.fromLTRB(wide?13:10,3,4,3),child:Row(children:[
 ... [IconButton(padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:36,height:38),tooltip:umaLocalize(c,'Volver atrás'),color:Colors.white,icon:const Icon(Icons.arrow_back),onPressed:shell.goBack),
 IconButton(padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:36,height:38),tooltip:umaLocalize(c,'Actualizar'),color:Colors.white,icon:const Icon(Icons.refresh),onPressed:s.loading?null:()=>s.refresh(force:true)),
 const SizedBox(width:3)],
 Expanded(child:Directionality(textDirection:lang,child:SizedBox(height:36,child:TextField(
 key:const ValueKey('uma-search'),controller:shell.ctrl,textInputAction:TextInputAction.search,style:const TextStyle(fontSize:14,color:navy),
 onSubmitted:(v)=>shell.query(v.trim()),decoration:InputDecoration(isDense:true,fillColor:Colors.white,filled:true,
 contentPadding:const EdgeInsets.symmetric(vertical:8,horizontal:10),prefixIcon:IconButton(tooltip:umaLocalize(c,'Buscar anuncios'),icon:const Icon(Icons.search,color:green,size:20),onPressed:(){FocusScope.of(c).unfocus();shell.query(shell.ctrl.text.trim());}),
 hintText:umaLocalize(c,'Buscar'),hintStyle:const TextStyle(color:navy),border:OutlineInputBorder(borderSide:BorderSide.none,borderRadius:BorderRadius.circular(24))))))),
 if(wide)...[const SizedBox(width:7),FilledButton(style:FilledButton.styleFrom(minimumSize:const Size(82,36),padding:const EdgeInsets.symmetric(horizontal:14)),onPressed:(){FocusScope.of(c).unfocus();shell.query(shell.ctrl.text.trim());},child:const UmaLabel('Buscar')),action('Idioma',Icons.language,shell.languages,custom:LanguageBadge(s.lang))],
 Bell157(s:s,onTap:()=>shell.route('/notificaciones/'),dark:true),if(wide)more
 ]))),
 PromotionRibbon159(s:s,route:shell.route) ])));
 }
}

class PromotionRibbon159 extends StatefulWidget {
 final UmaStore s;final void Function(String) route;
 const PromotionRibbon159({super.key,required this.s,required this.route});
 @override State<PromotionRibbon159> createState()=>_PromotionRibbon159State();
}
class _PromotionRibbon159State extends State<PromotionRibbon159>{
 Timer? timer;int i=0,j=0;bool featured=false;
 static const messages=['Publica lo que vendes y encuentra lo que buscas','Estamos ubicados en Malabo, Guinea Ecuatorial','Malabo · +240 555 777 442','Bata · +240 222 554 541','España · +34 631 86 64 73','Gerencia · msvgerencia@unmillondeanuncios.online','Comercial · info@unmillondeanuncios.online','Finanzas · msvfinanzas@unmillondeanuncios.online'];
 @override void initState(){super.initState();next();}
 void next(){timer?.cancel();timer=Timer(Duration(seconds:featured?5:3),(){if(!mounted)return;
  if(!widget.s.background&&TickerMode.of(context)&&!MediaQuery.disableAnimationsOf(context)){
   final ads=widget.s.listings.where((x)=>x.raw['featured']==true||x.raw['featured']==1).toList();
   setState((){if(featured){featured=false;j++;}else{i=(i+1)%messages.length;featured=i%3==0&&ads.isNotEmpty;}});
  }next();
 });}
 @override void dispose(){timer?.cancel();super.dispose();}
 @override Widget build(BuildContext c){
  final ads=widget.s.listings.where((x)=>x.raw['featured']==true||x.raw['featured']==1).toList();
  final x=featured&&ads.isNotEmpty?ads[j%ads.length]:null;
  return Material(color:Colors.white,child:InkWell(onTap:x==null?()=>openRibbon162(c,i,widget.route):()=>widget.route('/anuncios/?id=${x.id}'),child:SizedBox(height:25,width:double.infinity,child:Padding(padding:const EdgeInsets.symmetric(horizontal:10),child:Center(child:FittedBox(fit:BoxFit.scaleDown,child:UmaLabel(x==null?messages[i]:'Destacado · ${x.title}',style:const TextStyle(color:navy,fontSize:12,fontWeight:FontWeight.w700))))))));
 }
}

/// The list itself has unbounded height. Pass the measured space left after the
/// real header, safe area, banner and navigation bar to the two carousels.
class HomeViewport162 extends InheritedWidget {
 final double height;
 const HomeViewport162({super.key,required this.height,required super.child});
 static double of(BuildContext context)=>
   context.dependOnInheritedWidgetOfExactType<HomeViewport162>()?.height ??
   MediaQuery.sizeOf(context).height;
 @override bool updateShouldNotify(HomeViewport162 old)=>old.height!=height;
}

({double side,double panel}) homeLead162(double width,double viewport,
    {required bool populated,double controls=30}) {
 // Reserve top and bottom padding of the page. On very short windows prefer
 // scrolling to reducing the text and controls below usable dimensions.
 final usable=(viewport-24).clamp(0.0,780.0).toDouble();
 final panelLimit=(usable-controls-12-212).clamp(100.0,200.0).toDouble();
 final panel=populated?(usable*.296).clamp(100.0,panelLimit).toDouble():0.0;
 final free=usable-controls-(populated?panel+12:0);
 final cap=((width-12)*.335).clamp(212.0,480.0).toDouble();
 return (side:free.clamp(212.0,cap).toDouble(),panel:panel);
}

double mobileHeroHeight162(double width,double viewport){
 final preferred=(width*.94).clamp(280.0,430.0).toDouble();
 return (viewport-24).clamp(254.0,preferred).toDouble();
}

class WelcomePanel extends StatelessWidget{
 final UmaStore s;final void Function(String) route,query;
 final bool desktop;
 const WelcomePanel({super.key,required this.s,required this.route,required this.query,this.desktop=false});
 @override Widget build(BuildContext c){
 final actions=ConstrainedBox(constraints:BoxConstraints(maxWidth:desktop?540:420),child:Row(children:[
 Expanded(child:FilledButton(style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:6),minimumSize:const Size(42,40),backgroundColor:Colors.white,foregroundColor:green),onPressed:()=>route('/publicar/'),child:const FittedBox(fit:BoxFit.scaleDown,child:UmaLabel('Publicar gratis')))),const SizedBox(width:9),
 Expanded(child:OutlinedButton(style:OutlinedButton.styleFrom(minimumSize:const Size(42,40),foregroundColor:Colors.white,side:const BorderSide(color:Colors.white)),onPressed:()=>query(''),child:const FittedBox(fit:BoxFit.scaleDown,child:UmaLabel('Explorar'))))
 ]));
 const decoration=BoxDecoration(gradient:LinearGradient(colors:[navy,green]),borderRadius:BorderRadius.all(Radius.circular(16)));
 const greeting=UmaLabel('Bienvenido a',style:TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.w800));
 const site=Text('unmillondeanuncios.online',textDirection:TextDirection.ltr,style:TextStyle(color:Colors.white70,fontSize:13));
 const slogan=FittedBox(fit:BoxFit.scaleDown,child:UmaLabel('Publica lo que vendes y encuentra lo que buscas',style:TextStyle(color:Colors.white,fontSize:14)));
 if(desktop)return Container(key:const Key('welcome-surface160'),width:double.infinity,
  decoration:decoration,padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),
  child:LayoutBuilder(builder:(c,box){
    final full=box.maxHeight>=143;
    final medium=box.maxHeight>=110;
    return Column(children:[
      if(full)const SizedBox(height:23,child:FittedBox(fit:BoxFit.scaleDown,child:greeting))
      else if(medium)const SizedBox(height:18,child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,
        children:[UmaLabel('Bienvenido a',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w700)),SizedBox(width:5),site]))),
      Expanded(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:520,maxHeight:100),
        child:Container(width:double.infinity,height:double.infinity,padding:const EdgeInsets.all(3),
          decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(7)),
          child:assetPicture('assets/logo.webp',fit:BoxFit.contain))))),
      if(full)const SizedBox(height:16,child:FittedBox(fit:BoxFit.scaleDown,child:site)),
      if(medium)const SizedBox(height:19,child:slogan),
      const SizedBox(height:3),
      SizedBox(height:41,child:actions)
    ]);
  }));
 return Container(padding:const EdgeInsets.all(14),decoration:decoration,child:Column(children:[
  greeting,gap(5),Container(color:Colors.white,padding:const EdgeInsets.all(6),child:assetPicture('assets/logo.webp',height:60,fit:BoxFit.contain)),
  gap(3),site,gap(3),slogan,gap(10),actions
 ]));
 }
}

class UmaFooter extends StatelessWidget{
 final void Function(String) route;
 const UmaFooter({super.key,required this.route});

 void _contacts(BuildContext context){
  showModalBottomSheet<void>(
   context:context,showDragHandle:true,isScrollControlled:true,useSafeArea:true,
   constraints:const BoxConstraints(maxWidth:620),
   builder:(c)=>ConstrainedBox(
    constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(c).height*.72),
    child:ListView(shrinkWrap:true,padding:const EdgeInsets.fromLTRB(20,0,20,24),children:[
     heading('Contactos y departamentos',trailing:IconButton(tooltip:MaterialLocalizations.of(c).closeButtonTooltip,onPressed:()=>Navigator.pop(c),icon:const Icon(Icons.close))),
     const UmaLabel('MULTISERVICIOS VERO, S.L. · Malabo y Bata, Guinea Ecuatorial'),gap(8),
     for(final a in const [
      ('Gerencia','msvgerencia@unmillondeanuncios.online','Dirección general y coordinación empresarial'),
      ('Comercial','info@unmillondeanuncios.online','Publicidad, ventas, anuncios y promociones'),
      ('Finanzas','msvfinanzas@unmillondeanuncios.online','Pagos, facturación y comprobantes')
     ])ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.mail_outline,color:green),
      title:UmaLabel(a.$1,style:const TextStyle(fontWeight:FontWeight.w700)),
      subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       UmaLabel(a.$3),Text(a.$2,textDirection:TextDirection.ltr,style:const TextStyle(decoration:TextDecoration.underline))
      ]),onTap:()=>openLink(c,Uri(scheme:'mailto',path:a.$2))),
     const Divider(),
     for(final a in const [
      ('Malabo','+240 555 777 442'),('Bata','+240 222 554 541'),('España','+34 631 86 64 73')
     ])ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.call_outlined,color:green),
      title:UmaLabel(a.$1),subtitle:Text(a.$2,textDirection:TextDirection.ltr),
      onTap:()=>openLink(c,Uri(scheme:'tel',path:a.$2.replaceAll(' ',''))))
    ])
   )
  );
 }

 @override Widget build(BuildContext c)=>Material(key:const ValueKey('uma-footer-full'),color:navy,child:DefaultTextStyle(
  style:const TextStyle(color:Colors.white,fontSize:13,height:1.34),
  child:LayoutBuilder(builder:(c,co){
   final wide=co.maxWidth>=940;
   final small=co.maxWidth<520;
   final pad=wide?32.0:16.0;
   Widget link(String title,VoidCallback tap,{Widget? icon})=>TextButton(
    style:TextButton.styleFrom(
     minimumSize:Size(40,wide?32:40),padding:const EdgeInsets.symmetric(vertical:5),
     alignment:AlignmentDirectional.centerStart,tapTargetSize:MaterialTapTargetSize.shrinkWrap,
     foregroundColor:Colors.white,textStyle:const TextStyle(fontSize:13,fontWeight:FontWeight.w500,height:1.22)
    ),onPressed:tap,child:Row(children:[
     if(icon!=null)...[icon,const SizedBox(width:7)],Expanded(child:UmaLabel(title))
    ]));
   Widget list(String label,List<(String,String)> links,{List<Widget> first=const []}){
    final rows=<Widget>[...first,for(final a in links)link(a.$1,()=>route(a.$2))];
    final title=Semantics(header:true,child:UmaLabel(label,style:const TextStyle(fontSize:16,color:Color(0xff92e3b3),fontWeight:FontWeight.w800)));
    if(small)return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[title,gap(4),...rows]);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[title,gap(6),...rows]);
   }
   final identity=Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Semantics(button:true,label:'Un Millón de Anuncios',child:Material(color:Colors.white,borderRadius:BorderRadius.circular(10),clipBehavior:Clip.antiAlias,child:InkWell(
     onTap:()=>route('/'),child:Padding(padding:const EdgeInsets.all(7),child:IgnorePointer(child:assetPicture('assets/logo.webp',width:194,height:48,fit:BoxFit.contain)))))),
    gap(10),const UmaLabel('Publica lo que vendes y encuentra lo que buscas',style:TextStyle(fontWeight:FontWeight.w700,fontSize:14)),
    gap(6),const UmaLabel('Anuncios, negocios y oportunidades en Guinea Ecuatorial.',style:TextStyle(color:Colors.white70)),
    gap(10),socialBar157(c)
   ]);
   final explore=list('Explorar',const [
    ('Inicio','/'),('Categorías','/categorias/'),('Directorios','/directorios/'),('Transporte','/transporte/'),
    ('Empleos','/empleos/'),('Comunidad de WhatsApp','/comunidad-whatsapp/'),('Todos los anuncios','/anuncios/'),('Inmobiliarias','/inmobiliarias/')
   ]);
   final services=list('Usuarios y servicios',const [
    ('Publicar anuncio','/publicar/'),('Mi cuenta','/perfil/'),('Mis publicaciones','/mis-anuncios/'),
    ('Planes y servicios','/planes/'),('Nuestras aplicaciones','/aplicacion/'),('Centro de ayuda','/centro-de-informacion/')
   ]);
   final legal=list('Contacto e información legal',const [
    ('Contacto','/contacto/'),('Política de privacidad','/privacidad/'),('Términos y condiciones','/terminos/'),
    ('Información legal y registro','/aviso-legal/'),('Cookies','/cookies/')
   ],first:[
    link('Contáctanos por WhatsApp',()=>showWhatsApp(c),icon:const WhatsAppMark()),
    link('Contactos oficiales',()=>_contacts(c),icon:const Icon(Icons.contact_phone_outlined,size:20))
   ]);
   Widget pair(Widget a,Widget b)=>Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:a),const SizedBox(width:18),Expanded(child:b)]);
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1560),child:Padding(
     padding:EdgeInsets.symmetric(horizontal:pad,vertical:wide?24:13),
     child:wide?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(flex:30,child:identity),const SizedBox(width:24),Expanded(flex:21,child:explore),
      const SizedBox(width:18),Expanded(flex:22,child:services),const SizedBox(width:18),Expanded(flex:27,child:legal)
     ]):small?Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[identity,gap(12),pair(explore,services),gap(10),legal]):
      Column(children:[pair(identity,explore),gap(14),pair(services,legal)])
    ))),
    ColoredBox(color:const Color(0xff051e34),child:Padding(padding:EdgeInsets.symmetric(horizontal:pad,vertical:10),child:Wrap(
     alignment:WrapAlignment.spaceBetween,crossAxisAlignment:WrapCrossAlignment.center,runSpacing:5,spacing:12,children:[
      const UmaLabel('Empresa registrada en Guinea Ecuatorial · MULTISERVICIOS VERO, S.L. · R.I. 64093',style:TextStyle(fontSize:12,color:Colors.white70)),
      Text('© ${DateTime.now().year} Un Millón de Anuncios · ${umaLocalize(c,'Todos los derechos reservados.')}',style:const TextStyle(fontSize:12))
     ])))
   ]);
  })
 ));
}
Widget socialBar157(BuildContext c)=>Wrap(alignment:WrapAlignment.center,spacing:2,runSpacing:2,children:[
 for(final a in socialLinks.where((x)=>x.$2!='WhatsApp'))Tooltip(message:a.$2,child:InkWell(onTap:()=>openLink(c,Uri.parse(a.$3)),borderRadius:BorderRadius.circular(8),child:SizedBox(width:40,height:40,child:Center(child:a.$2=='WhatsApp'?const WhatsAppMark():SocialMark(name:a.$2,icon:a.$1,color:a.$4)))))
]);
// Photos are small local essentials; dynamic campaigns and listings remain on WordPress.
const _promoCategories158=<String,String>{
 '48':'travel','427':'agriculture','437':'animals','724':'publish','37':'bank','92':'beauty','415':'construction','86':'sport','82':'education','19':'electronics','26':'jobs','32':'directories','78':'hotels','374':'marketing','12':'realestate','54':'home','100':'restaurants','59':'fashion','70':'health','42':'insurance','63':'services','294':'categories','74':'supermarket','364':'phones','406':'fleet','2':'vehicles'
};
String? categoryScene158(Obj term){
 final id=txt(term['value']);if(_promoCategories158.containsKey(id))return _promoCategories158[id];
 final raw=fold([txt(term['label']),txt(term['parent']),id].join(' '));
 const keys={
  'realestate':['inmobili','viviend','apartament','terreno','alquiler de casa'],
  'vehicles':['vehicul','automovil','coche','motocicl','repuesto'],
  'phones':['telefon','movil','smartphone'],
  'electronics':['electronic','informat','ordenador','comput','televisor'],
  'travel':['viaje','agencia de viaje','turismo'],
  'agriculture':['agricultur','ganader','cultivo'],
  'animals':['animal','mascota','veterinari'],
  'bank':['banco','financ'],
  'beauty':['belleza','peluquer','cosmet'],
  'construction':['construc','ferreter','material de obra'],
  'sport':['deporte','ocio','futbol'],
  'education':['educac','curso','formacion','libro'],
  'jobs':['empleo','trabajo','profesion'],
  'directories':['empresa','negocio','directorio'],
  'hotels':['hotel','alojamiento'],
  'home':['mueble','hogar','decoracion'],
  'restaurants':['restaurante','comida','gastronom'],
  'fashion':['ropa','moda','calzado'],
  'health':['salud','medic','farmacia'],
  'insurance':['seguro'],
  'supermarket':['supermerc','aliment'],
  'transport':['transporte','taxi','movilidad','autobus','conductor'],
  'services':['servicio'],
  'publish':['anuncio'],
 };
 for(final e in keys.entries){if(e.value.any((k)=>raw.contains(k)))return e.key;}
 return null; // unknown categories use a neutral background, never an unrelated photo.
}
String categoryDescription159(String? scene)=>switch(scene){
 'realestate'=>'Casas, pisos, locales y terrenos',
 'vehicles'=>'Compra, venta y alquiler de vehículos',
 'electronics'=>'Pantallas, audio y accesorios',
 'marketing'=>'Ordenadores y equipos informáticos',
 'categories'=>'Servicios de UMA',
 'phones'=>'Teléfonos y accesorios móviles',
 'jobs'=>'Ofertas y oportunidades laborales',
 'directories'=>'Empresas, negocios y servicios',
 'transport'||'fleet'=>'Movilidad, rutas y transporte',
 'education'=>'Cursos, formación y materiales',
 'sport'=>'Deportes, ocio y actividades',
 'health'=>'Clínicas, farmacias y bienestar',
 'fashion'=>'Ropa, calzado y complementos',
 'restaurants'=>'Restaurantes y gastronomía',
 'home'=>'Muebles y artículos para el hogar',
 'travel'=>'Viajes, excursiones y reservas',
 'agriculture'=>'Cultivos, animales y herramientas',
 'animals'=>'Mascotas y servicios veterinarios',
 'bank'=>'Bancos y servicios financieros',
 'beauty'=>'Peluquerías, cosmética y cuidados',
 'construction'=>'Obras, reformas y materiales',
 'hotels'=>'Hoteles, pensiones y alojamientos',
 'insurance'=>'Coberturas para personas y bienes',
 'supermarket'=>'Alimentación y compras diarias',
 'services'=>'Profesionales y asistencia local',
 'publish'=>'Ofertas y novedades de la comunidad',
 _=>'Descubre anuncios y oportunidades',
};
String serviceDescription159(String path)=>switch(path){
 '/crear-directorio/'=>'Presenta tu negocio y tus servicios a nuevos clientes.',
 '/vincular-transporte/'=>'Conecta un vehículo o una empresa con tu cuenta.',
 '/registrar-conductor-transporte/'=>'Registra al conductor y sus datos profesionales.',
 '/registrar-empresa-transporte/'=>'Gestiona los datos de tu empresa de movilidad.',
 '/publicar-transporte/'=>'Ofrece tus servicios a pasajeros y clientes.',
 '/ayuda-transporte/'=>'Consulta cómo funcionan las solicitudes y la movilidad.',
 _=>'Consulta las opciones y gestiona tu servicio.',
};
class PromoTile158 extends StatelessWidget{
 final String label;final String? scene;final String? description;final IconData icon;final VoidCallback? onTap;final double? height;
 const PromoTile158({super.key,required this.label,required this.icon,this.scene,this.description,this.onTap,this.height});
 @override Widget build(BuildContext c)=>LayoutBuilder(builder:(c,b){
  final h=height??(b.maxWidth*.322).clamp(72.0,220.0).toDouble();
  return Material(color:navy,borderRadius:BorderRadius.circular(17),clipBehavior:Clip.antiAlias,child:InkWell(onTap:onTap,child:SizedBox(height:h,width:double.infinity,child:Stack(fit:StackFit.expand,children:[
   if(scene!=null)IgnorePointer(child:kIsWeb?browserPicture('assets/promo158-$scene.webp',asset:true,fit:BoxFit.cover):Image.asset('assets/promo158-$scene.webp',fit:BoxFit.cover,excludeFromSemantics:true,errorBuilder:(_,__,___)=>const ColoredBox(color:navy))),
   DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:scene?.startsWith('header-')==true?const [Color(0xe6082746),Color(0x88082746),Color(0x0a082746)]:const [Color(0xee082746),Color(0xb0082746),Color(0x16082746)],stops:const [0,.46,1],begin:Alignment.centerLeft,end:Alignment.centerRight))),
   Padding(padding:EdgeInsets.symmetric(horizontal:h>=130?22:12),child:Row(children:[
    Icon(icon,color:Colors.white,size:h>=130?28:22),const SizedBox(width:10),Expanded(child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[UmaLabel(label,maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white,fontSize:h>=190?24:h>=130?17:14,fontWeight:FontWeight.w800)),if(description!=null&&h>=105)...[const SizedBox(height:4),UmaLabel(description!,maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:11))]]))
   ]))
  ]))));
 });
}
class SectionPromo extends StatelessWidget{
 final String kind;final void Function(String) route;final bool online;const SectionPromo({super.key,required this.kind,required this.route,required this.online});
 @override Widget build(BuildContext c){
 final a=switch(kind){
  'transport'=>('Transporte',Icons.directions_car_outlined),
  'jobs'=>('Empleos',Icons.work_outline),
  'directories'=>('Directorios',Icons.storefront_outlined),
  'community'=>('Comunidad de WhatsApp',Icons.chat_outlined),
  'publish'=>('Publicar anuncio',Icons.add_circle_outline),
  'marketing'=>('Publicidad y planes',Icons.campaign_outlined),
  'services'=>('Servicios',Icons.business_center_outlined),
  _=>('Categorías',Icons.grid_view_rounded)};
 final scene=const {'transport','jobs','directories','community','categories'}.contains(kind)?'header-'+kind:kind;
 return PromoTile158(label:a.$1,icon:a.$2,scene:scene);
 }
}
class CampaignGroups extends StatelessWidget{
 final UmaStore s;final void Function(String) route;
 const CampaignGroups({super.key,required this.s,required this.route});
 @override Widget build(BuildContext c){
 if(s.squareAds.isEmpty&&s.wideAds.isEmpty)return const SizedBox.shrink();

 return LayoutBuilder(builder:(c,co){
  final paired=co.maxWidth>=860&&s.wideAds.isNotEmpty&&s.squareAds.isNotEmpty;
  final count=paired?s.squareAds.length.clamp(1,4).toInt():(co.maxWidth/180).floor().clamp(3,7).toInt();
  final squares=_Rotator(key:const ValueKey('squares'),s:s,items:s.squareAds,count:count,square:true,route:route);
  final wide=_Rotator(key:const ValueKey('panoramas'),s:s,items:s.wideAds,count:1,square:false,route:route);
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   heading('Campañas y oportunidades'),gap(7),
   if(paired)Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(flex:3,child:wide),const SizedBox(width:10),Expanded(flex:count,child:squares)])
   else ...[if(s.wideAds.isNotEmpty)wide,if(s.squareAds.isNotEmpty)squares]
  ]);
 });
 }
}
class _Rotator extends StatefulWidget{
 final UmaStore s;final List<Obj> items;final int count;final bool square;final int interval;final void Function(String) route;
 final bool flush;
 const _Rotator({super.key,required this.s,required this.items,required this.count,required this.square,required this.route,this.interval=3,this.flush=false});
 @override State<_Rotator> createState()=>_RotatorState();
}
class _RotatorState extends State<_Rotator>{
 final pg=PageController(keepPage:false);
 final _buffer=CarouselBuffer159();
 Timer? timer;
 bool held=false,hover=false;
 int i=0;
 int get pages=>(widget.items.length/widget.count).ceil();
 void go(int n){if(pages>1)_moveSlide(pg,i,n%pages,context);}
 Future<bool> _prepare(int page)async{
   final items=widget.items.skip(page*widget.count).take(widget.count);
   final ready=await Future.wait([for(final x in items)
     _stagePicture(context,txt(x['image']),_SlideKind.campaign)]);
   // One unavailable asset must not hide the other campaigns in the row.
   return ready.any((ok)=>ok);
 }
 void _warm(){
   if(mounted&&!widget.s.background&&TickerMode.of(context)&&!MediaQuery.disableAnimationsOf(context)){
     _buffer.stage(i,pages,_prepare);
   }
 }
 void restart(){
   timer?.cancel();
   if(pages<2)return;
   timer=Timer.periodic(Duration(seconds:widget.interval),(_){
     if(!mounted||widget.s.background||held||hover||!TickerMode.of(context)||
        MediaQuery.disableAnimationsOf(context)||!pg.hasClients||pg.position.isScrollingNotifier.value)return;
     final next=_buffer.advance(i,pages,_prepare);
     if(next!=null)go(next);
   });
 }
 @override void initState(){
   super.initState();restart();
   WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)_warm();});
 }
 @override void didUpdateWidget(_Rotator old){
   super.didUpdateWidget(old);
   if(old.count!=widget.count||old.interval!=widget.interval||
     !listEquals(old.items.map((x)=>(x['image'],x['path'])).toList(),
                 widget.items.map((x)=>(x['image'],x['path'])).toList())){
     i=0;_buffer.clear();
     WidgetsBinding.instance.addPostFrameCallback((_){
       if(mounted&&pg.hasClients){pg.jumpToPage(0);_warm();}
     });
     restart();
   }
 }
 @override void dispose(){timer?.cancel();_buffer.clear();pg.dispose();super.dispose();}
 @override Widget build(BuildContext c)=>MouseRegion(onEnter:(_)=>hover=true,onExit:(_){hover=false;restart();},child:Listener(onPointerDown:(_)=>held=true,onPointerUp:(_){held=false;restart();},onPointerCancel:(_)=>held=false,child:Column(children:[
 AspectRatio(aspectRatio:widget.square?widget.count.toDouble():3.0,child:PageView.builder(controller:pg,itemCount:pages,onPageChanged:(n){setState(()=>i=n);_warm();},itemBuilder:(c,n)=>Row(mainAxisAlignment:MainAxisAlignment.center,children:[
 for(final x in widget.items.skip(n*widget.count).take(widget.count))Flexible(fit:FlexFit.loose,child:AspectRatio(aspectRatio:widget.square?1:3,child:Padding(padding:widget.flush?EdgeInsets.zero:const EdgeInsets.all(2),child:ClipRRect(borderRadius:BorderRadius.circular(widget.flush?16:9),child:InkWell(key:ValueKey((txt(x['image']),txt(x['path']))),onTap:()=>openCampaign162(c,x,widget.route),child:IgnorePointer(child:artCard159(x,square:widget.square)))))))
 ]))),
 if(pages>1)SizedBox(height:30,child:Row(mainAxisAlignment:MainAxisAlignment.center,children:[
 IconButton(tooltip:umaLocalize(c,'Anterior'),padding:EdgeInsets.zero,onPressed:()=>go(i-1),icon:const Icon(Icons.chevron_left,size:20)),
 Flexible(child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,children:[for(var j=0;j<pages;j++)Container(margin:const EdgeInsets.all(2),width:i==j?12:5,height:5,decoration:BoxDecoration(color:i==j?green:green.withAlpha(70),borderRadius:BorderRadius.circular(4)))]))),
 IconButton(tooltip:umaLocalize(c,'Siguiente'),padding:EdgeInsets.zero,onPressed:()=>go(i+1),icon:const Icon(Icons.chevron_right,size:20))
 ]))
 ])));
}
String? umaFieldError(Obj field,String value){
 final v=value.trim(),type=txt(field['type']);
 if(v.isEmpty)return field['required']==true?'Completa este campo.':null;
 if(type=='email'&&!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v))return 'Revisa la dirección de correo.';
 if(type=='tel'&&!RegExp(r'^\+?[0-9]{6,15}$').hasMatch(v.replaceAll(RegExp(r'[().\s-]'),'')))return 'Revisa el número de teléfono.';
 if(type=='url'){
 final u=Uri.tryParse(v);if(u==null||!{'http','https'}.contains(u.scheme)||u.host.isEmpty||u.userInfo.isNotEmpty)return 'Introduce un enlace completo.';
 }
 return null;
}
String umaNotificationPath(String target,List<Listing> items){
 const fallback='/notificaciones/';
 if(!validSite(target)&&!permittedRoute(target))return fallback;
 final u=Uri.tryParse(target);
 if(u==null||!permittedRoute(u.path))return fallback;
 if(const {'/mis-solicitudes-planes/','/planes-pendientes/','/transporte/','/empleos/','/comunidad-whatsapp/','/directorios/','/notificaciones/','/mi-cuenta/','/mis-anuncios/','/categorias/'}.contains(u.path))return u.path;
 if(u.path=='/anuncios/'&&validRecordId(u.queryParameters['id']))return '/anuncios/?id='+u.queryParameters['id']!;
 for(final item in items){
 if(item.live&&validSite(item.url)&&u.path!='/'&&Uri.tryParse(item.url)?.path==u.path&&validRecordId(item.id))return '/anuncios/?id='+item.id+(item.transportService?'&type=transport':'');
 }
 return fallback;
}
