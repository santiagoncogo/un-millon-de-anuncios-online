part of 'main.dart';

// Only these packaged slides can open an office or an email application.
// WordPress creatives always use the same validated internal routes as before.
const _art159 = [
 ('Malabo', 'Escríbenos por WhatsApp para contratar publicidad.', '+240 555 777 442','/contactar-publicidad/','spot159-0'),
 ('Bata', 'Cuéntanos qué producto o negocio quieres anunciar.', '+240 222 554 541','/contactar-publicidad/','spot159-1'),
 ('España', '¿Estás en España? Pide información por WhatsApp.', '+34 631 86 64 73','/contactar-publicidad/','spot159-2'),
 ('Gerencia','¿Tienes una sugerencia? Escríbele a gerencia.','msvgerencia@unmillondeanuncios.online','/contacto/','spot159-3'),
 ('Publicar gratis','Añade fotos y una descripción de lo que vendes.','Crear anuncio','/publicar/','spot159-4'),
 ('Transporte','Busca un vehículo para tu próximo viaje.','Buscar transporte','/transporte/','spot159-5'),
 ('Empleos','Explora las vacantes o publica una oferta de trabajo.','Ver empleos','/empleos/','spot159-6'),
 ('Canales y grupos','Únete a una comunidad o registra tu canal de WhatsApp.','Explorar canales','/comunidad-whatsapp/','spot159-7'),
 ('Directorios','Haz que tus clientes encuentren tu negocio.','Registrar negocio','/crear-directorio/','spot159-8'),
 ('Publicidad en redes','Promociona tu negocio en Facebook, Instagram y TikTok.','Solicitar por WhatsApp','/contactar-publicidad/','promo158-community'),
 ('Publicidad en UMA','Elige un espacio para mostrar tus productos o servicios.','Ver planes de publicidad','/planes-publicidad/','promo158-marketing'),
 ('Planes de publicación','Elige cómo destacar tus anuncios en UMA.','Ver planes de publicación','/planes-publicacion/','promo158-phones'),
 ('Comercial','Solicita una propuesta para tu campaña.','info@unmillondeanuncios.online','/contacto/','promo158-services'),
 ('Finanzas','¿Tienes una consulta sobre tu pago o factura?','msvfinanzas@unmillondeanuncios.online','/contacto/','promo158-bank'),
];

List<Obj> homeArt159(List<Obj> remote) {
 final local=<Obj>[for(final item in _art159)
  {'image':'assets/${item.$5}.webp','title':item.$1,'description':item.$2,'caption':item.$3,'path':item.$4}];
 final result=<Obj>[];
 final live=umaCampaigns(remote);
 for(int i=0;i<live.length||i<local.length;i++){
   if(i<live.length)result.add(live[i]);
   if(i<local.length)result.add(local[i]);
 }
 return result;
}

Uri? campaignContact162(String asset){
 switch(asset){
  case 'assets/spot159-0.webp':
  case 'assets/spot159-1.webp':
  case 'assets/spot159-2.webp':
   final i=['assets/spot159-0.webp','assets/spot159-1.webp','assets/spot159-2.webp'].indexOf(asset);
   final digits=_art159[i].$3.replaceAll(RegExp(r'\D'),'');
   return Uri.https('wa.me','/$digits',{'text':'Hola, me gustaría recibir información sobre publicidad en UMA.'});
  case 'assets/spot159-3.webp':return Uri(scheme:'mailto',path:_art159[3].$3);
  case 'assets/promo158-services.webp':return Uri(scheme:'mailto',path:_art159[12].$3);
  case 'assets/promo158-bank.webp':return Uri(scheme:'mailto',path:_art159[13].$3);
  default:return null;
 }
}
void openCampaign162(BuildContext c,Obj item,void Function(String) route){
 final image=txt(item['image']);
 final contact=campaignContact162(image);
 if(contact!=null){unawaited(openLink(c,contact));return;}
 if(image=='assets/promo158-community.webp'){unawaited(showPromotion157(c));return;}
 final path=txt(item['path']);
 if(permittedRoute(path)){route(path);}
}
void openRibbon162(BuildContext c,int message,void Function(String) route){
 if(message==0){route('/publicar/');return;}
 if(message==1){unawaited(showWhatsApp(c));return;}
 final id=const [0,1,2,3,12,13][message-2];
 final contact=campaignContact162('assets/${_art159[id].$5}.webp');
 if(contact!=null){unawaited(openLink(c,contact));}
}
String campaignCaption162(Obj item){
 final authored=clean(item['caption']);
 if(authored.isNotEmpty)return authored;
 final description=clean(item['description']);
 if(description.isNotEmpty)return description;
 final path=Uri.tryParse(txt(item['path']))?.path;
 return switch(path){
  '/anuncios/'=>'Ver anuncio',
  '/publicar/'||'/publicar-anuncio/'=>'Crear anuncio',
  '/publicidad/'||'/solicitud-publicidad/'||'/solicitar-publicidad/'||'/planes-publicidad/'||
  '/planes/'||'/espacios-publicitarios/'||'/tarifas-comerciales/'=>'Ver planes de publicidad',
  '/planes-publicacion/'||'/planes-de-pago/'=>'Ver planes de publicación',
  '/transporte/'||'/solicitar-transporte/'=>'Buscar transporte',
  '/empleos/'||'/buscar-empleo/'=>'Ver empleos',
  '/directorios/'=>'Explorar directorios',
  '/crear-directorio/'=>'Registrar negocio',
  '/comunidad-whatsapp/'=>'Explorar canales',
  '/contactar-publicidad/'=>'Contáctanos por WhatsApp',
  _=>'Más información',
 };
}

