part of 'main.dart';

const jobsEndpoint = '/wp-json/uma-flutter/v1/jobs';
const _jobTypes = {'oferta-empleos':'Ofertas','demandas-empleo':'Demandas'};
const _jobDates = {'today':'Hoy','24h':'Últimas 24 horas','7d':'Últimos 7 días','30d':'Últimos 30 días'};
const _jobModes = {'Presencial':'Presencial','Híbrida':'Híbrida','Remota':'Remota'};

String _jobPath(String path) => path.endsWith('/') ? path : '$path/';
bool isJobRoute(String value) {
  if (!permittedRoute(value)) return false;
  final uri = Uri.parse(value);
  return switch (_jobPath(uri.path)) {
    '/empleos/' => uri.hasQuery || !uri.path.endsWith('/'),
    '/buscar-empleo/' || '/buscar-talento/' || '/mi-perfil-talento/' || '/publicar-empleo/' => true,
    _ => false,
  };
}

Map<String,String> jobFilters(Map<String,String> source,{bool talent=false}) {
  final allowed = talent
      ? ['q','ubicacion','profesion','disponibilidad','modalidad','usuario']
      : ['q','ubicacion','tipo','fecha','categoria','salario','experiencia','contrato','modalidad'];
  final result = <String,String>{};
  for (final key in allowed) {
    final value = txt(source[key]);
    if (value.isEmpty || value.length > 100) continue;
    if (key == 'tipo' && !_jobTypes.containsKey(value)) continue;
    if (key == 'fecha' && !_jobDates.containsKey(value)) continue;
    if (key == 'usuario' && !RegExp(r'^[1-9][0-9]{0,17}$').hasMatch(value)) continue;
    if (key == 'categoria' && !RegExp(r'^[a-z0-9-]+$').hasMatch(value)) continue;
    result[key] = value;
  }
  return result;
}

bool matchesCachedJob(Listing item, Map<String,String> filters, {DateTime? now}) {
  if (!item.live || !['26','empleo',..._jobTypes.keys].any((slug)=>item.matches('',slug))) return false;
  final job = obj(item.raw['job']);
  final loc = item.location;
  final searchable = {
    'q':[item.title,item.description,item.excerpt,job['company'],item.author['name'],item.category],
    'ubicacion':[item.city,loc['region'],loc['province'],loc['neighborhood'],job['location']],
    'salario':[job['salary'],item.raw['price']],
    'experiencia':[job['experience']],
    'contrato':[job['contract_type']],
    'modalidad':[job['mode']],
  };
  for (final key in ['tipo','categoria']) {
    if (!item.matches('',txt(filters[key]))) return false;
  }
  for (final row in searchable.entries) {
    final haystack = fold(row.value.map(clean).join(' '));
    if (!fold(txt(filters[row.key])).split(RegExp(r'\s+')).every(haystack.contains)) return false;
  }
  final date = txt(filters['fecha']);
  if (date.isEmpty) return true;
  final published = DateTime.tryParse(txt(item.raw['published_at'] ?? item.raw['date']));
  if (published == null) return false;
  final today = (now ?? DateTime.now()).toUtc().add(const Duration(hours:1));
  final local = published.toUtc().add(const Duration(hours:1));
  if (local.isAfter(today)) return false;
  if (date == 'today') return DateUtils.isSameDay(today,local);
  return today.difference(local) <= Duration(days:date == '7d' ? 7 : date == '30d' ? 30 : 1);
}

bool jobReceipt(Obj result,String uuid) =>
    result['uuid'] == uuid && uuid.isNotEmpty && RegExp(r'^[1-9][0-9]*$').hasMatch(txt(result['id']))
    && ['pending','publish'].contains(result['status']);

bool jobContactAuthorized(Map<String,String> values) =>
    (txt(values['phone']).isEmpty && txt(values['email']).isEmpty) || values['contact_authorized']=='1';

Map<String,String> jobProfileFields(Obj response) {
  const keys=['profession','specialty','experience','availability','mode','city','bio','public','revision'];
  final profile=obj(response['profile']);
  if (keys.any((k)=>profile[k] is! String) || !['0','1'].contains(profile['public']) || txt(profile['revision']).isEmpty) {
    throw const FormatException();
  }
  return {for(final k in keys) k:profile[k] as String};
}

