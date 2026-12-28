part of 'main.dart';

/// Only validated aggregates. Sessions are never summed across different countries.
int? _count160(dynamic value) => value is int && value >= 0 ? value : null;
String _format160(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}\u202f');

class VisitCountry160 {
  final String code, name;
  final int total, last24;
  final int? sessions, sessions24;
  final Offset? position;
  const VisitCountry160(this.code,this.name,this.total,this.last24,
      this.sessions,this.sessions24,this.position);
  int count(bool day) => day ? last24 : total;
  int? sessionCount(bool day) => day ? sessions24 : sessions;
  String get flag => String.fromCharCodes(code.codeUnits.map((c) => c+0x1f1e6-65));
}

class VisitReport160 {
  final int total, last24;
  final int? sessions, sessions24, unknown, unknown24;
  final Map<String,int> devices, devices24;
  final List<VisitCountry160> countries;
  final DateTime? generated;
  const VisitReport160._(this.total,this.last24,this.sessions,this.sessions24,
      this.unknown,this.unknown24,this.devices,this.devices24,this.countries,this.generated);

  factory VisitReport160.parse(Obj envelope) {
    final data=obj(envelope['data']);
    final all=_count160(data['total']), day=_count160(data['last24']);
    if(envelope['success']!=true || all==null || day==null || data['countries'] is! List ||
        (data['countries'] as List).length>300){
      throw const FormatException('Invalid statistics');
    }
    final countries=<VisitCountry160>[];
    final codes=<String>{};
    for(final row in data['countries'] as List){
      final country=obj(row);
      final code=txt(country['code']), name=clean(country['name']);
      final views=_count160(country['total']), recent=_count160(country['last24']);
      if(!RegExp(r'^[A-Z]{2}$').hasMatch(code) || code=='XX' || code=='ZZ' ||
          !codes.add(code) || name.isEmpty || name.length>120 || views==null || recent==null){
        throw const FormatException('Invalid country statistics');
      }
      final lat=country['lat'], lon=country['lon'];
      Offset? position;
      // Fixed country centres on the original UMA map, never visitor GPS.
      if(lat is num && lon is num && lat.abs()<=90 && lon.abs()<=180){
        position=Offset(((lon+180)/360).clamp(.02,.98).toDouble(),
            ((85-lat)/145).clamp(.04,.96).toDouble());
      }
      countries.add(VisitCountry160(code,name,views,recent,_count160(country['sessions']),
          _count160(country['sessions24']),position));
    }
    Map<String,int> devices(dynamic raw){
      final d=obj(raw);
      return {for(final key in const ['mobile','desktop','tablet'])
        if(_count160(d[key])!=null) key:d[key] as int};
    }
    return VisitReport160._(all,day,_count160(data['sessions']),_count160(data['sessions24']),
        _count160(data['unknown']),_count160(data['unknown24']),devices(data['devices']),
        devices(data['devices24']),countries,DateTime.tryParse(txt(data['generated_at']))?.toLocal());
  }

  List<VisitCountry160> ranked(bool day,String query){
    final needle=fold(query.trim());
    return countries.where((row) => row.count(day)>0 &&
        (needle.isEmpty || fold(row.name).contains(needle) || row.code.toLowerCase()==needle))
        .toList()..sort((a,b){
      final byCount=b.count(day).compareTo(a.count(day));
      return byCount==0 ? a.name.compareTo(b.name) : byCount;
    });
  }
}

/// Share one request per active store, independent of local filters.
class _VisitCache160 {
  VisitReport160? report;
  DateTime? fetched;
  Future<VisitReport160>? pending;
  bool get fresh => fetched!=null && DateTime.now().difference(fetched!).inSeconds<45;
  Future<VisitReport160> load(PublicApi api,String lang) => pending??=
      api.get('/wp-json/uma/v1/visits',query:{'lang':lang}).then((raw){
        final result=VisitReport160.parse(raw);
        report=result;
        fetched=DateTime.now();
        return result;
      }).whenComplete(() => pending=null);
}
final _visitCaches160=Expando<Map<String,_VisitCache160>>();

class CountryVisits160 extends StatefulWidget {
  final PublicApi api;
  final String lang;
  final bool online;
  final Object? revision;
  const CountryVisits160({super.key,required this.api,required this.lang,
      required this.online,this.revision});
  @override State<CountryVisits160> createState()=>_CountryVisits160State();
}

