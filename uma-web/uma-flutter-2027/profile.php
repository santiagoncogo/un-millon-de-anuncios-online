<?php
/** Private profile and owner-only pages. The authenticated identity is the sole subject. */
defined('ABSPATH') || exit;

function uma156_account_summary($uid) {
    $u=get_userdata($uid);
    if(!$u || (int)$u->ID!==get_current_user_id())return null;
    $name=$u->display_name;
    $city=(string)get_user_meta($uid,'mv_city',true);
    $locked='1'===(string)get_user_meta($uid,'mv_marketplace_manual_blocked',true);
    return [
        'owner'=>(int)$uid, 'name'=>$name, 'city'=>$city,
        'revision'=>hash('sha256',wp_json_encode([$uid,$name,$city])),
        'approval'=>$locked?'blocked':sanitize_key(get_user_meta($uid,'mv_approval_status',true)),
        'edit'=>!$locked && current_user_can('edit_user',$uid),
        'moderate'=>current_user_can('edit_others_posts'),
        'plan'=>sanitize_text_field(get_user_meta($uid,'mv_selected_plan_key',true)),
        'plan_state'=>sanitize_key(get_user_meta($uid,'mv_selected_plan_status',true)),
    ];
}
function uma156_self_profile($r) {
    $uid=get_current_user_id();
    if(!$uid || !current_user_can('read'))return uma156_problem(403);
    $write=$r->get_method()==='POST';
    global $wpdb;
    $lock='uma-self-'.get_current_blog_id().'-'.$uid;
    if($write&&!$wpdb->get_var($wpdb->prepare('SELECT GET_LOCK(%s, 2)',$lock)))return uma156_problem(409);
    try{
        if($write)clean_user_cache($uid);
        $before=uma156_account_summary($uid);
        if(!$before)return uma156_problem(403);
        if(!$write)return uma153_response($before);
        if(!$before['edit'])return uma156_problem(403);
        $body=$r->get_json_params();
        if(!is_array($body) || array_diff(array_keys($body),['revision','name','city']) ||
          !is_string($body['name']??null)|| !is_string($body['city']??null) || !is_string($body['revision']??null)) return uma156_problem(422);
        if(!hash_equals($before['revision'],$body['revision']))return uma156_problem(409);
        $name=sanitize_text_field($body['name']);$city=sanitize_text_field($body['city']);
        $length=static fn($s)=>function_exists('mb_strlen')?mb_strlen($s):preg_match_all('/./us',$s);
        if($name!==trim($body['name'])||$city!==trim($body['city'])||$length($name)<2||$length($name)>80||$length($city)>80)return uma156_problem(422);
        // Never accept a user ID, role, email, login, phone or password from this form.
        if($name!==$before['name']){
            $saved=wp_update_user(wp_slash(['ID'=>$uid,'display_name'=>$name]));
            if(is_wp_error($saved)||(int)$saved!==$uid)return uma156_problem(422);
        }
        if($city!==$before['city'])update_user_meta($uid,'mv_city',wp_slash($city));
        $after=uma156_account_summary($uid);
        if(!$after||$after['name']!==$name||$after['city']!==$city)return uma156_problem(409);
        return uma153_response($after);
    }finally{if($write)$wpdb->get_var($wpdb->prepare('SELECT RELEASE_LOCK(%s)',$lock));}
}

function uma156_self_dashboard($r){
    $uid=get_current_user_id();
    if(!$uid||!current_user_can('read'))return uma156_problem(403);
    $kind=$r->get_param('kind')??'ads';
    if(!in_array($kind,['ads','directories','jobs'],true))return uma156_problem(422);
    $page=max(1,min(1000,(int)$r->get_param('page')));
    $args=['author'=>$uid,'post_status'=>['publish','pending','draft','private'],'has_password'=>false,
        'posts_per_page'=>24,'paged'=>$page,'orderby'=>['modified'=>'DESC','ID'=>'DESC'],'ignore_sticky_posts'=>true,
        'mv_skip_rewrite'=>true];
    if($kind==='directories'){
        if(!post_type_exists('mv_directory'))return uma156_problem(503);
        $args['post_type']='mv_directory';
    }else{
        if(function_exists('uma_account_listing_args'))$args=uma_account_listing_args($args);
        else $args['post_type']=['mv_listing','post'];
        if($kind==='jobs'){
            $filter=['relation'=>'OR'];
            foreach(['category','mv_category'] as $taxonomy)if(taxonomy_exists($taxonomy))$filter[]=['taxonomy'=>$taxonomy,'field'=>'slug','terms'=>['empleo','oferta-empleos','demandas-empleo']];
            if(count($filter)<2)return uma156_problem(503);
            $args['tax_query']=$filter;
        }
    }
    $query=new WP_Query($args);
    $out=[];
    foreach($query->posts as $post){
        if((int)$post->post_author!==$uid || $post->post_password!=='' || !in_array($post->post_status,$args['post_status'],true))continue;
        $id=(int)$post->ID;$ad=$kind!=='directories';
        if($ad?!uma156_listing($id):$post->post_type!=='mv_directory')continue;
        $state=$post->post_status;
        if($ad){
            if(get_post_meta($id,'mv_suspended',true))$state='suspended';
            elseif(get_post_meta($id,'mv_archived',true))$state='archived';
            elseif($state==='draft'&&get_post_meta($id,'mv_rejected_at',true))$state='rejected';
            elseif($state!=='pending'&&(get_post_meta($id,'mv_expired',true)==='1'||uma156_expired($id)))$state='expired';
        }
        $out[]=[
            'id'=>$id,'title'=>wp_strip_all_tags($post->post_title),'state'=>$state,
            'reason'=>$state==='rejected'?uma153_short(get_post_meta($id,'mv_rejection_reason',true),320):'',
            'edit'=>$ad && in_array($state,['publish','pending','draft','rejected'],true) && current_user_can('edit_post',$id),
            'trash'=>$ad && current_user_can('delete_post',$id) && defined('EMPTY_TRASH_DAYS') && EMPTY_TRASH_DAYS>0,
        ];
    }
    return uma153_response(['owner'=>$uid,'kind'=>$kind,'page'=>$page,'items'=>$out,'more'=>$page<$query->max_num_pages]);
}
add_action('rest_api_init',static function(){
    $guard=static function($r){
        return function_exists('uma_windows_bearer_permission')&&function_exists('uma_windows_as_user')?uma_windows_bearer_permission($r):uma156_problem(503);
    };
    foreach(['profile'=>['GET','POST'],'dashboard'=>['GET']] as $kind=>$methods){
        register_rest_route('uma-flutter/v1','/account/'.$kind,['methods'=>$methods,'permission_callback'=>$guard,'callback'=>static function($r)use($kind){
            return uma_windows_as_user($r,static function()use($kind,$r){
                return $kind==='profile'?uma156_self_profile($r):uma156_self_dashboard($r);
            });
        }]);
    }
});
