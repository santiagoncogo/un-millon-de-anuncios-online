part of 'main.dart';

// Admission is based on the separate, moderated /transport/services source.
// A matching title or commercial car category never grants provider status.
const mobilityRadii = <double>[.1,.25,.5,1,2,3,5];
const _mobilityStatuses = ['Disponible','Ocupado','Fuera de servicio','Desconectado'];
const _mobilityTypes = <String,String>{
 '':'Todos','taxi':'Taxi','bus':'Autobús','minibus':'Minibús','moving':'Mudanzas',
 'cargo':'Mercancías','truck':'Camión','rental':'Alquiler','company':'Empresa','event':'Eventos','other':'Otros servicios',
};
const _subTypes = <String,List<String>>{
 'taxi':['Taxi','Conductor particular'],'bus':['Autobús','Minibús','Transporte interurbano'],
 'cargo':['Camión','Transporte de mercancías','Reparto de paquetes','Transporte comercial'],'moving':['Mudanzas','Camioneta'],
 'other':['Empresa de transporte','Alquiler de vehículo','Otros servicios'],'event':['Transporte para eventos'],
};
String _mobilityKey(String input){
 final x=fold(input);
 if(_mobilityTypes.containsKey(x))return x;
 if(x.contains('minibus'))return 'minibus';
 if(x.contains('taxi'))return 'taxi';
 if(x.contains('autobus'))return 'bus';
 if(x.contains('mudanza')||x.contains('camioneta'))return 'moving';
 if(x.contains('camion'))return 'truck';
 if(x.contains('mercanc'))return 'cargo';
 if(x.contains('alquiler'))return 'rental';
 if(x.contains('empresa'))return 'company';
 if(x.contains('evento'))return 'event';
 return 'other';
}
String serviceRequestCategory(Listing l){
 for(final term in l.categories){
  final slug=txt(term['slug']);
  if(_TransportRequestPageState.types.containsKey(slug))return slug;
 }
 final label=clean(l.raw['service_kind']);
 final kind=label.isEmpty?l.category:label;
 return kind.isEmpty?'other':mobilityRequestCategory(kind);
}
String _fleetId(Obj row)=>txt(row['transport_id']??row['id']);
List<Obj> uniqueFleet(Iterable<Obj> registered,Iterable<Obj> remote){
 final rows=<String,Obj>{};
 for(final r in remote){
  final id=_fleetId(r);
  if(validRecordId(id))rows[id]={...r,'id':id,'from_registration':false};
 }
 for(final r in registered){
  final id=txt(r['id']);
  if(validRecordId(id)&&r['status']=='publish')rows.putIfAbsent(id,()=>{...r,'id':id,'from_registration':true});
 }
 return rows.values.toList();
}
String fleetSummary159(Iterable<Obj> own, Iterable<Obj> fleet, int proposals) {
 final vehicles=uniqueFleet(own,fleet).length;
 return 'Datos de transporte sincronizados · $vehicles ${vehicles==1?'vehículo':'vehículos'} · $proposals ${proposals==1?'propuesta':'propuestas'}';
}
String mobilityRequestCategory(String kind){
 final key=_mobilityKey(kind);
 return switch(key){'minibus'=>'bus','truck'=>'cargo','company'||'rental'=>'other',''=>'taxi',_=>key};
}
bool providerMatches(Listing l,{String kind='',String from='',String to='',String province='',String city='',int people=1,bool available=false}){
 if(!l.transportService||!l.live||!validRecordId(l.id))return false;
 final seats=int.tryParse(txt(l.raw['seats']))??0;
 if(seats>0&&seats<people)return false;
 if(available&&fold(clean(l.raw['availability']))!='disponible')return false;
 final types=<String>{for(final term in l.categories)_mobilityKey(txt(term['slug']??term['name']))};
 if(clean(l.raw['service_kind']).isNotEmpty)types.add(_mobilityKey(clean(l.raw['service_kind'])));
 if(l.raw['company_linked']==true)types.add('company');
 if(kind.isNotEmpty&&!types.contains(_mobilityKey(kind)))return false;
 final zone=fold([l.city,l.location['province'],l.location['municipality'],l.raw['service_zone']].map(clean).join(' '));
 if(!zone.contains(fold(province.trim()))||!zone.contains(fold(city.trim())))return false;
 return transportMatches(l,'',from.trim(),to.trim());
}
bool _geoPoint(double? lat,double? lon)=>lat!=null&&lon!=null&&lat.isFinite&&lon.isFinite&&lat.abs()<=90&&lon.abs()<=180&&(lat!=0||lon!=0);