class _CountryVisits160State extends State<CountryVisits160> {
  final search=TextEditingController();
  bool day=true, failed=false, loading=false;
  int limit=6;
  String? selected;
  late _VisitCache160 cache;
  void _bind(){
    final byLanguage=_visitCaches160[widget.api]??=<String,_VisitCache160>{};
    cache=byLanguage.putIfAbsent(widget.lang,()=>_VisitCache160());
    loading=false;
    failed=false;
    if(widget.online&&!cache.fresh)unawaited(_load());
  }
  @override void initState(){super.initState();_bind();}
  @override void didUpdateWidget(CountryVisits160 old){
    super.didUpdateWidget(old);
    if(old.api!=widget.api||old.lang!=widget.lang){
      search.clear();_bind();
    }else if(widget.online&&(!old.online||(old.revision!=widget.revision&&!cache.fresh))){
      unawaited(_load());
    }
  }
  @override void dispose(){search.dispose();super.dispose();}
  Future<void> _load()async{
    if(loading||!widget.online)return;
    final active=cache;
    setState((){loading=true;failed=false;});
    try{
      final next=await active.load(widget.api,widget.lang);
      if(mounted && active==cache && !next.countries.any((x)=>x.code==selected))selected=null;
    }catch(_){
      if(mounted&&active==cache)failed=true;
    }finally{
      if(mounted&&active==cache)setState(()=>loading=false);
    }
  }

  void _choose(String? code)=>setState((){
    selected=code;limit=6;search.clear();
  });

