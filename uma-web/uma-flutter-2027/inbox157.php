<?php
defined('ABSPATH') || exit;

// The original theme's per-user inbox. Never accept a client-supplied UID.
function uma157_inbox_rows($uid,$original){
    $staff=function_exists('mv_uman_is_staff') && mv_uman_is_staff($uid) && user_can($uid,'edit_others_posts');
    $out=[];
    foreach($original as $index=>$n){
        if(!is_array($n)||empty($n['title']))continue;
        $scope=(string)($n['scope']??'');
        if($scope==='staff'&&!$staff)continue;
        if(!in_array($scope,['','staff','user','public','all','owner'],true))continue;
        if(!in_array($n['status']??'sent',['sent','read'],true))continue;
        $post=absint($n['post_id']??0);
        if($scope==='staff'&&$post&&!user_can($uid,'edit_post',$post))continue;
        // Identity is stable across read changes and concurrent arrivals.
        $out[$index]=hash('sha256',wp_json_encode([$uid,$n['date']??'',$n['title'],$n['body']??'',$n['href']??'',$n['context']??'',$post]));
    }
    return $out;
}
function uma157_inbox_data($r){
    $uid=get_current_user_id();
    if(!$uid)return uma156_problem(401);
    $meta='mv_user_notifications';
    $views='uma157_seen_listings';
    $seen=(array)get_user_meta($uid,$views,true);
    $seen=array_values(array_filter(array_map('strval',$seen),static function($v){return preg_match('/^[1-9][0-9]{0,14}$/D',$v);}));
    if($r->get_method()==='POST'){
        $body=$r->get_json_params();
        if(!is_array($body)||count($body)!==1)return uma156_problem(400);
        if(isset($body['seen'])){
            if(!is_string($body['seen'])||!preg_match('/^[1-9][0-9]{0,14}$/D',$body['seen']))return uma156_problem(400);
            $p=get_post((int)$body['seen']);
            if(!$p||!uma156_listing($p->ID)||uma156_expired($p->ID)||$p->post_status!=='publish'||$p->post_password!=='')return uma156_problem(404);
            $id=$body['seen'];
            if(!in_array($id,$seen,true)){
                $next=array_slice(array_merge([$id],$seen),0,250);
                $ok=$seen?update_user_meta($uid,$views,$next,$seen):add_user_meta($uid,$views,$next,true);
                if(!$ok)return uma156_problem(409);
            }
            return uma153_response(['user_id'=>$uid,'seen'=>$id]);
        }
        $ids=$body['ids']??null;
        if(!is_array($ids)||!count($ids)||count($ids)>80)return uma156_problem(400);
        foreach($ids as $id)if(!is_string($id)||!preg_match('/^[a-f0-9]{64}$/D',$id))return uma156_problem(400);
        $old=(array)get_user_meta($uid,$meta,true);
        $allowed=uma157_inbox_rows($uid,$old);
        if(array_diff($ids,$allowed))return uma156_problem(409);
        $next=$old;
        foreach($allowed as $i=>$id)if(in_array($id,$ids,true))$next[$i]['read']=1;
        // Compare the old value so that concurrent arrivals are never discarded.
        if($next!==$old&&!update_user_meta($uid,$meta,wp_slash($next),$old))return uma156_problem(409);
        return uma153_response(['user_id'=>$uid,'read'=>array_values($ids)]);
    }
    $original=(array)get_user_meta($uid,$meta,true);
    $items=[];
    foreach(uma157_inbox_rows($uid,$original) as $i=>$id){
        $n=$original[$i];$post=absint($n['post_id']??0);
        $href=wp_parse_url((string)($n['href']??''));
        $safe=is_array($href)&&!isset($href['user'])&&(!isset($href['host'])||$href['host']===wp_parse_url(home_url(),PHP_URL_HOST));
        $path=$safe?($href['path']??''):'';
        $time=$n['date']??'';
        $live=$post&&get_post_status($post)==='publish'&&!post_password_required($post);
        $items[$id]=['id'=>$id,'read'=>!empty($n['read']),'date'=>$time?get_gmt_from_date($time,'c'):'',
            'title'=>uma153_short($n['title'],240),'body'=>wp_strip_all_tags((string)($n['body']??'')),
            'href'=>$path,'context'=>sanitize_key($n['context']??''),'post_id'=>$live?$post:0,
            'listing'=>$live&&uma156_listing($post)&&!uma156_expired($post),
            'moderation'=>($n['scope']??'')==='staff'&&($n['context']??'')==='moderacion'&&$post&&get_post_status($post)==='pending',
            'thumb'=>$live?esc_url_raw($n['thumb']??'',['https']):''];
    }
    return uma153_response(['user_id'=>$uid,'items'=>array_reverse(array_values($items)),'seen'=>$seen]);
}
add_action('rest_api_init',static function(){
    register_rest_route('uma-flutter/v1','/inbox',['methods'=>['GET','POST'],'permission_callback'=>static function($r){
        if(!function_exists('uma_windows_bearer_permission')||!function_exists('uma_windows_as_user'))return uma156_problem(503);
        return uma_windows_bearer_permission($r);
    },'callback'=>static function($r){return uma_windows_as_user($r,static function()use($r){return uma157_inbox_data($r);});}]);
});
