<?php
/**
 * Plugin Name: UMA · Portada de las aplicaciones
 * Description: Portada, documentos públicos y gestión de solicitudes de planes en UMA para la web, Android y Windows.
 * Version: 1.2.0
 * Requires PHP: 8.0
 */
defined('ABSPATH') || exit;
const UMA161_SERVICES = ['transport'=>'Transporte','directories'=>'Directorios','jobs'=>'Empleos','community'=>'Canales y grupos','fleet'=>'Importación','publish'=>'Video Stock','marketing'=>'Planes','education'=>'Educación'];
const UMA161_COUNTS = ['recent'=>20,'featured'=>8,'viewed'=>8];

function uma161_plain($value,$max){
    $s=is_string($value)?sanitize_text_field($value):'';
    $s=preg_replace('/[<>\x00-\x1f\x7f\x{202a}-\x{202e}\x{2066}-\x{2069}]/u','',$s);
    return preg_match('/^.{0,'.$max.'}/us',(string)$s,$m)?trim($m[0]):'';
}
function uma161_settings($input){
    $a=is_array($input)?$input:[];
    $services=[];
    foreach(UMA161_SERVICES as $id=>$label){
        $rank=$a['order'][$id]??null;
        if(is_numeric($rank)&&$rank>=1&&$rank<=8)$services[$id]=(int)$rank;
    }
    if(!$services)$services=array_combine(array_keys(UMA161_SERVICES),range(1,8));
    asort($services,SORT_NUMERIC);
    $pages=[];
    foreach(array_slice((array)($a['pages']??[]),0,6) as $id){
        if(is_scalar($id)&&preg_match('/^[1-9][0-9]{0,11}$/D',(string)$id))$pages[(int)$id]=(int)$id;
    }
    $out=['order'=>$services,'notice'=>uma161_plain($a['notice']??'',180),'pages'=>array_values($pages)];
    // Only presentation choices. The app never accepts code, permissions or a download URL.
    $out['accent']=in_array($a['accent']??null,['blue','green','teal'],true)?$a['accent']:'green';
    $out['radius']=in_array($a['radius']??null,[8,14,22,'8','14','22'],true)?(int)$a['radius']:14;
    $out['invitations']=!in_array($a['invitations']??true,['0',false,0],true);
    $v=$a['securityBuild']??0;
    $out['securityBuild']=is_scalar($v)&&preg_match('/^[0-9]{1,6}$/D',(string)$v)?(int)$v:0;
    foreach(UMA161_COUNTS as $key=>$default){
        $n=$a[$key]??null;
        $out[$key]=is_numeric($n)&&$n>=1&&$n<=24?(int)$n:$default;
    }
    return $out;
}
function uma161_read(){return uma161_settings(get_option('uma161_home',[]));}
function uma161_public_page($p){
    return $p instanceof WP_Post && $p->post_type==='page' && $p->post_status==='publish' && $p->post_password==='';
}
function uma161_feed(){
    $a=uma161_read();
    $data=['services'=>array_keys($a['order']),'notice'=>$a['notice'],'pages'=>[]];
    foreach(['accent','radius','invitations','securityBuild'] as $field)$data[$field]=$a[$field];
    foreach(UMA161_COUNTS as $key=>$default)$data[$key]=$a[$key];
    foreach($a['pages'] as $id){
        $page=get_post($id);
        if(!uma161_public_page($page))continue;
        $title=uma161_plain($page->post_title,90);
        if($title!=='')$data['pages'][]=['id'=>$id,'title'=>$title];
    }
    $out=new WP_REST_Response(['success'=>true,'schema'=>1,'data'=>$data]);
    $out->header('Cache-Control','no-store, max-age=0');
    return $out;
}
add_action('rest_api_init',static function(){
    register_rest_route('uma-hybrid/v1','/home',['methods'=>'GET','permission_callback'=>'__return_true','callback'=>'uma161_feed']);
});
function uma161_touch(){update_option('uma161_revision',str_replace('-','',wp_generate_uuid4()),false);}
foreach(['add_option_uma161_home','update_option_uma161_home','delete_option_uma161_home'] as $hook)add_action($hook,'uma161_touch');
function uma161_page_change($id){if(in_array((int)$id,uma161_read()['pages'],true))uma161_touch();}
add_action('save_post_page','uma161_page_change');
add_action('deleted_post','uma161_page_change');
function uma161_marker($response,$server,$request){
    if($request->get_route()!=='/uma-flutter/v1/revisions'||!($response instanceof WP_REST_Response)||$response->get_status()!==200)return $response;
    $payload=$response->get_data();
    if(($payload['success']??false)!==true||!is_array($payload['data']??null))return $response;
    $stamp=get_option('uma161_revision','');
    $payload['data']['home']=is_string($stamp)&&preg_match('/^[a-f0-9]{32}$/D',$stamp)?$stamp:str_repeat('0',32);
    $response->set_data($payload);
    return $response;
}
add_filter('rest_post_dispatch','uma161_marker',20,3);
add_action('admin_init',static function(){
    register_setting('uma161_group','uma161_home',['type'=>'array','sanitize_callback'=>'uma161_settings','show_in_rest'=>false]);
});
add_action('admin_menu',static function(){
    add_options_page('UMA · Aplicaciones','UMA · Aplicaciones','manage_options','uma-hybrid','uma161_admin');
});
function uma161_admin(){
    if(!current_user_can('manage_options'))return;
    $a=uma161_read();
    $pages=get_pages(['post_status'=>'publish','sort_column'=>'post_title','hierarchical'=>false]);
    ?>
    <div class="wrap"><h1>Portada de UMA para Android y Windows</h1>
    <p>Los cambios se aplican desde la versión 2.0.18 al sincronizar. Las páginas se abren con el diseño de WordPress.</p>
    <form action="options.php" method="post">
    <?php settings_fields('uma161_group'); ?>
    <h2>Apariencia y pruebas</h2>
    <p>Desde la versión 2.0.20, la web y las aplicaciones sincronizan estos ajustes. Se mantienen la franja verde y la navegación azul.</p>
    <p><label>Color de los botones principales <select name="uma161_home[accent]">
    <?php foreach(['green'=>'Verde UMA','blue'=>'Azul UMA','teal'=>'Verde azulado'] as $key=>$label): ?>
    <option value="<?php echo esc_attr($key); ?>" <?php selected($a['accent'],$key); ?>><?php echo esc_html($label); ?></option>
    <?php endforeach; ?></select></label></p>
    <p><label>Esquinas de botones <select name="uma161_home[radius]">
    <?php foreach([8=>'Suaves',14=>'Clásicas',22=>'Redondeadas'] as $key=>$label): ?>
    <option value="<?php echo (int)$key; ?>" <?php selected($a['radius'],$key); ?>><?php echo esc_html($label); ?></option>
    <?php endforeach; ?></select></label></p>
    <p><label>Invitación para probar Android <select name="uma161_home[invitations]">
    <option value="1" <?php selected($a['invitations'],true); ?>>Activada</option>
    <option value="0" <?php selected($a['invitations'],false); ?>>Desactivada</option></select></label></p>
    <h2>Actualizaciones de seguridad</h2>
    <p><label>Compilación recomendada <input type="number" required min="0" max="999999" name="uma161_home[securityBuild]" value="<?php echo (int)$a['securityBuild']; ?>"></label></p>
    <p>El valor 0 desactiva el aviso. Introduce únicamente el código de una versión publicada y disponible para los usuarios. Se mostrará un aviso en las aplicaciones compatibles anteriores a ese código. Los parches nativos requieren instalar la actualización.</p>
    <h2>Aviso público</h2>
    <input aria-label="Aviso público" type="text" class="large-text" maxlength="180" name="uma161_home[notice]" value="<?php echo esc_attr($a['notice']); ?>">
    <h2>Accesos a páginas públicas</h2>
    <?php for($i=0;$i<6;$i++): ?>
    <p><label>Página <?php echo $i+1; ?> <select style="max-width:80%" name="uma161_home[pages][]"><option value="0">Sin enlace</option>
    <?php foreach($pages as $p)if(uma161_public_page($p)): ?>
    <option value="<?php echo (int)$p->ID; ?>" <?php selected($a['pages'][$i]??0,$p->ID); ?>><?php echo esc_html($p->post_title); ?></option>
    <?php endif; ?></select></label></p>
    <?php endfor; ?>
    <h2>Servicios principales</h2><p>Usa del 1 al 8 para ordenar. El 0 oculta el acceso de la portada. Si todos están a cero se recupera el orden original.</p>
    <?php foreach(UMA161_SERVICES as $id=>$label): ?>
    <p><label><input type="number" min="0" max="8" required name="uma161_home[order][<?php echo esc_attr($id); ?>]" value="<?php echo (int)($a['order'][$id]??0); ?>"> <?php echo esc_html($label); ?></label></p>
    <?php endforeach; ?>
    <h2>Anuncios por sección</h2>
    <?php foreach(['recent'=>'Recientes','featured'=>'Destacados','viewed'=>'Más vistos'] as $id=>$label): ?>
    <p><label><input type="number" min="1" max="24" required name="uma161_home[<?php echo esc_attr($id); ?>]" value="<?php echo (int)$a[$id]; ?>"> <?php echo esc_html($label); ?></label></p>
    <?php endforeach; submit_button(); ?>
    </form></div>
    <?php
}

require_once __DIR__.'/plans162.php';
require_once __DIR__.'/captions162.php';
require_once __DIR__.'/information162.php';
