part of 'main.dart';

const plansCatalog162='/wp-json/uma-flutter/v1/plan-catalog';
const plansMine162='/wp-json/uma-flutter/v1/plan-requests';
const plansReview162='/wp-json/uma-flutter/v1/plan-review';
const _plansPages162={
 '/planes/':'advertising','/planes-publicacion/':'publication','/planes-publicidad/':'advertising',
 '/planes-de-pago/':'publication','/espacios-publicitarios/':'advertising','/tarifas-comerciales/':'advertising',
 '/solicitud-publicidad/':'advertising','/solicitar-publicidad/':'advertising',
 '/mis-solicitudes-planes/':'mine','/planes-pendientes/':'review',
};
bool isPlansRoute162(String path)=>_plansPages162.containsKey(path);
String plansTab162(String path){
 final uri=Uri.tryParse(path);
 final initial=_plansPages162[uri?.path]??'publication';
 if(initial=='mine'||initial=='review')return initial;
 return switch(uri?.queryParameters['familia']){
  'articulos'||'inmo_vehiculos'||'local'||'ilimitado_publicacion'=>'publication',
  'publicidad'||'ilimitado_publicidad'=>'advertising',_=>initial,
 };
}
const _planStatuses162={
 'pending':'Pendiente','active':'Activo','rejected':'Rechazado','cancelled':'Cancelada',
 'deactivated':'Desactivado','expired':'Caducado','approved':'Aprobado','blocked':'Bloqueado','reactivated':'Reactivado',
};
String _planPrice162(Obj p){
 final n=txt(p['price']).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'),(m)=>'${m[1]}.');
 return '$n ${txt(p['currency'])}';
}
String _planTime162(Obj p){
 int read(String key)=>int.tryParse(txt(p[key]))??0;
 final days=read('duration_days'),web=read('web_days'),campaign=read('campaign_days');
 String duration(int n)=>n==1?'1 día':'$n días';
 return [if(days>0)duration(days),if(web>0&&(days!=web||campaign>0))'Web · ${duration(web)}',
  if(campaign>0)'Campaña · ${duration(campaign)}'].join(' / ');
}
bool validCatalogPlan162(Obj p)=>clean(p['name']).isNotEmpty&&
 ['publication','advertising'].contains(p['type'])&&p['price'] is int&&(p['price'] as int)>=0&&
 txt(p['currency']).isNotEmpty&&txt(p['id']).isNotEmpty&&txt(p['family']).isNotEmpty&&txt(p['terms']).isNotEmpty;
bool validPlanReceipt162(Obj result,{required String plan,required String state,int? id}){
 final row=obj(result['item']);
 return result['success']==true&&row['id'] is int&&(row['id'] as int)>0&&(id==null||row['id']==id)&&
  plan.isNotEmpty&&row['plan_id']==plan&&_planStatuses162.containsKey(state)&&row['status']==state;
}
String _planError162(Object error,{bool write=false}){
 if(error is ApiFailure){
  switch(error.status){
   case 401:return 'Vuelve a iniciar sesión para continuar.';
   case 403:return 'Tu cuenta no tiene permiso para esta operación.';
   case 409:return 'Puede haber una solicitud pendiente, un plan activo o un cambio de tarifa. Revisa tus solicitudes y actualiza el catálogo.';
   case 422:return 'Revisa los datos de contacto y los campos obligatorios.';
   case 429:return 'Espera unos minutos antes de volver a intentarlo.';
  }
 }
 return write?'No se confirmó la operación. Comprueba las solicitudes antes de repetirla.'
  :'No se pudieron cargar los datos. Comprueba tu conexión y vuelve a intentarlo.';
}
String _plansIdentity162(AccountSession a)=>a.connected&&validRecordId(txt(a.profile['id']))?'${a.sessionRevision}:${a.profile['id']}':'';

Widget _planCover163(String kind)=>switch(kind){
 'advertising'=>_cover163('Publicidad en UMA',Icons.campaign_outlined,'marketing'),
 'mine'=>_cover163('Mis solicitudes de planes',Icons.pending_actions_outlined,'insurance'),
 'review'=>_cover163('Solicitudes de planes',Icons.fact_check_outlined,'bank'),
 _=>_cover163('Publicar anuncios',Icons.article_outlined,'publish'),
};