List<Obj> nearbyProviders(List<Obj> rows,Iterable<Listing> providers,double lat,double lon,double km,{DateTime? now}){
 if(!_geoPoint(lat,lon)||!mobilityRadii.contains(km))return [];
 final nowSec=(now??DateTime.now()).millisecondsSinceEpoch~/1000;
 final byId={for(final l in providers)if(providerMatches(l,available:true))l.id:l};
 final results=<String,Obj>{};
 // Resolve duplicates before evaluating radius: an older point inside the
 // radius must not revive a vehicle that has since moved away.
 final recent=<String,Obj>{};
 for(final row in rows){
  final id=txt(row['id']),seen=int.tryParse(txt(row['seen']));
  if(!byId.containsKey(id)||seen==null||seen>nowSec+5||seen<=nowSec-120)continue;
  if((int.tryParse(txt(recent[id]?['seen']))??0)<seen)recent[id]=row;
 }
 for(final row in recent.values){
  final id=txt(row['id']),seen=int.parse(txt(row['seen']));
  if(row.containsKey('availability')&&fold(clean(row['availability']))!='disponible')continue;
  final a=double.tryParse(txt(row['latitude']??row['lat'])),b=double.tryParse(txt(row['longitude']??row['lng']));
  if(!_geoPoint(a,b))continue;
  final distance=Geolocator.distanceBetween(lat,lon,a!,b!);
  if(!distance.isFinite||distance>km*1000)continue;
  results[id]={'id':id,'latitude':a,'longitude':b,'metres':distance,'updated':clean(row['updated']),'seen':seen};
 }
 return results.values.toList()..sort((a,b)=>(a['metres'] as double).compareTo(b['metres'] as double));
}
const mobilityActions159 = [
 ('/vincular-transporte/?tipo=empresa','Vincular mi empresa','Asocia tu empresa con un vehículo.','directories',Icons.business_outlined),
 ('/vincular-transporte/?tipo=vehiculo','Vincular mi vehículo','Asigna un vehículo a tu empresa.','vehicles',Icons.directions_car_outlined),
 ('/registrar-conductor-transporte/','Registrar conductor','Añade su licencia y datos profesionales.','transport',Icons.badge_outlined),
 ('/registrar-empresa-transporte/','Registrar empresa','Registra los servicios de tu empresa.','fleet',Icons.add_business_outlined),
 ('/publicar-transporte/','Publicar transporte','Ofrece un vehículo, ruta o servicio.','publish',Icons.add_road),
 ('/ayuda-transporte/','Ayuda de transporte','Aprende a solicitar y ofrecer viajes.','services',Icons.help_outline),
];
int mobilityColumns159(double width)=>width>=810?3:width>=510?2:1;
class MobilityActions159 extends StatelessWidget {
 final void Function(String) route;
 const MobilityActions159({super.key,required this.route});
 @override Widget build(BuildContext c)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  heading('Gestiona tu transporte'),gap(12),
  LayoutBuilder(builder:(c,b){
   final columns=mobilityColumns159(b.maxWidth);
   return Wrap(spacing:12,runSpacing:12,children:[for(final item in mobilityActions159)
    SizedBox(width:(b.maxWidth-12*(columns-1))/columns,child:PromoTile158(
      label:item.$2,description:item.$3,scene:item.$4,icon:item.$5,height:128,
      onTap:()=>route(item.$1)))]);
  }),
 ]);
}
List<Obj> linkChoices159(List<Obj> rows,String kind){
 if(!const ['vehicle','company'].contains(kind))return [];
 final entries=<String,Obj>{};
 for(final item in rows){
  final id=txt(item['id']);
  if(item['kind']==kind&&item['status']=='publish'&&validRecordId(id))entries[id]=item;
 }
 return entries.values.toList();
}
bool linkReceipt159(Obj response,String owner,String vehicle,String company)=>
 validRecordId(owner)&&validRecordId(vehicle)&&validRecordId(company)&&vehicle!=company&&
 response['linked']==true&&txt(response['owner'])==owner&&txt(response['transport_id'])==vehicle&&txt(response['company_id'])==company;
class TransportLink159 extends StatefulWidget {
 final UmaStore s;
 final bool companyFirst;
 final void Function(String) route;
 const TransportLink159({super.key,required this.s,required this.companyFirst,required this.route});
 @override State<TransportLink159> createState()=>_TransportLink159State();
}
class _TransportLink159State extends State<TransportLink159>{
 AccountSession get account=>widget.s.account;
 String owner='',vehicle='',company='',message='';
 List<Obj> rows=[];
 bool busy=false,loaded=false,saved=false;
 bool get current=>mounted&&account.connected&&owner==txt(account.profile['id'])&&validRecordId(owner);
 @override void initState(){
  super.initState();
  owner=txt(account.profile['id']);
  if(current)unawaited(load());
 }
 Future<void> load()async{
  if(!current||busy)return;
  setState((){busy=true;message='';rows=[];vehicle='';company='';loaded=false;saved=false;});
  try{
   final r=await account.call('GET','/wp-json/uma-flutter/v1/transport/registrations');
   if(!current)return;
   if(r['items'] is! List)throw const FormatException();
   setState((){rows=objs(r['items']);loaded=true;});
  }catch(e){if(current)setState(()=>message=transportFailure(e,'No se pudieron cargar los registros asociados.'));}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> link()async{
  if(!current||busy||saved||!validRecordId(vehicle)||!validRecordId(company))return;
  setState((){busy=true;message='';});
  try{
   final reply=await account.call('POST','/wp-json/uma-flutter/v1/transport/link',body:{'transport_id':int.parse(vehicle),'company_id':int.parse(company)});
   if(!current)return;
   if(!linkReceipt159(reply,owner,vehicle,company))throw const FormatException();
   setState((){saved=true;message='Vehículo vinculado a tu empresa.';});
   unawaited(widget.s.refreshTransport());
  }catch(e){if(current)setState(()=>message=e is ApiFailure&&e.status==409?'El vehículo ya está vinculado a otra empresa.':transportFailure(e,'No se confirmó el vínculo. Comprueba la conexión y tus registros.'));}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Widget picker(bool business){
  final choices=linkChoices159(rows,business?'company':'vehicle');
  if(choices.isEmpty)return OutlinedButton.icon(
   onPressed:busy?null:()=>widget.route(business?'/registrar-empresa-transporte/':'/publicar-transporte/'),
   icon:const Icon(Icons.add),label:UmaLabel(business?'Registrar empresa':'Publicar transporte'));
  final selected=business?company:vehicle;
  return DropdownButtonFormField<String>(
   isExpanded:true,initialValue:selected.isEmpty?null:selected,
   decoration:InputDecoration(label:UmaLabel(business?'Empresa asociada':'Vehículo asociado')),
   items:[for(final x in choices)DropdownMenuItem(value:txt(x['id']),child:Text('${clean(x['title'])} · #${txt(x['id'])}',overflow:TextOverflow.ellipsis))],
   onChanged:busy||saved?null:(v)=>setState((){if(business){company=v??'';}else{vehicle=v??'';}message='';}));
 }
 @override Widget build(BuildContext c)=>ListenableBuilder(listenable:account,builder:(c,_)=>Scaffold(
  appBar:AppBar(title:UmaLabel(widget.companyFirst?'Vincular mi empresa':'Vincular mi vehículo')),
  body:ListView(padding:const EdgeInsets.all(16),children:[Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:660),child:panel(
   Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(!current)FilledButton(onPressed:()=>widget.route('/perfil/'),child:const UmaLabel('Conectar mi cuenta'))else ...[
     const UmaLabel('Solo puedes vincular empresas y vehículos aprobados de tu cuenta.'),
     gap(12),if(busy)const LinearProgressIndicator(),
     if(loaded)...[picker(widget.companyFirst),gap(12),picker(!widget.companyFirst),gap(12),
      FilledButton.icon(onPressed:busy||saved||vehicle.isEmpty||company.isEmpty?null:link,
       icon:const Icon(Icons.link),label:const UmaLabel('Confirmar vínculo'))],
     if(message.isNotEmpty)...[gap(10),UmaLabel(message)],
     TextButton.icon(onPressed:busy?null:load,icon:const Icon(Icons.refresh),label:const UmaLabel('Actualizar')),
    ]
   ]))))])));
}