Widget _jobColumns(List<Widget> children,{double minWidth=270,int maxColumns=3}) =>
  LayoutBuilder(builder:(c,size) {
    final count = ((size.maxWidth+12)/(minWidth+12)).floor().clamp(1,maxColumns);
    final width = (size.maxWidth - 12*(count-1))/count;
    return Wrap(spacing:12,runSpacing:12,children:[for (final w in children) SizedBox(width:width,child:w)]);
  });

Widget _jobField(Map<String,String> values,String name,String label,{int rows=1,int max=350,bool mandatory=false,VoidCallback? submit}) =>
  Builder(builder:(jobContext)=>TextFormField(
    key:ValueKey('jobs.$name'),initialValue:values[name] ?? '',
    minLines:rows,maxLines:rows==1 ? 1 : rows+4,maxLength:max,
    textInputAction:submit!=null ? TextInputAction.search : rows>1 ? TextInputAction.newline : TextInputAction.next,
    keyboardType:name=='email' ? TextInputType.emailAddress : name=='phone' ? TextInputType.phone : rows>1 ? TextInputType.multiline : TextInputType.text,
    decoration:InputDecoration(label:UmaLabel(label),counterText:'',alignLabelWithHint:rows>1),
    onChanged:(v)=>values[name]=v,
    onFieldSubmitted:submit==null ? null : (_)=>submit(),
    validator:(raw) {
      final value = txt(raw);
      if (mandatory && value.isEmpty) return umaValidation(jobContext,'Completa este campo.');
      if (name=='email' && value.isNotEmpty && !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) return umaValidation(jobContext,'Revisa el correo.');
      if (name=='phone' && value.isNotEmpty && (!RegExp(r'^[+0-9 ()-]{6,40}$').hasMatch(value) || value.replaceAll(RegExp(r'\D'),'').length<6)) return umaValidation(jobContext,'Revisa el teléfono.');
      return null;
    },
  ));

Widget _jobChoice(Map<String,String> values,String name,String label,Map<String,String> choices) =>
  DropdownButtonFormField<String>(
    key:ValueKey('jobs.$name'),isExpanded:true,
    initialValue:choices.containsKey(values[name]) ? values[name] : choices.keys.first,
    decoration:InputDecoration(label:UmaLabel(label)),
    items:[for(final e in choices.entries) DropdownMenuItem(value:e.key,child:UmaLabel(e.value,overflow:TextOverflow.ellipsis))],
    onChanged:(v)=>values[name]=v ?? '',
  );

class JobRoute extends StatelessWidget {
  final UmaStore s;
  final String path;
  final void Function(String) route;
  final void Function(Listing) detail;
  const JobRoute({super.key,required this.s,required this.path,required this.route,required this.detail});
  @override Widget build(BuildContext context) {
    final uri = Uri.parse(path);
    final key = _jobPath(uri.path);
    final profile = key == '/mi-perfil-talento/';
    final private = profile || key == '/publicar-empleo/';
    return Scaffold(body:SafeArea(top:false,child:ListView(
      padding:EdgeInsets.zero,children:[
        Padding(padding:const EdgeInsets.fromLTRB(14,14,14,24),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1340),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          if (private) _cover163('Empleos',profile?Icons.badge_outlined:Icons.post_add,'header-jobs'),
          if (private)
            ListenableBuilder(listenable:s,builder:(c,_) {
              if (!s.account.connected) return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                heading(profile ? 'Mi perfil profesional' : 'Publicar empleo',subtitle:'Inicia sesión para continuar.'),gap(),SessionPanel(s:s,route:route),
              ]);
              return _JobEditor(key:ValueKey(txt(s.account.profile['id'])),s:s,profile:profile,route:route);
            })
          else
            JobsHub(s:s,route:route,detail:detail,talent:key=='/buscar-talento/',initial:uri.queryParameters),
        ])))),UmaFooter(route:route),
      ],
    )));
  }
}

class JobsHub extends StatefulWidget {
  final UmaStore s;
  final void Function(String) route;
  final void Function(Listing) detail;
  final bool talent;
  final Map<String,String> initial;
  const JobsHub({super.key,required this.s,required this.route,required this.detail,this.talent=false,this.initial=const {}});
  @override State<JobsHub> createState()=>_JobsHubState();
}