class Plans162 extends StatefulWidget{
 final UmaStore s;
 final String path;
 final void Function(String) route;
 const Plans162({super.key,required this.s,required this.path,required this.route});
 @override State<Plans162> createState()=>_Plans162State();
}
class _Plans162State extends State<Plans162>{
 late String tab,family,identity;
 AccountSession get account=>widget.s.account;
 bool get privateTab=>tab=='mine'||tab=='review';
 String get owner=>_plansIdentity162(account);
 List<Obj> catalog=[],requests=[];
 final scroll=ScrollController();
 int page=1,serial=0;
 bool next=false,loading=false,review=false,history=false,writing=false;
 String error='',message='';
 @override void initState(){
  super.initState();tab=plansTab162(widget.path);
  family=Uri.tryParse(widget.path)?.queryParameters['familia']??'';
  identity=owner;account.addListener(sessionChanged);unawaited(load());
 }
 @override void dispose(){account.removeListener(sessionChanged);scroll.dispose();super.dispose();}
 void sessionChanged(){
  if(!mounted||identity==owner)return;
  identity=owner;requests=[];review=false;history=false;writing=false;page=1;message='';
  if(tab=='review')tab='mine';
  unawaited(load());
 }
 void top(){if(scroll.hasClients)scroll.jumpTo(0);}
 void select(String to,{String notice=''}){
  if(writing)return;
  tab=to;page=1;family='';history=false;message=notice;top();unawaited(load());
 }
 Future<void> load()async{
  if(writing)return;
  final key=++serial,user=owner,reviewing=tab=='review',requestedPage=page;
  setState((){loading=true;error='';requests=[];next=false;if(!privateTab)catalog=[];});
  try{
   if(privateTab){
    if(owner.isEmpty)return;
    final r=await account.call('GET',reviewing?plansReview162:plansMine162,
     query:{'page':'$requestedPage',if(reviewing)'status':history?'all':'pending'});
    if(!mounted||key!=serial||user!=owner)return;
    if(r['success']!=true||r['items'] is! List||r['page']!=requestedPage||r['has_next'] is! bool)throw const FormatException();
    if(reviewing&&r['can_review']!=true)throw const ApiFailure(403);
    requests=objs(r['items']);review=r['can_review']==true;next=r['has_next']==true;
   }else{
    final r=await widget.s.api.get(plansCatalog162);
    if(!mounted||key!=serial)return;
    if(r['success']!=true||r['items'] is! List)throw const FormatException();
    catalog=objs(r['items']);
    if(catalog.any((p)=>!validCatalogPlan162(p)))throw const FormatException();
    if(!catalog.any((p)=>p['type']==tab&&p['family']==family))family='';
   }
  }catch(e){
   if(!mounted||key!=serial)return;
   if(reviewing&&e is ApiFailure&&e.status==403)review=false;
   error=_planError162(e);
  }finally{if(mounted&&key==serial)setState(()=>loading=false);}
 }
 Future<void> apply(Obj plan)async{
  final receipt=await Navigator.of(context).push<Obj>(MaterialPageRoute(
   builder:(_)=>_PlanRequest162(s:widget.s,plan:plan,route:widget.route)));
  if(!mounted||receipt==null||owner.isEmpty||receipt['owner']!=owner)return;
  final item=obj(receipt['item']);
  final label=receipt['duplicate']==true?'Solicitud ya registrada':'Solicitud recibida';
  select('mine',notice:'$label · #${item['id']} · ${_planStatuses162[item['status']]}');
 }
 Future<void> change(Obj row,String action)async{
  final manager=tab=='review',user=owner,id=int.tryParse(txt(row['id']));
  if(writing||user.isEmpty||row['status']!='pending'||id==null||id<=0)return;
  if(manager&&(!review||!_canReview162(row,action)))return;
  if(!manager&&!_canWithdraw162(row))return;
  const actions={'activate':'Activar plan','reject':'Rechazar solicitud','cancel':'Retirar solicitud'};
  const results={'activate':'active','reject':'rejected','cancel':'cancelled'};
  if(!actions.containsKey(action)||manager==(action=='cancel'))return;
  final activating=action=='activate',rejecting=action=='reject';
  String note='';
  bool checked=false;
  final yes=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,update)=>AlertDialog(
   title:UmaLabel(actions[action]!),scrollable:true,
   content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('#$id · ${clean(row['name'])}'),Text(_planPrice162(row)),gap(),
    if(activating)CheckboxListTile(contentPadding:EdgeInsets.zero,value:checked,
     onChanged:(v)=>update(()=>checked=v==true),title:const UmaLabel('He comprobado el pago y los datos de esta solicitud.'))
    else if(rejecting)TextField(maxLength:500,maxLines:3,decoration:const InputDecoration(label:UmaLabel('Motivo del rechazo *')),
      onChanged:(v)=>update(()=>note=v.trim()))
    else const UmaLabel('Esta solicitud dejará de estar pendiente.'),
   ]),
   actions:[
    TextButton(onPressed:()=>Navigator.pop(c,false),child:const UmaLabel('Cancelar')),
    FilledButton(onPressed:(activating&&!checked)||(rejecting&&note.isEmpty)?null:()=>Navigator.pop(c,true),
     child:UmaLabel(actions[action]!)),
   ],
  )));
  if(!mounted||yes!=true||user!=owner||writing)return;
  setState((){writing=true;message='';});
  try{
   final result=await account.call('POST',manager?plansReview162:plansMine162,body:{
    'id':id,'action':action,'confirmed':true,if(manager)'revision':row['revision'],
    if(activating)'verified':true,if(rejecting)'note':note,
   });
   if(!mounted||user!=owner)return;
   if(!validPlanReceipt162(result,plan:txt(row['plan_id']),state:results[action]!,id:id))throw const FormatException();
   message='Solicitud #$id · ${_planStatuses162[results[action]]}';
   if(page>1&&requests.length==1)page--;
  }catch(e){
   if(!mounted||user!=owner)return;
   message=_planError162(e,write:true);
  }finally{
   if(mounted&&user==owner){writing=false;top();await load();}
  }
 }
 Widget planCard(Obj p){
  final benefits=p['features'] is List?(p['features'] as List).map(clean).where((t)=>t.isNotEmpty):const <String>[];
  final period=_planTime162(p);
  return panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Text(clean(p['group']),style:Theme.of(context).textTheme.labelLarge),
   gap(6),Text(clean(p['name']),style:const TextStyle(fontWeight:FontWeight.w700,fontSize:19)),
   gap(6),Text(_planPrice162(p),style:TextStyle(color:Theme.of(context).colorScheme.primary,fontSize:23,fontWeight:FontWeight.w800)),
   if(period.isNotEmpty)Text(period),if(benefits.isNotEmpty)gap(8),
   for(final line in benefits)Padding(padding:const EdgeInsets.only(bottom:4),child:Row(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
     const Icon(Icons.check_rounded,size:18,color:green),const SizedBox(width:6),Expanded(child:Text(line)),
   ])),
   gap(12),FilledButton(key:ValueKey('apply-${p['id']}'),onPressed:()=>apply(p),child:const UmaLabel('Solicitar plan')),
  ]));
 }
 Widget requestCard(Obj row){
  final manager=tab=='review',period=_planTime162(row);
  return Padding(padding:const EdgeInsets.only(bottom:12),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Wrap(alignment:WrapAlignment.spaceBetween,spacing:8,runSpacing:6,children:[
    Text('#${row['id']} · ${clean(row['created_at'])}'),
    UmaLabel(_planStatuses162[row['status']]??'En revisión',style:const TextStyle(fontWeight:FontWeight.w700)),
   ]),
   gap(8),Text(clean(row['name']),style:const TextStyle(fontSize:18,fontWeight:FontWeight.w700)),
   Text([_planPrice162(row),if(period.isNotEmpty)period].join(' · ')),
   if(txt(row['expires_at']).isNotEmpty)Text('Vencimiento · ${clean(row['expires_at'])}'),
   for(final k in [if(manager)...['full_name','email','phone'],'business','campaign_title','notes'])
    if(clean(row[k]).isNotEmpty)Padding(padding:const EdgeInsets.only(top:5),child:SelectableText(clean(row[k]))),
   if(clean(row['reason']).isNotEmpty)Text('Motivo · ${clean(row['reason'])}'),
   if(manager&&row['proof']==true)const UmaLabel('Comprobante registrado. Compruébalo antes de activar el plan.'),
   if(row['status']=='pending')...[
    gap(10),Wrap(spacing:8,runSpacing:8,children:[
     if(manager)...[
      if(_canReview162(row,'activate'))FilledButton(onPressed:writing?null:()=>change(row,'activate'),child:const UmaLabel('Activar plan')),
      if(_canReview162(row,'reject'))OutlinedButton(onPressed:writing?null:()=>change(row,'reject'),child:const UmaLabel('Rechazar solicitud')),
     ]else if(_canWithdraw162(row))OutlinedButton(onPressed:writing?null:()=>change(row,'cancel'),child:const UmaLabel('Retirar solicitud'))
     else const UmaLabel('Contacta con UMA para modificar esta solicitud.'),
    ]),
   ],
  ])));
 }
 Widget catalogView(){
  final rows=catalog.where((p)=>p['type']==tab);
  final groups={for(final p in rows)txt(p['family']):clean(p['group'])};
  final visible=rows.where((p)=>family.isEmpty||p['family']==family);
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   if(groups.length>1)...[
    DropdownButtonFormField<String>(
     key:ValueKey('family-$tab-$family'),initialValue:family,isExpanded:true,
     decoration:const InputDecoration(label:UmaLabel('Tipo de plan')),
     items:[const DropdownMenuItem(value:'',child:UmaLabel('Todos')),
      for(final e in groups.entries)DropdownMenuItem(value:e.key,child:Text(e.value,overflow:TextOverflow.ellipsis))],
     onChanged:(v)=>setState(()=>family=v??''),
    ),gap(14),
   ],
   if(visible.isEmpty)empty('No hay planes disponibles en esta sección.')
   else LayoutBuilder(builder:(c,box){
    final n=box.maxWidth>=930?3:box.maxWidth>=600?2:1;
    return Wrap(spacing:12,runSpacing:12,children:[
     for(final p in visible)SizedBox(width:(box.maxWidth-12*(n-1))/n,child:planCard(p)),
    ]);
   }),
  ]);
 }
 @override Widget build(BuildContext c){
  final tabs={'publication':'Planes de publicación','advertising':'Planes de publicidad',
   'mine':'Mis solicitudes',if(review)'review':'Revisar solicitudes'};
  return Scaffold(
   appBar:AppBar(title:const UmaLabel('Planes y suscripciones'),actions:[
    IconButton(tooltip:umaLocalize(c,'Actualizar'),onPressed:loading||writing?null:()=>load(),icon:const Icon(Icons.refresh)),
   ]),
   body:SafeArea(child:Align(alignment:Alignment.topCenter,child:ConstrainedBox(
    constraints:const BoxConstraints(maxWidth:1180),child:RefreshIndicator(onRefresh:load,child:ListView(
     controller:scroll,physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(14),
     children:[
      _planCover163(tab),
      Wrap(spacing:8,runSpacing:4,children:[
       for(final e in tabs.entries)ChoiceChip(label:UmaLabel(e.value),selected:e.key==tab,
        showCheckmark:false,onSelected:writing?null:(_)=>select(e.key)),
      ]),gap(12),
      if(message.isNotEmpty)...[Semantics(liveRegion:true,child:panel(UmaLabel(message))),gap(12)],
      if(loading||writing)const LinearProgressIndicator(),
      if(privateTab&&owner.isEmpty)...[
       const UmaLabel('Inicia sesión para gestionar tus solicitudes.'),gap(),SessionPanel(s:widget.s,route:widget.route),
      ]else if(error.isNotEmpty)...[
       empty(error,icon:Icons.info_outline),gap(8),OutlinedButton(onPressed:()=>load(),child:const UmaLabel('Reintentar')),
      ]else if(!loading&&!privateTab)catalogView()
      else if(!loading&&privateTab)...[
       if(tab=='review'&&review)...[
        SwitchListTile(title:const UmaLabel('Incluir solicitudes resueltas'),value:history,
         onChanged:writing?null:(v){history=v;page=1;unawaited(load());}),gap(8),
       ],
       if(requests.isEmpty)empty(tab=='review'&&!history?'No hay solicitudes pendientes.':'No hay solicitudes.'),
       for(final row in requests)requestCard(row),
       if(page>1||next)Wrap(alignment:WrapAlignment.spaceBetween,children:[
        if(page>1)TextButton(onPressed:writing?null:(){page--;top();unawaited(load());},child:const UmaLabel('Anterior')),
        if(next)TextButton(onPressed:writing?null:(){page++;top();unawaited(load());},child:const UmaLabel('Siguiente')),
       ]),
      ],
      if(!privateTab&&!loading)...[gap(14),const ContactStrip157()],
     ],
    ))))),
  );
 }
}
bool _canReview162(Obj row,String action)=>row['own']==false&&row['status']=='pending'&&
 txt(row['revision']).isNotEmpty&&row['actions'] is List&&(row['actions'] as List).contains(action);
