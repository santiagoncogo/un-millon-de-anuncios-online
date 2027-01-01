part of 'main.dart';

// All matching stays on the device. Only public, live items may be suggested.
final _marks170=RegExp(r'[\u0300-\u036f]');
final _separators170=RegExp(r'[^\p{L}\p{N}]+',unicode:true);
final _digit170=RegExp(r'[0-9]');
final _nonAscii170=RegExp(r'[^\x00-\x7f]');
String _norm170(String text) {
  final lower=_nonAscii170.hasMatch(text)?fold(text).replaceAll(_marks170,''):text.toLowerCase();
  return lower.replaceAll(_separators170,' ').trim();
}

// Same visibility contract as compareFields170. Redact before returning any
// result to the grid, even if the match came from a non-location field.
Listing _publicSearch170(Listing x) {
  bool visible(Object? v)=>v==null||v==true||v==1||v=='1';
  final location=x.location;
  if(visible(x.raw['show_location'])&&visible(location['public'])&&visible(location['visible']))return x;
  return Listing({...x.raw,'show_location':false,'location':const {'visible':false,'public':false}});
}
List<String> searchCities170(Iterable<Listing> items) {
  final cities=<String>{};
  for(final item in items){
    if(!item.live)continue;
    final city=_publicSearch170(item).city;
    if(city.isNotEmpty)cities.add(city);
  }
  return cities.toList()..sort();
}
const _equiv170 = {
  'frigorifico':'nevera','refrigerador':'nevera','automovil':'coche','auto':'coche',
  'carro':'coche','movil':'telefono','celular':'telefono','tv':'televisor',
  'empleo':'trabajo','vacante':'trabajo','apartamento':'piso','departamento':'piso',
  'motocicleta':'moto','camioneta':'pickup','flete':'porte','mudanza':'traslado',
  'television':'televisor','pc':'ordenador','computadora':'ordenador',
};
String _stem170(String x) {
  if (x.length > 4 && x.endsWith('s')) x = x.substring(0,x.length-1);
  return _equiv170[x] ?? x;
}

// At most one substitution, insertion, deletion or adjacent transposition.
// Never blur numeric model identifiers or very short terms.
bool _near170(String a,String b) {
  if (a.length < 4 || b.length < 4 || (a.length-b.length).abs()>1 ||
      (_digit170.hasMatch(a)||_digit170.hasMatch(b))) {return false;}
  if (a.length > b.length) return _near170(b,a);
  var i=0;
  while (i<a.length && a[i]==b[i]) { i++; }
  if (i==a.length) return true;
  if (a.length!=b.length) return a.substring(i)==b.substring(i+1);
  return a.substring(i+1)==b.substring(i+1) ||
    (i+1<a.length && a[i]==b[i+1] && a[i+1]==b[i] && a.substring(i+2)==b.substring(i+2));
}

Iterable<String> _terms170(Listing x) sync* {
  final location=x.location;
  for(final field in ['city','region','province','country']){
    if(location[field] is String)yield clean(location[field]);
  }
  for (final c in x.categories) { yield clean(c['name']); }
  final specs=obj(x.raw['attributes']);
  for (final key in ['brand','marca','model','modelo','subcategory_name','company_name']) {
    final value=x.raw[key]??specs[key];
    if(value is String||value is num)yield clean(value);
  }
  if (x.author['name'] is String) yield clean(x.author['name']);
  if (x.author['display_name'] is String) yield clean(x.author['display_name']);
}

List<String> suggestions170(Iterable<Listing> items,String text) {
  final q=_norm170(text);
  if(q.length<2 || q.length>120)return [];
  final seen=<String>{}, found=<String>[], normalized=<String,String>{};
  final stem=_stem170(q);
  for(final item in items){
    if(!item.live)continue;
    for(final term in [item.title,..._terms170(_publicSearch170(item))]){
      if(term.isEmpty || term.length>140)continue;
      final key=normalized.putIfAbsent(term,()=>_norm170(term));
      if(!seen.add(key))continue;
      if(key.contains(q)||key.split(' ').any((w)=>_stem170(w)==stem||_near170(q,w))){
        found.add(term);
        if(found.length==6)return found;
      }
    }
  }
  return found;
}