Widget artCard159(Obj x,{bool square=true}){
 final src=txt(x['image']);
 final title=clean(x['title']);
 final photo=_slidePicture(src,_SlideKind.campaign,label:title);
 final caption=campaignCaption162(x);
 if(!_localSlide(src)){
  // Reserve a distinct line for the campaign name. No text covers artwork
  // uploaded with its own logo, dates, prices or contact details.
  return LayoutBuilder(builder:(c,box){
   final wide=!square && box.maxWidth>=490;
   final long=box.maxHeight>=158;
   final showTitle=title.isNotEmpty&&title!='UMA';
   final line=Text(showTitle?title:umaLocalize(c,caption),maxLines:1,overflow:TextOverflow.ellipsis,
       style:const TextStyle(color:Colors.white,fontSize:13,fontWeight:FontWeight.w700));
   final action=UmaLabel(caption,maxLines:1,overflow:TextOverflow.ellipsis,
       style:const TextStyle(color:Colors.white,fontSize:12,fontWeight:FontWeight.w500));
   return ColoredBox(color:navy,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Expanded(child:ColoredBox(color:mint,child:photo)),
    Padding(padding:EdgeInsets.symmetric(horizontal:box.maxWidth<150?4:9,vertical:long?6:3),
     child:Row(children:[
      Expanded(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
       line,
       if(!wide&&long&&showTitle&&caption!=title)action,
      ])),
      if(wide&&showTitle&&caption!=title)...[const SizedBox(width:8),Flexible(child:action)],
      const SizedBox(width:4),const Icon(Icons.arrow_forward_rounded,size:15,color:Colors.white)
     ])),
   ]));
  });
 }
 return LayoutBuilder(builder:(c,box){
  final u=box.maxWidth;
  final contact=campaignContact162(src);
  final email=contact?.scheme=='mailto';
  final description=txt(x['description']);
  final textWidth=u*.89;
  return Stack(fit:StackFit.expand,children:[
    photo,
    const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(
      begin:Alignment.topCenter,end:Alignment.bottomCenter,
      colors:[Colors.transparent,Color(0x07041d32),Color(0xd0042139),Color(0xff03192c)],
      stops:[0,.29,.67,1]))),
    Positioned(top:u*.045,left:u*.045,child:Container(width:u*.36,padding:EdgeInsets.all(u*.012),
      decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(7)),
      child:assetPicture('assets/logo.webp',height:u*.09,fit:BoxFit.contain))),
    Positioned(left:u*.055,right:u*.055,top:u*.38,bottom:u*.052,
      child:Align(alignment:AlignmentDirectional.bottomStart,child:FittedBox(fit:BoxFit.scaleDown,
       child:SizedBox(width:textWidth,child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        FittedBox(fit:BoxFit.scaleDown,child:UmaLabel(title,
          style:TextStyle(color:Colors.white,fontSize:(u*.084).clamp(18.0,32.0).toDouble(),height:1.08,fontWeight:FontWeight.w800))),
        SizedBox(height:u*.015),
        UmaLabel(description,style:TextStyle(color:Colors.white,fontSize:(u*.049).clamp(13.0,18.0).toDouble(),height:1.2,fontWeight:FontWeight.w500)),
        SizedBox(height:u*.032),
        if(email)FittedBox(fit:BoxFit.scaleDown,alignment:AlignmentDirectional.centerStart,child:Row(mainAxisSize:MainAxisSize.min,children:[
         const Icon(Icons.mail_outline,size:17,color:Colors.white),const SizedBox(width:5),
         UmaLabel('Enviar correo',style:TextStyle(color:Colors.white,fontSize:u*.049,height:1.2,fontWeight:FontWeight.w700)),
        ])),
        if(email)FittedBox(fit:BoxFit.scaleDown,child:Text(caption,textDirection:TextDirection.ltr,
          style:TextStyle(color:Colors.white,fontSize:u*.05,fontWeight:FontWeight.w600)))
        else FittedBox(fit:BoxFit.scaleDown,child:Container(
          decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(40)),
          padding:EdgeInsets.symmetric(horizontal:u*.036,vertical:u*.019),
          child:Row(mainAxisSize:MainAxisSize.min,children:[
           if(contact!=null||src=='assets/promo158-community.webp')FaIcon(FontAwesomeIcons.whatsapp,color:Colors.white,size:u*.061)
           else Icon(Icons.arrow_forward_rounded,color:Colors.white,size:u*.059),
           SizedBox(width:u*.02),UmaLabel(caption,textDirection:contact!=null?TextDirection.ltr:null,
             style:TextStyle(color:Colors.white,fontSize:(u*.053).clamp(13.0,19.0).toDouble(),height:1.2,fontWeight:FontWeight.w700)),
          ]))),
       ]))))
    ),
  ]);
 });
}

