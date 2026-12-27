part of 'main.dart';

const _blue=Color(0xff083f78);
class StatusRibbon extends StatefulWidget{
 final UmaStore s;const StatusRibbon({super.key,required this.s});
 @override State<StatusRibbon> createState()=>_StatusRibbonState();
}
class _StatusRibbonState extends State<StatusRibbon>{
 Timer? timer;
 void rollover(){
  final n=DateTime.now();
  timer=Timer(DateTime(n.year,n.month,n.day+1).difference(n)+const Duration(seconds:1),(){if(mounted){setState((){});rollover();}});
 }
 @override void initState(){super.initState();rollover();}
 @override void dispose(){timer?.cancel();super.dispose();}
 @override Widget build(BuildContext c){
 final s=widget.s;
 final days=const {
 'es':['lunes','martes','miércoles','jueves','viernes','sábado','domingo'],
 'fr':['lundi','mardi','mercredi','jeudi','vendredi','samedi','dimanche'],
 'en':['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'],
 'pt':['segunda-feira','terça-feira','quarta-feira','quinta-feira','sexta-feira','sábado','domingo'],
 'zh':['星期一','星期二','星期三','星期四','星期五','星期六','星期日'],
 'ar':['الاثنين','الثلاثاء','الأربعاء','الخميس','الجمعة','السبت','الأحد']};
 return Material(key:const ValueKey('status-ribbon'),color:const Color(0xffb31536),child:SizedBox(height:22,child:Center(child:DefaultTextStyle.merge(style:const TextStyle(color:Colors.white,fontSize:11,fontWeight:FontWeight.w600),child:Row(mainAxisSize:MainAxisSize.min,children:[
 Icon(s.online?Icons.wifi:Icons.wifi_off,color:Colors.white,size:14),const SizedBox(width:5),UmaLabel(s.online?'Conectado':'Sin conexión'),const Text('   ·   '),Text((days[s.lang]??days['es']!)[DateTime.now().weekday-1])])))));
 }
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
 for(final i in const [0,1,2,3,4,6,7])Expanded(flex:i==3?18:i==0?8:12,child:Semantics(selected:i==active,button:true,child:InkWell(key:ValueKey('desktop-nav-'+primaryKeys[i]),onTap:()=>select(i),child:Container(
 height:54,alignment:Alignment.center,padding:const EdgeInsets.symmetric(horizontal:4),decoration:BoxDecoration(color:i==active?mint:Colors.white,border:Border(bottom:BorderSide(color:i==active?green:Colors.transparent,width:3))),
 child:FittedBox(fit:BoxFit.scaleDown,child:Row(mainAxisSize:MainAxisSize.min,children:[if(i==3)const WhatsAppMark() else Icon(primary[i].icon,color:green,size:19),const SizedBox(width:5),UmaLabel(i==3?'Comunidad de WhatsApp':primary[i].label,style:const TextStyle(color:navy,fontSize:14,fontWeight:FontWeight.bold))]))))))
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
 SizedBox(height:wide?58:45,child:Row(children:[
 IconButton(tooltip:umaLocalize(c,'Abrir menú'),icon:const Icon(Icons.menu,color:green),onPressed:()=>shell.key.currentState?.openDrawer()),
 Flexible(fit:FlexFit.tight,flex:wide?2:4,child:InkWell(onTap:()=>shell.select(0),child:Align(alignment:Alignment.centerLeft,child:assetPicture('assets/logo.webp',fit:BoxFit.contain,height:wide?43:34,semanticLabel:'Un Millón de Anuncios')))),
 if(wide)Expanded(flex:10,child:DesktopNav(active:shell.active,select:shell.select,s:s))else ...[
 Expanded(flex:3,child:Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>shell.query(''),child:const FittedBox(fit:BoxFit.scaleDown,child:UmaLabel('Anuncios',style:TextStyle(color:green,fontWeight:FontWeight.bold)))))),more]
 ])),
 ColoredBox(color:_blue,child:Padding(padding:EdgeInsets.fromLTRB(wide?13:10,3,4,3),child:Row(children:[
 if(wide)...[IconButton(tooltip:umaLocalize(c,'Volver atrás'),color:Colors.white,icon:const Icon(Icons.arrow_back),onPressed:shell.goBack),
 IconButton(tooltip:umaLocalize(c,'Actualizar'),color:Colors.white,icon:const Icon(Icons.refresh),onPressed:s.loading?null:()=>s.refresh(force:true)),
 action('Transporte',Icons.directions_car_outlined,()=>shell.select(5)),const SizedBox(width:6)],
 Expanded(child:Directionality(textDirection:lang,child:SizedBox(height:36,child:TextField(
 key:const ValueKey('uma-search'),controller:shell.ctrl,textInputAction:TextInputAction.search,style:const TextStyle(fontSize:14,color:navy),
 onSubmitted:(v)=>shell.query(v.trim()),decoration:InputDecoration(isDense:true,fillColor:Colors.white,filled:true,
 contentPadding:const EdgeInsets.symmetric(vertical:8,horizontal:10),prefixIcon:IconButton(tooltip:umaLocalize(c,'Buscar anuncios'),icon:const Icon(Icons.search,color:green,size:20),onPressed:(){FocusScope.of(c).unfocus();shell.query(shell.ctrl.text.trim());}),
 hintText:umaLocalize(c,'Buscar'),hintStyle:const TextStyle(color:navy),border:OutlineInputBorder(borderSide:BorderSide.none,borderRadius:BorderRadius.circular(24))))))),
 if(wide)...[action('WhatsApp',Icons.chat,()=>showWhatsApp(c),custom:const WhatsAppMark()),action('Notificaciones',Icons.notifications_none,()=>shell.route('/notificaciones/'),count:true)],
 action('Idioma',Icons.language,shell.languages,custom:LanguageBadge(s.lang)),if(wide)more
 ]))) ])));
 }
}