const _fields176 = {'Marca','Modelo','Año','Estado','Habitaciones','Tipo de inmueble','Provincia','Combustible','Transmisión','Disponibilidad','Entrega','Kilometraje','Superficie','Operación','Memoria RAM','Almacenamiento','Capacidad','Talla','Color','Material','Sector','Contrato','Jornada','Especialidad','Actividad','Tipo de proveedor'};
Map<String,String> facets176(Listing x) {
  final category=_norm170(x.categories.map((c)=>'${clean(c['name'])} ${clean(c['slug'])}').join(' '));
  final vehicle=RegExp(r'\b(vehiculos?|motor|coches?|motocicletas?|automoviles?|motos?)\b').hasMatch(category);
  final home=RegExp(r'\b(inmuebles?|viviendas?|apartamentos?|casas?|pisos?|inmobiliaria)\b').hasMatch(category);
  bool inGroup(String pattern)=>RegExp('\\b($pattern)\\b').hasMatch(category);
  final tech=inGroup('moviles?|telefono[s]?|smartphones?|celulares?|tecnologia|informatica|electronica|ordenadores?|tablets?|computadoras?|portatiles?|televisores?');
  final fashion=inGroup('ropa|moda|calzado|vestidos?|zapatos?|complementos|accesorios');
  final jobs=inGroup('empleos?|trabajos?|laboral');
  final services=inGroup('servicios?|profesionales?');
  final business=inGroup('empresas?|comercios?|negocios?|proveedores?|pymes?|mayoristas?');
  final data=compareFields170(x);
  final loc=x.location;
  final result=<String,String>{
    'Provincia': clean(loc['province']??loc['region']),
    if(vehicle) for(final key in ['Marca','Modelo','Año','Estado','Combustible','Transmisión','Kilometraje'])key:data[key]??'',
    if(home) for(final key in ['Operación','Superficie'])key:data[key]??'',
    if(tech) for(final key in ['Marca','Modelo','Capacidad','Almacenamiento','Memoria RAM','Estado'])key:data[key]??'',
    if(fashion) for(final key in ['Talla','Color','Material','Estado'])key:data[key]??'',
    if(jobs) for(final key in ['Sector','Contrato','Jornada'])key:data[key]??'',
    if(services)'Especialidad':data['Especialidad']??'',
    if(business)for(final key in ['Actividad','Tipo de proveedor'])key:data[key]??'',
    if(home)'Habitaciones':data['Habitaciones']??'',
    if(home)'Tipo de inmueble':_compareText170(x.raw['property_type']??obj(x.raw['attributes'])['property_type']),
    if(!home&&!vehicle)'Entrega':data['Entrega']??'',
    'Disponibilidad':data['Disponibilidad']??'',
  };
  result.removeWhere((k,v)=>v.isEmpty||v.length>80||RegExp(r'[<>\x00-\x1f]').hasMatch(v));
  return result;
}
Map<String,List<String>> filterOptions176(Iterable<Listing> items,String category){
 final choices=<String,Set<String>>{};
 if(category.isEmpty)return {};
 for(final x in items){
  if(!x.live||!inCategory176(x,category))continue;
  facets176(x).forEach((key,value)=>choices.putIfAbsent(key,()=>{}).add(value));
 }
 return choices.map((key,values)=>MapEntry(key,values.toList()..sort()));
}
bool inCategory176(Listing x,String category)=>x.categories.any((c)=>txt(c['id'])==category||txt(c['slug'])==category||txt(c['parent'])==category);
class Search170 {
  final String query,category,city,sort,condition,code;
  final int? min,max;
  final Map<String,String> facets;
  const Search170({this.query='',this.category='',this.city='',this.sort='relevance',this.code='',this.condition='',this.min,this.max,this.facets=const {}});
  Search170 interpreted177(String words,{String? city,String? condition,String? code,int? min,int? max})=>Search170(
      query:words,city:city??this.city,condition:condition??this.condition,code:code??this.code,
      min:min??this.min,max:max??this.max,category:category,sort:sort,facets:facets);
  static const sorts=['relevance','recent','asc','desc'];
  Obj get data=>{'query':query,'category':category,'city':city,'sort':sort,'min':min,'max':max,if(condition.isNotEmpty)'condition':condition,if(code.isNotEmpty)'code':code,if(facets.isNotEmpty)'facets':facets};
  static Search170? parse(Object? value){
    if(value is! Map || !sorts.contains(value['sort']))return null;
    for(final k in ['query','category','city']){
      final v=value[k];
      if(v is! String||v.length>160||RegExp(r'[\x00-\x1f<>]').hasMatch(v))return null;
    }
    final condition=value['condition']??'',code=value['code']??'';
    if(!const {'','used','new'}.contains(condition)||code is! String||
        (code.isNotEmpty&&!_productRef177.hasMatch(code)))return null;
    final selected=value['facets']??const {};
    if(selected is! Map||selected.length>_fields176.length||(selected.isNotEmpty&&value['category']=='')||
        selected.entries.any((e)=>!_fields176.contains(e.key)|| e.value is! String||e.value.isEmpty||e.value.length>80||RegExp(r'[<>\x00-\x1f]').hasMatch(e.value)))return null;
    final lo=value['min'],hi=value['max'];
    for(final n in [lo,hi]){if(n!=null && (n is! int || n<0 || n>999999999999))return null;}
    if(lo!=null&&hi!=null&&lo>hi)return null;
    return Search170(query:value['query'],category:value['category'],city:value['city'],
        sort:value['sort'],condition:condition,code:code,min:lo,max:hi,facets:Map<String,String>.from(selected));
  }
  String get summary=>[if(query.isNotEmpty)query,if(city.isNotEmpty)city,
    if(min!=null)'≥ $min XAF',if(max!=null)'≤ $max XAF',for(final e in facets.entries)'${e.key} · ${e.value}'].join(' · ');

