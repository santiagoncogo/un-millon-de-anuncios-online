part of 'main.dart';
const _selfApi='/wp-json/uma-flutter/v1/account';
const _stateTitles=<String,String>{'publish':'Activo','pending':'Pendiente','rejected':'Rechazado','expired':'Caducado','draft':'Borrador','private':'Privado','suspended':'Suspendido','archived':'Archivado'};
const _statusFilters=<String,String>{'':'Mis anuncios','suspended':'Suspendido','publish':'Anuncios activos','pending':'Anuncios pendientes','rejected':'Anuncios rechazados','expired':'Anuncios caducados','draft':'Borradores'};
String accountListingState(dynamic source){
 final state=fold(txt(source));
 return switch(state){
  'active'||'activo'||'published'||'publicado'=>'publish',
  'pending_review'||'pendiente'=>'pending','rechazado'=>'rejected','caducado'=>'expired','borrador'=>'draft',_=>state,
 };
}
bool accountReceiptFor(Obj data,String owner)=>validRecordId(owner)&&txt(data['owner'])==owner;
String accountTypeLabel(Obj profile){
 const labels={'administrator':'Administrador','editor':'Editor','subscriber':'Suscriptor','customer':'Cliente','author':'Autor','contributor':'Colaborador'};
 final roles=profile['roles'];
 if(roles is List){for(final role in roles){final name=labels[txt(role)];if(name!=null)return name;}}
 return 'Cuenta personal';
}
String? accountDisplayName(String value){
 final s=value.trim();
 if(s.runes.length<2||s.runes.length>80||RegExp(r'[<>\x00-\x1F]').hasMatch(s))return 'Escribe un nombre de entre 2 y 80 caracteres.';
 return null;
}
// Keep thumbnails private to the authenticated profile, never make a public
// media upload or put the photograph into the shared offline catalogue.
MemoryImage? profilePhoto159(Object? value){
 if(value is! String||value.isEmpty||value.length>480000)return null;
 try{
  final bytes=base64Decode(value);
  if(bytes.length<8)return null;
  if(!(bytes[0]==0xff&&bytes[1]==0xd8||bytes[0]==0x89&&bytes[1]==0x50&&bytes[2]==0x4e&&bytes[3]==0x47))return null;
  return MemoryImage(bytes);
 }catch(_){return null;}
}
Future<String> accountThumbnail159(PlatformFile file)async{
 final bytes=file.bytes;
 if(bytes==null||bytes.isEmpty||bytes.length>8*1024*1024||file.size!=bytes.length)throw const FormatException();
 final buffer=await ui.ImmutableBuffer.fromUint8List(bytes);
 try{
  final descriptor=await ui.ImageDescriptor.encoded(buffer);
  try{
   if(descriptor.width*descriptor.height>32000000||descriptor.width>12000||descriptor.height>12000)throw const FormatException();
   final scale=256/(descriptor.width>descriptor.height?descriptor.width:descriptor.height);
   int fit(int n)=>scale>=1?n:(n*scale).round().clamp(1,256).toInt();
   final codec=await descriptor.instantiateCodec(targetWidth:fit(descriptor.width),targetHeight:fit(descriptor.height));
   try{
    if(codec.frameCount!=1)throw const FormatException();
    final frame=await codec.getNextFrame();
    try{
     final data=await frame.image.toByteData(format:ui.ImageByteFormat.png);
     if(data==null||data.lengthInBytes>360000)throw const FormatException();
     return base64Encode(data.buffer.asUint8List(data.offsetInBytes,data.lengthInBytes));
    }finally{frame.image.dispose();}
   }finally{codec.dispose();}
  }finally{descriptor.dispose();}
 }finally{buffer.dispose();}
}
class Account extends StatefulWidget{
 final UmaStore s;
 final void Function(Listing) detail;
 final void Function(String) route;
 const Account({super.key,required this.s,required this.detail,required this.route});
 @override State<Account> createState()=>_AccountState();
}
class _AccountState extends State<Account>{
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:widget.s.account,builder:(context,_){
  final a=widget.s.account,id=txt(a.profile['id']);
  final owner=a.connected&&validRecordId(id)?id:'';
  return _AccountBody(key:ValueKey(owner),page:widget,owner:owner);
 });
}
class _AccountBody extends StatefulWidget{
 final Account page;
 final String owner;
 const _AccountBody({super.key,required this.page,required this.owner});
 @override State<_AccountBody> createState()=>_AccountBodyState();
}
class _AccountBodyState extends State<_AccountBody>{
 UmaStore get s=>widget.page.s;
 AccountSession get a=>s.account;
 void go(String path)=>widget.page.route(path);
 bool get member=>widget.owner.isNotEmpty;
 int revision=0;
 String open='ads',search='';
 final anchor=GlobalKey();
 Obj self={};
 MemoryImage? portrait;
 void setProfile(Obj next){
  if(next['photo']!=self['photo']){
   portrait?.evict();
   portrait=profilePhoto159(next['photo']);
  }
  self=next;
  if(self['studio']!=true)studioExpanded=false;
 }
 @override void dispose(){portrait?.evict();super.dispose();}
 bool saving=false,studioExpanded=false;
 @override void initState(){
  super.initState();
  if(member)unawaited(loadProfile());
 }
 bool get current=>mounted&&member&&a.connected&&txt(a.profile['id'])==widget.owner;
 Future<void> loadProfile()async{
  final n=++revision;
  try{
   final data=await a.call('GET','$_selfApi/profile');
   if(current&&n==revision&&accountReceiptFor(data,widget.owner))setState(()=>setProfile(data));
  }catch(_){if(current&&n==revision)setState(()=>setProfile({}));}
 }
 Future<void> refresh()async{
  if(saving||a.refreshing)return;
  await a.refresh();
  if(current)await loadProfile();
 }
 void showPanel(String name){
  setState((){open=name;search='';});
  if(MediaQuery.sizeOf(context).width<950){
   WidgetsBinding.instance.addPostFrameCallback((_){
    final target=anchor.currentContext;
    if(mounted&&target!=null)Scrollable.ensureVisible(target,alignment:0,duration:const Duration(milliseconds:220));
   });
  }
 }
 Future<void> edit()async{
  if(!current||saving||self['edit']!=true)return;
  final saved=await showDialog<Obj>(context:context,useRootNavigator:false,builder:(d)=>_SelfEditor(a:a,owner:widget.owner,initial:self));
  if(!mounted||saved==null||!current||!accountReceiptFor(saved,widget.owner))return;
  revision++;
  setState(()=>setProfile(saved));
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:UmaLabel('Perfil actualizado')));
  await a.refresh();
 }
 Future<void> trash(String id)async{
  if(saving||!current||!validRecordId(id))return;
  final owner=widget.owner;
  final ok=await showDialog<bool>(context:context,useRootNavigator:false,builder:(d)=>AlertDialog(
    title:const UmaLabel('Retirar anuncio'),content:const UmaLabel('Se moverá a la papelera de WordPress y dejará de estar visible.'),
    actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const UmaLabel('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(d,true),child:const UmaLabel('Retirar'))]));
  if(ok!=true||!current||widget.owner!=owner)return;
  setState(()=>saving=true);
  try{
   await a.trashListing(id);
   if(!mounted||!current)return;
   ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:UmaLabel('Anuncio retirado')));
   await Future.wait([s.refresh(force:true),loadProfile()]);
  }catch(_){if(mounted&&current)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:UmaLabel('No se confirmó la retirada.')));}
  finally{if(current)setState(()=>saving=false);}
 }
 Widget profile(BuildContext c){
  final nickname=clean(self['name']).isNotEmpty?clean(self['name']):clean(a.profile['name']);
  final approval=switch(txt(self['approval'])){'approved'=>'Aprobado','blocked'=>'Bloqueado','pending_review'=>'Pendiente','rejected'=>'Rechazado',_=>'Sesión activa'};
  return Container(decoration:BoxDecoration(borderRadius:BorderRadius.circular(22),
   image:portrait==null?null:DecorationImage(image:portrait!,fit:BoxFit.cover,alignment:Alignment.centerRight,opacity:0.14,onError:(_,__){}),
   gradient:const LinearGradient(colors:[Color(0xff08703e),Color(0xff00502f)])),
   padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[
     CircleAvatar(backgroundColor:mint,foregroundColor:green,radius:26,foregroundImage:portrait,onForegroundImageError:portrait==null?null:(_,__){},child:nickname.isEmpty?const Icon(Icons.person_outline):Text(nickname.characters.first.toUpperCase(),style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold))),
     const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(nickname.isNotEmpty?nickname:umaLocalize(c,'Mi cuenta'),maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w800)),
      Text([umaLocalize(c,accountTypeLabel(a.profile)),umaLocalize(c,approval),if(clean(self['city']).isNotEmpty)clean(self['city'])].join(' · '),style:const TextStyle(color:Colors.white)),
     ])),
     IconButton(onPressed:a.busy||a.refreshing||saving?null:refresh,color:Colors.white,tooltip:umaLocalize(c,'Sincronizar cuenta'),icon:const Icon(Icons.sync)),
    ]),
    gap(8),Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
     if(self['edit']==true)FilledButton.tonalIcon(onPressed:a.busy?null:edit,icon:const Icon(Icons.edit_outlined,size:18),label:const UmaLabel('Editar perfil')),
     UmaLabel(a.status,style:const TextStyle(color:Colors.white70,fontSize:13)),
    ]),
    if(a.refreshing||a.busy||saving)const LinearProgressIndicator(),
   ]));
 }
 Future<void> openStudio163(BuildContext c,String path)async{
  if(!current||self['studio']!=true)return;
  if(path=='app'&&defaultTargetPlatform==TargetPlatform.android){
   try{
    if(await launchUrl(Uri.parse('umaestudio://abrir'),mode:LaunchMode.externalApplication))return;
   }catch(_){/* Continue to the authenticated installation page. */}
   if(!c.mounted||!current||self['studio']!=true)return;
  }
  final target=path=='web'?Uri.https(host,'/uma-estudio/'):
   studioCentre171(lang:s.lang,platform:defaultTargetPlatform);
  await openLink(c,target);
 }
 Widget actions(BuildContext c,bool wide){
  final canModerate=member&&(self.isNotEmpty?self['moderate']==true:a.profile['moderation'] is Map);
  final entries=<(String,String,IconData,VoidCallback?)>[
   if(member)('ads','Mis anuncios',Icons.view_list_outlined,()=>showPanel('ads')),
   if(member&&self['studio']==true)('studio','UMA Estudio',Icons.dashboard_outlined,
    ()=>setState(()=>studioExpanded=!studioExpanded)),
   ('publish','Publicar anuncio',Icons.add_circle_outline,()=>go('/publicar/')),
   ('favorites','Favoritos',Icons.favorite_border,()=>showPanel('favorites')),
   if(member)...[
    ('directories','Mis directorios',Icons.storefront_outlined,()=>showPanel('directories')),
    ('transport','Mis servicios de transporte',Icons.directions_bus_outlined,()=>showPanel('transport')),
    ('jobs','Mis publicaciones de empleo',Icons.work_outline,()=>showPanel('jobs')),
    ('requests','Mis solicitudes',Icons.assignment_outlined,()=>showPanel('requests')),
    ('bookings','Mis reservas',Icons.event_available_outlined,()=>showPanel('bookings')),
   ],
   ('community','Mis canales y grupos',Icons.forum_outlined,()=>go('/comunidad-whatsapp/')),
   ('notices','Notificaciones',Icons.notifications_none,()=>go('/notificaciones/')),
   ('plans','Planes y suscripciones',Icons.workspace_premium_outlined,()=>showPanel('plans')),
   if(member)('plan_history','Mis solicitudes de planes',Icons.pending_actions_outlined,()=>go('/mis-solicitudes-planes/')),
   if(canModerate)('admin','Gestionar moderación',Icons.admin_panel_settings_outlined,()=>go('/panel-admin-publicaciones/')),
   ('settings','Configuración',Icons.tune,()=>showPanel('settings')),
   ('security','Seguridad',Icons.shield_outlined,()=>go('/seguridad/')),
   ('help','Ayuda y soporte',Icons.support_agent_outlined,()=>go('/contacto/')),
   if(member)('logout','Cerrar sesión',Icons.logout,a.busy?null:a.signOut),
  ];
  return LayoutBuilder(builder:(context,box){
   final columns=wide||box.maxWidth<292?1:box.maxWidth>=630?3:2;
   return Wrap(spacing:8,runSpacing:8,children:[for(final entry in entries)
    SizedBox(width:(box.maxWidth-(columns-1)*8)/columns,child:Material(
     color:entry.$1=='studio'?_blue:entry.$1==open?green:Theme.of(c).colorScheme.surface,
     shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12),side:const BorderSide(color:Color(0x2908703e))),
     clipBehavior:Clip.antiAlias,child:Column(mainAxisSize:MainAxisSize.min,children:[
      InkWell(key:ValueKey('account-action-${entry.$1}'),onTap:entry.$4,
      child:Container(constraints:const BoxConstraints(minHeight:49),padding:const EdgeInsets.symmetric(horizontal:10,vertical:8),child:Row(children:[
       Icon(entry.$3,color:entry.$1=='studio'||entry.$1==open?Colors.white:entry.$1=='logout'?Theme.of(c).colorScheme.error:green,size:21),const SizedBox(width:8),
       Expanded(child:UmaLabel(entry.$2,style:TextStyle(fontWeight:FontWeight.w600,fontSize:13,color:entry.$1=='studio'||entry.$1==open?Colors.white:null))),
       if(entry.$1=='notices'&&a.notices.any((n)=>n['read']!=true))const Icon(Icons.circle,size:9,color:Colors.orange),
       if(entry.$1=='studio')Icon(studioExpanded?Icons.expand_less:Icons.expand_more,size:17,color:Colors.white),
      ]))),
      if(entry.$1=='studio'&&studioExpanded)
       for(final option in [
         if(defaultTargetPlatform==TargetPlatform.android)('app','Abrir aplicación',Icons.phone_android),
         ('web','Usar versión web',Icons.open_in_new),
         ('downloads','Instalar UMA Studio',Icons.download_outlined),
       ])Material(color:Theme.of(c).colorScheme.surface,child:InkWell(
         key:ValueKey('studio-${option.$1}'),onTap:()=>openStudio163(c,option.$1),
         child:Container(constraints:const BoxConstraints(minHeight:46),padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),
           child:Row(children:[Icon(option.$3,size:19,color:green),const SizedBox(width:8),Expanded(child:UmaLabel(option.$2,style:const TextStyle(fontSize:13)))])))),
     ]))),
   ]);
  });
 }
 Widget favorites()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   heading('Anuncios favoritos'),gap(6),UmaLabel(member?a.favoriteStatus:'En este dispositivo · conecta la cuenta para sincronizar'),
   if(a.favoritePending>0)Text('${a.favoritePending} ${umaLocalize(context,"cambios pendientes")}'),gap(8),
   if(comercio170.compare)compareButton170(context,s),
   ListingGrid(items:s.allListings.where((l)=>s.favorites.contains(l.id)).toList(),onTap:widget.page.detail,s:s),
 ]);
 Widget settings()=>panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  heading('Configuración'),if(isAndroid)const AndroidLockTile159(),SwitchListTile(contentPadding:EdgeInsets.zero,title:const UmaLabel('Modo oscuro'),value:s.dark,onChanged:(_)=>s.theme()),
  OutlinedButton.icon(onPressed:()=>go('/app-almacenamiento/'),icon:const Icon(Icons.storage),label:const UmaLabel('Almacenamiento')),
  gap(10),TextButton(onPressed:()=>go('/privacidad/'),child:const UmaLabel('Privacidad')),
  gap(8),const UmaLabel('Explorar todas las páginas',style:TextStyle(fontWeight:FontWeight.bold)),gap(8),
  TextField(onChanged:(v)=>setState(()=>search=v.trim()),decoration:const InputDecoration(label:UmaLabel('Buscar página'),prefixIcon:Icon(Icons.search))),
  if(search.isNotEmpty)for(final r in s.routes.where((r)=>!RegExp('admin|moderaci|gestion-|editor|permisos|/pos/').hasMatch(txt(r['path']))&&fold('${txt(r['title'])} ${txt(r['path'])}').contains(fold(search))).take(35))
    ListTile(title:UmaLabel(txt(r['title'])),onTap:()=>go(txt(r['path']))),
 ]));
 Widget body(){
  if(open=='favorites'||!member&&open=='ads')return favorites();
  if(open=='settings')return settings();
  if(open=='plans')return panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    _cover163('Planes y suscripciones',Icons.workspace_premium_outlined,'marketing'),
    if(clean(self['plan']).isNotEmpty)...[Text(clean(self['plan'])),UmaLabel(switch(txt(self['plan_state'])){'active'=>'Activo','selected_pending_payment'=>'Pendiente',_=>clean(self['plan_state'])}),gap(8)],
    for(final a in _commercial162)Padding(padding:const EdgeInsets.only(bottom:7),child:FilledButton.icon(onPressed:()=>go(a.$3),icon:Icon(a.$1),label:UmaLabel(a.$2)))]));
  if(!member)return const SizedBox.shrink();
  if(open=='transport')return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   heading('Mis servicios de transporte'),gap(),TransportShortcuts(s:s),gap(),FilledButton.icon(onPressed:()=>go('/vincular-transporte/'),icon:const Icon(Icons.add),label:const UmaLabel('Vincular vehículo o empresa')),
   gap(),FleetPanel(key:ValueKey('account-fleet-${widget.owner}'),s:s),gap(),TransportRequestsPanel(key:ValueKey('account-requests-${widget.owner}'),s:s),
  ]);
  if(open=='requests'||open=='bookings'){
   final rows=mapList(a.profile[open]);
   return panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    heading(open=='requests'?'Mis solicitudes':'Mis reservas'),gap(12),if(rows.isEmpty)const UmaLabel('Sin registros'),
    for(final row in rows)ListTile(title:Text(clean(row['title'])),subtitle:UmaLabel(clean(row['state'])),onTap:validSite(txt(row['url']))?()=>go(Uri.parse(txt(row['url'])).path):null),
   ]));
  }
  return _OwnedRecords(key:ValueKey('$open-$revision'),a:a,listingRevision:a.listingRevision,owner:widget.owner,kind:open,route:go,trash:trash,busy:saving);
 }
 @override Widget build(BuildContext c)=>LayoutBuilder(builder:(c,box){
  final wide=box.maxWidth>=880;
  final content=Material(color:Theme.of(c).colorScheme.surface,borderRadius:BorderRadius.circular(18),child:Padding(
    padding:EdgeInsets.all(wide?12:4),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(!member)...[SessionPanel(s:s,route:go),gap()],
    if(member&&a.pending.isNotEmpty)...[ReceiptPanel(s:s),gap()],
    _guideEntry169(c,s),
    ListTile(key:const ValueKey('account-updates169'),
      leading:const Icon(Icons.system_update_alt,color:green),
      title:Text(_copy169(s.lang,'accountUpdates')),subtitle:Text(_copy169(s.lang,'check')),
      onTap:()=>_openUpdates169(c)),
    if(_standalone173)localUpdateEntry173(s),
    ListTile(key:const ValueKey('account-news171'),leading:const Icon(Icons.auto_awesome_outlined,color:green),
      title:Text(releaseLabel171(s.lang,'news')),onTap:()=>openNews171(c)),
    ListTile(leading:const Icon(Icons.download_outlined,color:green),title:Text(releaseLabel171(s.lang,'downloads')),
      onTap:()=>openLink(c,_publicDownloads171(c))),
    KeyedSubtree(key:anchor,child:body()),
  ])));
  return Container(
   decoration:BoxDecoration(color:const Color(0xff086038),borderRadius:BorderRadius.circular(22)),
   padding:EdgeInsets.all(wide?16:8),
   child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   if(member)profile(c) else const Padding(padding:EdgeInsets.all(10),child:UmaLabel('Mi cuenta',style:TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.w800))),gap(14),
   if(member&&(self['moderate']==true||self.isEmpty&&a.profile['moderation'] is Map)&&txt(obj(a.profile['moderation'])['pending']).isNotEmpty)
    Padding(padding:const EdgeInsets.only(bottom:12),child:Text('${umaLocalize(c,"Pendientes de moderación")} · ${txt(obj(a.profile['moderation'])['pending'])}',style:const TextStyle(color:Colors.white))),
   if(wide)Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
    SizedBox(width:256,child:actions(c,true)),const SizedBox(width:18),Expanded(child:content),
   ])else if(member)...[actions(c,false),gap(),content]else...[content,gap(),actions(c,false)],
  ]));
 });
}