class Transport extends StatefulWidget{final UmaStore s;final void Function(String) route;final void Function(Listing) detail;final String initialType;final Map<String,String> initialParams;const Transport({super.key,required this.s,required this.route,required this.detail,this.initialType='',this.initialParams=const {}});@override State<Transport> createState()=>_TransportState();}
class _TransportState extends State<Transport>{final from=TextEditingController(),to=TextEditingController();String query='',origin='',destination='',gpsMessage='';Position? current;bool locating=false,nearBusy=false;int passengers=1;double radius=5;List<Obj> nearItems=[];String nearStatus='';int nearGeneration=0;bool filterRadius=false;final resultsKey=GlobalKey();
 @override void initState(){super.initState();query=widget.initialType;
 final values=widget.initialParams;
 from.text=origin=txt(values['origen']);to.text=destination=txt(values['destino']);
 final n=int.tryParse(txt(values['pasajeros']));
 if(n!=null&&[1,2,3,4,5,6,7,8,10,15,20].contains(n))passengers=n;
 }
 String city='',province='';
 bool availableOnly=false;
 Timer? expires,fixExpires;
 final cityCtrl=TextEditingController(),provinceCtrl=TextEditingController();
 @override void dispose(){
  expires?.cancel();fixExpires?.cancel();cityCtrl.dispose();provinceCtrl.dispose();
  from.dispose();to.dispose();super.dispose();
 }
 void forget(){nearGeneration++;nearBusy=false;nearItems=[];nearStatus='';filterRadius=false;expires?.cancel();}
 Future<void> locate()async{
  if(locating)return;
  setState((){locating=true;current=null;forget();gpsMessage='';});
  fixExpires?.cancel();
  try{
   final pos=await _readMobilityPosition();
   if(!mounted)return;
   setState((){current=pos;gpsMessage='Ubicación obtenida · precisión ±${pos.accuracy.ceil()} m';});
   fixExpires=Timer(const Duration(seconds:100),(){if(mounted)setState((){current=null;forget();gpsMessage='Actualiza tu ubicación para volver a buscar.';});});
  }catch(_){if(mounted)setState(()=>gpsMessage='No se pudo obtener ubicación. Comprueba el permiso y el GPS.');}
  finally{if(mounted)setState(()=>locating=false);}
 }
 Future<void> nearby()async{
  final pos=current;if(pos==null||nearBusy)return;
  if(pos.accuracy>radius*1000){setState(()=>nearStatus='Amplía el radio: la precisión GPS es insuficiente.');return;}
  setState((){forget();nearBusy=true;nearStatus='Consultando servicios cercanos…';});
  final gen=nearGeneration;
  try{
   await widget.s.refreshTransport();
   if(!mounted||gen!=nearGeneration)return;
   if(!widget.s.transportAvailable||DateTime.now().difference(pos.timestamp).inSeconds.abs()>=120)throw StateError('catalog');
   Future<List<Obj>?> readPoints(String path,{Map<String,String>? args}) async{
    try{
     final response=await widget.s.api.get(path,query:args);
     final data=response['data'] is Map?obj(response['data']):response;
     if(data['items'] is! List||data['radius_km']==0)return null;
     final items=objs(data['items']);
     return path.endsWith('/live')?items.where((row)=>row['seen']!=null).toList():items;
    }catch(_){return null;}
   }
   final feeds=await Future.wait([
    readPoints('/wp-json/uma/v1/transport/live'),
    readPoints('/wp-json/uma/v1/transport/gps/nearby',args:{
    'latitude':pos.latitude.toStringAsFixed(5),'longitude':pos.longitude.toStringAsFixed(5),'radius':radius.toString(),
    if(query.isNotEmpty&&_TransportRequestPageState.types.containsKey(_mobilityKey(query)))'category':_mobilityKey(query)
   })]);
   if(!mounted||gen!=nearGeneration)return;
   if(feeds.every((f)=>f==null))throw const FormatException('Respuesta no válida');
   final points=<Obj>[for(final feed in feeds)if(feed!=null)...feed];
   final results=nearbyProviders(points,widget.s.transportListings,pos.latitude,pos.longitude,radius);
   setState((){nearItems=results;filterRadius=true;nearStatus=feeds.contains(null)?'Actualización parcial. Reintenta para completar la consulta.':'Resultados de la última consulta GPS';});
   final now=DateTime.now().millisecondsSinceEpoch~/1000;
   var ttl=30;
   for(final row in results){
    final seen=int.tryParse(txt(row['seen']));if(seen!=null&&seen+120-now<ttl)ttl=seen+120-now;
   }
   expires=Timer(Duration(seconds:ttl),(){if(mounted&&nearGeneration==gen)setState((){nearItems=[];nearStatus='Actualiza la búsqueda GPS.';});});
  }catch(_){if(mounted&&gen==nearGeneration)setState(()=>nearStatus='No se pudo consultar el servicio GPS. Comprueba la conexión.');}
  finally{if(mounted&&gen==nearGeneration)setState(()=>nearBusy=false);}
 }
 void search(){
  setState((){origin=from.text.trim();destination=to.text.trim();province=provinceCtrl.text.trim();city=cityCtrl.text.trim();});
  WidgetsBinding.instance.addPostFrameCallback((_){final target=resultsKey.currentContext;if(target!=null)Scrollable.ensureVisible(target,duration:const Duration(milliseconds:260),alignment:0.05);});
 }
 @override Widget build(BuildContext c){
  final rows={for(final l in widget.s.transportListings)
    if(providerMatches(l,kind:query,from:origin,to:destination,people:passengers,province:province,city:city,available:availableOnly))l.id:l};
  final gps=nearItems.where((x){final row=rows[txt(x['id'])];return row!=null&&providerMatches(row,available:true);}).toList();
  final kind=_mobilityKey(query);
  return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   SectionPromo(online:widget.s.online,kind:'transport',route:widget.route),gap(10),
   heading('Transporte y movilidad',subtitle:'Encuentra una ruta o un vehículo cerca de ti.',
    trailing:IconButton(onPressed:()async{setState(forget);await widget.s.refreshTransport();},tooltip:umaLocalize(c,'Actualizar'),icon:const Icon(Icons.refresh))),
   if(widget.s.account.connected)...[gap(10),TransportShortcuts(s:widget.s)],
   gap(10),panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Wrap(spacing:6,runSpacing:4,children:[for(final item in _mobilityTypes.entries)
     ChoiceChip(label:UmaLabel(item.value),selected:kind==item.key,onSelected:(_)=>setState((){query=item.key;forget();}))]),
    gap(8),LayoutBuilder(builder:(c,box){
     final width=box.maxWidth>=820?(box.maxWidth-30)/4:box.maxWidth>=440?(box.maxWidth-10)/2:box.maxWidth;
     return Wrap(spacing:10,runSpacing:10,children:[for(final pair in [(from,'Origen (ciudad o barrio)'),(to,'Destino'),(provinceCtrl,'Provincia'),(cityCtrl,'Ciudad')])
     SizedBox(width:width,child:TextField(controller:pair.$1,decoration:InputDecoration(label:UmaLabel(pair.$2)),onSubmitted:(_)=>search()))]);
    }),gap(10),
    DropdownButtonFormField<int>(initialValue:passengers,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Pasajeros')),items:[for(final n in [1,2,3,4,5,6,7,8,10,15,20])DropdownMenuItem(value:n,child:Text('$n'))],onChanged:(n)=>setState(()=>passengers=n??1)),
    SwitchListTile(contentPadding:EdgeInsets.zero,title:const UmaLabel('Solo disponibles'),value:availableOnly,onChanged:(v)=>setState(()=>availableOnly=v)),
    LayoutBuilder(builder:(c,box){
     final actions=Wrap(spacing:8,runSpacing:8,children:[
     FilledButton.icon(onPressed:search,icon:const Icon(Icons.search),label:const UmaLabel('Buscar por origen y destino')),
     TextButton(onPressed:()=>widget.route('/rutas-de-transporte/'),child:const UmaLabel('Rutas y horarios')),
    ]);
     final request=PromoTile158(label:'Solicitar transporte',icon:Icons.assignment_outlined,scene:'header-request',height:112,description:'Indica origen, destino y pasajeros.',onTap:()=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>TransportRequestPage(s:widget.s,origin:from.text,destination:to.text,passengers:passengers,category:mobilityRequestCategory(kind)))));
     if(box.maxWidth<750)return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[actions,gap(8),request]);
     return Row(children:[Expanded(child:actions),const SizedBox(width:16),SizedBox(width:(box.maxWidth*.44).clamp(310.0,450.0).toDouble(),child:request)]);
    }),
   ])),gap(),
   panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    heading('Vehículos cercanos'),gap(8),
    OutlinedButton.icon(onPressed:locating?null:locate,icon:const Icon(Icons.my_location),label:UmaLabel(locating?'Obteniendo ubicación…':'Actualizar mi ubicación')),
    if(gpsMessage.isNotEmpty)UmaLabel(gpsMessage),
    if(current!=null)...[
     Wrap(spacing:6,children:[for(final km in mobilityRadii)
      ChoiceChip(label:Text(km<1?'${(km*1000).round()} m':'${km.round()} km'),selected:radius==km,onSelected:(_)=>setState((){radius=km;forget();}))]),
     const UmaLabel('La consulta envía tu ubicación a UMA para buscar servicios cercanos. El mapa externo solo se abre si lo eliges.'),
     FilledButton.icon(onPressed:nearBusy?null:(){search();unawaited(nearby());},icon:const Icon(Icons.near_me_outlined),label:UmaLabel(kind=='taxi'?'Taxis cercanos':'Buscar servicios cercanos')),
     if(nearStatus.isNotEmpty)UmaLabel(nearStatus),
     TextButton(onPressed:()=>setState((){current=null;forget();gpsMessage='';}),child:const UmaLabel('Mostrar todos'))
    ]
   ])),gap(),
   KeyedSubtree(key:resultsKey,child:heading('Servicios de transporte')),
   if(!widget.s.transportAvailable)const UmaLabel('Catálogo de movilidad: esperando actualización del servidor.'),
   if(filterRadius)...[
    if(gps.isEmpty)const UmaLabel('Sin resultados'),
    for(final x in gps)NearbyVehicle(service:rows[txt(x['id'])]!,point:x,detail:widget.detail,s:widget.s,origin:from.text,destination:to.text,passengers:passengers),
   ]else ...[
    gap(8),if(rows.isEmpty&&widget.s.transportAvailable)const UmaLabel('Sin resultados'),
    if(rows.isNotEmpty)ListingGrid(items:rows.values.toList(),onTap:widget.detail,s:widget.s),
   ],
   gap(),TransportRoutes(s:widget.s),gap(),
   if(widget.s.account.connected)...[FleetPanel(key:ValueKey('fleet-${widget.s.account.profile['id']}'),s:widget.s),gap()],
   MobilityActions159(route:widget.route)
  ]);
 }
}
Future<Position> _readMobilityPosition({bool askPermission=true})async{
 if(!await Geolocator.isLocationServiceEnabled())throw StateError('GPS');
 var p=await Geolocator.checkPermission();
 if(askPermission&&p==LocationPermission.denied)p=await Geolocator.requestPermission();
 if(p!=LocationPermission.always&&p!=LocationPermission.whileInUse)throw StateError('GPS permission');
 final pos=await Geolocator.getCurrentPosition(locationSettings:const LocationSettings(accuracy:LocationAccuracy.high,timeLimit:Duration(seconds:15)));
 if(!_geoPoint(pos.latitude,pos.longitude)||!pos.accuracy.isFinite||pos.accuracy<0||DateTime.now().difference(pos.timestamp).inSeconds.abs()>20)throw StateError('GPS unavailable');
 return pos;
}
class FleetPanel extends StatefulWidget{
 final UmaStore s;const FleetPanel({super.key,required this.s});
 @override State<FleetPanel> createState()=>_FleetPanelState();
}
class _FleetPanelState extends State<FleetPanel>{
 List<Json> fleet=[],proposals=[],own=[];bool busy=false;String message='Consulta los vehículos y propuestas de tu cuenta.';
 @override void initState(){super.initState();unawaited(load());}
 Future<void> load()async{
  if(busy)return;setState((){busy=true;fleet=[];proposals=[];own=[];});try{
   var successes=0;
   await Future.wait([()async{
    try{
     final a=await widget.s.account.call('GET','/wp-json/uma-flutter/v1/transport/registrations');
     if(mounted){setState(()=>own=objs(a['items']).where((x)=>x['kind']=='vehicle'&&validRecordId(txt(x['id']))).toList());successes++;}
    }catch(_){if(mounted)setState(()=>own=[]);}
   }(),()async{try{final a=await widget.s.account.call('GET','$native/transport/fleet');if(mounted){setState(()=>fleet=mapList(a['items']??a['fleet']??mapOf(a['data'])['items']));successes++;}}catch(_){} }(),()async{try{final b=await widget.s.account.call('GET','$native/transport/proposals');if(mounted){setState(()=>proposals=mapList(b['items']??b['proposals']??mapOf(b['data'])['items']));successes++;}}catch(_){} }()]);
   if(mounted)setState(()=>message=successes==3?fleetSummary159(own,fleet,proposals.length):successes>0?'Actualización parcial. Reintenta para completar la consulta.':'No se pudo conectar al transporte. Reintenta.');
  }catch(_){if(mounted)setState(()=>message='No se pudieron cargar tus vehículos. Comprueba tu sesión y vuelve a intentarlo.');}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> location(Json row,bool active)async{
  if(busy)return;final id=int.tryParse(txt(row['id']??row['transport_id']));if(id==null||id<=0)return;
  final confirm=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:UmaLabel(active?'Compartir una posición actual':'Detener ubicación compartida'),content:UmaLabel(active?'Se enviará tu posición actual al servicio de transporte de UMA, para este vehículo. No se activa seguimiento en segundo plano.':'Se solicitará al servidor detener la posición compartida.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const UmaLabel('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const UmaLabel('Confirmar'))]));if(confirm!=true||!mounted)return;
  setState(()=>busy=true);
  try{
   Json body={'transport_id':id,'active':active,'consent':active};
   if(active){final pos=await _readMobilityPosition();if(!mounted)return;body.addAll({'latitude':pos.latitude,'longitude':pos.longitude,'accuracy':pos.accuracy});}
   final registered=row['from_registration']==true||own.any((v)=>txt(v['id'])=='$id'&&v['status']=='publish');
   if(registered)body['operation']='position';
   final r=await widget.s.account.call('POST',registered?'/wp-json/uma-flutter/v1/transport/availability':'$native/transport/gps',body:body);
   if(!legacyPositionReceipt(r,id,active))throw StateError('GPS');if(mounted)setState(()=>message=active?'Posición enviada al servidor':'Ubicación detenida según respuesta del servidor');unawaited(widget.s.refreshTransport());
  }catch(_){if(mounted)setState(()=>message='No se confirmó la operación GPS. Comprueba los permisos de ubicación e inténtalo de nuevo.');}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> setAvailable(String id,String? selected) async{
  if(busy||selected==null||!_mobilityStatuses.contains(selected)||!validRecordId(id))return;
  setState(()=>busy=true);
  try{
   final reply=await widget.s.account.call('POST','/wp-json/uma-flutter/v1/transport/availability',body:{'transport_id':int.parse(id),'availability':selected});
   if(txt(reply['id'])!=id||reply['availability']!=selected)throw const FormatException('Disponibilidad');
   await widget.s.refreshTransport();
   if(mounted)setState((){message='Disponibilidad actualizada';});
  }catch(_){if(mounted)setState(()=>message='No se confirmó la disponibilidad.');}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Widget _availability(Json row){
  final id=txt(row['id']);
  final cached=maybeFirst(widget.s.transportListings.where((l)=>l.id==id));
  final state=clean(cached?.raw['availability']);
  return Padding(padding:const EdgeInsets.symmetric(vertical:6),child:Row(children:[
   Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(clean(row['title']),style:const TextStyle(fontWeight:FontWeight.bold)),
    UmaLabel(row['status']=='publish'?(state.isEmpty?'Publicado':state):row['status']=='pending'?'Pendiente de revisión':'No publicado')
   ])),
   if(row['status']=='publish')PopupMenuButton<String>(enabled:!busy,tooltip:umaLocalize(context,'Disponibilidad'),onSelected:(v)=>setAvailable(id,v),
    itemBuilder:(_)=>[for(final s in _mobilityStatuses)CheckedPopupMenuItem<String>(value:s,checked:s==state,child:UmaLabel(s))],
    child:Padding(padding:const EdgeInsets.all(10),child:Row(mainAxisSize:MainAxisSize.min,children:[const UmaLabel('Disponibilidad',style:TextStyle(color:green)),const Icon(Icons.expand_more,color:green)])))
  ]));
 }
 @override Widget build(BuildContext c)=>panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
  heading('Mi transporte',subtitle:message,trailing:IconButton(tooltip:umaLocalize(c,'Actualizar mi transporte'),onPressed:busy?null:load,icon:const Icon(Icons.refresh))),if(busy)const LinearProgressIndicator(),
  for(final x in own)_availability(x),
  for(final x in uniqueFleet(own,fleet))...[
    gap(8),if(x['from_registration']!=true)...[Text(clean(x['title']??x['name']??x['vehicle']),style:const TextStyle(fontWeight:FontWeight.bold)),Text(clean(x['status']??x['state']))]else Text(clean(x['title']),style:Theme.of(c).textTheme.labelMedium),Wrap(spacing:8,runSpacing:8,children:[OutlinedButton(onPressed:busy?null:()=>location(x,true),child:const UmaLabel('Compartir una posición')),TextButton(onPressed:busy?null:()=>location(x,false),child:const UmaLabel('Detener'))])],
  if(!busy&&fleet.isEmpty&&own.isEmpty&&message.startsWith('Datos de transporte sincronizados'))const Padding(padding:EdgeInsets.all(8),child:UmaLabel('No hay vehículos registrados en esta cuenta.')),
  if(!busy&&proposals.isEmpty&&message.startsWith('Datos de transporte sincronizados'))const Padding(padding:EdgeInsets.all(8),child:UmaLabel('No hay propuestas disponibles.')),
  for(final x in proposals)Padding(padding:const EdgeInsets.only(bottom:8),child:panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(clean(x['title']??x['name']??'Propuesta'),style:const TextStyle(fontWeight:FontWeight.bold)),gap(5),Text(clean(x['description']??x['message']??'')),if(txt(x['status']).isNotEmpty)UmaLabel('Estado: ${clean(x['status'])}')]))),
  OutlinedButton.icon(onPressed:()=>Navigator.of(c).push(MaterialPageRoute(builder:(_)=>TransportCenter(s:widget.s))),icon:const Icon(Icons.manage_accounts_outlined),label:const UmaLabel('Gestionar vehículos y solicitudes'))
 ]));
}

