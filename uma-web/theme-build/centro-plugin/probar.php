<?php
/** Load an unpacked build with simulated WordPress hooks. No HTTP calls. */
if(PHP_SAPI!=='cli')exit;
define('ABSPATH',__DIR__.'/');
$actions=[];$routes=[];$checks=0;
function add_action($name,$fn,...$args){$GLOBALS['actions'][$name][]=$fn;}
function add_filter($name,$fn,...$args){add_action($name,$fn);}
function run173($name){foreach($GLOBALS['actions'][$name]??[] as $fn)$fn();}
function check173($condition){if(!$condition)throw new Exception('Caso '.($GLOBALS['checks']+1));$GLOBALS['checks']++;}
function plugins_url($assets,$file){return "https://uma.invalid/plugins/uma-centro/$assets";}
function get_option($name,$fallback){return $fallback;}
function register_rest_route($name,$path,...$args){$GLOBALS['routes'][]=$name.$path;}
function get_transient($key){return ['schema'=>1,'releases'=>[]];}
function esc_html($s){return htmlspecialchars($s,ENT_QUOTES,'UTF-8');}
function esc_url($s){return esc_html($s);}
function esc_attr($s){return esc_html($s);}
function admin_url($path){return 'https://uma.invalid/wp-admin/'.$path;}
function home_url($path){return 'https://uma.invalid'.$path;}
function add_query_arg($params,$url){return $url.'?'.http_build_query($params);}
function current_user_can($role){return $role==='manage_options';}
require $argv[1].'/uma-centro.php';
check173(!function_exists('UMA\Centro168\catalog'));
if($argv[2]==='existing'){
    require $argv[1].'/centro168.php';
    run173('after_setup_theme');
    check173(function_exists('UMA\Permisos175\routes'));
    check173(defined('UMA175_PHOTO_TOOLS')&&isset($actions['admin_post_uma174_photo']));
    check173(str_contains(UMA\Fotos174\link(),'tools.php?page=uma175-fotos'));
    check173(!defined('UMA173_CENTRO_ASSETS')&&!function_exists('UMA\Descargas171\intercept'));
    ob_start();run173('admin_notices');$notice=ob_get_clean();
    check173(str_contains($notice,'evitar conflictos'));
}else{
    run173('after_setup_theme');
    check173(defined('UMA173_CENTRO_ASSETS')&&function_exists('UMA\Descargas171\intercept'));
    run173('rest_api_init');
    check173($routes===['uma-centro/v1/descargas']);
    check173(isset($actions['admin_menu'],$actions['template_redirect'],$actions['admin_post_uma172_distribution'],$actions['admin_post_uma174_photo']));
    ob_start();UMA\Descargas171\render(false,'studio','es','android');$html=ob_get_clean();
    check173(str_contains($html,'plugins/uma-centro/assets/logo.webp')&&str_contains($html,'plugins/uma-centro/assets/icon.png'));
    check173(!str_contains($html,'id="studio"')&&!str_contains($html,' download='));
}
echo "OK $checks\n";
