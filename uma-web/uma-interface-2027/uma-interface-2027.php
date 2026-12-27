<?php
/**
 * Plugin Name: UMA 2027 · Nueva interfaz
 * Description: Portada UMA reversible, con catálogo real, enlaces originales y conexión autenticada nativa.
 * Version: 0.1.4
 * Author: Un Millón de Anuncios
 */
defined('ABSPATH') || exit;
require_once __DIR__ . '/native-bridge.php';
function uma146_public_enabled() { return get_option('uma146_public_home','0') === '1'; }
function uma144_preview_enabled() {
    return isset($_GET['uma2027']) && is_string($_GET['uma2027']) && $_GET['uma2027'] === 'preview';
}
add_action('template_redirect', static function () {
    $preview=uma144_preview_enabled();
    $lang=isset($_COOKIE['mv_lang'])&&is_string($_COOKIE['mv_lang'])?sanitize_key(wp_unslash($_COOKIE['mv_lang'])):'es';
    $public=uma146_public_enabled() && empty($_GET) && !is_user_logged_in() && in_array($lang,array('','es'),true);
    if ((!$preview && !$public) || !is_front_page() || is_admin() || is_feed() || is_preview() || ($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') return;
    nocache_headers();
    if ($preview) header('X-Robots-Tag: noindex, nofollow');
    header('Content-Type: text/html; charset=UTF-8');
    $asset = trailingslashit(plugins_url('', __FILE__));
    $markup = file_get_contents(__DIR__ . '/index.html');
    $meta=$preview?'<meta name="robots" content="noindex,nofollow">':'<link rel="canonical" href="'.esc_url(home_url('/')).'">';
    echo strtr($markup, array('{{HEADMETA}}'=>$meta,'{{Q}}'=>$preview?'?uma2027=preview':'','{{MODE}}' => $preview ? 'preview' : 'public', '{{ASSET}}' => esc_url($asset), '{{BASE}}' => esc_url(home_url('/')), '{{API}}' => esc_url(rest_url('uma/v1/listings'))));
    exit;
}, 0);
add_filter('body_class', static function($classes) {
    if (uma144_preview_enabled() && !is_admin()) $classes[] = 'uma144-preview';
    return $classes;
});
add_action('wp_enqueue_scripts', static function() {
    if (uma144_preview_enabled() && !is_admin()) {
        wp_enqueue_style('uma144-legacy-preview', plugins_url('legacy.css', __FILE__), array(), '0.1.2');
        wp_enqueue_script('uma144-legacy-preview', plugins_url('legacy.js', __FILE__), array(), '0.1.2', true);
    }
}, PHP_INT_MAX);
add_action('wp_head', static function() {
    if (uma144_preview_enabled()) echo '<meta name="robots" content="noindex,nofollow">';
});

add_action('admin_menu',static function(){
    add_options_page('Portada UMA 2027','Portada UMA 2027','manage_options','uma146-home',static function(){
        if (!current_user_can('manage_options')) return;
        if (($_SERVER['REQUEST_METHOD']??'GET')==='POST') {
            check_admin_referer('uma146-home');
            update_option('uma146_public_home',isset($_POST['uma146_public'])?'1':'0',false);
            echo '<div class="notice notice-success"><p>Configuración guardada.</p></div>';
        }
        echo '<div class="wrap"><h1>Portada UMA 2027</h1><p>Activa la portada nueva para visitantes sin sesión; conserva todas las rutas originales y la portada clásica por enlace. Las cuentas autenticadas y otros idiomas conservan el flujo existente.</p><form method="post">';
        wp_nonce_field('uma146-home');
        echo '<label><input type="checkbox" name="uma146_public" value="1" '.checked(uma146_public_enabled(),true,false).'> Activar portada pública</label>';
        submit_button('Guardar');
        echo '</form><p><a href="'.esc_url(home_url('/?uma2027=preview')).'">Vista previa</a> · <a href="'.esc_url(home_url('/?uma2027=classic')).'">Portada anterior</a></p></div>';
    });
});
