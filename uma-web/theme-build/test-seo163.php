<?php
if (PHP_SAPI!=='cli')exit;
define('ABSPATH',__DIR__);
function add_action(...$params){}
function remove_action(...$params){$GLOBALS['removed'][]=$params;}
function get_option($key,$default=''){return $GLOBALS['options'][$key]??$default;}
function esc_html($s){return htmlspecialchars($s,ENT_QUOTES);}
function esc_attr($s){return esc_html($s);}
function esc_url($s){return esc_html($s);}
function home_url($p){return 'https://test.invalid'.$p;}
function get_stylesheet_directory_uri(){return home_url('/theme');}
function wp_json_encode($d,$o=0){return json_encode($d,$o);}
function is_singular($types){return !empty($GLOBALS['listing']);}
function is_category(){return false;}
function get_queried_object_id(){return 7;}
function get_post_status($id){return 'publish';}
function get_post_field($field,$id,$mode=''){return $field==='post_password'?$GLOBALS['password']:'Oferta </script><script>bad()</script> "envío"';}
function is_post_publicly_viewable($id){return true;}
function get_permalink($id){return home_url('/anuncio-publico/');}
function wp_strip_all_tags($s){return strip_tags($s);}
class UMA_Studio_Account_Entry131{}
function uma162_information(){}
function uma158_theme_ready(){return true;}
function uma156_route(){return $GLOBALS['route'];}
function is_admin(){return false;}
function wp_doing_ajax(){return false;}
function is_feed(){return false;}
function is_embed(){return false;}
function is_preview(){return false;}
function is_customize_preview(){return false;}
function sanitize_key($s){return $s;}
function wp_unslash($s){return $s;}
require __DIR__.'/uma-flutter-2027-theme/seo163.php';
function check163($ok,$label){
 if(!$ok)throw new RuntimeException($label);
 $GLOBALS['passed']++;
}
$passed=0;
$html='<html><head><meta name="description" content="old"><title>Old</title><link rel="canonical" href="old"></head><body><script src="flutter_bootstrap.js"></script></body></html>';
foreach(uma163_sections() as $path=>[$title,$description,$scene]){
 $h=uma163_document($html,$path,false);
 check163(substr_count($h,'<title>')===1&&str_contains($h,'<title>'.$title.' | '),$path.' title');
 check163(substr_count($h,'name="description"')===1&&str_contains($h,esc_attr($description)),$path.' description');
 check163(substr_count($h,'rel="canonical"')===1&&str_contains($h,'href="'.home_url($path).'"'),$path.' canonical');
 check163(str_contains($h,'property="og:image"')&&str_contains($h,'promo158-'.$scene.'.webp'),$path.' photo');
 preg_match('~type="application/ld\+json">(.+?)</script>~',$h,$m);
 check163(json_decode($m[1],true)['url']===home_url($path)&&str_contains($h,'flutter_bootstrap.js'),$path.' schema');
}
foreach(['/notificaciones/','/crear-directorio/','/mis-solicitudes-planes/','/planes-pendientes/','/perfil/','/publicar/','/publicar-empleo/','/editar-anuncio/?id=99','/buscar/?s=private','/anuncios/?id=99'] as $path){
 $h=uma163_document($html,$path,false);
 check163(str_contains($h,'noindex,nofollow')&&!preg_match('/og:|ld\+json|canonical|private|99/',$h),$path.' privacy');
}
check163(uma163_metadata('/planes/',false)[3]===home_url('/planes-publicidad/'),'alias');
check163(uma163_metadata('/planes/',true)===null,'preview');
$options=['blog_public'=>0];
check163(uma163_metadata('/',false)===null,'site private');
$listing=true;$password='private';$options=[];
check163(uma163_metadata('/anuncios/?id=7',false)===null,'password');
$password='';
check163(!str_contains(uma163_document($html,'/anuncios/?id=7',false),'<script>bad()'),'markup');
$removed=[];$_SERVER['REQUEST_METHOD']='GET';$route='/perfil/';
uma163_inline_studio();
$options['uma158_theme_visual_enabled']='1';
$_GET['uma2027']='classic';uma163_inline_studio();
$_GET=[];$route='';uma163_inline_studio();
check163(!$removed,'classic, disabled and non Flutter pages');
$route='/perfil/';uma163_inline_studio();
check163($removed===[['template_redirect',['UMA_Studio_Account_Entry131','prepare'],-50]],'only remove legacy overlay');
echo "OK ".$passed." validations for ".count(uma163_sections())." public routes, protected screens and Studio.\n";