class _OwnedRecords extends StatefulWidget{
 final AccountSession a;
 final String owner,kind;
 final bool busy;
 final int listingRevision;
 final void Function(String) route,trash;
 const _OwnedRecords({super.key,required this.a,required this.listingRevision,required this.kind,required this.owner,required this.route,required this.trash,required this.busy});
 @override State<_OwnedRecords> createState()=>_OwnedRecordsState();
}
class _OwnedRecordsState extends State<_OwnedRecords>{
 String filter='';
 int page=1,request=0;
 final history=<int>[];
 late Future<Obj> data=read();
 @override void didUpdateWidget(covariant _OwnedRecords oldWidget){
  super.didUpdateWidget(oldWidget);
  if(widget.kind!='directories'&&oldWidget.listingRevision!=widget.listingRevision)data=read();
 }
 Future<Obj> read()async{
  final generation=++request,start=page,kind=widget.kind,owner=widget.owner,target=filter;
  // Scan bounded batches only when a sparse filter would otherwise return a false empty page.
  for(int p=start;p<start+4;p++){
   final r=await widget.a.call('GET','$_selfApi/dashboard',query:{'kind':kind,'page':'$p'});
   if(!mounted||generation!=request||!accountReceiptFor(r,owner)||r['page']!=p||r['kind']!=kind||r['items'] is! List)throw const FormatException('Cuenta no válida');
   final matches=objs(r['items']).where((row)=>target.isEmpty||target==accountListingState(row['state'])).toList();
   if(matches.isNotEmpty||r['more']!=true||p==start+3||p>=1000)return {...r,'items':matches,'start':start,'filter':target,'more':p<1000&&r['more']==true};
  }
  throw const FormatException('Cuenta no válida');
 }
 void reload()=>setState((){data=read();});
 void select(String next)=>setState((){filter=next;page=1;history.clear();data=read();});
 @override Widget build(BuildContext c)=>FutureBuilder<Obj>(future:data,builder:(c,snap){
  if(!widget.a.connected||txt(widget.a.profile['id'])!=widget.owner)return const SizedBox.shrink();
  final ads=widget.kind=='ads',jobs=widget.kind=='jobs';
  final loaded=snap.connectionState==ConnectionState.done&&snap.hasData&&snap.data?['start']==page&&snap.data?['filter']==filter;
  final visible=loaded?objs(snap.data?['items']):ads&&page==1&&widget.listingRevision==0&&snap.hasError?objs(widget.a.profile['listings']).where((row)=>filter.isEmpty||filter==accountListingState(row['state'])).toList():<Obj>[];
  return panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   heading(ads?'Mis anuncios':jobs?'Mis publicaciones de empleo':'Mis directorios',trailing:IconButton(onPressed:()=>reload(),icon:const Icon(Icons.refresh),tooltip:umaLocalize(c,'Actualizar'))),
   if(!ads)Wrap(spacing:8,children:[
    FilledButton(onPressed:()=>widget.route(jobs?'/publicar-empleo/':'/crear-directorio/'),child:UmaLabel(jobs?'Publicar empleo':'Crear mi directorio')),
    if(jobs)TextButton(onPressed:()=>widget.route('/mi-perfil-talento/'),child:const UmaLabel('Mi perfil profesional')),
   ]),
   if(ads)Wrap(spacing:6,runSpacing:4,children:[for(final e in _statusFilters.entries)ChoiceChip(label:UmaLabel(e.value),selected:filter==e.key,onSelected:(_)=>select(e.key))]),
   gap(12),
   if(snap.connectionState!=ConnectionState.done)const LinearProgressIndicator(),
   if(snap.hasError)const UmaLabel('No se pudieron cargar todos los datos.'),
   if(visible.isEmpty&&loaded&&snap.data?['more']!=true&&history.isEmpty)const UmaLabel('Sin registros'),
   if(visible.isEmpty&&loaded&&(snap.data?['more']==true||history.isNotEmpty))Text('${umaLocalize(c,_statusFilters[filter]??"Mis anuncios")} · $page–${snap.data?["page"]} · 0'),
   for(final row in visible)record(c,row),
   Wrap(spacing:12,children:[
    if(history.isNotEmpty)OutlinedButton(onPressed:(){page=history.removeLast();reload();},child:const UmaLabel('Anterior')),
    if(loaded&&snap.data?['more']==true)OutlinedButton(onPressed:(){history.add(page);page=(snap.data!['page'] as int)+1;reload();},child:const UmaLabel('Siguiente')),
   ]),
  ]));
 });
 Widget record(BuildContext c,Obj item){
  final id=txt(item['id']),state=accountListingState(item['state']);
  final valid=validRecordId(id)&&widget.kind!='directories';
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   const Divider(),gap(6),Text(clean(item['title']),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w700)),
   Wrap(crossAxisAlignment:WrapCrossAlignment.center,spacing:9,children:[
    UmaLabel(_stateTitles[state]??clean(item['state'])),
    if(valid&&state=='publish')TextButton(onPressed:()=>widget.route('/anuncios/?id=$id'),child:const UmaLabel('Ver anuncio')),
    if(valid&&item['edit']==true)IconButton(tooltip:umaLocalize(c,'Editar anuncio'),icon:const Icon(Icons.edit_outlined),onPressed:()=>widget.route('/editar-anuncio/?id=$id')),
    if(valid&&item['trash']==true)IconButton(tooltip:umaLocalize(c,'Eliminar mi anuncio'),icon:const Icon(Icons.delete_outline),onPressed:widget.busy?null:()=>widget.trash(id)),
   ]),
   if(clean(item['reason']).isNotEmpty)Text(clean(item['reason'])),
  ]);
 }
}

