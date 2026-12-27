<?php
/**
 * Plugin Name: UMA Flutter 2027 - Vista previa
 * Description: Interfaz unificada Flutter y borrado reversible de anuncios propios.
 * Version: 2.0.7.1
 */
defined('ABSPATH') || exit;
add_action('template_redirect', function () {
    if (is_admin() || !is_front_page() || is_feed() || is_preview() || is_customize_preview() || $_SERVER['REQUEST_METHOD'] !== 'GET') return;
    $mode = isset($_GET['uma2027']) && is_string($_GET['uma2027']) ? sanitize_key(wp_unslash($_GET['uma2027'])) : '';
    if ($mode === 'classic') return;
    $preview = $mode === 'flutter';
    $active = get_option('uma_flutter_home_enabled', '0') === '1';
    if (!$preview && !$active) return;
    if (!$preview && wp_parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) !== wp_parse_url(home_url('/'), PHP_URL_PATH)) return;
    if (!defined('DONOTCACHEPAGE')) define('DONOTCACHEPAGE', true);
    do_action('litespeed_control_set_nocache','UMA Flutter bootstrap');
    $index = __DIR__ . '/app/index.html';
    if (!is_readable($index)) return;
    nocache_headers();
    if ($preview) header('X-Robots-Tag: noindex, nofollow');
    header('Content-Type: text/html; charset=UTF-8');
    if (($_GET['vista'] ?? '') === 'movil') {
        echo '<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>UMA · comprobación móvil</title><style>html,body{margin:0;background:#dcece2;display:grid;place-items:center;min-height:100vh}iframe{width:min(390px,100vw);height:min(844px,100vh);border:1px solid #08703e;border-radius:14px;background:white}</style></head><body><iframe title="UMA vista móvil 390 × 844" src="/?uma2027=flutter"></iframe></body></html>';
        exit;
    }
    $html = file_get_contents($index);
    if (!$preview) $html = str_replace('</head>', '<link rel="canonical" href="'.esc_url(home_url('/')).'"></head>', $html);
    $nonce = is_user_logged_in() ? wp_create_nonce('wp_rest') : '';
    echo str_replace('</head>', '<meta name="uma-rest-nonce" content="'.esc_attr($nonce).'"></head>', $html);
    exit;
}, -1);
add_action('admin_menu', function(){
    add_options_page('UMA Flutter','UMA Flutter','manage_options','uma-flutter-home',function(){
        if(!current_user_can('manage_options'))return;
        echo '<div class="wrap"><h1>Portada UMA Flutter</h1><p>Activar sustituye solamente la portada pública. WordPress, las rutas y las publicaciones se conservan. Para volver, desmarca esta opción o abre <code>/?uma2027=classic</code>.</p><form method="post" action="options.php">';
        settings_fields('uma_flutter_home'); 
        echo '<p><label><input type="checkbox" name="uma_flutter_home_enabled" value="1" '.checked(get_option('uma_flutter_home_enabled','0'),'1',false).'> Usar Flutter en la página principal</label></p>';
        submit_button();echo '</form><p><a href="'.esc_url(home_url('/?uma2027=flutter')).'">Abrir vista previa</a></p></div>';
    });
});
add_action('admin_init',function(){
    register_setting('uma_flutter_home','uma_flutter_home_enabled',[
        'type'=>'string','default'=>'0','sanitize_callback'=>static function($v){return $v==='1'?'1':'0';}
    ]);
});
add_action('rest_api_init', function () {
    register_rest_route('uma-flutter/v1', '/session', [
        'methods'=>'POST','permission_callback'=>function($r){
            if (!is_ssl() || !is_user_logged_in() || !wp_verify_nonce($r->get_header('X-WP-Nonce'),'wp_rest'))
                return new WP_Error('uma_auth','Sesión de WordPress requerida.', ['status'=>401]);
            return true;
        },
        'callback'=>function(){
            if (!function_exists('uma_windows_user_fingerprint') || !function_exists('uma_windows_profile')) return new WP_Error('uma_bridge','Servicio no disponible.',['status'=>503]);
            $user = wp_get_current_user();
            if (!$user->ID || (int)$user->user_status !== 0 || (is_multisite()&&!is_user_member_of_blog($user->ID))) return new WP_Error('uma_auth','Cuenta no disponible.',['status'=>403]);
            // Short-lived browser bearer; only its hash is stored. No token sent to anonymous visitors.
            $token='uw1_'.rtrim(strtr(base64_encode(random_bytes(32)),'+/','-_'),'=');
            $record=['user_id'=>(int)$user->ID,'created'=>time(),'expires'=>time()+3600,'device_name'=>'UMA Flutter Web','fingerprint'=>uma_windows_user_fingerprint($user),'revoked'=>false];
            if (!add_option('uma_win_token_'.hash('sha256',$token),$record,'',false)) return new WP_Error('uma_storage','No se pudo emitir sesión.',['status'=>503]);
            $r=new WP_REST_Response(['token'=>$token,'expires_at'=>$record['expires'],'profile'=>uma_windows_profile($user)]);
            $r->header('Cache-Control','private, no-store');return $r;
        }
    ]);
    register_rest_route('uma-flutter/v1', '/listings/(?P<id>[1-9][0-9]*)/trash',[
        'methods'=>'POST','permission_callback'=>function($r){return function_exists('uma_windows_bearer_permission')?uma_windows_bearer_permission($r):new WP_Error('uma_bridge','Servicio no disponible.',['status'=>503]);},
        'callback'=>function($r){
            return uma_windows_as_user($r,function()use($r){
                $id=(int)$r['id'];$post=get_post($id);
                if(!$post || $post->post_type!=='mv_listing' || (int)$post->post_author!==get_current_user_id() || !current_user_can('delete_post',$id)) return new WP_Error('uma_denied','Anuncio no disponible o sin permiso.',['status'=>403]);
                if(!defined('EMPTY_TRASH_DAYS') || EMPTY_TRASH_DAYS<=0) return new WP_Error('uma_trash_off','Papelera no habilitada.',['status'=>409]);
                if($post->post_status!=='trash'&&!wp_trash_post($id))return new WP_Error('uma_trash_failed','No se confirmó la retirada.',['status'=>503]);
                $out=new WP_REST_Response(['id'=>$id,'status'=>'trash']);$out->header('Cache-Control','private, no-store');return $out;
            });
        }
    ]);
});