  List<Listing> results(Iterable<Listing> items){
    final interpreted=naturalSearch177(this,items);
    return interpreted._matches177(items);
  }
  List<Listing> _matches177(Iterable<Listing> items){
    final words=_norm170(query).split(' ').where((w)=>w.isNotEmpty).toSet();
    final wantedCity=_norm170(city);
    final rows=<(Listing,int,int,double?,int)>[];
    final seen=<String>{};
    for(final original in items){
      if(!original.live || !seen.add(original.id))continue;
      if(category.isNotEmpty&&!inCategory176(original,category))continue;
      final item=_publicSearch170(original);
      if(code.isNotEmpty&&!productCodes177(item).contains(code))continue;
      if(!_conditionMatches177(item,condition))continue;
      if(city.isNotEmpty && (item.city.isEmpty||_norm170(item.city)!=wantedCity))continue;
      if(facets.isNotEmpty){
        final values=facets176(item);
        if(!facets.entries.every((e)=>values[e.key]==e.value))continue;
      }
      final currency=txt(item.raw['currency']).toUpperCase();
      final raw=double.tryParse(txt(item.raw['price']));
      final price=raw!=null && raw.isFinite && raw>0 &&
        const {'','XAF','FCFA','F CFA'}.contains(currency)?raw:null;
      if((min!=null || max!=null) && (price==null || price<(min??0) || price>(max??double.infinity)))continue;
      var score=0;
      if(words.isNotEmpty){
        final title=_norm170(item.title);
        late final text=_norm170([..._terms170(item),item.description,item.excerpt].join(' '));
        late final tokens=[...title.split(' '),...text.split(' ')];
        late final stems=tokens.map(_stem170).toSet();
        for(final w in words){
          if(title.contains(w)){score+=8;}
          else if(text.contains(w)){score+=5;}
          else if(stems.contains(_stem170(w))){score+=3;}
          else if(tokens.any((t)=>_near170(w,t))){score++;}
          else{score=-1;break;}
        }
        if(score<0)continue;
      }
      final date=sort=='recent'?(DateTime.tryParse(txt(item.raw['created_at']))?.millisecondsSinceEpoch??0):0;
      rows.add((item,score,date,price,rows.length));
    }
    rows.sort((a,b){
      var order=b.$2.compareTo(a.$2);
      if(sort=='recent')order=b.$3.compareTo(a.$3);
      if(sort=='asc'||sort=='desc'){
        final x=a.$4,y=b.$4;
        order=x==null?(y==null?0:1):y==null?-1:sort=='asc'?x.compareTo(y):y.compareTo(x);
      }
      return order==0?a.$5.compareTo(b.$5):order;
    });
    return rows.map((r)=>r.$1).toList();
  }
}