class TransportRegistrationPage extends StatefulWidget{
 final UmaStore s;final String kind;final ShareDraft159? shared;const TransportRegistrationPage({super.key,required this.s,required this.kind,this.shared});
 @override State<TransportRegistrationPage> createState()=>_TransportRegistrationPageState();
}
class _TransportRegistrationPageState extends State<TransportRegistrationPage> with _DraftGuard157<TransportRegistrationPage>{
 @override bool get working=>busy;
 @override bool get modified=>!sent&&(values.isNotEmpty||consent||photo!=null||selected.isNotEmpty||category!='taxi'||companyType!='Empresa de taxis');
 final form=GlobalKey<FormState>();final values=<String,String>{};final uuid=uuid4();final geoTypes=['region','province','district','municipality'];final geoLabels=['Región','Provincia','Distrito','Municipio'];final choices=<String,List<Obj>>{};final selected=<String,String>{};
 List<Obj> registrations=[];Map<String,String> cats=Map.of(_TransportRequestPageState.types);String category='taxi',companyType='Empresa de taxis',status='';bool busy=false,sent=false,consent=false,loading=false;MediaAttachment? photo;
 bool get vehicle=>widget.kind=='vehicle';bool get driver=>widget.kind=='driver';
 @override void initState(){super.initState();
 final incoming=widget.shared;
 if(incoming!=null){
  if(incoming.text.isNotEmpty)values['description']=incoming.text;
  photo=incoming.photos.firstOrNull;
 }
 unawaited(initialize());}
 Future<void> initialize()async{
 if(widget.s.account.connected){try{final r=await widget.s.account.call('GET','/wp-json/uma-flutter/v1/transport/registrations');if(mounted)setState(()=>registrations=objs(r['items']));}catch(_){if(mounted)setState(()=>status='No se pudieron cargar los registros asociados.');}}
 if(mounted&&vehicle)await loadGeo(0,'0');
 }
 Future<void> loadGeo(int index,String parent)async{
 if(index>=geoTypes.length||!mounted)return;setState((){loading=true;status='';});
 try{final r=await widget.s.api.get('/wp-json/uma-flutter/v1/transport/options',query:{'parent':parent,'type':geoTypes[index]});final raw=obj(r['categories']);if(mounted)setState((){choices[geoTypes[index]]=transportLocations(r['items'],parent);if(choices[geoTypes[index]]!.isEmpty)status='No hay localidades disponibles para esta selección. Actualiza la lista o cambia la zona.';if(raw.isNotEmpty){cats={for(final e in raw.entries)e.key:txt(e.value)};if(!cats.containsKey(category)){category=cats.keys.first;values.remove('service_kind');}}});}
 catch(_){if(mounted)setState(()=>status='No se pudo consultar la ubicación. Pulsa actualizar.');}
 finally{if(mounted)setState(()=>loading=false);}
 }
 Future<void> pick()async{try{final r=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['jpg','jpeg','png','webp'],withData:kIsWeb);if(r==null||r.files.isEmpty)return;final f=r.files.first;if(f.size>8*1024*1024){if(mounted)setState(()=>status='La foto debe pesar menos de 8 MB.');return;}if(mounted)setState(()=>photo=MediaAttachment(name:f.name,size:f.size,path:kIsWeb?null:f.path,bytes:f.bytes));}catch(_){if(mounted)setState(()=>status='No se pudo abrir el selector de fotografías.');}}
 Future<void> submit()async{
 if(busy||sent||!consent||form.currentState?.validate()!=true)return;if(!widget.s.account.connected){setState(()=>status='Conecta tu cuenta antes de registrar.');return;}
 if((values['description']??'').characters.length>2500){setState(()=>status='La descripción supera los 2500 caracteres.');return;}
 if(vehicle&&(selected.length!=4||photo==null)){setState(()=>status='Selecciona las cuatro ubicaciones y adjunta una fotografía.');return;}
 setState(()=>busy=true);
 try{final r=await widget.s.account.call('POST','/wp-json/uma-flutter/v1/transport/register',body:{...values,'uuid':uuid,'kind':widget.kind,'consent':true,if(vehicle)'service_kind':values['service_kind']??_subTypes[category]?.first??cats[category],'category':category,'company_type':companyType,if(vehicle)'availability':values['availability']??'Desconectado',for(final e in selected.entries)'${e.key}_id':e.value},files:photo==null?null:{'transport_image':[photo!]});if((int.tryParse(txt(r['id']))??0)<=0||!['pending','publish','draft','private'].contains(r['status']))throw const FormatException('No confirmado');if(mounted)setState((){sent=true;status='Registro n.º ${txt(r['id'])} recibido. Estado: ${r['status']=='pending'?'pendiente de revisión':txt(r['status'])}.';});unawaited(widget.s.refreshTransport());}
 catch(e){if(mounted)setState(()=>status=transportFailure(e,'No se confirmó el registro. Comprueba la sesión, los datos y la conexión.'));}
 finally{if(mounted)setState(()=>busy=false);}
 }
 Widget field(String key,String label,{bool required=false,int lines=1,int max=150,TextInputType? keyboard,bool private=false})=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextFormField(autovalidateMode:AutovalidateMode.onUserInteraction,initialValue:values[key]??'',key:ValueKey('transport-field-$key'),enabled:!busy&&!sent,maxLines:lines,maxLength:max,keyboardType:keyboard,decoration:InputDecoration(prefixIcon:Icon(private?Icons.lock_outline:key=='email'?Icons.email_outlined:keyboard==TextInputType.phone?Icons.phone_outlined:Icons.edit_outlined),errorMaxLines:3,suffixText:required?'*':null,label:UmaLabel(label),helperMaxLines:2,helperText:private?umaLocalize(context,'Dato no publicado en el catálogo'):null),onChanged:(v){values[key]=v.trim();changed157();},validator:(v){final error=mobilityFieldError(key,(v??'').trim(),required);return error==null?null:umaLocalize(context,error);}));
 Widget associate(String kind,String key,String label){final rows={for(final x in registrations)if(x['kind']==kind&&x['status']=='publish'&&validRecordId(txt(x['id'])))txt(x['id']):x}.values.toList();return Padding(padding:const EdgeInsets.only(bottom:8),child:DropdownButtonFormField<String>(initialValue:values[key]??'',isExpanded:true,decoration:InputDecoration(label:UmaLabel(label)),items:[const DropdownMenuItem(value:'',child:UmaLabel('Sin asociar')),for(final x in rows)DropdownMenuItem(value:txt(x['id']),child:Text(clean(x['title']),overflow:TextOverflow.ellipsis))],onChanged:busy||sent?null:(v)=>setState(()=>values[key]=v??'')));}
 @override Widget build(BuildContext c)=>guard157(Scaffold(appBar:AppBar(title:UmaLabel(vehicle?'Publicar transporte':driver?'Registrar conductor':'Registrar empresa')),body:ListView(padding:const EdgeInsets.all(16),children:[Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1100),child:Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 heading(vehicle?'Nuevo vehículo o servicio':driver?'Nuevo conductor':'Nueva empresa de transporte',subtitle:'La información se registrará en UMA y quedará pendiente de validación.'),gap(12),if((widget.shared?.photos.length??0)>1)const UmaLabel('El transporte admite una sola foto. Se ha seleccionado la primera.'),if(!widget.s.account.connected)OutlinedButton(onPressed:()=>openSite(c,'/perfil/'),child:const UmaLabel('Conectar mi cuenta')),
 field('name',vehicle?'Título del servicio':driver?'Nombre del conductor':'Nombre comercial',required:true,max:140),
 if(vehicle)...[
 DropdownButtonFormField<String>(initialValue:category,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Tipo de transporte')),items:[for(final e in cats.entries)DropdownMenuItem(value:e.key,child:UmaLabel(e.value,overflow:TextOverflow.ellipsis))],onChanged:sent||busy?null:(v)=>setState((){category=v??category;values.remove('service_kind');})),gap(8),
 if(_subTypes.containsKey(category))...[
 DropdownButtonFormField<String>(key:ValueKey('kind-$category'),initialValue:values['service_kind']??_subTypes[category]!.first,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Servicio')),items:[for(final kind in _subTypes[category]!)DropdownMenuItem(value:kind,child:UmaLabel(kind,overflow:TextOverflow.ellipsis))],onChanged:sent||busy?null:(v){if(v!=null)setState(()=>values['service_kind']=v);}),gap(8)],
 _fields157([field('service_zone','Zona de servicio'),field('schedule','Horario'),
 
 field('brand','Marca'),field('model','Modelo'),field('year','Año',keyboard:TextInputType.number),field('color','Color'),field('seats','Plazas',keyboard:TextInputType.number),field('load_capacity','Capacidad de carga'),field('plate','Matrícula',private:true),field('registration_number','N.º de registro',private:true),field('vehicle_identification_number','Identificación del vehículo',private:true),field('route_origin','Origen habitual'),field('route_destination','Destino habitual'),field('price','Precio XAF',keyboard:TextInputType.number),DropdownButtonFormField<String>(initialValue:values['availability']??'Desconectado',isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Disponibilidad')),items:[for(final s in _mobilityStatuses)DropdownMenuItem(value:s,child:UmaLabel(s))],onChanged:sent||busy?null:(v){if(v!=null)setState(()=>values['availability']=v);}),associate('company','company_id','Empresa asociada'),associate('driver','driver_id','Conductor asociado')]),
 heading('Ubicación'),gap(8),if(loading)const LinearProgressIndicator(),_fields157([for(var i=0;i<geoTypes.length;i++)Padding(padding:const EdgeInsets.only(bottom:8),child:DropdownButtonFormField<String>(key:ValueKey('${geoTypes[i]}-${i==0?'root':selected[geoTypes[i-1]]??''}'),initialValue:selected[geoTypes[i]],isExpanded:true,decoration:InputDecoration(label:UmaLabel(geoLabels[i])),items:[for(final row in choices[geoTypes[i]]??<Obj>[])DropdownMenuItem(value:txt(row['id']),child:Text(clean(row['name']),overflow:TextOverflow.ellipsis))],onChanged:loading||sent||busy?null:(v){if(v==null)return;setState((){selected[geoTypes[i]]=v;for(var j=i+1;j<geoTypes.length;j++){selected.remove(geoTypes[j]);choices.remove(geoTypes[j]);}});unawaited(loadGeo(i+1,v));}))]),TextButton.icon(onPressed:loading||sent?null:(){final i=selected.length<4?selected.length:3;unawaited(loadGeo(i,i==0?'0':selected[geoTypes[i-1]]!));},icon:const Icon(Icons.refresh),label:const UmaLabel('Actualizar ubicaciones')),
 ],
 if(!vehicle&&!driver)...[DropdownButtonFormField<String>(initialValue:companyType,isExpanded:true,decoration:const InputDecoration(label:UmaLabel('Tipo de empresa')),items:[for(final x in ['Empresa de taxis','Empresa de autobuses','Transporte turístico','Mudanzas','Transporte de mercancías','Alquiler de vehículos','Otros servicios'])DropdownMenuItem(value:x,child:UmaLabel(x,overflow:TextOverflow.ellipsis))],onChanged:sent||busy?null:(v)=>setState(()=>companyType=v??companyType)),gap(8),_fields157([field('website','Página web'),field('company_registration_number','N.º de registro mercantil',private:true),field('company_tax_id','Identificación fiscal',private:true)])],
 if(driver)_fields157([field('license','N.º de licencia',private:true),field('id_number','Documento de identidad',private:true),field('license_expiry','Caducidad de licencia (AAAA-MM-DD)',private:true),associate('company','company_id','Empresa asociada'),associate('vehicle','transport_id','Vehículo asociado')]),
 _fields157([field('phone','Teléfono',required:driver,keyboard:TextInputType.phone),field('whatsapp','WhatsApp',required:!driver&&!vehicle,keyboard:TextInputType.phone)]),if(!vehicle)field('email','Correo de contacto',keyboard:TextInputType.emailAddress),field('description','Descripción',required:!driver,lines:4,max:2500),
 OutlinedButton.icon(onPressed:sent||busy?null:pick,icon:const Icon(Icons.photo_library_outlined),label:photo==null?UmaLabel(vehicle?'Añadir fotografía principal (obligatoria)':'Añadir fotografía (opcional)'):Text(photo!.name,maxLines:1,overflow:TextOverflow.ellipsis)),
 CheckboxListTile(contentPadding:EdgeInsets.zero,value:consent,onChanged:sent||busy?null:(v)=>setState(()=>consent=v==true),title:UmaLabel(driver?'Confirmo que tengo autorización del conductor para facilitar estos datos.':'Autorizo el registro y publicación de los datos comerciales facilitados, tras revisión.')),gap(8),
 FilledButton(onPressed:busy||sent||!consent?null:submit,child:UmaLabel(busy?'Enviando…':'Enviar para revisión')),if(status.isNotEmpty)...[gap(10),UmaLabel(status)],if(sent)TextButton(onPressed:()=>Navigator.pop(c),child:const UmaLabel('Volver a Transporte'))
 ]))))])));
}
String? mobilityFieldError(String key,String value,bool mandatory){
 if(value.isEmpty)return mandatory?'Completa este campo':null;
 if({'whatsapp','phone'}.contains(key)&&(!RegExp(r'^\+?[0-9() -]{6,40}$').hasMatch(value)||!RegExp(r'^[0-9]{6,15}$').hasMatch(value.replaceAll(RegExp(r'\D'),''))))return 'Teléfono no válido';
 if(key=='email'&&!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value))return 'Correo no válido';
 if(key=='price'&&!RegExp(r'^\d{1,12}$').hasMatch(value))return 'Precio no válido';
 if(key=='seats'&&(!RegExp(r'^\d{1,3}$').hasMatch(value)||int.parse(value)<1))return 'Plazas no válidas';
 if(key=='year'&&(!RegExp(r'^\d{4}$').hasMatch(value)||int.parse(value)<1900||int.parse(value)>DateTime.now().year+1))return 'Año no válido';
 if(key=='license_expiry'&&(!RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(value)||DateTime.tryParse(value)?.toIso8601String().substring(0,10)!=value))return 'Fecha no válida';
 return null;
}