class _JobsHubState extends State<JobsHub> {
  late Map<String,String> fields, applied;
  int generation=0, page=0, reset=0;
  bool loading=false,failed=false,more=false;
  List<Obj> items=[];
  Map<String,String> categories={};
  Obj metrics={};
  bool get talent=>widget.talent;
  bool get person=>talent && applied.containsKey('usuario');
  DateTime? _sync;
  @override void initState() {
    super.initState();
    fields=jobFilters(widget.initial,talent:talent);
    applied=Map.of(fields);
    _sync=widget.s.lastSync;
    widget.s.addListener(sync);
    unawaited(load());
  }
  void sync() {
    if (mounted && widget.s.online && _sync!=widget.s.lastSync && TickerMode.of(context)) {
      _sync=widget.s.lastSync;
      if (!loading) unawaited(load());
    }
  }
  @override void dispose() {
    widget.s.removeListener(sync);
    super.dispose();
  }
  Future<void> load({bool append=false}) async {
    final version=++generation;
    final target=append ? page+1 : 1;
    setState(() {
      loading=true; failed=false;
      if(!append) {items=[];more=false;page=0;}
    });
    try {
      final result=await widget.s.api.get(talent ? '$jobsEndpoint/talent' : jobsEndpoint,query:{...applied,'page':'$target'});
      if (!mounted || version!=generation) return;
      if(result['items'] is! List || result['page']!=target || result['more'] is! bool) throw const FormatException();
      final rows=objs(result['items']);
      if(rows.length>12 || rows.any((r)=>!RegExp(r'^[1-9]\d*$').hasMatch(txt(r['id'])))) throw const FormatException();
      if(person && rows.any((r)=>txt(r['id'])!=applied['usuario'])) throw const FormatException();
      final seen=items.map((v)=>txt(v['id'])).toSet();
      setState(() {
        items.addAll(rows.where((r)=>seen.add(txt(r['id']))));
        page=target;
        more=!person && result['more']==true;
        if (!append && !talent) {
          metrics=obj(result['metrics']);
          categories={for(final t in objs(result['categories'])) if(txt(t['slug']).isNotEmpty) txt(t['slug']):clean(t['name'])};
        }
      });
    } catch (_) {
      if(mounted && version==generation) setState(() { failed=true; if(!append)metrics={}; });
    } finally {
      if(mounted && version==generation) setState(()=>loading=false);
    }
  }
  void search() {
    FocusScope.of(context).unfocus();
    applied=jobFilters(fields,talent:talent);
    unawaited(load());
  }
  void clear() {fields={};reset++;search();}
  Widget filters() => panel(Column(key:ValueKey(reset),crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    _jobColumns([
      _jobField(fields,'q',talent?'Palabra clave':'Puesto o profesión',max:100,submit:search),
      _jobField(fields,'ubicacion','Ubicación',max:100,submit:search),
      if(talent)...[
        _jobField(fields,'profesion','Profesión',max:100,submit:search),
        _jobField(fields,'disponibilidad','Disponibilidad',max:100,submit:search),
      ] else ...[
        _jobChoice(fields,'tipo','Tipo',{'':'Todos',..._jobTypes}),
        _jobChoice(fields,'fecha','Fecha',{'':'Cualquier fecha',..._jobDates}),
        _jobChoice(fields,'categoria','Categoría',{'':'Todas',...categories,if(txt(fields['categoria']).isNotEmpty && !categories.containsKey(fields['categoria'])) txt(fields['categoria']):txt(fields['categoria'])}),
        _jobField(fields,'salario','Salario',max:100,submit:search),
        _jobField(fields,'experiencia','Experiencia',max:100,submit:search),
        _jobField(fields,'contrato','Tipo de contrato',max:100,submit:search),
      ],
      _jobField(fields,'modalidad','Modalidad',max:100,submit:search),
    ]),
    gap(12),
    Wrap(spacing:8,runSpacing:6,children:[
      FilledButton.icon(onPressed:search,icon:const Icon(Icons.search),label:UmaLabel(talent?'Buscar talento':'Buscar empleo')),
      TextButton(onPressed:clear,child:const UmaLabel('Limpiar filtros')),
    ]),
  ]));
  Widget personCard(Obj row) {
    final id=txt(row['id']);
    final subtitle=[clean(row['profession']),clean(row['city'])].where((x)=>x.isNotEmpty).join(' · ');
    return panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const CircleAvatar(backgroundColor:mint,child:Icon(Icons.person_outline,color:green)),gap(8),
      Text(clean(row['name']),style:const TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
      if(subtitle.isNotEmpty) Text(subtitle,style:const TextStyle(fontWeight:FontWeight.w600)),
      for(final k in ['bio','experience']) if(clean(row[k]).isNotEmpty)...[
        gap(8),Text(clean(row[k]),maxLines:person?null:4,overflow:person?TextOverflow.visible:TextOverflow.ellipsis),
      ],
      if(!person)...[gap(10),OutlinedButton(onPressed:()=>widget.route('/buscar-talento/?usuario=$id'),child:const UmaLabel('Ver perfil'))],
    ]));
  }
  Widget jobCard(Listing item) {
    final job=obj(item.raw['job']);
    final date=DateTime.tryParse(txt(item.raw['published_at']??item.raw['date']));
    final line=[job['company']??item.author['name'],job['location']??item.city,job['mode'],job['contract_type']].map(clean).where((s)=>s.isNotEmpty).join(' · ');
    final salary=[job['salary'],job['currency']].map(clean).where((s)=>s.isNotEmpty).join(' ');
    return panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      if(item.images.isNotEmpty)...[
        ClipRRect(borderRadius:BorderRadius.circular(10),child:SizedBox(height:150,child:listingImage(item))),gap(8),
      ],
      Text(item.title,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
      if(line.isNotEmpty)Text(line),
      if(txt(job['salary']).isNotEmpty) Text(salary,style:const TextStyle(color:green,fontWeight:FontWeight.w700)),
      gap(6),Text(item.excerpt.isEmpty?item.description:item.excerpt,maxLines:4,overflow:TextOverflow.ellipsis),
      if(date!=null)Text(MaterialLocalizations.of(context).formatMediumDate(date.toLocal()),style:Theme.of(context).textTheme.bodySmall),
      gap(10),OutlinedButton(onPressed:()=>widget.detail(item),child:const UmaLabel('Ver empleo')),
    ]));
  }
  @override Widget build(BuildContext c) {
    final catalog={if(!talent)for(final x in widget.s.listings) if(x.live)x.id:x};
    final jobs=failed && page==0 && !talent
        ? catalog.values.where((v)=>matchesCachedJob(v,applied)).toList()
        : talent ? <Listing>[] : items.map((r)=>Listing({...r,...?catalog[txt(r['id'])]?.raw,'job':obj(r['job'])})).where((v)=>v.live).toList();
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      if(talent)_cover163('Empleos',Icons.people_outline,'header-jobs')
      else ...[SectionPromo(online:widget.s.online,kind:'jobs',route:widget.route),gap(10)],
      heading(person?'Perfil profesional':talent?'Buscar talento':'Empleos',
        subtitle:talent ? null : 'Encuentra tu próxima oportunidad.',
        trailing:IconButton(tooltip:umaLocalize(c,'Actualizar'),onPressed:loading?null:()=>load(),icon:const Icon(Icons.refresh))),
      gap(10),
      Wrap(spacing:8,runSpacing:6,children:[
        if(!talent)FilledButton.icon(onPressed:()=>widget.route('/publicar-empleo/'),icon:const Icon(Icons.add),label:const UmaLabel('Publicar empleo')),
        if(!talent)OutlinedButton.icon(onPressed:()=>widget.route('/buscar-talento/'),icon:const Icon(Icons.people_outline),label:const UmaLabel('Buscar talento')),
        if(person)OutlinedButton(onPressed:()=>widget.route('/buscar-talento/'),child:const UmaLabel('Volver a buscar talento')),
        if(talent)OutlinedButton(onPressed:()=>widget.route('/empleos/'),child:const UmaLabel('Empleos')),
        OutlinedButton.icon(onPressed:()=>widget.route('/mi-perfil-talento/'),icon:const Icon(Icons.badge_outlined),label:const UmaLabel('Mi perfil profesional')),
      ]),
      if(!talent && metrics.isNotEmpty)...[gap(10),Wrap(spacing:8,runSpacing:4,children:[
        for(final x in {..._jobTypes,'today':'Hoy','24h':'Últimas 24 horas'}.entries) if(metrics[x.key] is int)
          ActionChip(label:Text([umaLocalize(c,x.value),txt(metrics[x.key])].join(' · ')),onPressed:(){
            final key=_jobTypes.containsKey(x.key)?'tipo':'fecha';
            fields={key:x.key};reset++;search();
          }),
      ])],
      if(!person)...[gap(),filters()],
      gap(),
      if(loading)const LinearProgressIndicator(),
      if(failed)...[
        UmaLabel(!talent && page==0 && jobs.isNotEmpty?'Se muestran los empleos guardados. Algunos filtros necesitan conexión.':'No se pudo actualizar la búsqueda.'),
        TextButton(onPressed:()=>load(append:page>0),child:const UmaLabel('Reintentar')),
      ],
      if(!loading && !failed && (talent ? items.isEmpty : jobs.isEmpty))
        empty(person?'Este perfil ya no está disponible.':talent?'No hay perfiles públicos que coincidan.':'No hay empleos que coincidan.'),
      if(talent && items.isNotEmpty) _jobColumns(items.map(personCard).toList(),maxColumns:person?1:3),
      if(!talent && jobs.isNotEmpty)...[
        heading(applied['fecha']=='24h'?'Últimas 24 horas':'Empleos recientes'),gap(10),
        _jobColumns(jobs.map(jobCard).toList()),
      ],
      if(more && !loading && !failed)...[gap(),OutlinedButton(onPressed:()=>load(append:true),child:const UmaLabel('Ver más resultados'))],
    ]);
  }
}

