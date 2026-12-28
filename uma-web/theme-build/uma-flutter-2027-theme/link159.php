<?php
defined('ABSPATH') || exit;

// Link only approved records that belong to this authenticated account.
// This writes the same company key as the existing vehicle registration form.
add_action('rest_api_init',static function(){
 register_rest_route('uma-flutter/v1','/transport/link',[
  'methods'=>'POST',
  'permission_callback'=>static function($r){
   if(!function_exists('uma_windows_bearer_permission')||!function_exists('uma_windows_as_user')||
      !function_exists('uma156_transport_type')||!function_exists('uma153_response'))
       return new WP_Error('uma_unavailable','Servicio no disponible',['status'=>503]);
   return uma_windows_bearer_permission($r);
  },
  'callback'=>static function($r){
   return uma_windows_as_user($r,static function()use($r){
    global $wpdb;
    $uid=get_current_user_id();
    $denied=new WP_Error('uma_forbidden','Acceso no autorizado',['status'=>403]);
    $failed=new WP_Error('uma_unavailable','Vínculo sin confirmar',['status'=>503]);
    if(!$uid||!current_user_can('read')||get_user_meta($uid,'mv_marketplace_manual_blocked',true)==='1')return $denied;
    $body=$r->get_json_params();
    $invalid=new WP_Error('uma_invalid','Comprueba los registros',['status'=>422]);
    if(!is_array($body)||array_diff(array_keys($body),['transport_id','company_id']))return $invalid;
    foreach(['transport_id','company_id'] as $key){
     if(!is_int($body[$key]??null)||$body[$key]<1||$body[$key]>999999999999999)return $invalid;
    }
    $vehicle=$body['transport_id'];$company=$body['company_id'];
    if($vehicle===$company)return $invalid;
    $lock='uma-link-'.get_current_blog_id().'-'.$vehicle;
    if(!$wpdb->get_var($wpdb->prepare('SELECT GET_LOCK(%s, 2)',$lock)))return $failed;
    try{
     foreach([$vehicle=>'uma_transport',$company=>uma156_transport_type('company')] as $id=>$type){
      $post=get_post($id);
      if(!$post||$post->post_type!==$type||$post->post_status!=='publish'||$post->post_password!==''||(int)$post->post_author!==$uid)return $denied;
     }
     $key='uma_transport_company_id';
     $before=get_post_meta($vehicle,$key,true);
     if(!in_array($before,['','0',0],true)&&(string)$before!==(string)$company)
       return new WP_Error('uma_conflict','Ya existe otra asociación',['status'=>409]);
     if((string)$before!==(string)$company){
      if(metadata_exists('post',$vehicle,$key))update_post_meta($vehicle,$key,$company,$before);
      else add_post_meta($vehicle,$key,$company,true);
     }
     if((string)get_post_meta($vehicle,$key,true)!==(string)$company)return $failed;
     $reply=uma153_response(['owner'=>$uid,'transport_id'=>$vehicle,'company_id'=>$company,'linked'=>true]);
     $reply->header('Cache-Control','private, no-store');
     return $reply;
    }finally{$wpdb->get_var($wpdb->prepare('SELECT RELEASE_LOCK(%s)',$lock));}
   });
  },
 ]);
});
