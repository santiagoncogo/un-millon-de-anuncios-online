<?php
defined('ABSPATH') || exit;
require_once __DIR__.'/profile159.php';
require_once __DIR__.'/alerts159.php';
require_once __DIR__.'/seo163.php';
require_once __DIR__.'/installed-play.php';
require_once __DIR__.'/centro168.php';
require_once __DIR__.'/editorial169.php';
require_once __DIR__.'/studio169.php';
require_once __DIR__.'/almacen169.php';
require_once __DIR__.'/comercio170.php';
require_once __DIR__.'/conexion171.php';
require_once __DIR__.'/descargas171.php';
require_once __DIR__.'/fotos174.php';
require_once __DIR__.'/permisos175.php';
require_once __DIR__.'/clasica171.php';
// The private push extension is supplied by the local theme package only.
if (is_readable(__DIR__.'/inc/uma-push-167/uma-push-167.php')
    && !defined('UMA167_FILE') && !function_exists('uma167_ready') && !class_exists('UMA167_Studio',false)) {
    require_once __DIR__.'/avisos168.php';
    require_once __DIR__.'/inc/uma-push-167/uma-push-167.php';
}
function uma158_theme_ready(): bool {
 return function_exists('uma156_route') && is_readable(__DIR__.'/app/index.html') && is_readable(__DIR__.'/app/main.dart.js');
}
add_action('after_switch_theme', static function(){
 // Child themes have their own mods. Copy only missing settings, not content.
 $parent=get_option('theme_mods_uma2268',[]);
 $child=get_theme_mods();if(!is_array($child))$child=[];
 if(is_array($parent))foreach($parent as $key=>$value)if(!array_key_exists($key,$child))set_theme_mod($key,$value);
});
add_action('admin_init',static function(){
 register_setting('uma158_theme_visual','uma158_theme_visual_enabled',['type'=>'string','default'=>'0','sanitize_callback'=>static fn($value)=>$value==='1'?'1':'0']);
});
add_action('admin_menu',static function(){
 add_theme_page('UMA · Interfaz visual','UMA · Interfaz visual','manage_options','uma158-theme',static function(){
  if(!current_user_can('manage_options'))return;
  echo '<div class="wrap"><h1>UMA — interfaz del tema</h1><p>El complemento funcional UMA debe seguir activo. Primero verifica la vista previa. Si desactivas esta opción, la vista del complemento anterior sigue disponible.</p>';
  echo '<p>'.(uma158_theme_ready()?'Archivos y complemento disponibles.':'Faltan archivos compilados o el complemento funcional. No activar.').'</p>';
  echo '<p><a class="button" href="'.esc_url(home_url('/?uma2027=theme')).'" target="_blank" rel="noopener">Vista previa del tema</a></p>';
  echo '<form method="post" action="options.php">';
  settings_fields('uma158_theme_visual');
  echo '<p><label><input type="checkbox" name="uma158_theme_visual_enabled" value="1" '.checked(get_option('uma158_theme_visual_enabled','0'),'1',false).'> Utilizar la interfaz del tema en las rutas compatibles</label></p>';
  submit_button();echo '</form><p>Recuperación clásica: <a href="'.esc_url(home_url('/?uma2027=classic')).'">abrir versión clásica</a>.</p></div>';
 });
});
add_action('template_redirect',static function(){
 if(!uma158_theme_ready()||is_admin()||wp_doing_ajax()||is_feed()||is_embed()||is_preview())return;
 if(!in_array($_SERVER['REQUEST_METHOD']??'GET',['GET','HEAD'],true))return;
 $mode=isset($_GET['uma2027'])&&is_string($_GET['uma2027'])?sanitize_key(wp_unslash($_GET['uma2027'])):'';
 if(in_array($mode,['classic','flutter'],true))return; // explicit original plugin or classic fallback.
 $preview=$mode==='theme';
 if(!$preview&&get_option('uma158_theme_visual_enabled','0')!=='1')return;
 $route=uma156_route();
 if($route===''&&!is_customize_preview()&&($_SERVER['REQUEST_METHOD']??'')==='GET'){
  $path=wp_parse_url($_SERVER['REQUEST_URI']??'/',PHP_URL_PATH);
  if(!is_string($path)||substr($path,0,2)==='//'||array_diff(array_keys($_GET),['uma2027','mv_lang','utm_source','utm_medium','utm_campaign']))return;
  $path=trailingslashit($path);
  $virtual=['/planes-publicidad/','/planes-pendientes/','/mis-solicitudes-planes/','/buscar-directorios/','/planes-publicacion/','/buscar-empleo/','/publicar-empleo/','/mi-perfil-talento/','/buscar-talento/','/notificaciones/','/crear-directorio/','/vincular-canal-whatsapp/','/vincular-grupo-whatsapp/'];
  $docs=['/privacidad/','/terminos/','/cookies/','/seguridad/','/contacto-legal/','/aviso-legal/','/transporte-legal/','/roles-permisos/','/ayuda-transporte/','/contacto/','/servicios-digitales/','/nuestros-servicios/','/sobre-nosotros/','/metodos-de-pago/'];
  if(is_404()&&in_array($path,$virtual,true)){
   $route=$path;
  }elseif(is_page()&&get_post_status()==='publish'&&get_post_field('post_password',get_queried_object_id())===''&&in_array($path,array_merge($virtual,$docs),true))$route=$path;
 }
 if($route==='')return;
 $html=file_get_contents(__DIR__.'/app/index.html');if($html===false||strpos($html,'flutter_bootstrap.js')===false)return;
 if(is_404())status_header(200);
 if(!defined('DONOTCACHEPAGE'))define('DONOTCACHEPAGE',true);
 do_action('litespeed_control_set_nocache','UMA theme bootstrap');
 nocache_headers();
 header('Cache-Control: private, no-cache, no-store, must-revalidate');
 header('Content-Type: text/html; charset=UTF-8');
 $html=uma163_document($html,$route,$preview);
 // Preserve the exact bridge metadata generated by 157. No private data in caches.
 $nonce=is_user_logged_in()?wp_create_nonce('wp_rest'):'';
 $google=function_exists('uma1500_social_configured')&&function_exists('uma1500_social_start_url')&&uma1500_social_configured('google')?uma1500_social_start_url('google'):'';
 $html=uma159_browser_controls($html);
 if(!$preview && $route==='/' && is_front_page()) $html=uma160_home_beacon($html);
 echo str_replace('</head>','<meta name="uma-route" content="'.esc_attr($route).'"><meta name="uma-rest-nonce" content="'.esc_attr($nonce).'"><meta name="uma-google-start" content="'.esc_attr($google).'"><meta name="uma-visual-owner" content="theme-176"></head>',$html);
 exit;
},-2);

require_once __DIR__.'/link159.php';
require_once __DIR__.'/campaigns159.php';
require_once __DIR__.'/favorites159.php';

require_once __DIR__.'/visits160.php';
