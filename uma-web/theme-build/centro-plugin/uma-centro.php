<?php
/**
 * Plugin Name: UMA 2027 · Centro y Descargas
 * Description: Revisión de fotos, gestión del catálogo y descargas de UMA en sitios sin los módulos del tema privado.
 * Version: 2.0.31
 * Requires at least: 6.4
 * Requires PHP: 8.0
 * Author: Un Millón de Anuncios
 * Update URI: false
 */
namespace UMA\CentroPlugin173;
defined('ABSPATH') || exit;

function start(){
    // WordPress loads plugins before theme functions. Wait for both child and parent definitions.
    if(function_exists('UMA\Centro168\catalog')||function_exists('UMA\Descargas171\intercept')){
        add_action('admin_notices',static function(){
            if(!current_user_can('manage_options'))return;
            echo '<div class="notice notice-info"><p>UMA · El tema u otro complemento ya proporciona Centro o Descargas. El complemento independiente permanece inactivo para evitar conflictos.</p></div>';
        });
        return;
    }
    define('UMA173_CENTRO_ASSETS',plugins_url('assets',__FILE__));
    require_once __DIR__.'/centro168.php';
    require_once __DIR__.'/descargas171.php';
    require_once __DIR__.'/fotos174.php';
}
add_action('after_setup_theme',__NAMESPACE__.'\\start',99);