class _SearchHeader170 extends StatefulWidget {
  final _ShellState shell;
  const _SearchHeader170(this.shell);
  @override State<_SearchHeader170> createState()=>_SearchHeaderState170();
}
class _SearchHeaderState170 extends State<_SearchHeader170>{
  final focus=FocusNode();
  @override void dispose(){focus.dispose();super.dispose();}
  @override Widget build(BuildContext c){
    final shell=widget.shell;
    void go(String text){focus.unfocus();shell.query(text.trim());}
    return RawAutocomplete<String>(
      focusNode:focus,textEditingController:shell.ctrl,
      optionsBuilder:(text)=>suggestions170(shell.s.allListings,text.text),
      onSelected:go,
      fieldViewBuilder:(c,ctrl,node,submit)=>TextField(
        key:const ValueKey('uma-search'),controller:ctrl,focusNode:node,
        inputFormatters:[LengthLimitingTextInputFormatter(120)],
        textInputAction:TextInputAction.search,style:const TextStyle(fontSize:14,color:navy),
        onSubmitted:go,decoration:InputDecoration(isDense:true,fillColor:Colors.white,filled:true,
          contentPadding:const EdgeInsets.symmetric(vertical:8,horizontal:10),
          prefixIcon:IconButton(tooltip:umaLocalize(c,'Buscar anuncios'),
            icon:const Icon(Icons.search,color:green,size:20),onPressed:()=>go(ctrl.text)),
          hintText:umaLocalize(c,'Buscar'),border:OutlineInputBorder(borderSide:BorderSide.none,
            borderRadius:BorderRadius.circular(24)))),
      optionsViewBuilder:(c,pick,items)=>Align(alignment:AlignmentDirectional.topStart,
        child:Material(elevation:5,borderRadius:BorderRadius.circular(14),clipBehavior:Clip.antiAlias,
          child:ConstrainedBox(constraints:const BoxConstraints(maxHeight:240,maxWidth:460),
            child:ListView(shrinkWrap:true,padding:EdgeInsets.zero,children:[
              for(final x in items)ListTile(dense:true,title:Text(x,maxLines:2,overflow:TextOverflow.ellipsis),
                onTap:()=>pick(x)),
            ])))),
    );
  }
}