bool _canWithdraw162(Obj row)=>row['own']==true&&row['status']=='pending'&&
 row['proof']!=true&&row['can_cancel']==true;

class _PlanRequest162 extends StatelessWidget{
 final UmaStore s;
 final Obj plan;
 final void Function(String) route;
 const _PlanRequest162({required this.s,required this.plan,required this.route});
 @override Widget build(BuildContext c)=>Scaffold(
  appBar:AppBar(title:const UmaLabel('Solicitar plan')),
  body:SafeArea(child:Align(alignment:Alignment.topCenter,child:ConstrainedBox(
   constraints:const BoxConstraints(maxWidth:640),
   child:ListenableBuilder(listenable:s.account,builder:(c,_){
    final user=_plansIdentity162(s.account);
    if(user.isEmpty)return ListView(padding:const EdgeInsets.all(16),children:[
     _planCover163(txt(plan['type'])),
     heading(clean(plan['name'])),gap(8),Text(_planPrice162(plan)),gap(),
     const UmaLabel('Inicia sesión para solicitar el plan.'),gap(),SessionPanel(s:s,route:route),
    ]);
    return _PlanForm162(key:ValueKey(user),s:s,plan:plan,owner:user);
   }),
  ))),
 );
}

class _PlanForm162 extends StatefulWidget{
 final UmaStore s;
 final Obj plan;
 final String owner;
 const _PlanForm162({super.key,required this.s,required this.plan,required this.owner});
 @override State<_PlanForm162> createState()=>_PlanForm162State();
}
class _PlanForm162State extends State<_PlanForm162>{
 final form=GlobalKey<FormState>();
 final data=<String,String>{};
 final uuid=uuid4();
 String error='';
 bool busy=false;
 bool get advertising=>widget.plan['type']=='advertising';
 Future<void> send()async{
  final a=widget.s.account,p=widget.plan;
  if(busy||!form.currentState!.validate()||widget.owner!=_plansIdentity162(a))return;
  form.currentState!.save();
  setState((){busy=true;error='';});
  try{
   final r=await a.call('POST',plansMine162,body:{
    'plan_id':p['id'],'terms':p['terms'],'request_id':uuid,...data,
   });
   if(!mounted||widget.owner!=_plansIdentity162(a))return;
   if(!validPlanReceipt162(r,plan:txt(p['id']),state:'pending'))throw const FormatException();
   Navigator.pop(context,<String,dynamic>{...r,'owner':widget.owner});
  }catch(e){
   if(mounted)setState((){
    busy=false;
    error=e is ApiFailure&&e.status==403?'Solicita el plan desde una cuenta de cliente o suscriptor.':_planError162(e,write:true);
   });
  }
 }
 Widget field(String id,String label,int limit,{bool mandatory=false,String initial='',int lines=1}){
  final phone=id=='phone';
  return Padding(padding:const EdgeInsets.only(bottom:10),child:TextFormField(
   key:ValueKey('plan-$id'),enabled:!busy,initialValue:initial,
   keyboardType:phone?TextInputType.phone:lines>1?TextInputType.multiline:TextInputType.text,
   maxLength:limit,maxLines:lines,decoration:InputDecoration(label:UmaLabel(mandatory?'$label *':label)),
   validator:(raw){
    final v=raw?.trim()??'';
    if(mandatory&&v.isEmpty)return umaLocalize(context,'Campo obligatorio');
    if(phone&&!validAccountPhone(v))return umaLocalize(context,'Teléfono no válido');
    return null;
   },
   onSaved:(v)=>data[id]=v?.trim()??'',
  ));
 }
 @override Widget build(BuildContext c){
  final p=widget.plan,phone=txt(widget.s.account.profile['phone']);
  return Form(key:form,child:SingleChildScrollView(padding:const EdgeInsets.all(16),child:Column(
   crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    _planCover163(txt(p['type'])),
    heading(clean(p['name'])),gap(4),
    Text([_planPrice162(p),if(_planTime162(p).isNotEmpty)_planTime162(p)].join(' · ')),
    gap(),field('phone','Teléfono de contacto',24,mandatory:true,initial:validAccountPhone(phone)?phone:''),
    if(advertising)field('campaign_title','Título de la campaña',120,mandatory:true),
    field('business','Nombre del negocio',100),field('notes','Información adicional',800,lines:3),
    const UmaLabel('La solicitud quedará pendiente de revisión. El envío no genera ningún cobro.'),
    if(error.isNotEmpty)...[gap(8),Semantics(liveRegion:true,child:UmaLabel(error,style:TextStyle(color:Theme.of(c).colorScheme.error)))],
    gap(12),FilledButton(key:const ValueKey('submit-plan'),onPressed:busy?null:send,
     child:busy?const SizedBox.square(dimension:20,child:CircularProgressIndicator(strokeWidth:2)):const UmaLabel('Enviar solicitud')),
   ],
  )));
 }
}
