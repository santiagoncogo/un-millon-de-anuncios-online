<?php
/** Controles de presentación de la primera fase. Solo dos funciones de consulta. */
namespace UMA\Comercio170;
defined('ABSPATH') || exit;

const OPTION = 'uma170_comercio';
const ACTION = 'uma170_guardar_comercio';
const PAGE = 'uma-comercio';
const FLAGS = ['compare'=>'Comparador de anuncios', 'search'=>'Búsqueda mejorada'];

function authorized() {
    $uid = get_current_user_id();
    return $uid > 0 && is_super_admin($uid) && current_user_can('manage_options') && current_user_can('edit_theme_options');
}

function seal($revision, $compare, $search) {
    return wp_hash(OPTION.'|'.get_current_blog_id().'|'.$revision.'|'.(int)$compare.'|'.(int)$search, 'auth');
}

function state() {
    $row = get_option(OPTION, null);
    $empty = ['revision'=>0, 'compare'=>false, 'search'=>false];
    if (!is_array($row) || count($row)!==4 ||
        !is_int($row['revision']??null) || $row['revision']<1 || $row['revision']>=PHP_INT_MAX ||
        !is_bool($row['compare']??null) || !is_bool($row['search']??null) || !is_string($row['seal']??null) ||
        !hash_equals(seal($row['revision'],$row['compare'],$row['search']),$row['seal'])) return $empty;
    unset($row['seal']);
    return $row;
}

function read_public() {
    $s = state();
    return new \WP_REST_Response(['schema'=>1,'compare'=>$s['compare'],'search'=>$s['search']],200,
        ['Cache-Control'=>'no-store, max-age=0','X-Content-Type-Options'=>'nosniff']);
}

function routes() {
    register_rest_route('uma-centro/v1','/comercio',[
        'methods'=>'GET','permission_callback'=>'__return_true','callback'=>__NAMESPACE__.'\\read_public'
    ]);
}

function menu() {
    if (authorized()) add_theme_page('Comercio UMA','Comercio UMA','manage_options',PAGE,__NAMESPACE__.'\\screen');
}

function screen() {
    if (!authorized()) wp_die('Acceso restringido a superadministración.', '', ['response'=>403]);
    $s=state();
    echo '<div class="wrap"><h1>Comercio UMA</h1><p>Activa por separado las funciones disponibles en las versiones compatibles de UMA. Estos controles solo cambian la consulta de anuncios. Las compras y los pagos permanecen fuera de esta fase.</p>';
    if (isset($_GET['guardado']) && $_GET['guardado']==='1') echo '<div class="notice notice-success"><p>Configuración guardada.</p></div>';
    echo '<form method="post" action="'.esc_url(admin_url('admin-post.php')).'">';
    echo '<input type="hidden" name="action" value="'.esc_attr(ACTION).'"><input type="hidden" name="revision" value="'.(int)$s['revision'].'">';
    wp_nonce_field(ACTION.'_'.$s['revision'],'_uma170_nonce',false);
    echo '<table class="form-table" role="presentation">';
    foreach (FLAGS as $id=>$label) {
        echo '<tr><th scope="row"><label for="uma170-'.esc_attr($id).'">'.esc_html($label).'</label></th><td>';
        echo '<select id="uma170-'.esc_attr($id).'" name="'.esc_attr($id).'">';
        echo '<option value="0"'.selected($s[$id],false,false).'>Desactivado</option>';
        echo '<option value="1"'.selected($s[$id],true,false).'>Activado</option></select></td></tr>';
    }
    echo '</table><p>Para volver al comportamiento anterior, desactiva la función correspondiente y guarda los cambios.</p>';
    submit_button('Guardar cambios','primary','',true);
    echo '</form></div>';
}

/** The caller receives an HTTP status only. No form values are reflected. */
function save($method, $input) {
    if (!authorized()) return 403;
    if ($method!=='POST') return 405;
    if (!is_array($input) || count($input)!==5 || ($input['action']??null)!==ACTION ||
        !is_string($input['revision']??null) || !preg_match('/^(?:0|[1-9][0-9]{0,18})$/D',$input['revision'])) return 400;
    foreach (FLAGS as $id=>$label) if (!in_array($input[$id]??null,['0','1'],true)) return 400;
    if (!is_string($input['_uma170_nonce']??null) || !wp_verify_nonce($input['_uma170_nonce'],ACTION.'_'.$input['revision'])) return 403;
    // Serialise concurrent submissions, then check the revision again inside the lock.
    $lock=OPTION.'_lock';
    if (!add_option($lock,time(),'',false)) return 409;
    try {
        $s=state();
        if ((string)$s['revision']!==$input['revision']) return 409;
        $compare=$input['compare']==='1';
        $search=$input['search']==='1';
        if ($s['revision'] && $s['compare']===$compare && $s['search']===$search) return 200;
        $revision=$s['revision']+1;
        if ($revision>=PHP_INT_MAX) return 409;
        $next=compact('revision','compare','search');
        $next['seal']=seal($revision,$compare,$search);
        return update_option(OPTION,$next,false) && state()['revision']===$revision ? 200 : 500;
    } finally {
        delete_option($lock);
    }
}

function handle() {
    $code=save($_SERVER['REQUEST_METHOD']??'',wp_unslash($_POST));
    if ($code!==200) {
        $messages=[400=>'Revisa las dos opciones del formulario.',403=>'Acceso o comprobación de seguridad no válidos.',
            405=>'Se requiere el formulario de configuración.',409=>'La configuración cambió o está ocupada. Recarga la página.',
            500=>'No se pudo verificar el guardado. Revisa las opciones antes de repetir.'];
        wp_die(esc_html($messages[$code]), '', ['response'=>$code]);
    }
    wp_safe_redirect(admin_url('themes.php?page='.PAGE.'&guardado=1'),303);
    exit;
}

add_action('admin_menu',__NAMESPACE__.'\\menu',91);
add_action('admin_post_'.ACTION,__NAMESPACE__.'\\handle');
add_action('rest_api_init',__NAMESPACE__.'\\routes');
