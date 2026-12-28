part of 'main.dart';

const directoryApi='/wp-json/uma-flutter/v1/directories';
const _directoryMedia={'featured_image':'Foto principal o logotipo','gallery[]':'Galería de fotos','videos[]':'Vídeo del establecimiento'};

bool validDirectoryMedia(Map<String,List<MediaAttachment>> files) {
  var total=0;
  for(final entry in files.entries){
    final video=entry.key=='videos[]';
    if(!_directoryMedia.containsKey(entry.key)||entry.value.length>(entry.key=='gallery[]'?10:1))return false;
    final allowed=video?['mp4','webm','mov']:['jpeg','jpg','png','webp'];
    for(final f in entry.value){
      if(!f.name.contains('.')||!allowed.contains(f.name.split('.').last.toLowerCase())||
          f.size<=0||f.size>(video?24:8)*1024*1024)return false;
      total+=f.size;
    }
  }
  return total<=32*1024*1024;
}
bool directoryReceipt(Obj result,String uuid)=>uuid.isNotEmpty&&result['uuid']==uuid&&
  (int.tryParse(txt(result['id']))??0)>0&&['pending','publish'].contains(result['status']);

class DirectoryFormPage extends StatelessWidget{
  final UmaStore s;
  final String initialType;
  const DirectoryFormPage({super.key,required this.s,this.initialType='local'});
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const UmaLabel('Crear directorio')),
    body:SafeArea(child:ListenableBuilder(listenable:s.account,builder:(c,_){
      if(!s.account.connected)return ListView(padding:const EdgeInsets.all(16),children:[
        const UmaLabel('Inicia sesión para registrar tu negocio.'),gap(),SessionPanel(s:s,route:(path)=>openSite(c,path))
      ]);
      return _DirectoryEditor(key:ValueKey(s.account.profile['id']),s:s,initialType:initialType);
    })));
}