class JobFacts extends StatelessWidget {
  final Obj job;
  const JobFacts({super.key,required this.job});
  @override Widget build(BuildContext context) {
    const labels={'company':'Empresa','location':'Ubicación','requirements':'Requisitos','experience':'Experiencia','education':'Formación','contract_type':'Tipo de contrato','mode':'Modalidad','schedule':'Jornada','deadline':'Fecha límite','extra':'Información adicional'};
    final logo=txt(job['logo']);
    if(!validSite(logo) && labels.keys.every((k)=>clean(job[k]).isEmpty)) return const SizedBox.shrink();
    return panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(validSite(logo)) assetPicture(logo,height:64,semanticLabel:'Logotipo de la empresa'),
      heading('Información del empleo'),
      for(final row in labels.entries) if(clean(job[row.key]).isNotEmpty)...[
        gap(8),UmaLabel(row.value,style:const TextStyle(fontWeight:FontWeight.bold)),Text(clean(job[row.key])),
      ],
    ]));
  }
}

String jobPrice(Listing listing,Obj job) {
  if (job.isEmpty) return listing.price;
  final amount=clean(job['salary']);
  if(amount.isEmpty) return 'Salario a consultar';
  if(double.tryParse(amount)==null) return amount;
  return Listing({...listing.raw,'price':amount,'currency':job['currency']??listing.raw['currency']}).price;
}

