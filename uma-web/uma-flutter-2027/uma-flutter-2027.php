<?php
/**
 * Plugin Name: UMA Flutter 2027 - Vista previa
 * Description: Interfaz unificada Flutter y borrado reversible de anuncios propios.
 * Version: 2.0.6.2
 */
defined('ABSPATH') || exit;
add_action('template_redirect', function () {
    if (is_admin() || !is_front_page() || ($_GET['uma2027'] ?? '') !== 'flutter') return;
    $index = __DIR__ . '/app/index.html';
    if (!is_readable($index)) return;
    nocache_headers();
    header('X-Robots-Tag: noindex, nofollow');
    header('Content-Type: text/html; charset=UTF-8');
    $html = file_get_contents($index);
    $nonce = is_user_logged_in() ? wp_create_nonce('wp_rest') : '';
    echo str_replace('</head>', '<meta name="uma-rest-nonce" content="'.esc_attr($nonce).'"></head>', $html);
    exit;
}, -1);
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
