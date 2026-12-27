<?php
defined('ABSPATH') || exit;

// Each value is a random public change marker, never a post, user, nonce or token.
// A bulk edit invalidates each affected section only once, after its metadata.
function uma157_changed($section) {
    static $queued=[];
    if(isset($queued[$section]))return;
    $queued[$section]=true;
    add_action('shutdown',static function()use($section){
        update_option('uma157_rev_'.$section,str_replace('-','',wp_generate_uuid4()),false);
    },100);
}
function uma157_public_post_change($post){
    if(!($post instanceof WP_Post))return;
    if(in_array($post->post_type,['mv_listing','post'],true))uma157_changed('listings');
    elseif(in_array($post->post_type,['uma_transport','uma_transport_compan','uma_transport_company'],true))uma157_changed('transport');
    elseif($post->post_type==='mv_banner')uma157_changed('campaigns');
}
add_action('transition_post_status',static function($to,$from,$post){
    if($to==='publish'||$from==='publish')uma157_public_post_change($post);
},20,3);
add_action('before_delete_post',static function($id,$post){
    if($post->post_status==='publish')uma157_public_post_change($post);
},10,2);
add_action('set_object_terms',static function($id,$terms,$ids,$taxonomy){
    if(in_array($taxonomy,['category','mv_category','uma_transport_category'],true)&&get_post_status($id)==='publish')
        uma157_public_post_change(get_post($id));
},10,4);
foreach(['created_term','edited_term','delete_term'] as $hook){
    add_action($hook,static function($id,$tt,$taxonomy){
        if(in_array($taxonomy,['category','mv_category'],true)){
            uma157_changed('categories');
            uma157_changed('listings');
        }elseif($taxonomy==='uma_transport_category')uma157_changed('transport');
    },10,3);
}
foreach(['add_option_uma515_company','update_option_uma515_company','delete_option_uma515_company'] as $hook)
    add_action($hook,static function(){uma157_changed('campaigns');});
foreach(['added_post_meta','updated_post_meta','deleted_post_meta'] as $hook){
    add_action($hook,static function($mid,$id,$key){
        if($key==='uma_campaign_link'){uma157_changed('campaigns');return;}
        // Explicit allowlist excludes counters, session and live GPS writes.
        if(!in_array($key,['_thumbnail_id','mv_price','mv_currency','mv_is_marketplace','mv_expires_at','uma_transport_available','uma_transport_availability','uma_transport_service_kind','uma_transport_service_zone'],true))return;
        if(get_post_status($id)==='publish')uma157_public_post_change(get_post($id));
    },10,3);
}
add_action('rest_api_init',static function(){
    register_rest_route('uma-flutter/v1','/revisions',[
        'methods'=>'GET','permission_callback'=>'__return_true','callback'=>static function(){
            $data=[];
            foreach(['listings','transport','campaigns','categories'] as $name){
                $v=get_option('uma157_rev_'.$name,'');
                $data[$name]=is_string($v)&&preg_match('/^[a-f0-9]{32}$/D',$v)?$v:str_repeat('0',32);
            }
            $response=new WP_REST_Response(['success'=>true,'data'=>$data]);
            // Only anonymous requests are eligible for shared caching.
            $anonymous=empty($_COOKIE)&&empty($_SERVER['HTTP_AUTHORIZATION'])&&empty($_SERVER['REDIRECT_HTTP_AUTHORIZATION'])&&!is_user_logged_in();
            $response->header('Cache-Control',$anonymous?'public, max-age=0, s-maxage=1, must-revalidate':'private, no-store');
            return $response;
        }
    ]);
});
