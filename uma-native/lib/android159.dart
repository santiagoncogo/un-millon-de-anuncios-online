part of 'main.dart';

const _android159=MethodChannel('uma/android159');

class AndroidLockTile159 extends StatefulWidget {
 const AndroidLockTile159({super.key});
 @override State<AndroidLockTile159> createState()=>_AndroidLockTile159State();
}
class _AndroidLockTile159State extends State<AndroidLockTile159>{
 bool? enabled;
 bool busy=false;
 String message='';
 @override void initState(){super.initState();unawaited(read());}
 Future<void> read()async{
  try{
   final active=await _android159.invokeMethod<bool>('locked');
   if(mounted)setState(()=>enabled=active);
  }catch(_){if(mounted)setState(()=>message='No se pudo consultar la protección del dispositivo.');}
 }
 Future<void> change(bool next)async{
  if(busy||enabled==null)return;
  setState((){busy=true;message='';});
  try{
   if(await _android159.invokeMethod<bool>('configure',next)!=true)throw const FormatException();
   if(mounted)setState(()=>enabled=next);
  }catch(_){if(mounted)setState(()=>message='No se confirmó el cambio. Revisa el bloqueo de pantalla de Android.');}
  finally{if(mounted)setState(()=>busy=false);}
 }
 @override Widget build(BuildContext c)=>SwitchListTile(
  contentPadding:EdgeInsets.zero,secondary:const Icon(Icons.fingerprint),
  title:const UmaLabel('Bloquear UMA al salir'),
  subtitle:UmaLabel(message.isNotEmpty?message:'Al volver, usa la huella, el PIN, el patrón o la contraseña de Android.'),
  value:enabled==true,onChanged:busy||enabled==null?null:change);
}
class ShareDraft159 {
 final String text;
 final List<MediaAttachment> photos;
 const ShareDraft159(this.text,this.photos);
 factory ShareDraft159.parse(String input,List<dynamic> items){
  final clean=input.trim();
  if(clean.length>16000||items.length>5||(clean.isEmpty&&items.isEmpty))throw const FormatException('Contenido no válido');
  final images=<MediaAttachment>[];
  var total=0;
  for(final item in items){
   if(item is! Map)throw const FormatException();
   final ext=item['ext'],bytes=item['bytes'];
   if(!{'jpg','webp','png'}.contains(ext)||bytes is! Uint8List||bytes.isEmpty||bytes.length>8*1024*1024)throw const FormatException();
   total+=bytes.length;
   if(total>16*1024*1024)throw const FormatException();
   images.add(MediaAttachment(name:'uma-${images.length+1}.$ext',size:bytes.length,bytes:bytes));
  }
  return ShareDraft159(clean,List.unmodifiable(images));
 }
 void fillAd(Obj values,Map<String,List<MediaAttachment>> attachments){
  if(text.isNotEmpty)values['content']=text;
  if(photos.isNotEmpty)attachments['featured_image']=[photos.first];
  if(photos.length>1)attachments['gallery[]']=photos.skip(1).toList();
 }
}
Future<bool> confirmDraft159(BuildContext c,UmaStore s)async{
 if(s.draft.isEmpty)return true;
 final owner=s.account.sessionRevision;
 final replace=await showDialog<bool>(context:c,builder:(d)=>AlertDialog(
  title:const UmaLabel('¿Reemplazar el borrador guardado?'),
  content:const UmaLabel('Hay otro anuncio guardado en este dispositivo. Si continúas, se reemplazará por este anuncio.'),
  actions:[TextButton(onPressed:()=>Navigator.pop(d,false),child:const UmaLabel('Conservar anterior')),
   FilledButton(onPressed:()=>Navigator.pop(d,true),child:const UmaLabel('Reemplazar'))]));
 return c.mounted&&replace==true&&owner==s.account.sessionRevision;
}
bool _sharing159=false,_again159=false;
void attachShare159(_ShellState shell){
 _android159.setMethodCallHandler((call)async{
  if(call.method=='shared')await receiveShare159(shell);
  return null;
 });
}
void detachShare159()=>_android159.setMethodCallHandler(null);

Future<void> receiveShare159(_ShellState shell)async{
 if(!shell.mounted||!shell.s.ready||!isAndroid)return;
 if(_sharing159){_again159=true;return;}
 _sharing159=true;
 try{
  final item=await _android159.invokeMapMethod<String,dynamic>('peek');
  if(item==null||!shell.mounted)return;
  final id=item['id'] as int;
  if(item['error']==true){
   await _android159.invokeMethod<void>('discard',id);
   throw const FormatException();
  }
  final text=item['text'] as String;
  final n=item['count'] as int;
  final s=shell.s;
  final owner=s.account.sessionRevision;
  final target=await showDialog<String>(context:shell.context,builder:(c)=>AlertDialog(
    title:const UmaLabel('Compartir en UMA'),
    content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
     if(text.isNotEmpty)Text(text,maxLines:4,overflow:TextOverflow.ellipsis),
     if(n>0)Text('$n · ${umaLocalize(c,"Fotografías")}'),
     gap(10),const UmaLabel('Se abrirá un formulario para revisar los datos. Nada se publica automáticamente.'),
     if(n>1)const UmaLabel('Transporte utiliza solo la primera imagen.'),
     if(text.length>2500)const UmaLabel('Para Transporte, comparte un texto de hasta 2500 caracteres.'),
     gap(10),
     ListTile(leading:const Icon(Icons.campaign_outlined),title:const UmaLabel('Publicar anuncio'),onTap:()=>Navigator.pop(c,'ad')),
     if(text.length<=2500)ListTile(leading:const Icon(Icons.directions_car_outlined),title:const UmaLabel('Publicar transporte'),onTap:()=>Navigator.pop(c,'vehicle'))
    ])),
    actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const UmaLabel('Cancelar'))]));
  if(target==null||!shell.mounted||owner!=s.account.sessionRevision){
    await _android159.invokeMethod<void>('discard',id);return;
  }
  final raw=await _android159.invokeListMethod<dynamic>('receive',id);
  if(raw==null||raw.length!=n)throw const FormatException();
  final share=ShareDraft159.parse(text,raw);
  if(!shell.mounted||owner!=s.account.sessionRevision)return;
  final navigator=shell.contentNav.currentState;
  if(navigator==null)return;
  final view=target=='ad'?Scaffold(appBar:AppBar(title:const UmaLabel('Anuncio compartido')),body:Publication(s:s,shared:share))
    :TransportRegistrationPage(s:s,kind:'vehicle',shared:share);
  unawaited(navigator.push<void>(MaterialPageRoute<void>(builder:(_)=>view)));
 }on MissingPluginException{
 }catch(_){
  if(shell.mounted)ScaffoldMessenger.maybeOf(shell.context)?.showSnackBar(const SnackBar(content:UmaLabel('No se pudo importar. Comparte texto o hasta cinco fotos JPG, PNG o WebP, de 8 MB cada una y 16 MB en total.')));
 }finally{
  _sharing159=false;
  if(_again159&&shell.mounted){_again159=false;unawaited(receiveShare159(shell));}
 }
}
