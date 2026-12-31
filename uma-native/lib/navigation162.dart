part of 'main.dart';
const officialPages162=<String,String>{
 '/centro-de-informacion/':'Centro de ayuda','/contacto/':'Contacto',
 '/privacidad/':'Privacidad','/terminos/':'Términos','/cookies/':'Cookies',
 '/seguridad/':'Seguridad','/aviso-legal/':'Aviso legal','/publicidad/':'Política de publicidad',
 '/publicacion/':'Normas de publicación','/transporte-legal/':'Condiciones de transporte',
 '/contacto-legal/':'Contacto legal','/roles-permisos/':'Roles y permisos',
 '/ayuda-transporte/':'Ayuda de transporte','/aplicacion/':'Nuestras aplicaciones',
 '/sobre-nosotros/':'Sobre nosotros','/nuestros-servicios/':'Nuestros servicios',
 '/servicios-digitales/':'Servicios digitales','/metodos-de-pago/':'Métodos de pago',
};
const _services162=<(IconData,String,String)>[
 (Icons.storefront_outlined,'Buscar directorios','/directorios/'),
 (Icons.add_business_outlined,'Crear mi directorio','/crear-directorio/'),
 (Icons.work_outline,'Buscar empleos','/buscar-empleo/'),
 (Icons.post_add,'Publicar empleo','/publicar-empleo/'),
 (Icons.person_search_outlined,'Buscar talento','/buscar-talento/'),
 (Icons.badge_outlined,'Mi perfil profesional','/mi-perfil-talento/'),
 (Icons.forum_outlined,'Canales y grupos','/comunidad-whatsapp/'),
 (Icons.link,'Vincular canal','/vincular-canal-whatsapp/'),
 (Icons.group_add_outlined,'Vincular grupo','/vincular-grupo-whatsapp/'),
 (Icons.directions_bus_outlined,'Buscar transporte','/buscar-transporte/'),
 (Icons.add_road,'Vincular transporte','/vincular-transporte/'),
 (Icons.route_outlined,'Rutas y horarios','/rutas-de-transporte/'),
 (Icons.video_library_outlined,'Vídeos y Stories','/video-stock/'),
];
const _commercial162=<(IconData,String,String)>[
 (Icons.article_outlined,'Planes de publicación','/planes-publicacion/'),
 (Icons.campaign_outlined,'Planes de publicidad','/planes-publicidad/'),
 (Icons.pending_actions_outlined,'Gestionar mis solicitudes','/mis-solicitudes-planes/'),
];
Widget noticeEntry162(UmaStore s,VoidCallback open,{bool primary=false})=>
 ListenableBuilder(listenable:s.account,builder:(c,_){
  final count=unread157(s.account);
  return ListTile(key:ValueKey(primary?'left-notices':'open-notices'),dense:true,
    leading:Badge.count(count:count,isLabelVisible:count>0,child:const Icon(Icons.notifications_outlined,color:green)),
    title:const UmaLabel('Notificaciones'),onTap:open);
 });
List<Widget> menuEntries162(UmaStore s,ValueChanged<String> choose,{bool primary=false}){
 Widget row((IconData,String,String) entry)=>ListTile(dense:true,
   leading:Icon(entry.$1,color:green),title:UmaLabel(entry.$2),onTap:()=>choose(entry.$3));
 Widget group(String label)=>Padding(padding:const EdgeInsetsDirectional.fromSTEB(14,15,8,5),
    child:UmaLabel(label,style:const TextStyle(fontSize:14,fontWeight:FontWeight.bold)));
 return [
  group('Publicaciones y planes'),
  if(!primary)row((Icons.post_add,'Publicar anuncio','/publicar/')),
  for(final e in _commercial162)row(e),
  row((Icons.manage_accounts_outlined,s.account.connected?'Mis anuncios':'Entrar o crear cuenta','/mi-cuenta/')),
  if(s.account.connected&&s.account.profile['moderation'] is Map)
   row((Icons.admin_panel_settings_outlined,'Pendientes de moderación','/panel-admin-publicaciones/')),
  group('Servicios'),
  for(final e in _services162)row(e),
  group('Ayuda y privacidad'),
  for(final p in officialPages162.entries)row((switch(p.key){
    '/privacidad/'=>Icons.privacy_tip_outlined,'/contacto/'=>Icons.contact_support_outlined,
    '/centro-de-informacion/'=>Icons.support_agent,'/aplicacion/'=>Icons.apps,
    _=>Icons.description_outlined},p.value,p.key)),
  row((Icons.storage_outlined,'Almacenamiento','/app-almacenamiento/')),
 ];
}
List<String> pageBody162(dynamic raw){
 if(raw is! List)return const [];
 return raw.whereType<String>().map((s)=>s.trim()).where((s)=>s.isNotEmpty&&!RegExp(r'^\[[^\]]+\]$').hasMatch(s)).toList();
}
List<Widget> actions162(BuildContext c,String path){
 final support=path=='/centro-de-informacion/'||path=='/nuestros-servicios/';
 final contact=support||const {'/contacto/','/contacto-legal/','/servicios-digitales/','/sobre-nosotros/'}.contains(path);
 return [
 if(support)for(final a in [..._commercial162,..._services162])
  ListTile(leading:Icon(a.$1,color:green),title:UmaLabel(a.$2),trailing:const Icon(Icons.chevron_right),onTap:()=>openSite(c,a.$3)),
 if(contact)...[
  FilledButton.icon(onPressed:()=>showWhatsApp(c),icon:const Icon(Icons.chat_outlined),label:const UmaLabel('Contactar por WhatsApp')),
  OutlinedButton.icon(onPressed:()=>openLink(c,Uri(scheme:'mailto',path:'info@unmillondeanuncios.online')),icon:const Icon(Icons.email_outlined),label:const UmaLabel('Escribir a UMA'))],
 if(path=='/publicacion/'||path=='/publicidad/'||path=='/metodos-de-pago/')
  for(final a in _commercial162)OutlinedButton.icon(onPressed:()=>openSite(c,a.$3),icon:Icon(a.$1),label:UmaLabel(a.$2)),
 if(path=='/ayuda-transporte/')FilledButton(onPressed:()=>openSite(c,'/transporte/'),child:const UmaLabel('Transporte y movilidad')),
 if(officialPages162.containsKey(path))TextButton.icon(
  onPressed:()=>openLink(c,publicInstallRoute171(path)?_publicDownloads171(c):Uri.https(host,path,{'uma2027':'classic'})),icon:const Icon(Icons.open_in_new),label:const UmaLabel('Abrir página oficial')),
 ];
}