class _JobEditor extends StatefulWidget {
  final UmaStore s;
  final bool profile;
  final void Function(String) route;
  const _JobEditor({super.key,required this.s,required this.profile,required this.route});
  @override State<_JobEditor> createState()=>_JobEditorState();
}

class _JobEditorState extends State<_JobEditor> {
  final form=GlobalKey<FormState>();
  final values=<String,String>{};
  final media=<String,List<MediaAttachment>>{};
  bool busy=false,ready=false,saved=false,conflict=false;
  String message='';
  int revision=0;
  @override void initState() {
    super.initState();
    if(widget.profile) {
      unawaited(read());
    } else {
      values.addAll({'uuid':uuid4(),'currency':'XAF','mode':'Presencial','contact_authorized':'0'});
      ready=true;
    }
  }
  void applyProfile(Obj data) {
    final profile=jobProfileFields(data);
    values..clear()..addAll(profile);
    revision++;
  }
  Future<void> read() async {
    if(busy)return;
    setState(() {busy=true;message='';});
    try {
      final result=await widget.s.account.call('GET','$jobsEndpoint/profile');
      if(!mounted)return;
      applyProfile(result);
      ready=true;conflict=false;
    } catch(_) {
      message='No se pudo cargar tu perfil. Vuelve a intentarlo antes de editar.';
    } finally {
      if(mounted)setState(()=>busy=false);
    }
  }
  Future<void> pick(String key) async {
    if(busy)return;
    setState(() {busy=true;message='';});
    try {
      final result=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['jpg','jpeg','png','webp'],withData:kIsWeb);
      if(!mounted || result==null)return;
      final file=result.files.single;
      if(file.size<=0 || file.size>8*1024*1024 || (file.bytes==null && (kIsWeb||file.path==null))) throw const FormatException();
      media[key]=[MediaAttachment(name:file.name,size:file.size,bytes:file.bytes,path:kIsWeb?null:file.path)];
    } catch(_) {
      message='Selecciona una imagen JPG, PNG o WebP de hasta 8 MB.';
    } finally {
      if(mounted)setState(()=>busy=false);
    }
  }
  Future<void> deadline() async {
    final now=DateTime.now();
    final selected=await showDatePicker(context:context,firstDate:DateUtils.dateOnly(now),lastDate:DateTime(now.year+5,12,31));
    if(mounted && selected!=null)setState(()=>values['deadline']=selected.toIso8601String().split('T').first);
  }
  Future<void> save() async {
    if(!ready || busy || saved || !widget.s.account.connected || form.currentState?.validate()!=true)return;
    if(!widget.profile && !jobContactAuthorized(values)) {
      setState(()=>message='Para incluir el correo o el teléfono, autoriza su publicación o borra esos campos.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {busy=true;message='';});
    try {
      final response=await widget.s.account.call('POST',widget.profile?'$jobsEndpoint/profile':'$jobsEndpoint/submit',
        body:Map<String,dynamic>.of(values),files:media.isEmpty?null:Map.of(media));
      if(!mounted)return;
      if(widget.profile) {
        applyProfile(response);
        message=values['public']=='1'?'Perfil guardado y visible en Buscar talento.':'Perfil guardado. No aparece en Buscar talento.';
      } else {
        if(!jobReceipt(response,txt(values['uuid']))) throw const FormatException();
        saved=true;
        message=response['existing']==true?'Esta oferta ya se había recibido. No se ha duplicado.':
          response['status']=='pending'?'Oferta recibida. Está pendiente de revisión.':'Oferta publicada.';
        if(response['status']=='publish') unawaited(widget.s.refresh(force:true));
      }
    } on ApiFailure catch(e) {
      conflict=widget.profile && e.status==409;
      message=switch(e.status) {
        400 => 'Revisa los campos, los datos de contacto y las imágenes.',
        401 || 403 => 'Comprueba tu sesión y tus permisos.',
        409 => widget.profile?'Tu perfil ha cambiado. Copia los cambios que quieras conservar antes de recargar.':'Comprueba tus anuncios antes de volver a intentarlo.',
        413 => 'Reduce el tamaño de las imágenes.',
        _ => 'No se confirmó el guardado. Vuelve a intentarlo.',
      };
    } catch(_) {
      message='No se confirmó el guardado. Comprueba la conexión y vuelve a intentarlo.';
    } finally {
      if(mounted)setState(()=>busy=false);
    }
  }
  Widget filePicker(String key,String label) => Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    OutlinedButton.icon(onPressed:()=>pick(key),icon:const Icon(Icons.image_outlined),label:UmaLabel(label)),
    if(media.containsKey(key))Row(children:[
      Expanded(child:Text(media[key]!.single.name,maxLines:2,overflow:TextOverflow.ellipsis)),
      IconButton(tooltip:umaLocalize(context,'Quitar imagen'),onPressed:()=>setState(()=>media.remove(key)),icon:const Icon(Icons.close)),
    ]),
  ]);
  List<Widget> professional()=>[
    const UmaLabel('Solo aparecerás en Buscar talento si activas la visibilidad. Se mostrarán tu nombre, profesión, ciudad, descripción y experiencia.'),
    gap(),
    _jobColumns([
      _jobField(values,'profession','Profesión'),
      _jobField(values,'specialty','Especialidad'),
      _jobField(values,'experience','Experiencia'),
      _jobField(values,'availability','Disponibilidad'),
      _jobField(values,'mode','Modalidad'),
      _jobField(values,'city','Ciudad de mi cuenta'),
    ]),
    gap(),_jobField(values,'bio','Descripción profesional',rows:4,max:6000),
    SwitchListTile(contentPadding:EdgeInsets.zero,value:values['public']=='1',
      onChanged:(v)=>setState(()=>values['public']=v?'1':'0'),title:const UmaLabel('Aparecer en Buscar talento')),
  ];
  List<Widget> offer()=>[
    const UmaLabel('Completa el puesto y la descripción. Las ofertas de los usuarios se revisan antes de publicarse.'),
    gap(),
    _jobColumns([
      _jobField(values,'title','Título del puesto *',max:160,mandatory:true),
      _jobField(values,'company','Empresa o anunciante'),
    ],maxColumns:2),
    gap(),_jobField(values,'description','Descripción *',rows:5,max:6000,mandatory:true),
    gap(),_jobField(values,'requirements','Requisitos',rows:3,max:6000),
    gap(),_jobColumns([
      _jobField(values,'experience','Experiencia'),
      _jobField(values,'education','Formación'),
      _jobField(values,'location','Ubicación'),
      _jobField(values,'salary','Salario'),
      _jobChoice(values,'currency','Moneda',const {'XAF':'XAF','EUR':'EUR','USD':'USD'}),
      _jobField(values,'contract_type','Tipo de contrato'),
      _jobChoice(values,'mode','Modalidad',_jobModes),
      _jobField(values,'schedule','Jornada'),
      Row(children:[
        Expanded(child:OutlinedButton.icon(onPressed:deadline,icon:const Icon(Icons.event_outlined),label:UmaLabel(values['deadline']??'Fecha límite'))),
        if(values.containsKey('deadline'))IconButton(tooltip:umaLocalize(context,'Quitar fecha'),onPressed:()=>setState(()=>values.remove('deadline')),icon:const Icon(Icons.close)),
      ]),
    ]),
    gap(),_jobField(values,'extra','Información adicional',rows:3,max:6000),
    gap(),const UmaLabel('Imágenes opcionales · JPG, PNG o WebP · Máximo 8 MB por imagen'),
    gap(8),_jobColumns([filePicker('featured_image','Imagen de la oferta'),filePicker('logo_image','Logotipo')],maxColumns:2),
    gap(),_jobColumns([
      _jobField(values,'email','Correo público',max:254),
      _jobField(values,'phone','Teléfono o WhatsApp público',max:40),
    ],maxColumns:2),
    CheckboxListTile(contentPadding:EdgeInsets.zero,value:values['contact_authorized']=='1',
      onChanged:(v)=>setState(()=>values['contact_authorized']=v==true?'1':'0'),title:const UmaLabel('Autorizo publicar los datos de contacto indicados.')),
  ];
  @override Widget build(BuildContext context)=>panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    heading(widget.profile?'Mi perfil profesional':'Publicar oferta de empleo'),gap(),
    if(ready && !saved)AbsorbPointer(absorbing:busy,child:Form(key:form,child:Column(
      key:ValueKey(revision),crossAxisAlignment:CrossAxisAlignment.stretch,children:widget.profile?professional():offer()))),
    if(message.isNotEmpty)...[gap(8),Semantics(liveRegion:true,child:UmaLabel(message,style:const TextStyle(fontWeight:FontWeight.w600))),gap(8)],
    if(busy) const LinearProgressIndicator()
    else if(!ready || conflict)OutlinedButton(onPressed:read,child:UmaLabel(conflict?'Descartar cambios y recargar':'Reintentar'))
    else if(saved)FilledButton(onPressed:()=>widget.route('/empleos/'),child:const UmaLabel('Volver a Empleos'))
    else FilledButton.icon(onPressed:save,icon:const Icon(Icons.check),label:UmaLabel(widget.profile?'Guardar perfil profesional':'Enviar oferta')),
  ]));
}