class _Catalog170 extends StatefulWidget {
  final Categories source;
  const _Catalog170(this.source);
  @override State<_Catalog170> createState()=>_CatalogState170();
}
class _CatalogState170 extends State<_Catalog170>{
  Categories get page=>widget.source;
  UmaStore get s=>page.s;
  Search170 get initial=>naturalSearch177(Search170(query:page.search,category:page.filter),s.allListings);
  late Search170 current=initial;
  late int session=s.account.sessionRevision;
  bool busy=false;
  @override void didUpdateWidget(_Catalog170 old){
    super.didUpdateWidget(old);
    if(old.source.search!=page.search||old.source.filter!=page.filter||
       session!=s.account.sessionRevision){
      current=initial;
      session=s.account.sessionRevision;
    }
  }
  String tr(String es,String en,String fr,String pt,String zh,String ar)=>
      switch(s.lang){'en'=>en,'fr'=>fr,'pt'=>pt,'zh'=>zh,'ar'=>ar,_=>es};
  String get saveLabel=>tr('Guardar búsqueda','Save search','Enregistrer la recherche','Guardar pesquisa','保存搜索','حفظ البحث');
  String get savedLabel=>tr('Búsquedas guardadas','Saved searches','Recherches enregistrées','Pesquisas guardadas','已保存的搜索','عمليات البحث المحفوظة');
  String get filterLabel=>tr('Filtros y orden','Filter and sort','Filtrer et trier','Filtrar e ordenar','筛选和排序','التصفية والترتيب');
  List<String> get sorts=>[
    tr('Relevancia','Relevance','Pertinence','Relevância','相关性','الصلة'),
    tr('Más recientes','Newest','Plus récents','Mais recentes','最新','الأحدث'),
    tr('Precio ↑ · XAF','Price ↑ · XAF','Prix ↑ · XAF','Preço ↑ · XAF','价格 ↑ · XAF','السعر ↑ · XAF'),
    tr('Precio ↓ · XAF','Price ↓ · XAF','Prix ↓ · XAF','Preço ↓ · XAF','价格 ↓ · XAF','السعر ↓ · XAF'),
  ];
  String describe(Search170 f){
    final category=maybeFirst([...s.categories,...classicCategoryTerms(s.catalog)]
        .where((e)=>txt(e['value'])==f.category));
    return [if(f.category.isNotEmpty)category==null?f.category:clean(category['label']),
      if(f.condition.isNotEmpty)_shopLabel177(s.lang,f.condition),
      if(f.code.isNotEmpty)'REF · ${f.code}',
      if(f.summary.isNotEmpty)f.summary,sorts[Search170.sorts.indexOf(f.sort)]].join(' · ');
  }
  void apply(Search170 next){
    setState(()=>current=next);
    final shell=context.findAncestorStateOfType<_ShellState>();
    if(shell!=null && shell.ctrl.text!=next.query)shell.ctrl.text=next.query;
  }
  Future<void> filters()async{
    var city=current.city,order=current.sort,condition=current.condition;
    var low=current.min?.toString()??'',high=current.max?.toString()??'';
    final cities=searchCities170(s.allListings.where((x)=>current.category.isEmpty||inCategory176(x,current.category)));
    final options=filterOptions176(s.allListings,current.category);
    final selected=Map.of(current.facets)..removeWhere((k,v)=>options[k]?.contains(v)!=true);
    if(!cities.contains(city))city='';
    final form=GlobalKey<FormState>();
    final next=await showDialog<Search170>(context:context,builder:(c)=>AlertDialog(
      title:Text(filterLabel),scrollable:true,
      alignment:MediaQuery.sizeOf(c).width>=860?AlignmentDirectional.centerEnd:null,
      content:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
        DropdownButtonFormField<String>(initialValue:city,isExpanded:true,
          decoration:InputDecoration(labelText:umaLocalize(c,'Ciudad')),
          items:[DropdownMenuItem(value:'',child:Text(tr('Todas','All','Toutes','Todas','全部','الكل'))),
            for(final name in cities)DropdownMenuItem(value:name,child:Text(name,overflow:TextOverflow.ellipsis))],
          onChanged:(v)=>city=v??''),
        if(!options.containsKey('Estado')||condition.isNotEmpty) Padding(padding:const EdgeInsets.only(top:10),
          child:DropdownButtonFormField<String>(initialValue:condition,isExpanded:true,
            decoration:InputDecoration(labelText:umaLocalize(c,'Estado')),
            items:[DropdownMenuItem(value:'',child:Text(tr('Cualquiera','Any','Tous','Qualquer','不限','الكل'))),
              for(final value in ['used','new'])DropdownMenuItem(value:value,child:Text(_shopLabel177(s.lang,value)))],
            onChanged:(v)=>condition=v??'')),
        for(final field in options.entries)
          if(field.key!='Estado'||current.condition.isEmpty) Padding(padding:const EdgeInsets.only(top:10),
          child:DropdownButtonFormField<String>(initialValue:selected[field.key]??'',isExpanded:true,
            decoration:InputDecoration(labelText:_shopLabel177(s.lang,field.key)),
            items:[DropdownMenuItem(value:'',child:Text(tr('Cualquiera','Any','Tous','Qualquer','不限','الكل'))),
              for(final value in field.value)DropdownMenuItem(value:value,child:Text(value,maxLines:1,overflow:TextOverflow.ellipsis))],
            onChanged:(v){if(v==null||v.isEmpty){selected.remove(field.key);}else{selected[field.key]=v;}})),
        for(final isMin in [true,false])Padding(padding:const EdgeInsets.only(top:12),child:TextFormField(
          initialValue:isMin?low:high,keyboardType:TextInputType.number,
          inputFormatters:[FilteringTextInputFormatter.digitsOnly,LengthLimitingTextInputFormatter(12)],
          decoration:InputDecoration(labelText:isMin?'Min · XAF':'Max · XAF'),
          onChanged:(v){if(isMin){low=v;}else{high=v;}},
          validator:(_)=>!isMin&&low.isNotEmpty&&high.isNotEmpty&&int.parse(low)>int.parse(high)?'Min ≤ Max':null)),
        gap(12),
        DropdownButtonFormField<String>(initialValue:order,isExpanded:true,
          items:[for(var i=0;i<sorts.length;i++)DropdownMenuItem(value:Search170.sorts[i],child:Text(sorts[i]))],
          onChanged:(v)=>order=v??'relevance'),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const UmaLabel('Cancelar')),
        TextButton(onPressed:()=>Navigator.pop(c,Search170(query:current.query,category:current.category)),
          child:Text(_shopLabel177(s.lang,'clear'))),
        FilledButton(onPressed:(){
          if(form.currentState!.validate()){Navigator.pop(c,Search170(query:current.query,
            category:current.category,city:city,condition:condition,code:current.code,min:int.tryParse(low),max:int.tryParse(high),sort:order,facets:Map.unmodifiable(selected)));}
        },child:Text(_shopLabel177(s.lang,'apply')))],
    ));
    if(mounted&&next!=null)apply(next);
  }

  // No passive search history. The chosen filters are stored only when
  // confirmed, separately for each account, with no sync or push subscription.
  Future<void> saved({required bool save})async{
    if(busy)return;
    final rev=s.account.sessionRevision;
    final identity=s.account.connected?txt(s.account.profile['id']):'guest';
    if(identity!='guest'&&!validRecordId(identity))return;
    final key='uma.search.170.$identity';
    bool active()=>mounted&&rev==s.account.sessionRevision;
    void note(String text){if(active())ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));}
    setState(()=>busy=true);
    try{
      if(save){
        final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
          scrollable:true,title:Text(saveLabel),content:Text('${describe(current)}\n\n${tr(
            '¿Guardar estos filtros solo en este dispositivo? No se activan avisos.',
            'Save these filters only on this device? No alerts will be enabled.',
            'Enregistrer ces filtres sur cet appareil uniquement, sans alertes ?',
            'Guardar os filtros apenas neste dispositivo, sem alertas?',
            '仅在此设备上保存这些筛选条件？不会启用通知。',
            'هل تريد حفظ عوامل التصفية على هذا الجهاز فقط دون تفعيل الإشعارات؟')}'),
          actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const UmaLabel('Cancelar')),
            FilledButton(onPressed:()=>Navigator.pop(c,true),child:Text(saveLabel))]));
        if(ok!=true||!active())return;
      }
      final raw=await s.secure.read(key:key);
      if(!active())return;
      final values=jsonDecode(raw??'[]');
      if(values is! List||values.length>30)throw const FormatException();
      final list=values.map(Search170.parse).whereType<Search170>().toList();
      Future<void> write()async{
        if(!active())return;
        if(list.isEmpty){await s.secure.delete(key:key);}
        else{await s.secure.write(key:key,value:jsonEncode(list.map((e)=>e.data).toList()));}
      }
      if(save){
        if(Search170.parse(current.data)==null)throw const FormatException();
        list.removeWhere((e)=>mapEquals(e.facets,current.facets)&&mapEquals(
            Map.of(e.data)..remove('facets'),Map.of(current.data)..remove('facets')));
        if(list.length>=30){note('$savedLabel · 30/30');return;}
        list.insert(0,current);
        await write();
        note('✓ $savedLabel · ${list.length}');
        return;
      }
      if(list.isEmpty){note('$savedLabel · 0');return;}
      if(!mounted)return;
      final result=await showDialog<(Search170,bool)>(context:context,builder:(c)=>SimpleDialog(
        title:Text(savedLabel),children:[
          for(final row in list)ListTile(title:Text(describe(row)),
            onTap:()=>Navigator.pop(c,(row,false)),
            trailing:IconButton(tooltip:umaLocalize(c,'Eliminar'),icon:const Icon(Icons.delete_outline),
              onPressed:()=>Navigator.pop(c,(row,true)))),
        ]));
      if(result==null||!active())return;
      if(result.$2){
        list.remove(result.$1);
        await write();
        note('$savedLabel · ${list.length}');
      }else{apply(result.$1);}
    }catch(_){note(tr('No se pudo acceder al almacenamiento local.','Local storage unavailable.',
      'Stockage local indisponible.','Armazenamento local indisponível.','本地存储不可用。','التخزين المحلي غير متاح.'));}
    finally{if(mounted)setState(()=>busy=false);}
  }

  @override Widget build(BuildContext c){
    final result=current.results(s.allListings);
    final terms=classicCategoryTerms(s.catalog);
    final selected=maybeFirst(s.categories.where((t)=>txt(t['value'])==current.category));
    final slug=selected==null?current.category:fold(txt(selected['label'])).replaceAll(RegExp(r'[^a-z0-9]+'),'-').replaceAll(RegExp(r'^-|-$'),'');
    final subset=terms.where((t)=>current.category.isNotEmpty?txt(t['parent'])==slug:
        current.query.isNotEmpty&&fold(txt(t['label'])).contains(fold(current.query))).toList();
    final active=!mapEquals(current.data,const Search170().data);
    void choose(String id)=>apply(Search170(query:current.query,category:id,city:current.city,
      condition:current.condition,code:current.code,min:current.min,max:current.max,sort:current.sort));
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      heading('Categorías',subtitle:'Productos, servicios y oportunidades'),gap(8),
      Wrap(spacing:8,runSpacing:4,children:[
        OutlinedButton.icon(onPressed:filters,icon:const Icon(Icons.tune),label:Text(filterLabel)),
        TextButton.icon(onPressed:()=>_openLists177(context,s),icon:const Icon(Icons.playlist_add_check),label:Text(_shopLabel177(s.lang,'lists'))),
        TextButton.icon(onPressed:busy?null:()=>saved(save:false),icon:const Icon(Icons.bookmarks_outlined),label:Text(savedLabel)),
        if(active)...[
          TextButton.icon(onPressed:busy?null:()=>saved(save:true),icon:const Icon(Icons.bookmark_add_outlined),label:Text(saveLabel)),
          TextButton.icon(onPressed:(){apply(const Search170());page.onClear();},icon:const Icon(Icons.clear),label:const UmaLabel('Limpiar filtro')),
        ],
      ]),
      if(active)Text(describe(current)),
      if(!active)...[
        CategoryTiles(online:s.online,items:s.categories,onTap:choose),
        ExpansionTile(title:UmaLabel('Todas las subcategorías (${terms.length})'),
          children:[CategoryTiles(online:s.online,items:terms,onTap:choose)]),
      ],
      if(subset.isNotEmpty)...[gap(),heading('Subcategorías'),gap(7),
        CategoryTiles(online:s.online,items:subset,onTap:choose)],
      gap(),heading('Anuncios disponibles',subtitle:'${result.length} en el catálogo disponible'),gap(8),
      ListingGrid(items:result,onTap:page.detail,s:s),
    ]);
  }
}
