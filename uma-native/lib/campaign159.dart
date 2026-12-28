part of 'main.dart';
const _art159 = [
 ('Malabo', '+240 555 777 442','/contactar-publicidad/'),
 ('Bata', '+240 222 554 541','/contactar-publicidad/'),
 ('España', '+34 631 86 64 73','/contactar-publicidad/'),
 ('Gerencia','msvgerencia@unmillondeanuncios.online','/contacto/'),
 ('Publicar gratis','Publica lo que vendes y encuentra lo que buscas','/publicar/'),
 ('Transporte','Encuentra tu transporte','/transporte/'),
 ('Empleos','Ofertas y oportunidades laborales','/empleos/'),
 ('Canales y grupos','Comunidad de WhatsApp','/comunidad-whatsapp/'),
 ('Directorios','Presenta tu negocio','/crear-directorio/'),
];
List<Obj> homeArt159(List<Obj> remote) {
 final local=<Obj>[for(var i=0;i<_art159.length;i++)
  {'image':'assets/spot159-$i.webp','title':_art159[i].$1,'caption':_art159[i].$2,'path':_art159[i].$3}];
 final result=<Obj>[];
 final live=umaCampaigns(remote);
 for(int i=0;i<live.length||i<local.length;i++){
   if(i<live.length)result.add(live[i]);
   if(i<local.length)result.add(local[i]);
 }
 return result;
}
Widget artCard159(Obj x){
 final src=txt(x['image']);
 final photo=assetPicture(src,fit:src.startsWith('assets/spot159-')?BoxFit.cover:BoxFit.contain,semanticLabel:txt(x['title']));
 if(!src.startsWith('assets/spot159-'))return photo;
 return LayoutBuilder(builder:(c,box){
   final u=box.maxWidth;
   return Stack(fit:StackFit.expand,children:[
     photo,
     const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.transparent,Color(0x11002037),Color(0xfa042946)],stops:[0,.44,1]))),
     Positioned(top:u*.045,left:u*.045,child:Container(width:u*.36,padding:EdgeInsets.all(u*.012),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(7)),child:assetPicture('assets/logo.webp',height:u*.09,fit:BoxFit.contain))),
     Positioned(left:u*.055,right:u*.055,bottom:u*.055,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       FittedBox(fit:BoxFit.scaleDown,child:UmaLabel(txt(x['title']),style:TextStyle(color:Colors.white,fontSize:u*.095,fontWeight:FontWeight.w800))),
       FittedBox(fit:BoxFit.scaleDown,child:UmaLabel(txt(x['caption']),style:TextStyle(color:Colors.white,fontSize:u*.052,fontWeight:FontWeight.w600))),
     ]))
   ]);
 });
}
bool inviteDue159({required bool disabled,required bool fromPlay,required int seconds,required int now,required int next}) =>
  !disabled&&!fromPlay&&seconds>=300&&now>=next;
Future<void> inviteDialog159(BuildContext context,UmaStore s) async {
 final answer=await showDialog<String>(context:context,builder:(c)=>AlertDialog(
  icon:const Icon(Icons.science_outlined,color:green),title:const UmaLabel('¿Quieres probar UMA en Android?'),
  content:const SingleChildScrollView(child:UmaLabel('Usa tu cuenta de Google para participar. Si la prueba requiere invitación, necesitarás una cuenta autorizada. Después podrás instalar o actualizar UMA en Google Play.')),
  actions:[
   TextButton(onPressed:()=>Navigator.pop(c,'later'),child:const UmaLabel('Más tarde')),
   TextButton(onPressed:()=>Navigator.pop(c,'skip'),child:const UmaLabel('No volver a mostrar')),
   TextButton(onPressed:()=>Navigator.pop(c,'play'),child:const UmaLabel('Ya participo')),
   FilledButton(onPressed:()=>Navigator.pop(c,'join'),child:const UmaLabel('Participar en la prueba'))
  ]));
 try{
  await s.prefs.setInt('uma.play.after.159',DateTime.now().add(const Duration(minutes:30)).millisecondsSinceEpoch);
  if(answer=='skip'||answer=='play')await s.prefs.setBool('uma.play.skip.159',true);
 }catch(_){}
 if(!context.mounted||!{'join','play'}.contains(answer))return;
 await openLink(context,Uri.parse(answer=='join'?'https://play.google.com/apps/testing/com.unmillondeanuncios.app':'https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app'));
}
class InviteClock159 {
 final _ShellState view;
 Timer? timer;
 bool disposed=false,showing=false;
 int seconds=0;
 InviteClock159(this.view);
 Future<void> start()async{
  if(defaultTargetPlatform!=TargetPlatform.android)return;
  if(isAndroid){
   try{
    final origin=await const MethodChannel('uma/android159').invokeMethod<String>('getInstaller');
    if(origin==null||origin=='com.android.vending')return;
   }catch(_){return;}
  }
  if(disposed||!view.mounted)return;
  timer=Timer.periodic(const Duration(seconds:10),(_)async{
   if(disposed||showing||!view.mounted||!view.s.ready||view.s.background)return;
   seconds+=10;
   if(seconds<300||view.active!=0||view.contentNav.currentState?.canPop()==true||
      ModalRoute.of(view.context)?.isCurrent!=true||view.key.currentState?.isDrawerOpen==true||
      view.key.currentState?.isEndDrawerOpen==true||view.ctrl.text.isNotEmpty||
      MediaQuery.viewInsetsOf(view.context).bottom>0)return;
   try{
    final prefs=view.s.prefs;
    if(prefs.getBool('uma.play.skip.159')==true){dispose();return;}
    if(!inviteDue159(disabled:false,fromPlay:false,seconds:seconds,now:DateTime.now().millisecondsSinceEpoch,next:prefs.getInt('uma.play.after.159')??0))return;
    showing=true;seconds=0;
    await inviteDialog159(view.context,view.s);
   }catch(_){dispose();}finally{showing=false;}
  });
 }
 void dispose(){disposed=true;timer?.cancel();}
}
