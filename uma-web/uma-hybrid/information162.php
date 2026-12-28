<?php
defined('ABSPATH') || exit;

// Only the public document renderers used by the parent theme. Never run
// arbitrary page shortcodes or render the private commercial help centre.
const UMA162_DOCS=[
 '/privacidad/'=>'mv_render_privacy_full','/terminos/'=>'mv_render_terms_full',
 '/cookies/'=>'mv_render_cookies_full','/seguridad/'=>'mv_render_security_full',
 '/publicidad/'=>'mv_render_advertising_full','/publicacion/'=>'mv_render_publishing_full',
 '/transporte-legal/'=>'mv_render_transport_legal_full','/aviso-legal/'=>'mv_render_disclaimer_full',
 '/contacto-legal/'=>'mv_render_contact_legal_full','/roles-permisos/'=>'mv_render_roles_full',
];
function uma162_information($request){
 $path=$request->get_param('path');
 if(!is_string($path)||(!isset(UMA162_DOCS[$path])&&!in_array($path,[
  '/contacto/','/ayuda-transporte/','/sobre-nosotros/','/centro-de-informacion/',
  '/nuestros-servicios/','/metodos-de-pago/','/servicios-digitales/','/aplicacion/'
 ],true)))return new WP_Error('uma_page','Ruta no disponible.',['status'=>404]);
 $p=get_page_by_path(trim($path,'/'),OBJECT,['page']);
 if(!uma161_public_page($p)||!is_post_publicly_viewable($p))return new WP_Error('uma_page','Documento no disponible.',['status'=>404]);
 $renderer=UMA162_DOCS[$path]??'';
 $html=$renderer&&function_exists($renderer)?$renderer():'';
 if(!$html&&!in_array($path,['/centro-de-informacion/','/aplicacion/'],true)){
   $html=strip_shortcodes((string)$p->post_content);
 }
 $text=wp_strip_all_tags(preg_replace('#</(?:h[1-6]|p|li|div|tr|header|article)>|<br\s*/?>#i',"\n",(string)$html));
 $rows=array_values(array_filter(array_map('trim',preg_split('/[\r\n]+/',html_entity_decode($text,ENT_QUOTES|ENT_HTML5,'UTF-8'))),
  static fn($s)=>$s!==''&&!preg_match('/^\[[^\]]+\]$/D',$s)));
 $res=new WP_REST_Response(['title'=>wp_strip_all_tags($p->post_title),'paragraphs'=>$rows]);
 $res->header('Cache-Control','private, no-store');
 return $res;
}
add_action('rest_api_init',static function(){
 register_rest_route('uma-flutter/v1','/information',['methods'=>'GET','permission_callback'=>'__return_true','callback'=>'uma162_information']);
});
add_filter('rest_post_dispatch',static function($response,$server,$request){
 if(!($response instanceof WP_REST_Response)||$response->get_status()!==200)return $response;
 $route=$request->get_route();
 // Studio decision notices predate the path field. Preserve the original
 // event IDs and the per-user permission checks when enabling the shortcut.
 if($route==='/uma-flutter/v1/inbox'&&$request->get_method()==='GET'){
  $d=$response->get_data();
  if(is_array($d)&&!empty($d['user_id'])&&is_array($d['items']??null)){
   foreach($d['items'] as $key=>$row){
    if(is_array($row)&&empty($row['context'])&&empty($row['href'])&&in_array($row['title']??'',[
      'Solicitud de plan · Aprobado','Solicitud de plan · Rechazado'],true)){
      $d['items'][$key]['context']='plans';
      $d['items'][$key]['href']='/mis-solicitudes-planes/';
    }
   }
   $response->set_data($d);
  }
 }
 if($route==='/uma-flutter/v1/account/profile'&&is_callable(['UMA_Studio_Downloads131','staff'])&&class_exists('UMA_Studio_Identity')){
  $d=$response->get_data();
  if(is_array($d)&&!empty($d['owner'])){
   $d['studio']=(bool)UMA_Studio_Downloads131::staff(get_user_by('id',(int)$d['owner']));
   $response->set_data($d);
  }
 }
 if($route==='/uma-flutter/v1/page'&&$request->get_method()==='GET'){
  $path=$request->get_param('path');
  if(is_string($path)&&isset(UMA162_DOCS[$path])&&function_exists(UMA162_DOCS[$path])){
   $info=uma162_information($request);
   if($info instanceof WP_REST_Response)return $info;
  }
 }
 return $response;
},30,3);
