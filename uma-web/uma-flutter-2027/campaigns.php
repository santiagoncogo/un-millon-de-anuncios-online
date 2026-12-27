<?php
defined('ABSPATH') || exit;
// Read only publicly renderable campaigns. Never expose attachment or theme settings.
function uma156_campaign_groups() {
    $groups=['square'=>[],'wide'=>[]];
    $seen=[];
    $add=static function($group,$image,$url,$title) use (&$groups,&$seen) {
        if(!is_string($url)||!is_string($image)||!$image||!$url||count($groups[$group])>=60)return;
        $site=wp_parse_url(home_url('/'),PHP_URL_HOST);
        if(strpos($url,'/')===0&&strpos($url,'//')!==0)$url=home_url($url);
        foreach([$url,$image] as $link)if(wp_parse_url($link,PHP_URL_SCHEME)!=='https'||wp_parse_url($link,PHP_URL_HOST)!==$site)return;
        $path=wp_make_link_relative($url);if(substr($path,0,1)!=='/'||preg_match('/wp-admin|wp-login|logout|nonce|token|password|crm|canal-sol/i',$path))return;
        $sig=wp_parse_url($image,PHP_URL_PATH);
        if(isset($seen[$sig]))return;
        $seen[$sig]=1;
        $groups[$group][]=['image'=>esc_url_raw($image),'path'=>$path,'title'=>sanitize_text_field($title)];
    };
    $o=function_exists('uma515_options')?uma515_options():[];
    $dir=get_template_directory().'/assets/uma-apps43/diciembre/';
    $base=get_template_directory_uri().'/assets/uma-apps43/diciembre/';
    $items=is_readable($dir.'campanas.json')?json_decode(file_get_contents($dir.'campanas.json'),true):[];
    foreach(['square'=>'mobile','wide'=>'desktop'] as $group=>$field){
        $ids=$o[$group==='square'?'mobile_images':'images']??'';
        if(($o['campaign_mode']??'')==='custom'&&is_string($ids)&&trim($ids)!==''){
            foreach(array_slice(array_unique(array_map('absint',explode(',',$ids))),0,60) as $i=>$id){
                if(!$id||!wp_attachment_is_image($id)||get_post_status($id)!=='publish')continue;
                $meta=wp_get_attachment_metadata($id);if(empty($meta['width'])||empty($meta['height']))continue;
                $ratio=$meta['width']/$meta['height'];if(($group==='square'&&abs(1-$ratio)>.1)||($group==='wide'&&$ratio<1.25))continue;
                $link=get_post_meta($id,'uma_campaign_link',true);
                $add($group,wp_get_attachment_image_url($id,'large'),$link?:'/planes-publicacion/',get_the_title($id));
            }
            continue;
        }
        foreach(is_array($items)?$items:[] as $x){
            if(!is_array($x)||empty($x[$field])||empty($x['route'])||!is_string($x[$field]))continue;
            foreach(['active','enabled'] as $key)if(isset($x[$key])&&!filter_var($x[$key],FILTER_VALIDATE_BOOLEAN))continue 2;
            if(isset($x['status'])&&!in_array($x['status'],['active','publish','published','enabled'],true))continue;
            if((!empty($x['start'])&&strtotime($x['start'])>time())||(!empty($x['end'])&&strtotime($x['end'])<=time()))continue;
            $file=basename($x[$field]);if(!preg_match('/^[a-zA-Z0-9_.-]+\.(?:webp|jpg|jpeg|png|avif)$/i',$file)||!is_file($dir.$file))continue;
            $add($group,add_query_arg('v',filemtime($dir.$file),$base.$file),$x['route'],$x['title']??'UMA');
        }
    }
    $r=new WP_REST_Response($groups,200);$r->header('Cache-Control','no-cache, must-revalidate');return $r;
}
add_action('rest_api_init',static function(){register_rest_route('uma-flutter/v1','/campaigns',['methods'=>'GET','permission_callback'=>'__return_true','callback'=>'uma156_campaign_groups']);});
