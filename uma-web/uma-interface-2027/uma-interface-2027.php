<?php
/**
 * Plugin Name: UMA 2027 · Nueva interfaz
 * Description: Vista previa reversible de la nueva portada UMA, con catálogo de anuncios real y servicios originales. No altera la portada pública.
 * Version: 0.1.1
 * Author: Un Millón de Anuncios
 */
defined('ABSPATH') || exit;
function uma144_preview_enabled() {
    return isset($_GET['uma2027']) && is_string($_GET['uma2027']) && $_GET['uma2027'] === 'preview';
}
add_action('template_redirect', static function () {
    if (!uma144_preview_enabled() || !is_front_page() || is_admin() || $_SERVER['REQUEST_METHOD'] !== 'GET') return;
    nocache_headers();
    header('X-Robots-Tag: noindex, nofollow');
    header('Content-Type: text/html; charset=UTF-8');
    $asset = trailingslashit(plugins_url('', __FILE__));
    $markup = file_get_contents(__DIR__ . '/index.html');
    echo strtr($markup, array('{{ASSET}}' => esc_url($asset), '{{BASE}}' => esc_url(home_url('/')), '{{API}}' => esc_url(rest_url('uma/v1/listings'))));
    exit;
}, 0);
add_filter('body_class', static function($classes) {
    if (uma144_preview_enabled() && !is_admin()) $classes[] = 'uma144-preview';
    return $classes;
});
add_action('wp_enqueue_scripts', static function() {
    if (uma144_preview_enabled() && !is_admin()) {
        wp_enqueue_style('uma144-legacy-preview', plugins_url('legacy.css', __FILE__), array(), '0.1.1');
        wp_enqueue_script('uma144-legacy-preview', plugins_url('legacy.js', __FILE__), array(), '0.1.1', true);
    }
}, PHP_INT_MAX);
add_action('wp_head', static function() {
    if (uma144_preview_enabled()) echo '<meta name="robots" content="noindex,nofollow">';
});
