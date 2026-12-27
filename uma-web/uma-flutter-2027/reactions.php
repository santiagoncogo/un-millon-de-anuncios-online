<?php
/** Native interaction bridge. Same metadata and events as the active UMA theme. */
if (!defined('ABSPATH')) exit;
function uma156_rx_error($status){return new WP_Error('uma_interaction','Operación no confirmada.',['status'=>$status]);}
function uma156_rx_keys(){return ['love','up','like','down','dislike'];}
function uma156_rx_permission($r){
    if(!uma_flutter_origin_ok()||!$r->is_json_content_type())return uma156_rx_error(403);
    $action=$r->get_json_params()['action']??'';
    if(!in_array($action,['read','react','review','comment'],true))return uma156_rx_error(400);
    if($r->get_header('Authorization')||in_array($action,['comment','review'],true)){
        if(!function_exists('uma_windows_bearer_permission')||!function_exists('uma_windows_as_user'))return uma156_rx_error(503);
        return uma_windows_bearer_permission($r);
    }
    return true;
}
function uma156_rx_public($id){
    $p=get_post($id);
    if(!$p||$p->post_status!=='publish'||$p->post_password!==''||!is_post_publicly_viewable($p))return false;
    if($p->post_type==='mv_listing')return function_exists('mv_listing_is_expired')&&mv_listing_is_expired($id)?false:$p;
    if($p->post_type!=='post'||(get_post_meta($id,'mv_is_marketplace',true)!=='1'&&!(function_exists('mv_native_is_marketplace_post')&&mv_native_is_marketplace_post($id))))return false;
    return function_exists('mv_native_is_expired')&&mv_native_is_expired($id)?false:$p;
}
function uma156_rx_actor($id,$uid,$guest){
    if($uid)return 'u:'.$uid;
    if(!is_string($guest)||!preg_match('/^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/D',$guest))return '';
    return 'g:'.wp_hash('uma-rx|'.$id.'|'.$guest);
}
function uma156_rx_update($id,$uid,$actor,$reaction,$expected){
    if(!$actor||!in_array($reaction,uma156_rx_keys(),true)||!is_string($expected))return uma156_rx_error(400);
    global $wpdb;
    if(false===$wpdb->query('START TRANSACTION'))return uma156_rx_error(503);
    $committed=false;
    try{
        if(!$wpdb->get_var($wpdb->prepare("SELECT ID FROM {$wpdb->posts} WHERE ID=%d AND post_status='publish' FOR UPDATE",$id)))return uma156_rx_error(404);
        wp_cache_delete($id,'post_meta');
        $people=get_post_meta($id,'_mv_reaction_people',true);
        $counts=get_post_meta($id,'_mv_reaction_counts',true);
        if(($people!==''&&!is_array($people))||($counts!==''&&!is_array($counts)))return uma156_rx_error(503);
        if($people==='')$people=[];
        if($counts==='')$counts=[];
        $old=$people[$actor]['reaction']??'';
        if($old===$reaction)return 'unchanged';
        if($old!==$expected)return uma156_rx_error(409);
        if(in_array($old,uma156_rx_keys(),true))$counts[$old]=max(0,(int)($counts[$old]??0)-1);
        $counts[$reaction]=max(0,(int)($counts[$reaction]??0))+1;
        $person=$uid&&function_exists('mv_v1101_reaction_identity')?mv_v1101_reaction_identity($id,$reaction):
            ['key'=>$actor,'user_id'=>$uid,'name'=>$uid?wp_get_current_user()->display_name:'Visitante','location'=>'','reaction'=>$reaction,'updated'=>current_time('mysql')];
        if(($person['key']??'')!==$actor)return uma156_rx_error(403);
        $people[$actor]=$person;
        if(!update_post_meta($id,'_mv_reaction_people',wp_slash($people))||!update_post_meta($id,'_mv_reaction_counts',wp_slash($counts)))return uma156_rx_error(503);
        if(false===$wpdb->query('COMMIT'))return uma156_rx_error(503);
        $committed=true;
    }finally{
        if(!$committed)$wpdb->query('ROLLBACK');
        wp_cache_delete($id,'post_meta');
    }
    if(!headers_sent()&&!empty($_SERVER['HTTP_ORIGIN']))setcookie('mv_rx_'.$id,$reaction,time()+30*DAY_IN_SECONDS,COOKIEPATH?:'/',COOKIE_DOMAIN,is_ssl(),false);
    do_action('mv_v1105_reaction_recorded',$id,$reaction,$person);
    return 'saved';
}
function uma156_rx_review($post,$uid,$rating,$text){
    $target=(int)$post->post_author;
    if(!$uid||!$target||$target===$uid)return uma156_rx_error(403);
    if(!is_int($rating)||$rating<1||$rating>5)return uma156_rx_error(400);
    if(!post_type_exists('mv_review')||!function_exists('mv_user_can_review'))return uma156_rx_error(503);
    global $wpdb;
    $lock='uma156_review_'.substr(hash('sha256',get_current_blog_id().'|'.$uid.'|'.$target),0,36);
    if((int)$wpdb->get_var($wpdb->prepare('SELECT GET_LOCK(%s, 2)',$lock))!==1)return uma156_rx_error(409);
    try{
        if(!mv_user_can_review($uid,$target))return uma156_rx_error(409);
        $author=get_userdata($target);
        if(!$author)return uma156_rx_error(404);
        $rid=wp_insert_post(wp_slash(['post_type'=>'mv_review','post_status'=>'publish','post_author'=>$uid,
            'post_title'=>sprintf('Reseña a %s — %d★',$author->display_name,$rating),'post_content'=>$text,
            'meta_input'=>['_mv_target_user'=>$target,'_mv_listing_id'=>(int)$post->ID,'_mv_rating'=>$rating]]),true);
        if(is_wp_error($rid)||!$rid||(int)get_post_meta($rid,'_mv_target_user',true)!==$target||
            (int)get_post_meta($rid,'_mv_listing_id',true)!==(int)$post->ID||(int)get_post_meta($rid,'_mv_rating',true)!==$rating)return uma156_rx_error(503);
        wp_cache_delete('mv_review_stats_'.$target,'mv_reviews');
    }finally{$wpdb->get_var($wpdb->prepare('SELECT RELEASE_LOCK(%s)',$lock));}
    do_action('mv_v1187_review_recorded',$rid,$uid,$target,$post->ID,$rating);
    return get_post_status($rid)==='publish'?'published':'pending';
}
function uma156_rx_handle($r,$uid){
    $id=(int)$r->get_url_params()['id'];$post=uma156_rx_public($id);
    if(!$post)return uma156_rx_error(404);
    $d=$r->get_json_params();$action=$d['action'];$actor=uma156_rx_actor($id,$uid,$d['guest']??'');$status='read';
    if($action!=='read'){
        $key='uma_rx_rate_'.wp_hash($uid?'u:'.$uid:'g:'.($_SERVER['REMOTE_ADDR']??''));
        $n=(int)get_transient($key);
        if($n>=30)return uma156_rx_error(429);
        set_transient($key,$n+1,60);
    }
    if($action==='react'){
        $status=uma156_rx_update($id,$uid,$actor,$d['reaction']??null,$d['expected']??null);
    }elseif($action==='comment'||$action==='review'){
        if(!$uid||$uid!==get_current_user_id())return uma156_rx_error(401);
        if(!is_string($d['text']??null)||strlen($d['text'])>10000)return uma156_rx_error(400);
        $text=trim(sanitize_textarea_field($d['text']));
        if($action==='review')$status=uma156_rx_review($post,$uid,$d['rating']??null,$text);
        else{
            if(!comments_open($id))return uma156_rx_error(403);
            if($text==='')return uma156_rx_error(400);
            $comment=wp_handle_comment_submission(['comment_post_ID'=>$id,'comment'=>$text]);
            if(is_wp_error($comment))return uma156_rx_error($comment->get_error_code()==='comment_duplicate'?409:400);
            if(!($comment instanceof WP_Comment)||(int)$comment->comment_post_ID!==$id)return uma156_rx_error(503);
            $status=(string)$comment->comment_approved==='1'?'published':'pending';
        }
    }
    if(is_wp_error($status))return $status;
    $people=$actor?get_post_meta($id,'_mv_reaction_people',true):[];
    $active=$people[$actor]['reaction']??'';
    $counts=get_post_meta($id,'_mv_reaction_counts',true);
    $out=['listing_id'=>$id,'status'=>$status,'counts'=>[],'active'=>in_array($active,uma156_rx_keys(),true)?$active:''];
    foreach(uma156_rx_keys() as $type)$out['counts'][$type]=max(0,(int)($counts[$type]??0));
    if($action==='react')return uma153_response($out);
    $author=(int)$post->post_author;
    $stats=$author&&function_exists('mv_get_user_review_stats')?mv_get_user_review_stats($author):[];
    $out['review_count']=(int)($stats['count']??0);$out['average']=(float)($stats['average']??0);
    $out['can_review']=$uid&&$author&&function_exists('mv_user_can_review')&&mv_user_can_review($uid,$author);
    $out['comments_open']=comments_open($id);
    $out['reviews']=[];$out['comments']=[];
    $rp=max(1,min(200,(int)($d['review_page']??1)));$cp=max(1,min(200,(int)($d['comment_page']??1)));
    $reviews=$author?get_posts(['post_type'=>'mv_review','post_status'=>'publish','has_password'=>false,
        'meta_query'=>[['key'=>'_mv_target_user','value'=>$author],['key'=>'_mv_listing_id','value'=>$id]],
        'numberposts'=>11,'offset'=>($rp-1)*10,'orderby'=>['date'=>'DESC','ID'=>'DESC']]):[];
    $out['more_reviews']=count($reviews)>10&&$rp<200;
    foreach(array_slice($reviews,0,10) as $review){
        $writer=get_userdata($review->post_author);
        $out['reviews'][]=['listing_id'=>$id,'author'=>['name'=>$writer?$writer->display_name:'Usuario'],
            'comment'=>wp_strip_all_tags($review->post_content),'rating'=>(int)get_post_meta($review->ID,'_mv_rating',true)];
    }
    $comments=get_comments(['post_id'=>$id,'status'=>'approve','type'=>'comment','number'=>11,'offset'=>($cp-1)*10,
        'orderby'=>'comment_ID','order'=>'DESC']);
    $out['more_comments']=count($comments)>10&&$cp<200;
    foreach(array_slice($comments,0,10) as $c){
        if((string)$c->comment_approved!=='1'||(int)$c->comment_post_ID!==$id)continue;
        $out['comments'][]=['listing_id'=>$id,'author'=>['name'=>$c->comment_author],'content'=>wp_strip_all_tags($c->comment_content)];
    }
    return uma153_response($out);
}
add_action('rest_api_init',function(){
    register_rest_route('uma-flutter/v1','/listings/(?P<id>[1-9][0-9]{0,14})/reactions',[
        'methods'=>'POST','permission_callback'=>'uma156_rx_permission',
        'callback'=>function($r){
            if(!$r->get_header('Authorization'))return uma156_rx_handle($r,0);
            return uma_windows_as_user($r,function()use($r){
                $uid=get_current_user_id();return $uid?uma156_rx_handle($r,$uid):uma156_rx_error(401);
            });
        }]);
});
