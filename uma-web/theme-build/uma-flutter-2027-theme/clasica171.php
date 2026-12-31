<?php
/** Compatibilidad con la web clásica. No gestiona descargas ni permisos de Studio. */
namespace UMA\Clasica171;
defined('ABSPATH') || exit;

function path(){
    $uri=$_SERVER['REQUEST_URI']??'';
    if(!is_string($uri)||!preg_match('~^/(?!/)~D',$uri))return '';
    $path=wp_parse_url($uri,PHP_URL_PATH);
    if(!is_string($path)||str_contains($path,chr(92)))return '';
    return rtrim($path,'/').'/';
}
function centre($studio=false,$platform='',$lang=''){
    $query=['app'=>$studio?'studio':'uma'];
    if(in_array($platform,['android','windows','web'],true))$query['platform']=$platform;
    if(in_array($lang,['es','en','fr','pt','zh','ar'],true))$query['mv_lang']=$lang;
    return add_query_arg($query,home_url('/descargas/'));
}
function eligible(){
    return !is_admin()&&!wp_doing_ajax()&&!(defined('REST_REQUEST')&&REST_REQUEST)
        &&!is_feed()&&!is_embed()&&!is_preview()&&!is_customize_preview()
        &&in_array($_SERVER['REQUEST_METHOD']??'GET',['GET','HEAD'],true);
}
function old_page($path,$params){
    if(!in_array($path,['/aplicacion/','/descargas-uma/'],true))return '';
    if(array_intersect(['preview','customize_changeset_uuid','code','state','action','_wpnonce','apk','verificar'],array_keys($params)))return '';
    return centre(false,($params['descargar']??null)==='windows-portable'?'windows':($params['platform']??''),$params['mv_lang']??'');
}
function link($link,$studio=false,$button=false){
    if(!is_string($link)||$link===''||str_contains($link,chr(92))||str_starts_with($link,'//'))return $link;
    $u=wp_parse_url($link);
    if(!is_array($u)||isset($u['user'])||isset($u['pass'])||isset($u['port']))return $link;
    if(isset($u['host'])&&(($u['scheme']??'')!=='https'||strtolower($u['host'])!==strtolower((string)wp_parse_url(home_url('/'),PHP_URL_HOST))))return $link;
    if(!isset($u['host'])&&(!str_starts_with($link,'/')||isset($u['scheme'])))return $link;
    $p=rtrim($u['path']??'','/').'/';
    if(!in_array($p,['/aplicacion/','/uma-estudio/descargas/','/descargas/','/descargas-uma/'],true))return $link;
    $q=[];wp_parse_str($u['query']??'',$q);
    if(array_diff(array_keys($q),['mv_lang','descargar','platform','app']))return $link;
    if(isset($q['descargar'])&&$q['descargar']!=='windows-portable')return $link;
    if(!$button&&$p==='/descargas/'&&isset($q['app']))return $link;
    $platform=isset($q['descargar'])?'windows':($q['platform']??'');
    return centre($studio&&($q['app']??'')!=='uma',$platform,$q['mv_lang']??'');
}
function wp_link($url,$requested,$scheme,$blog){
    if(!in_array($requested,['/aplicacion/','/uma-estudio/descargas/'],true)||
       ($blog!==null&&(int)$blog!==get_current_blog_id()))return $url;
    // The two generic calls are emitted by the parent campaign and the
    // account card. The private downloads controller is explicitly excluded.
    return centre(false);
}
function studio_menu($atts,$item){
    if(isset($atts['href'])&&class_exists('UMA_Studio_Downloads131',false)&&
       is_callable(['UMA_Studio_Downloads131','allowed'])&&\UMA_Studio_Downloads131::allowed()){
        $atts['href']=link($atts['href'],true);
    }
    return $atts;
}
function menu($atts,$item){
    if(isset($atts['href']))$atts['href']=link($atts['href']);
    return $atts;
}
function block($html){
    if(!is_string($html)||!class_exists('WP_HTML_Tag_Processor'))return $html;
    $tags=new \WP_HTML_Tag_Processor($html);
    while($tags->next_tag('a')){
        if($tags->get_attribute('download')!==null||$tags->get_attribute('data-uma-launch')!==null)continue;
        $old=$tags->get_attribute('href');$next=link($old);
        if($old!==$next)$tags->set_attribute('href',$next);
    }
    return $tags->get_updated_html();
}
function labels($html){
    if(!is_string($html)||!str_contains($html,'<nav id="uma-account131"')||!class_exists('UMA_Studio_Downloads131',false)||
       !is_callable(['UMA_Studio_Downloads131','allowed'])||!\UMA_Studio_Downloads131::allowed())return $html;
    return preg_replace_callback('~<nav id="uma-account131"[^>]*>.*?</nav>~s',static function($m){
        return strtr($m[0],['Lanzar aplicación móvil'=>'Abrir UMA Studio','>Usar versión web<'=>'>Usar UMA Studio web<',
            '>Instalar aplicación<'=>'>Instalar Un Millón de Anuncios<']);
    },$html,1)??$html;
}
function shortcode($html,$tag){
    if(!in_array($tag,['uma_app_downloads','uma_market_app'],true))return $html;
    $caption=function_exists('uma_app_text')?uma_app_text('Instalar Un Millón de Anuncios','Install Un Millón de Anuncios',
        'Installer Un Millón de Anuncios','Instalar Un Millón de Anuncios','安装 Un Millón de Anuncios','تثبيت Un Millón de Anuncios'):'Instalar Un Millón de Anuncios';
    return '<section class="uma-app-downloads"><a class="uma-btn-pwa uma-action43" href="'.esc_url(centre(false,'',$_GET['mv_lang']??'')).'">'.esc_html($caption).'</a></section>';
}
function start(){
    if(!eligible())return;
    $path=path();
    if($path==='')return;
    $next=old_page($path,$_GET);
    if($next!==''){
        nocache_headers();
        do_action('litespeed_control_set_nocache','UMA public app');
        if(wp_safe_redirect($next,302,'UMA'))exit;
        return;
    }
    // Studio's short-lived delivery cookie is path-bound. Never rewrite a
    // protected receipt, a session grant, an installer action or a deep link.
    if($path==='/uma-estudio/acceso-equipo/'){
        add_filter('home_url',__NAMESPACE__.'\\wp_link',99,4);
        return;
    }
    if($path==='/uma-estudio/')add_filter('nav_menu_link_attributes',__NAMESPACE__.'\\studio_menu',99,2);
    if(preg_match('~^/(?:uma-estudio|wp-json|wp-admin|wp-login\.php|descargas|descargas-uma)/~D',$path))return;
    add_filter('home_url',__NAMESPACE__.'\\wp_link',99,4);
    add_filter('nav_menu_link_attributes',__NAMESPACE__.'\\menu',99,2);
    add_filter('render_block_core/button',__NAMESPACE__.'\\block',99);
    if(in_array($path,['/perfil/','/mi-cuenta/','/mis-anuncios/'],true))add_filter('the_content',__NAMESPACE__.'\\labels',21);
    add_filter('pre_do_shortcode_tag',__NAMESPACE__.'\\shortcode',99,2);
}
add_action('template_redirect',__NAMESPACE__.'\\start',-110);