class WelcomePanel extends StatelessWidget{
 final UmaStore s;final void Function(String) route,query;
 const WelcomePanel({super.key,required this.s,required this.route,required this.query});
 @override Widget build(BuildContext c)=>Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(gradient:const LinearGradient(colors:[navy,green]),borderRadius:BorderRadius.circular(16)),child:Column(children:[
 const FittedBox(fit:BoxFit.scaleDown,child:UmaLabel('Bienvenido a Un Millón de Anuncios',style:TextStyle(color:Colors.white,fontSize:21,fontWeight:FontWeight.w800))),
 gap(3),const FittedBox(fit:BoxFit.scaleDown,child:UmaLabel('Publica lo que vendes y encuentra lo que buscas',style:TextStyle(color:Colors.white,fontSize:14))),
 gap(10),ConstrainedBox(constraints:const BoxConstraints(maxWidth:420),child:Row(children:[
 Expanded(child:FilledButton(style:FilledButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:6),minimumSize:const Size(42,40),backgroundColor:Colors.white,foregroundColor:green),onPressed:()=>route('/publicar/'),child:const FittedBox(fit:BoxFit.scaleDown,child:UmaLabel('Publicar gratis')))),const SizedBox(width:9),
 Expanded(child:OutlinedButton(style:OutlinedButton.styleFrom(minimumSize:const Size(42,40),foregroundColor:Colors.white,side:const BorderSide(color:Colors.white)),onPressed:()=>query(''),child:const FittedBox(fit:BoxFit.scaleDown,child:UmaLabel('Explorar'))))
 ]))
 ]));
}