class _SelfEditor extends StatefulWidget{
 final String owner;
 final AccountSession a;
 final Obj initial;
 const _SelfEditor({required this.owner,required this.a,required this.initial});
 @override State<_SelfEditor> createState()=>_SelfEditorState();
}
class _SelfEditorState extends State<_SelfEditor>{
 late final name=TextEditingController(text:txt(widget.initial['name']));
 late final city=TextEditingController(text:txt(widget.initial['city']));
 bool busy=false;
 String status='';
 bool get active=>widget.a.connected&&txt(widget.a.profile['id'])==widget.owner;
 late MemoryImage? preview=profilePhoto159(widget.initial['photo']);
 String? updatePhoto;
 @override void dispose(){preview?.evict();name.dispose();city.dispose();super.dispose();}
 void changePreview(String value){
  preview?.evict();
  setState((){updatePhoto=value;preview=profilePhoto159(value);});
 }
 Future<void> pick()async{
  if(!active||busy)return;
  setState((){busy=true;status='';});
  try{
   final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['jpg','jpeg','png','webp'],allowMultiple:false,withData:true);
   if(!mounted||!active||result==null||result.files.isEmpty)return;
   final data=await accountThumbnail159(result.files.single);
   if(mounted&&active)changePreview(data);
  }catch(_){if(mounted)setState(()=>status='Selecciona una imagen JPG, PNG o WebP de hasta 8 MB.');}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> save()async{
  if(!active||busy)return;
  final issue=accountDisplayName(name.text);
  if(issue!=null){setState(()=>status=issue);return;}
  setState((){busy=true;status='';});
  try{
   final r=await widget.a.call('POST','$_selfApi/profile',body:{'revision':widget.initial['revision'],'name':name.text.trim(),'city':city.text.trim(),
    if(updatePhoto!=null)...{'photo':updatePhoto,'photo_revision':widget.initial['photo_revision']}});
   if(!mounted||!active)return;
   if(!accountReceiptFor(r,widget.owner)||r['name']!=name.text.trim()||r['city']!=city.text.trim())throw const FormatException('Datos no confirmados');
   if(updatePhoto!=null&&(r['photo'] is! String||r['photo_revision'] is! String||
    (updatePhoto!.isEmpty?r['photo']!='':profilePhoto159(r['photo'])==null)))throw const FormatException('Fotografía no confirmada');
   Navigator.of(context).pop(r);
  }catch(e){if(mounted)setState((){busy=false;status=e is ApiFailure&&e.status==409?'El perfil cambió. Actualiza antes de guardar.':'No se pudo actualizar el perfil.';});}
 }
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:widget.a,builder:(c,_)=>AlertDialog(
  scrollable:true,title:const UmaLabel('Editar perfil'),
  content:active?SizedBox(width:410,child:Column(mainAxisSize:MainAxisSize.min,children:[
   if(widget.initial['photo_edit']==true||preview!=null)...[
    CircleAvatar(radius:42,backgroundColor:mint,foregroundImage:preview,onForegroundImageError:preview==null?null:(_,__){},child:const Icon(Icons.person_outline,size:38,color:green)),
    gap(8),Wrap(alignment:WrapAlignment.center,children:[
     if(widget.initial['photo_edit']==true)OutlinedButton.icon(key:const ValueKey('select-profile-photo'),onPressed:busy?null:pick,icon:const Icon(Icons.add_a_photo_outlined),label:const UmaLabel('Fotografía')),
     if(preview!=null)IconButton(key:const ValueKey('remove-profile-photo'),onPressed:busy?null:()=>changePreview(''),icon:const Icon(Icons.delete_outline),tooltip:umaLocalize(c,'Quitar imagen')),
    ]),gap(8),
   ],
   const UmaLabel('Las modificaciones afectan a tu perfil público.'),gap(),
   TextField(controller:name,enabled:!busy,maxLength:80,decoration:const InputDecoration(label:UmaLabel('Nombre público'))),
   TextField(controller:city,enabled:!busy,maxLength:80,decoration:const InputDecoration(label:UmaLabel('Ciudad'))),
   if(busy)const LinearProgressIndicator(),
   if(status.isNotEmpty)UmaLabel(status),
  ])):const UmaLabel('Sesión cerrada'),
  actions:[
   TextButton(onPressed:busy?null:()=>Navigator.pop(c),child:const UmaLabel('Cancelar')),
   if(active)FilledButton(onPressed:busy?null:save,child:const UmaLabel('Guardar cambios')),
  ],
 ));
}
