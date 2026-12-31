part of 'main.dart';

const _inboxApi157='/wp-json/uma-flutter/v1/inbox';
final _eventId157=RegExp(r'^[a-f0-9]{64}$');

class _Views157 {
 final guest=<String>{};
 final pending=<String>{};
 int generation=-1;
 bool syncing=false;
}
final _storeViews157=Expando<_Views157>();
_Views157 _views157(UmaStore store){
 final v=_storeViews157[store]??_Views157();
 _storeViews157[store]=v;
 if(v.generation!=store.account.sessionRevision){
   v.pending.clear();
   v.generation=store.account.sessionRevision;
 }
 return v;
}

Future<void> seenListing157(UmaStore store,Listing listing) async {
 if(!listing.live||listing.transportService||!validRecordId(listing.id))return;
 final v=_views157(store);
 if(!store.account.connected){
   v.guest.add(listing.id);
   if(v.guest.length>250)v.guest.remove(v.guest.first);
   return;
 }
 if(store.account.seenListingIds.contains(listing.id))return;
 v.pending.add(listing.id);
 if(v.pending.length>250)v.pending.remove(v.pending.first);
 await _syncViews157(store);
}

Future<void> _syncViews157(UmaStore store) async {
 final a=store.account,v=_views157(store),g=a.sessionRevision,owner=txt(a.profile['id']);
 if(v.syncing||!a.sameSession(g,owner))return;
 v.syncing=true;
 try{
   while(v.pending.isNotEmpty&&a.sameSession(g,owner)){
     final id=v.pending.first;
     try{
       final result=await a.call('POST',_inboxApi157,body:{'seen':id});
       if(!a.sameSession(g,owner)||txt(result['user_id'])!=owner||txt(result['seen'])!=id)return;
       v.pending.remove(id);
       a.seenListingIds.add(id);
       a.changed();
     }on ApiFailure catch(e){
       if(!a.sameSession(g,owner)||e.status!=404)return;
       v.pending.remove(id);
     }
   }
 }catch(_){/* Retry when opening the inbox or another listing. */}
 finally{v.syncing=false;}
}

List<Listing> unseen157(UmaStore s){
 final v=_views157(s);
 final hidden=s.account.connected?{...s.account.seenListingIds,...v.pending}:v.guest.toSet();
 return s.listings.where((l)=>l.live&&!l.transportService&&validRecordId(l.id)&&hidden.add(l.id)).take(8).toList();
}

String noticeTarget157(Obj n,List<Listing> items){
 if(playNotice165(n))return installUrl163;
 if(const {'plan','plans','plan_request','mv_plan_request'}.contains(txt(n['context']).toLowerCase()))return '/mis-solicitudes-planes/';
 if(n['moderation']==true)return '/panel-admin-publicaciones/';
 final id=txt(n['post_id']);
 if(validRecordId(id)){
   for(final l in items){
     if(l.id==id&&l.live)return '/anuncios/?id=$id'+(l.transportService?'&type=transport':'');
   }
   if(n['listing']==true)return '/anuncios/?id=$id';
 }
 final route=umaNotificationPath(txt(n['href']),items);
 if(route!='/notificaciones/')return route;
 final kind=txt(n['context']).toLowerCase();
 if(kind.contains('transport'))return '/transporte/';
 if(kind.contains('job')||kind.contains('empleo'))return '/empleos/';
 if(kind.contains('director'))return '/directorios/';
 return '/mi-cuenta/';
}

int unread157(AccountSession a)=>a.connected?a.notices.where((n)=>n['read']!=true).length:0;