class UmaFooter extends StatelessWidget{
 final void Function(String) route;const UmaFooter({super.key,required this.route});
 @override Widget build(BuildContext c)=>ColoredBox(color:navy,child:DefaultTextStyle(style:const TextStyle(color:Colors.white,fontSize:13),textAlign:TextAlign.center,child:LayoutBuilder(builder:(c,co){
 final cols=co.maxWidth>=1140?4:co.maxWidth>=680?2:1;
 Widget block(String title,List<Widget> children)=>SizedBox(width:(co.maxWidth-34)/cols,child:Padding(padding:const EdgeInsets.symmetric(horizontal:9,vertical:6),child:Column(children:[if(title.isNotEmpty)...[UmaLabel(title,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16)),gap(8)],...children])));
 Widget links(List<(String,String)> rows)=>Wrap(alignment:WrapAlignment.center,spacing:5,children:[for(final a in rows)TextButton(style:TextButton.styleFrom(foregroundColor:Colors.white,padding:const EdgeInsets.symmetric(horizontal:6,vertical:4),minimumSize:const Size(44,36)),onPressed:()=>route(a.$2),child:UmaLabel(a.$1,textAlign:TextAlign.center))]);
 return Padding(padding:const EdgeInsets.symmetric(horizontal:16,vertical:19),child:Column(children:[
 Wrap(alignment:WrapAlignment.center,runSpacing:14,children:[
 block('',[Container(constraints:const BoxConstraints(maxWidth:246),padding:const EdgeInsets.all(10),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(12)),child:assetPicture('assets/logo.webp',height:51,fit:BoxFit.contain,semanticLabel:'Un Millón de Anuncios')),gap(10),
 const UmaLabel('Publica lo que vendes y encuentra lo que buscas',style:TextStyle(fontWeight:FontWeight.w700)),gap(6),const UmaLabel('MULTISERVICIOS VERO, S.L. · Malabo y Bata, Guinea Ecuatorial')]),
 block('Enlaces rápidos',[links([('Inicio','/'),('Todos los anuncios','/anuncios/'),('Categorías','/categorias/'),('Publicar','/publicar/'),('Mi cuenta','/perfil/')]),gap(8),const UmaLabel('Servicios',style:TextStyle(fontWeight:FontWeight.w800,fontSize:16)),links([('Empleos','/empleos/'),('Transporte','/transporte/'),('Directorios','/directorios/'),('Inmobiliarias','/inmobiliarias/'),('Publicidad y planes','/planes/')])]),
 block('Contactos y departamentos',[
 for(final a in [('Gerencia','msvgerencia@unmillondeanuncios.online','Dirección general y coordinación empresarial'),('Comercial','info@unmillondeanuncios.online','Publicidad, ventas, anuncios y promociones'),('Finanzas','msvfinanzas@unmillondeanuncios.online','Pagos, facturación y comprobantes')])
 Padding(padding:const EdgeInsets.only(bottom:10),child:InkWell(onTap:()=>openLink(c,Uri(scheme:'mailto',path:a.$2)),child:Column(children:[UmaLabel(a.$1,style:const TextStyle(fontWeight:FontWeight.bold)),FittedBox(fit:BoxFit.scaleDown,child:Text(a.$2,textDirection:TextDirection.ltr)),UmaLabel(a.$3,style:const TextStyle(fontSize:12,color:Colors.white70))]))) ]),
 block('Redes sociales',[Wrap(alignment:WrapAlignment.center,spacing:12,runSpacing:10,children:[for(final a in socialLinks)InkWell(onTap:()=>openLink(c,Uri.parse(a.$3)),child:Row(mainAxisSize:MainAxisSize.min,children:[SocialMark(name:a.$2,icon:a.$1,color:a.$4),const SizedBox(width:5),Text(a.$2)]))]),gap(12),
 for(final a in [('Malabo: 555 777 442','+240555777442'),('Bata: 222 554 541','+240222554541'),('España: +34 631 86 64 73','+34631866473')])InkWell(onTap:()=>openLink(c,Uri(scheme:'tel',path:a.$2)),child:Padding(padding:const EdgeInsets.all(6),child:Text(a.$1,textDirection:TextDirection.ltr))),
 FilledButton.icon(onPressed:()=>showWhatsApp(c),icon:const WhatsAppMark(),label:const UmaLabel('Contactar por WhatsApp'))])
 ]),const Divider(color:Colors.white24),
 links([('Contacto','/contacto/'),('Información legal y registro','/aviso-legal/'),('Términos','/terminos/'),('Privacidad','/privacidad/'),('Cookies','/cookies/')]),
 const UmaLabel('Empresa registrada en Guinea Ecuatorial · MULTISERVICIOS VERO, S.L. · R.I. 64093',style:TextStyle(fontSize:12,color:Colors.white70)),gap(6),
 Wrap(alignment:WrapAlignment.center,children:[const Icon(Icons.verified_user_outlined,size:16,color:Colors.white70),Text(' © Un Millón de Anuncios ${DateTime.now().year} · '),const UmaLabel('Todos los derechos reservados.')])
 ]));
 })));
}
class SectionPromo extends StatelessWidget{
 final String kind;final void Function(String) route;final bool online;const SectionPromo({super.key,required this.kind,required this.route,required this.online});
 @override Widget build(BuildContext c){
 final a=switch(kind){
 'transport'=>('Transporte','images/uma523-dir-transport.webp',Icons.directions_car_outlined),
 'jobs'=>('Empleos','images/visual-sections-v2026/uma-empleos-v2026-final.webp',Icons.work_outline),
 'directories'=>('Directorios','images/visual-sections-v2026/uma-directorios-v2026-final.webp',Icons.storefront_outlined),
 'community'=>('Comunidad de WhatsApp','uma-apps43/campanas/atencion-guinea-comunidad.webp',Icons.chat_outlined),
 _=>('Categorías','images/uma-hero-ofertas.jpg',Icons.grid_view_rounded)};
 return LayoutBuilder(builder:(c,co){
 final h=(co.maxWidth*.322).clamp(106.0,286.0).toDouble();
 return ClipRRect(borderRadius:BorderRadius.circular(16),child:SizedBox(width:double.infinity,height:h,child:Stack(fit:StackFit.expand,children:[
 const ColoredBox(color:navy),
 if(online)assetPicture('https://unmillondeanuncios.online/wp-content/themes/uma2268/assets/'+a.$2,height:h,width:double.infinity,fit:BoxFit.cover,semanticLabel:a.$1),
 const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[Color(0xeb082746),Color(0x06082746)],begin:Alignment.centerLeft,end:Alignment.centerRight))),
 Align(alignment:Alignment.centerLeft,child:Padding(padding:const EdgeInsets.symmetric(horizontal:24),child:Row(mainAxisSize:MainAxisSize.min,children:[Icon(a.$3,color:Colors.white,size:28),const SizedBox(width:9),Flexible(child:UmaLabel(a.$1,style:TextStyle(color:Colors.white,fontSize:h>180?34:19,fontWeight:FontWeight.bold)))])))
 ])));});
 }
}
class CampaignGroups extends StatelessWidget{
 final UmaStore s;final void Function(String) route;
 const CampaignGroups({super.key,required this.s,required this.route});
 @override Widget build(BuildContext c){
 if(s.squareAds.isEmpty&&s.wideAds.isEmpty)return const SizedBox.shrink();
 return LayoutBuilder(builder:(c,co)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 heading('Campañas y oportunidades'),gap(7),
 if(s.squareAds.isNotEmpty)_Rotator(key:const ValueKey('squares'),s:s,items:s.squareAds,count:(co.maxWidth/180).floor().clamp(3,7).toInt(),square:true,route:route),
 if(s.wideAds.isNotEmpty)_Rotator(key:const ValueKey('panoramas'),s:s,items:s.wideAds,count:1,square:false,route:route)
 ]));
 }
}
class _Rotator extends StatefulWidget{
 final UmaStore s;final List<Obj> items;final int count;final bool square;final void Function(String) route;
 const _Rotator({super.key,required this.s,required this.items,required this.count,required this.square,required this.route});
 @override State<_Rotator> createState()=>_RotatorState();
}
class _RotatorState extends State<_Rotator>{
 final pg=PageController();Timer? timer;bool held=false,hover=false;int i=0;
 int get pages=>(widget.items.length/widget.count).ceil();
 void go(int n){if(pg.hasClients&&pages>1)pg.animateToPage(n%pages,duration:const Duration(milliseconds:280),curve:Curves.easeOut);}
 void restart(){timer?.cancel();if(pages<2)return;timer=Timer.periodic(const Duration(seconds:3),(_){
 if(!mounted||widget.s.background||held||hover||!TickerMode.of(context)||MediaQuery.disableAnimationsOf(context)||!pg.hasClients||pg.position.isScrollingNotifier.value)return;
 go(i+1);});}
 @override void initState(){super.initState();restart();}
 @override void didUpdateWidget(_Rotator old){super.didUpdateWidget(old);if(old.count!=widget.count||old.items.length!=widget.items.length){i=0;WidgetsBinding.instance.addPostFrameCallback((_){if(mounted&&pg.hasClients)pg.jumpToPage(0);});restart();}}
 @override void dispose(){timer?.cancel();pg.dispose();super.dispose();}
 @override Widget build(BuildContext c)=>MouseRegion(onEnter:(_)=>hover=true,onExit:(_){hover=false;restart();},child:Listener(onPointerDown:(_)=>held=true,onPointerUp:(_){held=false;restart();},onPointerCancel:(_)=>held=false,child:Column(children:[
 AspectRatio(aspectRatio:widget.square?widget.count.toDouble():3.0,child:PageView.builder(controller:pg,itemCount:pages,onPageChanged:(n)=>setState(()=>i=n),itemBuilder:(c,n)=>Row(mainAxisAlignment:MainAxisAlignment.center,children:[
 for(final x in widget.items.skip(n*widget.count).take(widget.count))Flexible(fit:FlexFit.loose,child:AspectRatio(aspectRatio:widget.square?1:3,child:Padding(padding:const EdgeInsets.all(2),child:ClipRRect(borderRadius:BorderRadius.circular(9),child:InkWell(onTap:()=>widget.route(txt(x['path'])),child:assetPicture(txt(x['image']),fit:BoxFit.contain,semanticLabel:txt(x['title'])))))))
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
 if(const {'/transporte/','/empleos/','/comunidad-whatsapp/','/directorios/','/notificaciones/','/mi-cuenta/','/mis-anuncios/','/categorias/'}.contains(u.path))return u.path;
 if(u.path=='/anuncios/'&&validRecordId(u.queryParameters['id']))return '/anuncios/?id='+u.queryParameters['id']!;
 for(final item in items){
 if(item.live&&validSite(item.url)&&u.path!='/'&&Uri.tryParse(item.url)?.path==u.path&&validRecordId(item.id))return '/anuncios/?id='+item.id+(item.transportService?'&type=transport':'');
 }
 return fallback;
}
