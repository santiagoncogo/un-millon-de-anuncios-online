<?php
/** Lightweight public check. The echo is a request counter, never a session identifier. */
namespace UMA\Conexion171;
defined('ABSPATH') || exit;
const OPTION='uma_conexion171_deployment';

function identity(){
    static $cached;
    if (isset($cached)) return $cached;
    $path=__DIR__.'/app/version.json';
    if(!is_readable($path))return [];
    $json=json_decode((string)file_get_contents($path,false,null,0,1025),true);
    $theme=(string)wp_get_theme()->get('Version');
    if(!is_array($json)||($json['app_name']??'')!=='uma_native'||($json['package_name']??'')!=='uma_native'
        ||!is_string($json['version']??null)||!preg_match('/^\d{1,6}\.\d{1,6}\.\d{1,6}$/D',$json['version'])
        ||!is_string($json['build_number']??null)||!preg_match('/^[1-9]\d{0,9}$/D',$json['build_number'])
        ||(int)$json['build_number']>2147483647||!preg_match('/^\d{1,6}(?:\.\d{1,6}){2,4}(?:-rc\d{1,4})?$/D',$theme))return [];
    return $cached=['version'=>$json['version'],'build'=>(int)$json['build_number'],'theme'=>$theme];
}

// ZIP replacement does not invoke after_switch_theme. Record the first active
// request for each build, never the time of the visitor's current check.
function observe(){
    if(wp_installing()||is_customize_preview()||get_stylesheet()!=='uma-flutter-2027-theme')return;
    $id=identity();
    if(!$id)return;
    $previous=get_option(OPTION,null);
    if(is_array($previous)&&($previous['active']??[])===$id&&is_int($previous['since']??null))return;
    update_option(OPTION,['active'=>$id,'since'=>time()],false);
}

function response($request){
    $headers=['Cache-Control'=>'private, no-store, no-cache, must-revalidate, max-age=0',
      'X-Content-Type-Options'=>'nosniff','X-Robots-Tag'=>'noindex'];
    $query=$request->get_query_params();
    $echo=array_key_exists('eco',$query)?$query['eco']:'';
    if(!is_string($echo)||($echo!==''&&!preg_match('/^[0-9]{6,18}$/D',$echo))){
        return new \WP_REST_Response(['schema'=>1,'ok'=>false],400,$headers);
    }
    $id=identity();
    $stamp=get_option(OPTION,null);
    $since=is_array($stamp)&&($stamp['active']??null)===$id?($stamp['since']??null):null;
    $ok=$id&&function_exists('uma158_theme_ready')&&uma158_theme_ready();
    $out=['schema'=>1,'ok'=>$ok,'eco'=>$echo];
    if($ok)$out+=$id+['deployed_at'=>is_int($since)&&$since>0?gmdate('Y-m-d\TH:i:s\Z',$since):null];
    return new \WP_REST_Response($out,$ok?200:503,$headers);
}
function routes(){
    register_rest_route('uma-centro/v1','/conexion',['methods'=>'GET','permission_callback'=>'__return_true',
        'callback'=>__NAMESPACE__.'\\response']);
}

// Only dynamic UMA GET responses. Keep WordPress, images and other REST routes unchanged.
function fresh($response,$server,$request){
    if($request->get_method()!=='GET'||!($response instanceof \WP_REST_Response))return $response;
    $route=$request->get_route();
    if(!is_string($route)||!preg_match('~^/(?:uma-centro/v1/(?:conexion|versiones|descargas|comercio|bienvenida)|uma-flutter/v1/(?:revisions|campaigns|publication/categories|transport/services)|uma/v1/(?:listings|public-metrics|advertising)|uma-hybrid/v1/home)/?$~D',$route))return $response;
    $headers=array_change_key_case($response->get_headers());
    if(!str_contains(strtolower((string)($headers['cache-control']??'')),'no-store')){
        $response->header('Cache-Control','private, no-cache, must-revalidate, max-age=0');
    }
    do_action('litespeed_control_set_nocache','UMA dynamic data');
    return $response;
}
add_action('init',__NAMESPACE__.'\\observe',9);
add_action('rest_api_init',__NAMESPACE__.'\\routes');
add_filter('rest_post_dispatch',__NAMESPACE__.'\\fresh',99,3);