// Alternativa integrada cuando Windows no muestra la ventana temporal.
class WindowsNotices168 extends StatelessWidget{
 final AccountSession account;
 final VoidCallback openInbox;
 const WindowsNotices168({super.key,required this.account,required this.openInbox});
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:account,builder:(c,_){
  final n=account.desktopNotice;
  if(n==null||MediaQuery.sizeOf(c).height<430)return const SizedBox.shrink();
  final title=txt(n['title']),body=txt(n['body']);
  final label=umaLocalize(c,'Consultar bandeja');
  return Material(color:Theme.of(c).colorScheme.secondaryContainer,
    child:Row(children:[
     Expanded(child:InkWell(key:const ValueKey('uma-open-desktop-notice'),onTap:(){
      if(account.dismissDesktopNotice(n))openInbox();
     },child:Padding(padding:const EdgeInsets.symmetric(vertical:8,horizontal:14),child:Column(
      mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
       if(title.isNotEmpty)Text(title,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.bold)),
       if(body.isNotEmpty&&title!=body)Text(body,maxLines:2,overflow:TextOverflow.ellipsis),
       Text(label,style:const TextStyle(decoration:TextDecoration.underline)),
      ])))),
     IconButton(tooltip:MaterialLocalizations.of(c).closeButtonTooltip,icon:const Icon(Icons.close),
       onPressed:()=>account.dismissDesktopNotice(n))
    ]));
 });
}

class Bell157 extends StatelessWidget {
 final UmaStore s;
 final VoidCallback onTap;
 final bool dark;
 const Bell157({super.key,required this.s,required this.onTap,required this.dark});
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:s.account,builder:(c,_){
   final count=unread157(s.account);
   return IconButton(tooltip:umaLocalize(c,'Notificaciones'),onPressed:onTap,icon:Badge.count(
     count:count,isLabelVisible:count>0,child:Icon(Icons.notifications_none_rounded,color:dark?Colors.white:navy)));
 });
}

Future<void> showInbox157(BuildContext context,UmaStore s,ValueChanged<String> route) async {
 final result=await Navigator.of(context).push<String>(PageRouteBuilder<String>(
  settings:const RouteSettings(name:'/notificaciones/'),
  transitionDuration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:240),
  transitionsBuilder:(c,m,_,child)=>SlideTransition(position:Tween<Offset>(begin:const Offset(0,-.12),end:Offset.zero).chain(CurveTween(curve:Curves.easeOutCubic)).animate(m),child:FadeTransition(opacity:m,child:child)),
  pageBuilder:(c,_,__)=>Scaffold(body:SafeArea(child:Align(alignment:Alignment.topCenter,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:960),child:Notices(s:s)))))));
 if(context.mounted&&result!=null)route(result);
}