const joinUrl163='https://play.google.com/apps/testing/com.unmillondeanuncios.app';
const installUrl163=playNoticeUrl165;
bool inviteDue159({required bool disabled,required bool fromPlay,required int seconds,required int now,required int next,bool web=false}) =>
  !disabled&&!fromPlay&&seconds>=(web?20:300)&&now>=next;
Future<void> inviteDialog159(BuildContext context,UmaStore s) async {
 final answer=await showDialog<String>(context:context,builder:(c)=>AlertDialog(
  icon:const Icon(Icons.science_outlined,color:green),title:const UmaLabel('Prueba UMA en Android'),
  content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   const UmaLabel('Usa la misma cuenta de Google en ambos pasos. La prueba cerrada requiere una invitación.'),gap(14),
   FilledButton(onPressed:()=>openLink(c,Uri.parse(joinUrl163)),child:const UmaLabel('1. Unirme como tester')),gap(8),
   OutlinedButton(onPressed:(){unawaited(openLink(c,Uri.parse(installUrl163)));Navigator.pop(c,'play');},child:const UmaLabel('2. Instalar o actualizar UMA')),gap(8),
   const UmaLabel('Si ya tienes UMA, elige Actualizar. Si tu cuenta no tiene acceso, solicita la invitación antes de desinstalar nada.'),
   TextButton(onPressed:()=>openLink(c,Uri(scheme:'mailto',path:'info@unmillondeanuncios.online',query:'subject='+Uri.encodeComponent('Solicitud de acceso a la prueba de UMA')+'&body='+Uri.encodeComponent('Quiero probar UMA. Mi cuenta de Google Play es '))),child:const UmaLabel('Solicitar invitación')),
  ])),
  actions:[
   TextButton(onPressed:()=>Navigator.pop(c,'later'),child:const UmaLabel('Más tarde')),
   TextButton(onPressed:()=>Navigator.pop(c,'skip'),child:const UmaLabel('Ya participo o no volver a mostrar'))
  ]));
 try{
  await s.prefs.setInt('uma.play.after.159',DateTime.now().add(const Duration(days:1)).millisecondsSinceEpoch);
  if(answer=='skip'||answer=='play')await s.prefs.setBool('uma.play.skip.159',true);
 }catch(_){}
}
class InviteClock159 {
 final _ShellState view;
 Timer? timer;
 bool disposed=false,showing=false;
 int seconds=0;
 InviteClock159(this.view);
 Future<void> start()async{
  if(!kIsWeb&&defaultTargetPlatform!=TargetPlatform.android)return;
  if(isAndroid){
   try{
    final origin=await const MethodChannel('uma/android159').invokeMethod<String>('getInstaller');
    if(origin==null||origin=='com.android.vending')return;
   }catch(_){return;}
  }
  if(disposed||!view.mounted)return;
  timer=Timer.periodic(const Duration(seconds:10),(_)async{
   if(disposed||showing||!view.mounted||!view.s.ready||view.s.background)return;
   // Avoid a second invitation over the inline Play announcement.
   if (kIsWeb && _releaseFromNotice(view.s.home.notice) != null) return;
   seconds+=10;
   if(!view.s.home.invitations||!view.s.online||seconds<(kIsWeb?20:300)||view.active!=0||view.contentNav.currentState?.canPop()==true||
      ModalRoute.of(view.context)?.isCurrent!=true||view.key.currentState?.isDrawerOpen==true||
      view.key.currentState?.isEndDrawerOpen==true||view.ctrl.text.isNotEmpty||
      MediaQuery.viewInsetsOf(view.context).bottom>0)return;
   try{
    final prefs=view.s.prefs;
    if(prefs.getBool('uma.play.skip.159')==true){dispose();return;}
    if(!inviteDue159(web:kIsWeb,disabled:false,fromPlay:false,seconds:seconds,now:DateTime.now().millisecondsSinceEpoch,next:prefs.getInt('uma.play.after.159')??0))return;
    showing=true;seconds=0;
    await inviteDialog159(view.context,view.s);
   }catch(_){dispose();}finally{showing=false;}
  });
 }
 void dispose(){disposed=true;timer?.cancel();}
}
