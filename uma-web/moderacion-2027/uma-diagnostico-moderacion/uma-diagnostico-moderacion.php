<?php
/**
 * Plugin Name: UMA · Diagnóstico de moderación
 * Description: Comprueba permisos por anuncio y permite observar un ID durante 15 minutos. No publica, cambia estados ni envía avisos.
 * Version: 1.0.0
 * Requires PHP: 7.4
 */
namespace UMA\DiagnosticoModeracion;
defined('ABSPATH') || exit;

const KEY = 'uma_diag_moderacion_v1';
const PAGE = 'uma-diagnostico-moderacion';
function permitido() {
    return current_user_can('manage_options') && current_user_can('list_users');
}
function anuncio($id) {
    if (!$id || !permitido()) return false;
    $p=get_post($id);
    if (!$p || !in_array($p->post_type,['post','mv_listing'],true) || $p->post_password!==''
        || !current_user_can('edit_post',$p->ID)) return false;
    return $p;
}
function resumen($id) {
    $p=anuncio($id);
    if (!$p) return [];
    $tipo=get_post_type_object($p->post_type);
    if (!$tipo || empty($tipo->cap->publish_posts)) return [];
    $rows=[];
    foreach (get_users(['role'=>'administrator','fields'=>'ID','number'=>100,'orderby'=>'ID','order'=>'ASC']) as $uid) {
        $rows[(int)$uid]=[user_can($uid,'edit_others_posts'),user_can($uid,'edit_post',$id),
            user_can($uid,$tipo->cap->publish_posts)];
    }
    $flags=[];
    foreach (['mv_suspended','mv_archived','mv_expired','mv_rejected_at'] as $key) {
        if (get_post_meta($id,$key,true)) $flags[]=$key;
    }
    if ('1'===(string)get_user_meta((int)$p->post_author,'mv_marketplace_manual_blocked',true)) $flags[]='Bloqueo manual del autor';
    $trial=get_option('uma_android_private_trial',[]);
    if (!empty($trial['owner']) && (int)$trial['owner']===(int)$p->post_author
        && (int)($trial['until']??0)>=time()) $flags[]='Ensayo privado activo para el autor';
    return ['estado'=>$p->post_status,'tipo'=>$p->post_type,'filas'=>$rows,'marcas'=>$flags,
        'reconocido'=>function_exists('uma156_listing')?(bool)uma156_listing($id):null,
        'vencido'=>function_exists('uma156_expired')?(bool)uma156_expired($id):null,
        'filtros'=>has_filter('rest_endpoints','UMA\\Revision2027\\envolver')!==false &&
            has_filter('rest_request_after_callbacks','UMA\\Revision2027\\comprobar')!==false,
        'completo'=>trim($p->post_title)!=='' && trim(wp_strip_all_tags($p->post_content))!==''];
}
function borrar() { delete_transient(KEY); }
register_deactivation_hook(__FILE__,__NAMESPACE__.'\\borrar');
function comenzar($id) {
    if (!anuncio($id)) return false;
    return set_transient(KEY,['id'=>(int)$id,'hasta'=>time()+900,'eventos'=>[]],900);
}
function fuente() {
    if (wp_doing_cron()) return 'Tarea programada';
    $cliente=$_SERVER['HTTP_X_UMA_CLIENT']??'';
    if (in_array($cliente,['web','android','windows'],true)) return 'Cliente declarado '.$cliente;
    if (wp_doing_ajax()) return 'AJAX';
    if (defined('REST_REQUEST') && REST_REQUEST) return 'REST sin identificar';
    return is_admin()?'Escritorio WP':'Web u otro';
}
function estado($v) {
    return in_array($v,['publish','pending','draft','trash','private','future','auto-draft','new'],true)?$v:'otro';
}
function observar($id,$etapa,$antes,$despues,$http=0) {
    static $busy=false;
    if ($busy || !$id) return;
    $busy=true;
    try {
        $t=get_transient(KEY);
        if (!is_array($t) || (int)$t['id']!==(int)$id || $t['hasta']<=time()) return;
        $t['eventos'][]=[gmdate('H:i:s'),fuente(),$etapa,estado($antes),estado($despues),(int)$http];
        $t['eventos']=array_slice($t['eventos'],-36);
        set_transient(KEY,$t,max(1,$t['hasta']-time()));
    } finally { $busy=false; }
}
function filtrar($data,$args,$original=[]){
    $id=(int)($args['ID']??0);
    if ($id && in_array($data['post_type']??'',['post','mv_listing'],true)) {
        observar($id,'Solicitado → filtrado',$original['post_status']??$args['post_status']??'', $data['post_status']??'');
    }
    return $data;
}
function cambio($nuevo,$previo,$p){
    if (in_array($p->post_type,['post','mv_listing'],true)) observar($p->ID,'Transición en WordPress',$previo,$nuevo);
}
function respuesta($r,$server,$req){
    if ($req->get_method()==='POST' && preg_match('~^/uma-flutter/v1/listings/([1-9][0-9]{0,14})/edit/?$~D',$req->get_route(),$m)) {
        $id=(int)$m[1];
        $intent=$req->get_param('intent');
        $log=get_transient(KEY);
        if (is_array($log) && (int)$log['id']===$id && is_object($r) && method_exists($r,'get_status')) {
            observar($id,'Respuesta Flutter',$intent==='approve'?'publish':'',get_post_status($id),$r->get_status());
        }
    }
    return $r;
}
add_action('plugins_loaded',static function(){
    $t=get_transient(KEY);
    if (!is_array($t) || empty($t['id']) || $t['hasta']<=time()) return;
    add_filter('wp_insert_post_data',__NAMESPACE__.'\\filtrar',PHP_INT_MAX,3);
    add_action('transition_post_status',__NAMESPACE__.'\\cambio',PHP_INT_MAX,3);
    add_filter('rest_post_dispatch',__NAMESPACE__.'\\respuesta',PHP_INT_MAX,3);
},99);
function gestionar(){
    if (($_SERVER['REQUEST_METHOD']??'')!=='POST' || !permitido()) wp_die('Acceso denegado','',['response'=>403]);
    check_admin_referer('uma_diag_panel');
    $id=isset($_POST['anuncio'])&&is_string($_POST['anuncio'])?absint($_POST['anuncio']):0;
    if (($_POST['modo']??'')==='borrar') borrar();
    elseif (($_POST['modo']??'')!=='iniciar' || !comenzar($id)) wp_die('No se inició el diagnóstico.');
    wp_safe_redirect(add_query_arg(['page'=>PAGE,'anuncio'=>$id],admin_url('tools.php')));
    exit;
}
add_action('admin_post_uma_diag_gestion',__NAMESPACE__.'\\gestionar');
function formulario($id,$modo){
    echo '<form method="post" action="'.esc_url(admin_url('admin-post.php')).'">';
    wp_nonce_field('uma_diag_panel');
    echo '<input type="hidden" name="action" value="uma_diag_gestion"><input type="hidden" name="anuncio" value="'.(int)$id.'">';
    echo '<input type="hidden" name="modo" value="'.esc_attr($modo).'">';
    echo '<p><button type="submit" class="button">'.($modo==='iniciar'?'Observar este ID durante 15 minutos':'Detener y borrar registro').'</button></p>';
    echo '</form>';
}
function si($v) { return $v===null?'Sin dato':($v?'Sí':'No'); }
function pantalla(){
    if (!permitido()) wp_die('Acceso denegado','',['response'=>403]);
    $id=isset($_GET['anuncio'])&&is_string($_GET['anuncio'])?absint($_GET['anuncio']):0;
    echo '<div class="wrap"><h1>Diagnóstico de moderación UMA</h1><form method="get"><input type="hidden" name="page" value="'.PAGE.'">';
    echo '<label>ID del anuncio <input name="anuncio" type="number" min="1" required value="'.($id?:'').'"></label> <button class="button">Consultar sin modificar</button></form>';
    $t=get_transient(KEY);
    $activo=is_array($t) && $t['hasta']>time();
    if ($activo) {
        echo '<p>Observación en curso hasta las '.esc_html(gmdate('H:i:s',$t['hasta'])).' UTC. Solo se observa un anuncio a la vez.</p>';
        if (anuncio($t['id'])) echo '<p>ID observado '.(int)$t['id'].'</p>';
        formulario($id,'borrar');
    }
    $v=resumen($id);
    if (!$v) { echo ($id?'<p>No disponible para esta cuenta.</p>':'').'</div>';return; }
    echo '<h2>Registro '.(int)$id.' · '.esc_html($v['tipo']).' · '.esc_html($v['estado']).'</h2>';
    foreach (['reconocido'=>'Reconocido por UMA','vencido'=>'Vencido según el puente','completo'=>'Título y descripción presentes','filtros'=>'Filtros de moderación cargados'] as $k=>$label)
        echo '<p>'.esc_html($label).' · '.si($v[$k]).'</p>';
    echo '<p>Marcas presentes · '.esc_html(implode(', ',$v['marcas'])?:'Ninguna de las consultadas').'</p>';
    echo '<table class="widefat striped"><thead><tr><th>Administrador</th><th>Editar ajenos</th><th>Editar este registro</th><th>Publicar este tipo</th></tr></thead><tbody>';
    foreach ($v['filas'] as $uid=>$fila) {
        echo '<tr><td>ID '.(int)$uid.'</td>';
        foreach ($fila as $b) echo '<td>'.si($b).'</td>';
        echo '</tr>';
    }
    echo '</tbody></table><p>Los permisos de WordPress no incluyen todas las reglas de pago o vigencia del motor. La consulta no inicia sesión como otro usuario.</p>';
    echo '<p>La observación opcional guarda temporalmente las etapas, estados, canal declarado, hora y código de respuesta. No guarda textos, sesiones ni nombres. Solo registra operaciones posteriores a su inicio. No publica ni bloquea ninguna acción.</p>';
    if (!$activo) formulario($id,'iniciar');
    elseif ((int)$t['id']===$id) {
        echo '<h2>Eventos recientes en UTC</h2><p>Actualiza la página para ver nuevos eventos. La respuesta HTTP se registra solo en la ruta de edición de UMA Flutter.</p>';
        echo '<table class="widefat striped"><thead><tr><th>Hora</th><th>Origen</th><th>Etapa</th><th>Entrada</th><th>Salida</th><th>HTTP</th></tr></thead><tbody>';
        foreach ($t['eventos'] as $fila) {
            echo '<tr>';foreach ($fila as $valor) echo '<td>'.esc_html((string)($valor?:'—')).'</td>';echo '</tr>';
        }
        echo '</tbody></table>';
    }
    echo '</div>';
}
add_action('admin_menu',static function(){
    if (permitido()) add_management_page('Diagnóstico de moderación UMA','Diagnóstico UMA','manage_options',PAGE,__NAMESPACE__.'\\pantalla');
});