class Notices extends StatefulWidget {
 final UmaStore s;
 const Notices({super.key,required this.s});
 @override State<Notices> createState()=>_NoticesState();
}
class _NoticesState extends State<Notices>{
 bool loading=false,writing=false,failed=false;String filter='all',kind='';
 @override void initState(){
   super.initState();
   if(widget.s.account.connected)unawaited(reload());
 }
 Future<void> reload()async{
   if(loading||!widget.s.account.connected)return;
   setState(()=>loading=true);
   await _syncViews157(widget.s);
   await widget.s.account.refreshNotices(afterCurrent:true);
   if(mounted)setState(()=>loading=false);
 }
 Future<void> mark(Iterable<Obj> rows)async{
   final a=widget.s.account,g=a.sessionRevision,owner=txt(a.profile['id']);
   if(writing||!a.sameSession(g,owner))return;
   final ids=rows.where((r)=>r['read']!=true).map((r)=>txt(r['id'])).toSet();
   if(ids.isEmpty)return;
   setState((){writing=true;failed=false;});
   try{
     if(ids.every(_eventId157.hasMatch)){
       final receipt=await a.call('POST',_inboxApi157,body:{'ids':ids.toList()});
       if(!a.sameSession(g,owner))return;
       if(txt(receipt['user_id'])!=owner||receipt['read'] is! List||!(receipt['read'] as List).toSet().containsAll(ids)){
         throw const FormatException('Invalid receipt');
       }
     }else if(ids.every((id)=>RegExp(r'^[0-9]+$').hasMatch(id))){
       await a.call('POST','$win/notice-reads',body:{'ids':ids.toList()});
     }else{throw const FormatException('Invalid event');}
     await a.refreshNotices(afterCurrent:true);
     if(a.sameSession(g,owner)&&a.notices.any((n)=>ids.contains(txt(n['id']))&&n['read']!=true))failed=true;
   }catch(_){
     if(a.sameSession(g,owner)){failed=true;await a.refreshNotices(afterCurrent:true);}
   }finally{if(mounted)setState(()=>writing=false);}
 }
 String stamp(BuildContext c,Obj n){
   final date=DateTime.tryParse(txt(n['date']??n['created_at']))?.toLocal();
   if(date==null)return '';
   final f=MaterialLocalizations.of(c);
   return '${f.formatMediumDate(date)} · ${f.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
 }
 Widget thumb(String src,IconData fallback)=>SizedBox.square(dimension:44,
   child:validSite(src)?ClipRRect(borderRadius:BorderRadius.circular(9),child:assetPicture(src,height:44,width:44,fit:BoxFit.cover)):
     Icon(fallback,color:green));
 Widget event(BuildContext c,Obj n,List<Listing> items){
   final read=n['read']==true;
   final title=txt(n['title']),body=txt(n['body']);
   return ListTile(
     tileColor:read?null:green.withAlpha(18),
     contentPadding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
     leading:thumb(txt(n['thumb']),read?Icons.notifications_none:Icons.notifications_active_outlined),
     title:title.isEmpty&&body.isEmpty?const UmaLabel('Consultar aviso'):Text(title.isEmpty?body:title,style:TextStyle(fontWeight:read?FontWeight.w500:FontWeight.bold)),
     subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       if(title.isNotEmpty&&body.isNotEmpty&&body!=title)Text(body),
       Text(stamp(c,n),style:Theme.of(c).textTheme.labelSmall),
     ]),
     trailing:read?const Icon(Icons.done_all,color:green):IconButton(
       tooltip:umaLocalize(c,'Marcar leído'),onPressed:writing?null:()=>mark([n]),icon:const Icon(Icons.mark_email_read_outlined)),
     onTap:writing?null:(){
       if(!read)unawaited(mark([n]));
       final destination=noticeTarget157(n,items);
       if(destination==installUrl163){
         unawaited(openLink(c,Uri.parse(installUrl163)));
         return;
       }
       Navigator.pop(c,destination);
     });
 }
 @override Widget build(BuildContext context)=>ListenableBuilder(listenable:widget.s,builder:(c,_){
   final s=widget.s,a=s.account,unread=unread157(a),fresh=unseen157(s),items=s.allListings;
   return Column(children:[
     Padding(padding:const EdgeInsetsDirectional.only(start:16,top:6,end:4),child:Row(children:[
       const Expanded(child:UmaLabel('Tus notificaciones',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold))),
       if(a.connected)IconButton(tooltip:umaLocalize(c,'Actualizar avisos'),onPressed:loading||writing?null:reload,icon:const Icon(Icons.refresh)),
       IconButton(key:const ValueKey('close-inbox'),tooltip:MaterialLocalizations.of(c).closeButtonTooltip,onPressed:()=>Navigator.pop(c),icon:const Icon(Icons.close))
     ])),
     if(loading||writing)const LinearProgressIndicator(minHeight:2),
     Expanded(child:RefreshIndicator(onRefresh:reload,child:ListView(padding:const EdgeInsets.fromLTRB(10,8,10,24),physics:const AlwaysScrollableScrollPhysics(),children:[
       if(isWindows&&a.connected)SwitchListTile(
         key:const ValueKey('uma-desktop-alerts'),value:a.desktopEnabled,
         title:const UmaLabel('Mostrar avisos de esta cuenta en Windows'),
         subtitle:const UmaLabel('Ventanas con título y descripción mientras usas UMA. Solo durante esta sesión.'),
         onChanged:a.setDesktopAlerts),
       if(isWindows&&a.desktopEnabled)...[
         SwitchListTile(
           key:const ValueKey('uma-windows-tray'),value:a.desktopTrayEnabled,
           title:const UmaLabel('Seguir recibiendo avisos al cerrar la ventana'),
           subtitle:const UmaLabel('UMA seguirá en la bandeja de Windows y consultará tu buzón cada 20 segundos. Los avisos pueden verse sobre otras ventanas. Para detenerlos, haz clic derecho en el icono de UMA y elige Salir.'),
           onChanged:a.desktopTrayBusy?null:(on)=>unawaited(a.setDesktopTray(on))),
         if(a.desktopTrayMessage.isNotEmpty)Text(a.desktopTrayMessage),
       ],
       if(isAndroid)ExpansionTile(
         key:const PageStorageKey('uma-device-alerts'),
         leading:const Icon(Icons.notifications_active_outlined),
         title:const UmaLabel('Avisos en este teléfono'),
         subtitle:const UmaLabel('Activar publicaciones y avisos de mi cuenta'),
         children:[PublicPushSettings(key:ValueKey(a.sessionRevision),account:a)]),
       if(kIsWeb && browserAlertsAvailable159()) Align(
         alignment:AlignmentDirectional.centerStart,
         child:OutlinedButton.icon(key:const ValueKey('browser-device-alerts'),
           onPressed:()=>openBrowserAlerts159(Localizations.localeOf(c).languageCode),
           icon:const Icon(Icons.notifications_active_outlined),
           label:const UmaLabel('Avisos en el navegador'))),
       if(!a.connected)panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
         const UmaLabel('Conecta tu cuenta para consultar los avisos reales de tus anuncios, solicitudes y servicios.'),gap(10),
         FilledButton.icon(onPressed:()=>Navigator.pop(c,'/perfil/'),icon:const Icon(Icons.person_outline),label:const UmaLabel('Ir a Mi cuenta'))
       ])),
       if(a.connected)...[
         Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[
           const UmaLabel('Sin leer',style:TextStyle(fontWeight:FontWeight.bold)),Text(' · $unread  '),
           if(unread>0)TextButton.icon(onPressed:writing?null:()=>mark(a.notices),icon:const Icon(Icons.done_all),label:const UmaLabel('Marcar todas como leídas'))
         ]),
         if(failed)const UmaLabel('No se pudo confirmar la lectura. Inténtalo de nuevo.'),
         if(a.noticeStatus.isNotEmpty)UmaLabel(a.noticeStatus),
         if(!loading&&a.notices.isEmpty)empty('No hay avisos disponibles.',icon:Icons.notifications_none),
         Wrap(spacing:6,children:[for(final f in [('all','Todas'),('unread','No leídas'),('read','Leídas')])ChoiceChip(label:UmaLabel(f.$2),selected:filter==f.$1,onSelected:(_)=>setState(()=>filter=f.$1))]),
         if(a.notices.any((n)=>txt(n['context']).isNotEmpty))DropdownButtonFormField<String>(initialValue:kind.isNotEmpty&&a.notices.any((n)=>txt(n['context'])==kind)?kind:'',isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Categoría')),items:[const DropdownMenuItem(value:'',child:UmaLabel('Todas las categorías')),for(final k in a.notices.map((n)=>txt(n['context'])).where((k)=>k.isNotEmpty).toSet())DropdownMenuItem(value:k,child:UmaLabel(k))],onChanged:(v)=>setState(()=>kind=v??'')),
         for(final n in a.notices.reversed.where((n)=>(kind.isEmpty||txt(n['context'])==kind)&&(filter=='all'||(filter=='read'&&n['read']==true)||(filter=='unread'&&n['read']!=true))))event(c,n,items),
       ],

       if(fresh.isNotEmpty)...[
         const Divider(height:24),
         const UmaLabel('Anuncios recientes que aún no has visto',style:TextStyle(fontWeight:FontWeight.bold)),
         for(final l in fresh)ListTile(contentPadding:EdgeInsets.zero,leading:thumb(l.images.isEmpty?'':l.imageUrl(l.images.first),Icons.image_outlined),
           title:Text(l.title),subtitle:Text([l.city,l.price].where((x)=>x.isNotEmpty).join(' · ')),
           onTap:()=>Navigator.pop(c,'/anuncios/?id=${l.id}')),
       ]
     ])))
   ]);
 });
}