class _DirectoryEditor extends StatefulWidget{
  final UmaStore s;
  final String initialType;
  const _DirectoryEditor({super.key,required this.s,required this.initialType});
  @override State<_DirectoryEditor> createState()=>_DirectoryEditorState();
}
class _DirectoryEditorState extends State<_DirectoryEditor>{
  final form=GlobalKey<FormState>();
  final uuid=uuid4();
  final values=<String,String>{};
  final media=<String,List<MediaAttachment>>{};
  Obj types={},schemas={},countries={},regions={},cities={};
  String type='local',country='GQ',status='';
  bool loading=true,busy=false,sent=false,consent=false;
  int generation=0;
  @override void initState(){
    super.initState();
    unawaited(load());
  }
  Future<void> load({String? code})async{
    final seq=++generation;
    setState((){
      loading=true;status='';
      if(code!=null){
        country=code;regions={};cities={};
        values.remove('region');values.remove('city');
      }
    });
    try{
      final data=await widget.s.account.call('GET','$directoryApi/options',query:code==null?null:{'country':code});
      if(!mounted||seq!=generation)return;
      if(data['country']!=country)throw const FormatException();
      if(code==null){
        final available=obj(data['types']),fields=obj(data['schemas']);
        if(!available.containsKey('local')||!obj(data['countries']).containsKey('GQ')||
           available.keys.any((k)=>objs(fields[k]).isEmpty))throw const FormatException();
        types=available;schemas=fields;countries=obj(data['countries']);
        type=types.containsKey(widget.initialType)?widget.initialType:'local';
      }
      regions=obj(data['regions']);cities=obj(data['cities']);
    }catch(_){
      if(mounted&&seq==generation)status=types.isEmpty?'No se pudo obtener el formulario.':'Escribe la provincia y la ciudad a mano.';
    }finally{
      if(mounted&&seq==generation)setState(()=>loading=false);
    }
  }
  Future<void> pick(String key)async{
    if(busy)return;
    setState((){busy=true;status='';});
    try{
      final video=key=='videos[]';
      final r=await FilePicker.platform.pickFiles(type:FileType.custom,
        allowedExtensions:video?['mp4','webm','mov']:['jpg','jpeg','png','webp'],
        allowMultiple:key=='gallery[]',withData:kIsWeb);
      if(r==null||!mounted)return;
      final batch=[for(final f in r.files)MediaAttachment(name:f.name,size:f.size,path:kIsWeb?null:f.path,bytes:f.bytes)];
      if(batch.any((f)=>f.bytes==null&&f.path==null)||!validDirectoryMedia({...media,key:batch})){
        status='Comprueba el formato, la cantidad y el tamaño de los archivos.';
      }else{media[key]=batch;}
    }catch(_){status='No se pudo abrir el archivo. Vuelve a elegirlo.';}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> submit()async{
    if(busy||sent||loading)return;
    if(!form.currentState!.validate()||!consent){
      setState(()=>status='Revisa los campos marcados y confirma el envío.');
      return;
    }
    setState((){busy=true;status='';});
    try{
      final result=await widget.s.account.call('POST','$directoryApi/create',body:{
        for(final e in values.entries)e.key:e.value.trim(),
        'directory_type':type,'country':country,'uuid':uuid,'consent':true,
        for(final k in _directoryMedia.keys)'${k.replaceAll('[]','')}_count':media[k]?.length??0,
      },files:media);
      if(!mounted)return;
      if(!directoryReceipt(result,uuid))throw const FormatException();
      sent=true;
      status=result['status']=='publish'?'Tu ficha ya está publicada.':'Ficha n.º ${result['id']} recibida. Está pendiente de revisión.';
      media.clear();
    }on ApiFailure catch(e){
      status=switch(e.status){
        409=>'Se está tramitando tu solicitud. Espera unos segundos antes de reintentar.',
        413||422=>'Revisa el tamaño y el formato de los archivos adjuntos.',
        429=>'Se ha alcanzado el límite de solicitudes. Vuelve a intentarlo en una hora.',
        400=>'Revisa el nombre, la ubicación y los datos de contacto.',
        _=>'No se ha podido confirmar el envío. Puedes reintentarlo.',
      };
    }catch(_){status='No se ha podido confirmar el envío. Puedes reintentarlo.';}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Widget field(String name,String label,{bool mandatory=false,int lines=1,int limit=140,String kind='text'}){
    return TextFormField(key:ValueKey('$name-${name.startsWith('specific_')?type:['city','region'].contains(name)?country:''}'),
      initialValue:values[name]??'',maxLength:limit,minLines:lines,maxLines:lines,
      keyboardType:switch(kind){'email'=>TextInputType.emailAddress,'tel'=>TextInputType.phone,'url'=>TextInputType.url,'number'=>TextInputType.number,_=>lines==1?TextInputType.text:TextInputType.multiline},
      decoration:InputDecoration(label:UmaLabel(mandatory?'$label *':label),counterText:''),
      onChanged:(v)=>values[name]=v,validator:(raw){
        final v=raw?.trim()??'';
        if(v.isEmpty)return mandatory?umaValidation(context,'Completa este campo.'):null;
        if(kind=='number'&&!RegExp(r'^[0-9]{1,15}$').hasMatch(v))return umaValidation(context,'Indica un número entero positivo.');
        if(kind=='email'&&!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v))return umaValidation(context,'Revisa la dirección de correo.');
        if(kind=='tel'&&!RegExp(r'^[+0-9 ()-]{6,40}$').hasMatch(v))return umaValidation(context,'Revisa el número de teléfono.');
        if(kind=='url'){
          final u=Uri.tryParse(v);
          if(u==null||!['https','http'].contains(u.scheme)||u.host.isEmpty||u.userInfo.isNotEmpty)return umaValidation(context,'Introduce un enlace completo.');
        }
        return null;
      });
  }
  Widget choice(String name,String label,Obj opts,String selected,ValueChanged<String> apply,{bool optional=false})=>
    DropdownButtonFormField<String>(key:ValueKey('$name-$type-$selected'),isExpanded:true,
      initialValue:opts.containsKey(selected)?selected:null,decoration:InputDecoration(label:UmaLabel(label)),
      items:[if(optional)const DropdownMenuItem(value:'',child:UmaLabel('Sin indicar')),
        for(final e in opts.entries)DropdownMenuItem(value:e.key,child:name=='country'?countryLabel163(e.key,txt(e.value)):Text(txt(e.value),maxLines:1,overflow:TextOverflow.ellipsis))],
      onChanged:(v){if(v!=null)apply(v);});
  Widget specific(Obj f){
    final key=txt(f['name']),label=txt(f['label']),kind=txt(f['kind']),opts=obj(f['options']);
    if(kind=='select')return choice(key,label,opts,values[key]??'',(v)=>setState(()=>values[key]=v),optional:true);
    if(kind=='multi'){
      final selected=(values[key]??'').split(', ').where((v)=>v.isNotEmpty).toSet();
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[UmaLabel(label),Wrap(spacing:6,children:[
        for(final e in opts.entries)FilterChip(label:Text(txt(e.value)),selected:selected.contains(e.key),
          onSelected:(yes)=>setState((){
            if(yes){selected.add(e.key);}else{selected.remove(e.key);}
            values[key]=selected.join(', ');
          }))
      ])]);
    }
    return field(key,label,kind:kind);
  }
  Widget section(String title,List<Widget> children)=>Padding(padding:const EdgeInsets.only(bottom:12),
    child:panel(Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[heading(title),for(final w in children)...[gap(12),w]])));
  @override Widget build(BuildContext c){
    if(types.isEmpty||sent)return Center(child:Padding(padding:const EdgeInsets.all(18),child:Column(
      mainAxisSize:MainAxisSize.min,children:[
        if(loading)const CircularProgressIndicator()else ...[
          if(sent)const Icon(Icons.check_circle_outline,color:green,size:48),
          UmaLabel(status),gap(),FilledButton(onPressed:sent?()=>Navigator.of(c).maybePop():()=>load(),
            child:UmaLabel(sent?'Volver':'Reintentar'))
        ]
      ])));
    final regionCode=regions.keys.where((k)=>regions[k]==values['region']).firstOrNull;
    final towns=cities['$country-$regionCode'];
    return SingleChildScrollView(padding:const EdgeInsets.all(14),child:Center(
      child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1240),child:AbsorbPointer(absorbing:busy,
        child:Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          const PromoTile158(label:'Crear mi directorio',scene:'directories',icon:Icons.storefront_outlined,height:130,description:'Presenta tu negocio y tus servicios a nuevos clientes.'),gap(12),
          section('Tu negocio',[
            choice('type','Tipo de directorio',types,type,(v)=>setState((){
              if(type!=v)values.removeWhere((k,_)=>k.startsWith('specific_'));
              type=v;
            })),
            field('title','Nombre comercial',mandatory:true,limit:160),
            field('description','Descripción',mandatory:true,lines:4,limit:5000),
          ]),
          section('Ubicación y cobertura',[
            choice('country','País *',countries,country,(v){if(country!=v)unawaited(load(code:v));}),
            if(loading)const LinearProgressIndicator(),
            if(regions.length>12)choice('preset','Seleccionar región',regions,regionCode??'',(code)=>setState((){
              values['region']=txt(regions[code]);values.remove('city');
            }))else if(regions.isNotEmpty)Wrap(spacing:5,children:[
              for(final e in regions.entries)ChoiceChip(label:Text(txt(e.value)),selected:values['region']==e.value,
                onSelected:(_)=>setState((){
                  if(values['region']!=e.value)values.remove('city');
                  values['region']=txt(e.value);
                }))
            ]),
            KeyedSubtree(key:ValueKey('region-$regionCode'),child:field('region','Provincia o región',mandatory:true)),
            if(towns is List)Wrap(spacing:5,children:[
              for(final t in towns)ChoiceChip(label:Text(txt(t)),selected:values['city']==t,
                onSelected:(_)=>setState(()=>values['city']=txt(t)))
            ]),
            KeyedSubtree(key:ValueKey('city-$regionCode-${towns is List&&towns.contains(values['city'])?values['city']:''}'),
              child:field('city','Ciudad o localidad',mandatory:true)),
            _fields157([field('zone','Barrio o zona'),field('address','Dirección',limit:350)]),
            field('google_maps_url','Enlace de Google Maps',kind:'url',limit:700),
            field('services','Otros servicios',lines:3,limit:1500),
          ]),
          section('Datos de contacto',[
            _fields157([field('contact_name','Persona de contacto'),field('email','Correo electrónico',kind:'email',limit:254),
            field('phone','Teléfono',kind:'tel',limit:40),field('whatsapp','WhatsApp',kind:'tel',limit:40)]),
            field('website','Página web',kind:'url',limit:700),
          ]),
          section('Características del negocio',[for(final f in objs(schemas[type]))specific(f)]),
          section('Fotos y vídeo',[
            const UmaLabel('Fotos JPG, PNG o WebP de hasta 8 MB. Galería de hasta 10 fotos. Vídeo MP4, MOV o WebM de hasta 24 MB. Máximo total de 32 MB.'),
            for(final entry in _directoryMedia.entries)...[
              OutlinedButton.icon(onPressed:()=>pick(entry.key),icon:Icon(entry.key=='videos[]'?Icons.videocam_outlined:Icons.photo_library_outlined),
                label:UmaLabel(entry.value)),
              for(final file in media[entry.key]??const <MediaAttachment>[])ListTile(contentPadding:EdgeInsets.zero,
                title:Text(file.name,maxLines:1,overflow:TextOverflow.ellipsis),
                trailing:IconButton(icon:const Icon(Icons.close),tooltip:umaLocalize(c,'Quitar archivo'),
                  onPressed:()=>setState(()=>media[entry.key]?.remove(file)))),
            ]
          ]),
          OutlinedButton.icon(icon:const Icon(Icons.preview_outlined),label:const UmaLabel('Vista previa'),onPressed:(){
            showDialog<void>(context:c,builder:(dialog)=>AlertDialog(
              title:Text(values['title']??'Nombre comercial'),
              content:SingleChildScrollView(child:Text([values['city'],values['region'],values['description'],
                values['services'],values['phone'],values['whatsapp'],values['email'],values['website']]
                .whereType<String>().where((v)=>v.trim().isNotEmpty).join('\n\n'))),
              actions:[TextButton(onPressed:()=>Navigator.pop(dialog),child:const UmaLabel('Cerrar'))]));
          }),
          CheckboxListTile(contentPadding:EdgeInsets.zero,value:consent,onChanged:(v)=>setState(()=>consent=v??false),
            title:const UmaLabel('Autorizo que la ficha y sus datos de contacto se muestren públicamente tras la revisión.')),
          if(status.isNotEmpty)Semantics(liveRegion:true,child:UmaLabel(status)),
          if(busy)const LinearProgressIndicator(),gap(),
          FilledButton.icon(onPressed:busy||loading?null:submit,icon:const Icon(Icons.send_outlined),label:const UmaLabel('Enviar para revisión')),
        ]))))));
  }
}
