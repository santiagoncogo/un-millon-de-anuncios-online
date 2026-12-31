<?php
/**
 * Plugin Name: UMA 2027 · Centro y Descargas
 * Description: Moderación de anuncios, permisos de equipo, revisión de fotos y gestión de descargas de UMA.
 * Version: 2.0.32
 * Requires at least: 6.4
 * Requires PHP: 8.0
 * Author: Un Millón de Anuncios
 * Update URI: false
 */
namespace UMA\CentroPlugin173;
defined('ABSPATH') || exit;

function start(){
    // WordPress loads plugins before theme functions. Wait for both child and parent definitions.
    if(!function_exists('UMA\Permisos175\routes'))require_once __DIR__.'/permisos175.php';
    $existing=function_exists('UMA\Centro168\catalog')||function_exists('UMA\Descargas171\intercept');
    if(!function_exists('UMA\Fotos174\page')){
        if($existing){
            define('UMA175_PHOTO_TOOLS',true);
            add_action('admin_menu',static function(){
                add_management_page('Fotos UMA','Fotos UMA','manage_options','uma175-fotos','UMA\Fotos174\page');
            });
        }
        require_once __DIR__.'/fotos174.php';
    }
    if($existing){
        add_action('admin_notices',static function(){
            if(!current_user_can('manage_options'))return;
            echo '<div class="notice notice-info"><p>UMA · El tema u otro complemento ya proporciona Centro o Descargas. Se conservan esos módulos para evitar conflictos. La revisión de anuncios está en Herramientas → Anuncios UMA.</p></div>';
        });
        return;
    }
    define('UMA173_CENTRO_ASSETS',plugins_url('assets',__FILE__));
    require_once __DIR__.'/centro168.php';
    require_once __DIR__.'/descargas171.php';
}
add_action('after_setup_theme',__NAMESPACE__.'\\start',99);