  Widget _period(bool recent,int count){
    final active=recent==day;
    final colour=active?Colors.white:navy;
    return Semantics(button:true,selected:active,child:Material(
      color:active?navy:mint,borderRadius:BorderRadius.circular(15),
      child:InkWell(key:ValueKey('visits-period-$recent'),borderRadius:BorderRadius.circular(15),
        onTap:()=>setState((){day=recent;limit=6;}),
        child:Padding(padding:const EdgeInsets.all(12),child:Column(
          crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          UmaLabel(recent?'Últimas 24 horas':'Desde el inicio',
            style:TextStyle(color:colour,fontSize:13,fontWeight:FontWeight.w600)),
          gap(3),
          FittedBox(fit:BoxFit.scaleDown,alignment:AlignmentDirectional.centerStart,child:Text(_format160(count),
              style:TextStyle(fontWeight:FontWeight.w800,color:colour,fontSize:25))),
          UmaLabel('Visitas',style:TextStyle(color:colour,fontSize:12)),
        ])))));
  }

  Widget _map(List<VisitCountry160> rows,VisitCountry160? chosen){
    final pins=rows.where((x)=>x.position!=null).toList();
    if(pins.isEmpty)return const SizedBox.shrink();
    return ClipRRect(borderRadius:BorderRadius.circular(14),child:AspectRatio(
      aspectRatio:864/348,child:LayoutBuilder(builder:(c,b){
        final size=b.maxWidth>=520?20.0:14.0;
        return Stack(fit:StackFit.expand,children:[
          IgnorePointer(child:assetPicture('assets/visits-world.webp',fit:BoxFit.fill)),
          for(final country in pins.reversed)
            Positioned(left:country.position!.dx*b.maxWidth-size/2,
              top:country.position!.dy*b.maxHeight-size/2,
              width:size,height:size,child:Tooltip(message:country.name,
                child:GestureDetector(onTap:()=>_choose(country.code),
                  behavior:HitTestBehavior.opaque,child:Center(child:Container(
                    width:chosen==country?size:size*.68,height:chosen==country?size:size*.68,
                    decoration:BoxDecoration(shape:BoxShape.circle,color:chosen==country?navy:green,
                      border:Border.all(color:Colors.white,width:1.4))))))),
        ]);
      })));
  }

  Widget _chip(IconData icon,String label,int value)=>Row(mainAxisSize:MainAxisSize.min,children:[
    Icon(icon,color:green,size:17),const SizedBox(width:5),
    Flexible(child:UmaLabel(label,style:const TextStyle(fontSize:12))),
    const SizedBox(width:5),Text(_format160(value),style:const TextStyle(fontWeight:FontWeight.w700)),
  ]);

  Widget _country(VisitCountry160 row,int all){
    final n=row.count(day),sessions=row.sessionCount(day);
    return Material(color:selected==row.code?mint:Colors.transparent,
      borderRadius:BorderRadius.circular(12),child:InkWell(
      key:ValueKey('visits-row-${row.code}'),borderRadius:BorderRadius.circular(12),
      onTap:()=>_choose(selected==null?row.code:null),child:Padding(
        padding:const EdgeInsets.symmetric(vertical:10,horizontal:5),
        child:Row(children:[
          ExcludeSemantics(child:Text(row.flag,style:const TextStyle(fontSize:21))),
          const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,
            children:[
              Text(row.name,style:TextStyle(fontWeight:FontWeight.bold,color:selected==row.code?navy:null)),
              if(sessions!=null)Text('${umaLocalize(context,"Sesiones registradas")} · ${_format160(sessions)}',
                  style:TextStyle(fontSize:12,color:selected==row.code?navy:null)),
              if(all>0)...[gap(6),LinearProgressIndicator(value:(n/all).clamp(0.0,1.0).toDouble(),
                  minHeight:4,backgroundColor:const Color(0xffd2e5df),color:green)],
            ])),
          const SizedBox(width:10),ConstrainedBox(constraints:const BoxConstraints(maxWidth:82),
            child:FittedBox(fit:BoxFit.scaleDown,child:Text(_format160(n),
              style:TextStyle(fontWeight:FontWeight.w800,color:selected==row.code?navy:null)))),
          Icon(selected==null?Icons.chevron_right:Icons.close,color:green,size:18),
        ]))));
  }

  Widget _report(VisitReport160 data){
    final chosen=maybeFirst(data.countries.where((row)=>row.code==selected));
    final active=data.ranked(day,'');
    final rows=chosen==null?data.ranked(day,search.text):[chosen];
    final total=day?data.last24:data.total;
    final sessions=chosen!=null?chosen.sessionCount(day):(day?data.sessions24:data.sessions);
    final unknown=day?data.unknown24:data.unknown;
    final devices=day?data.devices24:data.devices;
    final updated=data.generated??cache.fetched;
    final summary=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      if(chosen!=null)...[
        Text('${chosen.flag}  ${chosen.name}',style:const TextStyle(fontSize:19,fontWeight:FontWeight.w700)),gap(10)],
      Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Expanded(child:_period(false,chosen?.total??data.total)),const SizedBox(width:8),
        Expanded(child:_period(true,chosen?.last24??data.last24))]),
      gap(14),Wrap(spacing:16,runSpacing:8,children:[
        if(sessions!=null)_chip(Icons.groups_outlined,'Sesiones registradas',sessions),
        if(chosen==null)_chip(Icons.public,'Países con visitas',active.length),
        if(chosen==null&&unknown!=null&&unknown>0)_chip(Icons.location_off_outlined,'Visitas sin país',unknown),
      ]),gap(12),
      _map(rows,chosen),
      if(chosen==null&&devices.isNotEmpty)...[gap(12),Wrap(spacing:14,runSpacing:6,children:[
        for(final d in const [('mobile','Móvil',Icons.phone_android),('desktop','Escritorio',Icons.desktop_windows_outlined),('tablet','Tableta',Icons.tablet_android)])
          if(devices.containsKey(d.$1))_chip(d.$3,d.$2,devices[d.$1]!),
      ])],
      if(updated!=null)...[gap(12),Text('${umaLocalize(context,"Última actualización")} · ${MaterialLocalizations.of(context).formatShortDate(updated)} · ${TimeOfDay.fromDateTime(updated).format(context)}',
          style:const TextStyle(fontSize:11))],
    ]);
    final list=Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      if(chosen!=null)OutlinedButton.icon(onPressed:()=>_choose(null),icon:const Icon(Icons.public),label:const UmaLabel('Todos los países'))
      else TextField(key:const ValueKey('visits-search'),controller:search,maxLength:100,
        onChanged:(_)=>setState(()=>limit=6),
        decoration:InputDecoration(counterText:'',prefixIcon:const Icon(Icons.search),
          label:const UmaLabel('Buscar país'),suffixIcon:search.text.isEmpty?null:IconButton(
            tooltip:umaLocalize(context,'Borrar búsqueda'),onPressed:()=>_choose(null),icon:const Icon(Icons.clear)))),
      if(rows.isEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:20),child:UmaLabel(
          search.text.isEmpty?'Aún no hay visitas con país registrado.':'Sin resultados')),
      for(final row in rows.take(limit))_country(row,total),
      if(rows.length>limit)TextButton(onPressed:()=>setState(()=>limit+=6),child:const UmaLabel('Ver más'))
      else if(limit>6)TextButton(onPressed:()=>setState(()=>limit=6),child:const UmaLabel('Ver menos')),
    ]);
    return LayoutBuilder(builder:(c,b)=>b.maxWidth>=830
        ?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Expanded(flex:6,child:summary),const SizedBox(width:26),Expanded(flex:5,child:list)])
        :Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[summary,gap(16),list]));
  }

  @override Widget build(BuildContext context){
    final data=cache.report;
    return panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      heading('Visitas por país',trailing:IconButton(tooltip:umaLocalize(context,'Actualizar'),
        onPressed:widget.online&&!loading?_load:null,icon:const Icon(Icons.refresh))),
      if(loading)const LinearProgressIndicator(minHeight:2),
      if(!widget.online)const UmaLabel('Sin conexión')
      else if(failed)const UmaLabel('No se pudieron actualizar las visitas.'),
      if(data!=null)...[gap(10),_report(data)],
    ]));
  }
}
