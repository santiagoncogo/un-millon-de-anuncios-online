part of 'main.dart';

bool validRecordId(String? id)=>RegExp(r'^[1-9][0-9]{0,14}$').hasMatch(id??'');
bool validCategoryPair(List<Obj> rows,String parent,String child)=>validRecordId(parent)&&validRecordId(child)&&rows.any((p)=>txt(p['id'])==parent&&objs(p['children']).any((a)=>txt(a['id'])==child));
const _bridge='/wp-json/uma-flutter/v1';
class LiveListingPage extends StatefulWidget{
 final UmaStore s;final String id;final bool transport;
 const LiveListingPage({super.key,required this.s,required this.id,required this.transport});
 @override State<LiveListingPage> createState()=>_LiveListingPageState();
}
class _LiveListingPageState extends State<LiveListingPage>{
 late Future<Listing> task;
 @override void initState(){super.initState();task=load();}
 Future<Listing> load()async{
  final id=widget.id;
  final local=maybeFirst(widget.s.allListings.where((x)=>x.id==id&&x.transportService==widget.transport&&x.live));
  if(local!=null)return local;
  final r=await widget.s.api.get(widget.transport?'$_bridge/transport/services/$id':'/wp-json/uma/v1/listings/$id');
  final item=Listing(obj(r['data']));
  if(item.id!=id||!item.live||item.transportService!=widget.transport)throw const FormatException();
  return item;
 }
 @override Widget build(BuildContext c)=>FutureBuilder<Listing>(future:task,builder:(c,snap){
  if(snap.hasData)return Detail(s:widget.s,item:snap.data!);
  return Scaffold(body:Center(child:snap.hasError?OutlinedButton.icon(onPressed:()=>setState(()=>task=load()),icon:const Icon(Icons.refresh),label:const UmaLabel('Anuncio no disponible. Reintentar')):const CircularProgressIndicator()));
 });
}
class CommunityStart extends StatefulWidget{
 final UmaStore s;final bool group;const CommunityStart({super.key,required this.s,required this.group});
 @override State<CommunityStart> createState()=>_CommunityStartState();
}
class _CommunityStartState extends State<CommunityStart>{
 late Future<Obj> data=widget.s.api.get(communityEndpoint);
 @override Widget build(BuildContext c){
  if(!widget.s.account.connected)return Scaffold(body:Center(child:FilledButton(onPressed:()=>openSite(c,'/perfil/'),child:const UmaLabel('Conectar mi cuenta'))));
  return FutureBuilder<Obj>(future:data,builder:(c,r){
   if(r.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
   final raw=r.data?['categories'];final cats=raw is List?raw.map(txt).where((t)=>t.isNotEmpty).toSet().toList():<String>[];
   if(cats.isEmpty)return Center(child:OutlinedButton(onPressed:()=>setState(()=>data=widget.s.api.get(communityEndpoint)),child:const UmaLabel('Reintentar')));
   return CommunityForm(s:widget.s,kind:widget.group?'group':'channel',categories:cats);
  });
 }
}
// Match the photographic headers of the main sections without clipping
// labels on compact windows. Keep the cover inside the scrollable content.
Widget _cover163(String label,IconData icon,String scene)=>LayoutBuilder(builder:(c,b){
 final h=(b.maxWidth*.285).clamp(86.0,MediaQuery.sizeOf(c).height<640?105.0:164.0).toDouble();
 return Padding(padding:const EdgeInsets.only(bottom:12),
  child:Semantics(header:true,child:PromoTile158(key:ValueKey('cover163-$scene'),
    label:label,icon:icon,scene:scene,height:h)));
});
Widget _infoCover163(String path,String title){
 final (icon,scene)=switch(path){
  '/publicidad/'=>(Icons.campaign_outlined,'marketing'),
  '/publicacion/'=>(Icons.article_outlined,'publish'),
  '/ayuda-transporte/'||'/transporte-legal/'=>(Icons.directions_car_outlined,'header-transport'),
  '/privacidad/'||'/cookies/'||'/seguridad/'||'/roles-permisos/'=>(Icons.shield_outlined,'insurance'),
  '/contacto/'||'/contacto-legal/'=>(Icons.contact_support_outlined,'header-community'),
  '/aplicacion/'=>(Icons.phone_android_outlined,'phones'),
  '/metodos-de-pago/'=>(Icons.account_balance_outlined,'bank'),
  '/terminos/'||'/aviso-legal/'=>(Icons.description_outlined,'header-jobs'),
  '/sobre-nosotros/'=>(Icons.groups_outlined,'header-community'),
  '/servicios-digitales/'||'/nuestros-servicios/'=>(Icons.business_center_outlined,'services'),
  _=>(Icons.help_outline,'header-categories'),
 };
 return _cover163(title,icon,scene);
}
class StorageView extends StatelessWidget{
 final UmaStore s;const StorageView({super.key,required this.s});
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const UmaLabel('Almacenamiento')),body:ListenableBuilder(listenable:s,builder:(c,_)=>ListView(padding:const EdgeInsets.all(18),children:[
  _cover163('Contenido disponible',Icons.storage_outlined,'phones'),
  panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[gap(),UmaLabel('Anuncios: ${s.listings.length}'),UmaLabel('Transportes: ${s.transportListings.length}'),if(s.lastSync!=null)UmaLabel('Última actualización: ${s.lastSync!.toLocal().toString().split(".").first}'),gap(),FilledButton.icon(onPressed:s.loading?null:()=>s.refresh(force:true),icon:const Icon(Icons.refresh),label:const UmaLabel('Actualizar contenidos'))]))
 ])));
}
class RouteScreen extends StatefulWidget{
 final UmaStore s;final String path;const RouteScreen({super.key,required this.s,required this.path});
 @override State<RouteScreen> createState()=>_RouteScreenState();
}
class _RouteScreenState extends State<RouteScreen>{
 late Future<Obj> data=read();
 Future<Obj> read()async{
  final path=Uri.parse(widget.path).path;
  if(officialPages162.containsKey(path)){
   try{return await widget.s.api.get('$_bridge/information',query:{'path':path});}catch(_){}
  }
  return widget.s.api.get('$_bridge/page',query:{'path':path});
 }
 @override Widget build(BuildContext c){
  final path=Uri.parse(widget.path).path;
  final local=obj(widget.s.catalog['static'])[path];final title=clean(maybeFirst(widget.s.routes.where((r)=>r['path']==path))?['title']);
  return Scaffold(body:FutureBuilder<Obj>(future:data,builder:(c,snap){
   final live=pageBody162(snap.data?['paragraphs']);
   final body=live.isNotEmpty?live:pageBody162(local);
   final name=clean(snap.data?['title']);
   return ListView(padding:EdgeInsets.zero,children:[Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    _infoCover163(path,name.isNotEmpty?name:officialPages162[path]??(title.isNotEmpty?title:'Un Millón de Anuncios')),
    if(snap.connectionState!=ConnectionState.done)const LinearProgressIndicator(),
    if(const {'/aplicacion/','/centro-de-informacion/','/sobre-nosotros/'}.contains(path))
     _guideEntry169(c, widget.s),
    if(path=='/aplicacion/')...[
     FilledButton(onPressed:()=>openLink(c,Uri.parse('https://play.google.com/apps/testing/com.unmillondeanuncios.app')),child:const UmaLabel('Participar en la prueba')),
     TextButton(onPressed:()=>openLink(c,Uri.parse('https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app')),child:const UmaLabel('Abrir Google Play')),gap()],
    if(live.isEmpty&&body.isNotEmpty&&snap.connectionState==ConnectionState.done)const UmaLabel('Copia local. Consulta la página oficial para ver la última versión.'),
    if(body.isNotEmpty)for(final p in body)Padding(padding:const EdgeInsets.only(bottom:12),child:SelectableText(txt(p)))
    else if(!officialPages162.containsKey(path)&&snap.connectionState==ConnectionState.done)...[empty('Contenido no disponible.'),OutlinedButton(onPressed:()=>setState(()=>data=read()),child:const UmaLabel('Reintentar'))],
    ...actions162(c,path),
    ])),UmaFooter(route:(p)=>openSite(c,p))]);
  }));
 }
}
// Las rutas directas se abren antes de que termine de restaurarse la cuenta.
// Esperar al actor evita conservar para siempre una primera consulta fallida.
Widget _withListingSession(UmaStore store,String label,Widget Function(String,int) ready){
 return ListenableBuilder(listenable:store.account,builder:(c,_){
  final a=store.account;
  final owner=txt(a.profile['id']);
  if(a.connected&&validRecordId(owner))return ready(owner,a.sessionRevision);
  return Scaffold(appBar:AppBar(title:UmaLabel(label)),body:Center(
    child:a.busy||a.refreshing?const CircularProgressIndicator():
      FilledButton(onPressed:()=>openSite(c,'/perfil/'),child:const UmaLabel('Conectar mi cuenta'))));
 });
}
class ListingEditor extends StatelessWidget{
 final UmaStore s;final String id;
 const ListingEditor({super.key,required this.s,required this.id});
 @override Widget build(BuildContext context)=>_withListingSession(s,'Editar anuncio',
   (owner,session)=>_ListingForm(key:ValueKey('$owner/$id'),s:s,id:id));
}
class _ListingForm extends StatefulWidget{
 final UmaStore s;final String id;
 const _ListingForm({super.key,required this.s,required this.id});
 @override State<_ListingForm> createState()=>_ListingEditorState();
}
class _ListingEditorState extends State<_ListingForm>{
 final title=TextEditingController(),body=TextEditingController();
 Obj? entry;bool busy=false,changed=false,stale=false;String feedback='';
 int? loadedSession;
 bool get needsReload=>stale||(loadedSession!=null&&loadedSession!=widget.s.account.sessionRevision);
 String get path=>'$_bridge/listings/${widget.id}/edit';
 @override void initState(){super.initState();unawaited(load());}
 @override void dispose(){title.dispose();body.dispose();super.dispose();}
 bool sameActor(Obj value)=>widget.s.account.connected&&txt(value['id'])==widget.id&&
   txt(value['actor']).isNotEmpty&&txt(value['actor'])==txt(widget.s.account.profile['id']);
 bool validRecord(Obj value)=>sameActor(value)&&value['revision'] is String&&txt(value['revision']).isNotEmpty&&
   value['title'] is String&&value['content'] is String&&const {'publish','pending','draft'}.contains(value['state']);
 String stateLabel(Obj value)=>switch(value['state']){
   'publish'=>'Publicado','pending'=>'Pendiente de revisión','draft'=>'Borrador',_=>'Estado no confirmado'};
 Future<Obj> readCurrent()async{
  if(!validRecordId(widget.id))throw const FormatException();
  final a=widget.s.account,session=a.sessionRevision,owner=txt(a.profile['id']);
  final r=await a.call('GET',path);
  if(!mounted||!identical(widget.s.account,a)||!a.sameSession(session,owner)||!validRecord(r))throw const FormatException();
  return r;
 }
 void display(Obj value,String message){
  title.text=txt(value['title']);body.text=value['content'].toString();
  setState((){entry=value;feedback=message;changed=false;stale=false;loadedSession=widget.s.account.sessionRevision;});
 }
 Future<void> load()async{
  if(busy)return;
  if(changed){
   final reload=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
    title:const UmaLabel('¿Descartar cambios y volver a abrir?'),actions:[
     TextButton(onPressed:()=>Navigator.pop(c,false),child:const UmaLabel('Conservar texto')),
     FilledButton(onPressed:()=>Navigator.pop(c,true),child:const UmaLabel('Volver a abrir'))]));
   if(!mounted||reload!=true||busy)return;
  }
  setState(()=>busy=true);
  try{
   final r=await readCurrent();
   if(mounted)display(r,'');
  }catch(_){if(mounted)setState(()=>feedback='No se pudo abrir el anuncio. Comprueba tu cuenta y permisos.');}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> unconfirmed(String message,{bool check=false})async{
  if(!mounted)return;
  setState((){stale=true;feedback=message;});
  if(!check)return;
  try{
   final latest=await readCurrent();
   if(!mounted||entry==null||txt(latest['actor'])!=txt(entry!['actor']))return;
   // Conservar el texto local y la revisión original hasta que se confirme la recarga.
   setState(()=>feedback='$message Estado consultado en WordPress · ${stateLabel(latest)}.');
  }catch(_){/* La lectura no provoca una segunda escritura. */}
 }
 Future<void> save(String action)async{
  final previous=entry;
  if(busy||needsReload||previous==null||!sameActor(previous))return;
  final account=widget.s.account,actor=txt(previous['actor']);
  final session=account.sessionRevision;
  final approve=action=='approve';
  if(approve&&(previous['can_publish']!=true||previous['state']!='pending'))return;
  if(title.text.trim().isEmpty||body.text.trim().isEmpty){setState(()=>feedback='Completa el título y la descripción.');return;}
  final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:UmaLabel(approve?'Aprobar y publicar':'Guardar los cambios'),content:Text(title.text),actions:[
   TextButton(onPressed:()=>Navigator.pop(c,false),child:const UmaLabel('Cancelar')),
   FilledButton(onPressed:()=>Navigator.pop(c,true),child:const UmaLabel('Confirmar'))]));
  if(!mounted||ok!=true||busy||stale||!identical(previous,entry)||!identical(account,widget.s.account)||!account.sameSession(session,actor)||!sameActor(previous))return;
  setState((){busy=true;feedback='';});
  try{
   final r=await account.submitListingEdit(widget.id,{'revision':previous['revision'],'title':title.text,'content':body.text,'intent':action},session,actor);
   if(!mounted)return;
   if(!validRecord(r)||r['saved']!=true||(approve&&(r['state']!='publish'||r['revision']==previous['revision']))){
    await unconfirmed('No se confirmó el cambio.',check:true);return;
   }
   Obj current=r;
   if(approve){
    try{current=await readCurrent();}
    catch(_){
     await unconfirmed('Se envió la aprobación, pero no se pudo verificar el estado. Vuelve a abrir la ficha antes de repetir.');return;
    }
   }
   if(!mounted||!account.sameSession(session,actor))return;
   if(approve&&(current['state']!='publish'||current['revision']!=r['revision']||current['actor']!=r['actor'])){
    await unconfirmed('Cambió la ficha. Estado en WordPress · ${stateLabel(current)}.');return;
   }
   display(current,approve?'Publicación confirmada.':'Cambios guardados. ${stateLabel(current)}.');
   try{await Future.wait([widget.s.account.refresh(),widget.s.refresh(force:true)]);}
   catch(_){if(mounted)setState(()=>feedback+=' No se actualizó el catálogo. Vuelve a cargarlo.');}
  }on ApiFailure catch(e){
   if(!mounted)return;
   if(e.status==422){setState(()=>feedback='Revisa el título y la descripción. El texto con formato se conserva.');return;}
   final message=switch(e.status){
    401=>'Tu sesión necesita verificación.',
    403=>'Esta cuenta no puede realizar la acción sobre la ficha actual.',
    409=>'La revisión cambió. Copia tus cambios antes de volver a abrir.',
    412=>'Publicación sin confirmar. Revisa el estado y las restricciones.',
    503=>'El servidor no pudo confirmar el guardado.',
    _=>'No se pudo confirmar la operación.'};
   await unconfirmed(message,check:approve&&e.status!=401&&e.status!=403);
  }catch(_){await unconfirmed('No se confirmó la operación. Comprueba el estado antes de repetir.',check:approve);}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:widget.s,builder:(c,_){
  if(!widget.s.account.connected||(entry!=null&&txt(entry!['actor'])!=txt(widget.s.account.profile['id'])))return Center(child:FilledButton(onPressed:()=>openSite(c,'/perfil/'),child:const UmaLabel('Conectar mi cuenta')));
  return Scaffold(appBar:AppBar(title:const UmaLabel('Editar anuncio')),body:ListView(padding:const EdgeInsets.all(18),children:[
   _cover163('Mis anuncios',Icons.edit_outlined,'publish'),
   if(busy)const LinearProgressIndicator(),
   if(entry!=null)...[
    if(!needsReload)UmaLabel(stateLabel(entry!)),
    if(!needsReload&&entry!['publication_hold']=='review')const UmaLabel('Publicación restringida. Revisa la vigencia y la moderación en WordPress.'),
    if(loadedSession!=widget.s.account.sessionRevision)const UmaLabel('Tu sesión cambió. Copia tus cambios antes de volver a abrir.'),
    if(needsReload)OutlinedButton(onPressed:busy?null:load,child:const UmaLabel('Volver a abrir')),
    if(txt(entry!['last_editor']).isNotEmpty)UmaLabel('Última edición: ${txt(entry!['last_editor'])}'),
    gap(),TextField(controller:title,enabled:!busy,onChanged:(_)=>setState(()=>changed=true),decoration:const InputDecoration(label:UmaLabel('Título'))),
    gap(),TextField(controller:body,readOnly:entry!['rich']==true,enabled:!busy,onChanged:(_)=>setState(()=>changed=true),minLines:5,maxLines:16,decoration:const InputDecoration(label:UmaLabel('Descripción'))),
    if(entry!['rich']==true)const UmaLabel('El formato enriquecido se conserva. Aquí solo puedes editar el título.'),
    gap(),FilledButton(onPressed:busy||needsReload||!changed?null:()=>save('save'),child:const UmaLabel('Guardar los cambios')),
    if(!needsReload&&entry!['state']=='pending'&&entry!['can_publish']==true)OutlinedButton(onPressed:busy?null:()=>save('approve'),child:const UmaLabel('Aprobar y publicar')),
   ]else if(!busy)OutlinedButton(onPressed:load,child:const UmaLabel('Reintentar')),
   if(feedback.isNotEmpty)UmaLabel(feedback),
  ]));
 });
}
class ModerationQueue extends StatelessWidget{
 final UmaStore s;const ModerationQueue({super.key,required this.s});
 @override Widget build(BuildContext context)=>_withListingSession(s,'Gestionar moderación',
   (owner,session)=>_PendingListings(key:ValueKey('$owner/$session'),s:s));
}
class _PendingListings extends StatefulWidget{
 final UmaStore s;const _PendingListings({super.key,required this.s});
 @override State<_PendingListings> createState()=>_ModerationQueueState();
}
class _ModerationQueueState extends State<_PendingListings>{
 int page=1;
 late Future<Obj> data=get();
 Future<Obj> get()=>widget.s.account.call('GET','$_bridge/moderation',query:{'page':'$page'});
 void reload([int delta=0])=>setState((){page+=delta;data=get();});
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const UmaLabel('Gestionar moderación')),body:ListenableBuilder(listenable:widget.s,builder:(c,_)=>FutureBuilder<Obj>(future:data,builder:(c,snap){
  if(snap.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
  if(!snap.hasData||!widget.s.account.connected||txt(snap.data?['actor'])!=txt(widget.s.account.profile['id']))return Center(child:OutlinedButton(onPressed:()=>reload(),child:const UmaLabel('Comprueba tu cuenta y vuelve a intentar')));
  final rows=objs(snap.data?['items']);
  return ListView(padding:const EdgeInsets.all(16),children:[
   _cover163('Anuncios pendientes',Icons.pending_actions_outlined,'header-categories'),
   if(rows.isEmpty)empty('No hay anuncios pendientes.'),
   for(final r in rows)ListTile(title:Text(clean(r['title'])),subtitle:Text(clean(r['author'])),trailing:const Icon(Icons.edit_outlined),onTap:()async{
    await Navigator.of(c).push(MaterialPageRoute(builder:(_)=>ListingEditor(s:widget.s,id:txt(r['id']))));if(mounted)reload();
   }),Wrap(children:[if(page>1)TextButton(onPressed:()=>reload(-1),child:const UmaLabel('Anterior')),if(snap.data?['more']==true)TextButton(onPressed:()=>reload(1),child:const UmaLabel('Siguiente'))])
  ]);
 })));
}

