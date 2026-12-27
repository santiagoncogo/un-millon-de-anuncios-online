part of 'main.dart';

bool validRecordId(String? id)=>RegExp(r'^[1-9][0-9]{0,14}$').hasMatch(id??'');
bool validCategoryPair(List<Obj> rows,String parent,String child)=>validRecordId(parent)&&validRecordId(child)&&rows.any((p)=>txt(p['id'])==parent&&objs(p['children']).any((a)=>txt(a['id'])==child));
const _bridge='/wp-json/uma-flutter/v1';
class StatusRibbon extends StatelessWidget{
 final UmaStore s;
 const StatusRibbon({super.key,required this.s});
 @override Widget build(BuildContext c){
  final count=txt(s.metrics['views-all']);
  return Material(key:const ValueKey('status-ribbon'),color:const Color(0xffb31536),child:SizedBox(height:32,child:Row(children:[
   Expanded(child:Center(child:FittedBox(fit:BoxFit.scaleDown,child:Padding(padding:const EdgeInsets.symmetric(horizontal:6),child:Row(mainAxisSize:MainAxisSize.min,children:[
    Icon(s.online?Icons.wifi:Icons.wifi_off,size:15,color:Colors.white,semanticLabel:umaLocalize(c,s.online?'Conectado':'Sin conexión')),
    const SizedBox(width:6),const Icon(Icons.visibility_outlined,color:Colors.white,size:14),const SizedBox(width:3),Text(count.isEmpty?'—':count,style:const TextStyle(fontSize:12,color:Colors.white,fontWeight:FontWeight.bold)),
   ]))))),
   const Expanded(flex:4,child:Center(child:FittedBox(fit:BoxFit.scaleDown,child:UmaClock()))),
   Expanded(child:Center(child:FittedBox(fit:BoxFit.scaleDown,child:Padding(padding:const EdgeInsets.symmetric(horizontal:6),child:Text('24 h · ${txt(s.metrics['views-24h']).isEmpty?'—':txt(s.metrics['views-24h'])}',style:const TextStyle(fontSize:12,color:Colors.white,fontWeight:FontWeight.bold)))))),
  ])));
 }
}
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
class StorageView extends StatelessWidget{
 final UmaStore s;const StorageView({super.key,required this.s});
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const UmaLabel('Almacenamiento')),body:ListenableBuilder(listenable:s,builder:(c,_)=>ListView(padding:const EdgeInsets.all(18),children:[
  panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Contenido disponible'),gap(),Text('Anuncios: ${s.listings.length}'),Text('Transportes: ${s.transportListings.length}'),if(s.lastSync!=null)Text('Última actualización: ${s.lastSync!.toLocal().toString().split(".").first}'),gap(),FilledButton.icon(onPressed:s.loading?null:()=>s.refresh(force:true),icon:const Icon(Icons.refresh),label:const UmaLabel('Actualizar contenidos'))]))
 ])));
}
class RouteScreen extends StatefulWidget{
 final UmaStore s;final String path;const RouteScreen({super.key,required this.s,required this.path});
 @override State<RouteScreen> createState()=>_RouteScreenState();
}
class _RouteScreenState extends State<RouteScreen>{
 late Future<Obj> data=read();
 Future<Obj> read()=>widget.s.api.get('$_bridge/page',query:{'path':Uri.parse(widget.path).path});
 @override Widget build(BuildContext c){
  final path=Uri.parse(widget.path).path;
  final local=obj(widget.s.catalog['static'])[path];final title=clean(maybeFirst(widget.s.routes.where((r)=>r['path']==path))?['title']);
  return Scaffold(body:FutureBuilder<Obj>(future:data,builder:(c,snap){
   final body=snap.data?['paragraphs']??local;
   final name=clean(snap.data?['title']);
   return ListView(padding:const EdgeInsets.all(16),children:[heading(name.isNotEmpty?name:title.isNotEmpty?title:'Un Millón de Anuncios'),gap(),
    if(snap.connectionState!=ConnectionState.done)const LinearProgressIndicator(),
    if(path=='/aplicacion/')...[
     FilledButton(onPressed:()=>openLink(c,Uri.parse('https://play.google.com/apps/testing/com.unmillondeanuncios.app')),child:const UmaLabel('Participar en la prueba')),
     TextButton(onPressed:()=>openLink(c,Uri.parse('https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app')),child:const UmaLabel('Abrir Google Play')),gap()],
    if(body is List&&body.isNotEmpty)for(final p in body)Padding(padding:const EdgeInsets.only(bottom:12),child:SelectableText(txt(p)))
    else if(path!='/aplicacion/'&&snap.connectionState==ConnectionState.done)...[empty('Contenido no disponible.'),OutlinedButton(onPressed:()=>setState(()=>data=read()),child:const UmaLabel('Reintentar'))],
    gap(),UmaFooter(route:(p)=>openSite(c,p))]);
  }));
 }
}
class ListingEditor extends StatefulWidget{
 final UmaStore s;final String id;
 const ListingEditor({super.key,required this.s,required this.id});
 @override State<ListingEditor> createState()=>_ListingEditorState();
}
class _ListingEditorState extends State<ListingEditor>{
 final title=TextEditingController(),body=TextEditingController();
 Obj? entry;bool busy=false,changed=false;String feedback='';
 String get path=>'$_bridge/listings/${widget.id}/edit';
 @override void initState(){super.initState();unawaited(load());}
 @override void dispose(){title.dispose();body.dispose();super.dispose();}
 Future<void> load()async{
  if(busy)return;
  setState(()=>busy=true);
  try{
   final r=await widget.s.account.call('GET',path);
   if(!mounted||txt(r['id'])!=widget.id||txt(r['revision']).isEmpty)return;
   title.text=txt(r['title']);body.text=r['content'].toString();
   setState((){entry=r;feedback='';changed=false;});
  }catch(_){if(mounted)setState(()=>feedback='No se pudo abrir el anuncio. Comprueba tu cuenta y permisos.');}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> save(String action)async{
  if(busy||entry==null)return;
  if(title.text.trim().isEmpty||body.text.trim().isEmpty){setState(()=>feedback='Completa el título y la descripción.');return;}
  final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:UmaLabel(action=='approve'?'Aprobar y publicar':'Guardar los cambios'),content:Text(title.text),actions:[
   TextButton(onPressed:()=>Navigator.pop(c,false),child:const UmaLabel('Cancelar')),
   FilledButton(onPressed:()=>Navigator.pop(c,true),child:const UmaLabel('Confirmar'))]));
  if(!mounted||ok!=true)return;
  setState(()=>busy=true);
  try{
   final r=await widget.s.account.call('POST',path,body:{'revision':entry!['revision'],'title':title.text,'content':body.text,'intent':action});
   if(txt(r['id'])!=widget.id||r['saved']!=true)throw const FormatException();
   if(!mounted)return;
   title.text=txt(r['title']);body.text=txt(r['content']);setState((){changed=false;entry=r;feedback=r['state']=='pending'?'Cambios enviados a revisión.':'Cambios guardados.';});
   await Future.wait([widget.s.account.refresh(),widget.s.refresh(force:true)]);
  }on ApiFailure catch(e){if(mounted)setState(()=>feedback=e.status==409?'Otra persona modificó el anuncio. Copia tu texto antes de volver a abrirlo.':'No se confirmó la edición. Revisa tu cuenta y permisos.');}
  catch(_){if(mounted)setState(()=>feedback='Verifica el estado antes de repetir la operación.');}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:widget.s,builder:(c,_){
  if(!widget.s.account.connected||(entry!=null&&txt(entry!['actor'])!=txt(widget.s.account.profile['id'])))return Center(child:FilledButton(onPressed:()=>openSite(c,'/perfil/'),child:const UmaLabel('Conectar mi cuenta')));
  return Scaffold(appBar:AppBar(title:const UmaLabel('Editar anuncio')),body:ListView(padding:const EdgeInsets.all(18),children:[
   if(busy)const LinearProgressIndicator(),
   if(entry!=null)...[
    if(txt(entry!['last_editor']).isNotEmpty)Text('Última edición: ${txt(entry!['last_editor'])}'),
    gap(),TextField(controller:title,enabled:!busy,onChanged:(_)=>setState(()=>changed=true),decoration:const InputDecoration(label:UmaLabel('Título'))),
    gap(),TextField(controller:body,readOnly:entry!['rich']==true,enabled:!busy,onChanged:(_)=>setState(()=>changed=true),minLines:5,maxLines:16,decoration:const InputDecoration(label:UmaLabel('Descripción'))),
    if(entry!['rich']==true)const UmaLabel('El formato enriquecido se conserva. Aquí solo puedes editar el título.'),
    gap(),FilledButton(onPressed:busy||!changed?null:()=>save('save'),child:const UmaLabel('Guardar los cambios')),
    if(entry!['can_publish']==true)OutlinedButton(onPressed:busy?null:()=>save('approve'),child:const UmaLabel('Aprobar y publicar')),
   ]else if(!busy)OutlinedButton(onPressed:load,child:const UmaLabel('Reintentar')),
   if(feedback.isNotEmpty)UmaLabel(feedback),
  ]));
 });
}
class ModerationQueue extends StatefulWidget{
 final UmaStore s;const ModerationQueue({super.key,required this.s});
 @override State<ModerationQueue> createState()=>_ModerationQueueState();
}
class _ModerationQueueState extends State<ModerationQueue>{
 int page=1;
 late Future<Obj> data=get();
 Future<Obj> get()=>widget.s.account.call('GET','$_bridge/moderation',query:{'page':'$page'});
 void reload([int delta=0])=>setState((){page+=delta;data=get();});
 @override Widget build(BuildContext c)=>Scaffold(appBar:AppBar(title:const UmaLabel('Gestionar moderación')),body:ListenableBuilder(listenable:widget.s,builder:(c,_)=>FutureBuilder<Obj>(future:data,builder:(c,snap){
  if(snap.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
  if(!snap.hasData||!widget.s.account.connected||txt(snap.data?['actor'])!=txt(widget.s.account.profile['id']))return Center(child:OutlinedButton(onPressed:()=>reload(),child:const UmaLabel('Comprueba tu cuenta y vuelve a intentar')));
  final rows=objs(snap.data?['items']);
  return ListView(padding:const EdgeInsets.all(16),children:[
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
class LanguageBadge extends StatelessWidget{
 final String code;const LanguageBadge(this.code,{super.key});
 @override Widget build(BuildContext c){
  // CanvasKit and Windows may replace regional indicator pairs with boxes.
  if(isAndroid||(!kIsWeb&&defaultTargetPlatform==TargetPlatform.iOS))return Text(languageFlag(code),style:const TextStyle(fontSize:22));
  return Semantics(label:code.toUpperCase(),child:Container(width:26,height:22,alignment:Alignment.center,decoration:BoxDecoration(color:mint,borderRadius:BorderRadius.circular(6),border:Border.all(color:green.withAlpha(120))),child:Text(code.toUpperCase(),textDirection:TextDirection.ltr,style:const TextStyle(color:green,fontWeight:FontWeight.w800,fontSize:12))));
 }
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