List<Obj> publicationTree(Obj catalog){
 final form=objs(catalog['publicationForm']);
 final childMap=obj(maybeFirst(form.where((f)=>f['name']=='subcategory_id'))?['byCategory']);
 final parent=maybeFirst(form.where((f)=>f['name']=='category_id'));
 return [for(final row in objs(parent?['options'])) if(validRecordId(txt(row['value'])))
  {'id':row['value'],'name':row['label'],'children':[
   for(final child in objs(childMap[txt(row['value'])]))if(validRecordId(txt(child['value']))) {'id':child['value'],'name':child['label']}
  ]}];
}
class LocalPromotion extends StatelessWidget{
 final String title;final IconData icon;final double? height;
 const LocalPromotion(this.title,this.icon,{super.key,this.height});
 @override Widget build(BuildContext c)=>Container(height:height,width:double.infinity,
  padding:const EdgeInsets.all(8),decoration:const BoxDecoration(gradient:LinearGradient(colors:[navy,green],begin:Alignment.topLeft,end:Alignment.bottomRight)),
  child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
    Flexible(flex:2,child:FittedBox(fit:BoxFit.scaleDown,child:Icon(icon,color:Colors.white,size:height==null?26:36))),
    gap(5),Flexible(flex:3,child:Center(heightFactor:1,child:UmaLabel(title,textAlign:TextAlign.center,maxLines:3,overflow:TextOverflow.ellipsis,style:TextStyle(color:Colors.white,fontSize:height==null?12:18,height:1.1,fontWeight:FontWeight.w700))))
  ]));
}
