<?php
/** Permisos por anuncio. No asigna roles ni suplanta el inicio de sesión del puente. */
namespace UMA\Permisos175;
defined('ABSPATH') || exit;

const MARK='_uma175_suspension';
const AUDIT='_uma175_moderation';
const LABELS=['pending'=>'Pendientes','publish'=>'Publicados','suspended'=>'Suspendidos','draft'=>'Borradores'];
const ACTIONS=['pending'=>'Pasar a pendientes','suspend'=>'Suspender','reactivate'=>'Reactivar para revisión'];

function fail($status=403){
    $message=match($status){
        409=>'La ficha cambió. Vuelve a abrirla antes de continuar.',
        412=>'Revisa la vigencia, el pago y las restricciones del anuncio.',
        422=>'Revisa los campos de la solicitud.',
        503=>'No se pudo confirmar el estado del anuncio.',
        default=>'La cuenta no tiene permiso para esta operación.',
    };
    return new \WP_Error('uma_listing_guard',$message,['status'=>$status]);
}
function positive($value){
    return (is_int($value)||is_string($value))&&preg_match('/^[1-9]\d{0,14}$/D',(string)$value)?(int)$value:0;
}
function available($user){
    return $user instanceof \WP_User && $user->ID>0 && (int)$user->user_status===0
        && (!is_multisite()||is_user_member_of_blog($user->ID))
        && user_can($user,'read') && !get_user_meta($user->ID,'mv_marketplace_manual_blocked',true)
        && !in_array(get_user_meta($user->ID,'mv_approval_status',true),['blocked','suspended','banned','disabled'],true);
}
function moderator($user){
    return available($user)&&user_can($user,'edit_others_posts')&&user_can($user,'edit_posts');
}
function manager(){
    return moderator(wp_get_current_user())&&current_user_can('manage_options');
}
function studio($user){
    if(!moderator($user)||!is_callable(['UMA_Studio_Downloads131','staff']))return false;
    try{
        return \UMA_Studio_Downloads131::staff($user)===true &&
            (!is_callable(['UMA171_Distribution','canDownload'])||\UMA171_Distribution::canDownload($user)===true);
    }catch(\Throwable $e){return false;}
}
function listing($p){
    return $p instanceof \WP_Post && $p->post_password===''&&in_array($p->post_type,['mv_listing','post'],true)
        && in_array($p->post_status,['pending','publish','draft'],true)
        && function_exists('uma156_listing')&&uma156_listing($p->ID);
}
function allowed($p){
    return listing($p)&&available(wp_get_current_user())&&current_user_can('edit_post',$p->ID)
        && ((int)$p->post_author===get_current_user_id()||moderator(wp_get_current_user()));
}
function suspended($id){
    return (bool)get_post_meta($id,'mv_suspended',true)||metadata_exists('post',$id,MARK);
}
function state($p){return suspended($p->ID)?'suspended':$p->post_status;}
function restricted($p){
    if(!available(get_userdata($p->post_author))||!function_exists('uma156_expired')||uma156_expired($p->ID))return true;
    foreach(['mv_archived','mv_expired','mv_requires_payment','mv_paid_request_pending','mv_rejected_at'] as $key)
        if(get_post_meta($p->ID,$key,true))return true;
    $trial=get_option('uma_android_private_trial',[]);
    if((int)($trial['owner']??0)===(int)$p->post_author&&(int)($trial['until']??0)>=time())return true;
    return post_type_exists('mv_paid_pub_request') && (bool)get_posts([
        'post_type'=>'mv_paid_pub_request','post_status'=>['pending','publish'],'numberposts'=>1,
        'fields'=>'ids','meta_key'=>'mv_pp_listing_id','meta_value'=>$p->ID,
    ]);
}
function can_publish($p){
    $type=get_post_type_object($p->post_type);
    return $type&&current_user_can($type->cap->publish_posts)&&moderator(wp_get_current_user())
        && current_user_can('edit_post',$p->ID);
}
function marked_here($p){
    $tag=get_post_meta($p->ID,MARK,true);
    return $p->post_status==='draft' && get_post_meta($p->ID,'mv_suspended',false)===['1']
        && is_array($tag)&&($tag['owner']??null)===(int)$p->post_author
        && ($tag['revision']??null)===uma156_revision($p);
}
function rights($p){
    $state=state($p);
    $writable=allowed($p)&&!restricted($p);
    $eligible=$writable&&can_publish($p);
    $admin=$eligible&&manager();
    return ['state'=>$state,'suspended'=>$state==='suspended',
        'can_edit'=>$writable&&$state!=='suspended',
        'can_publish'=>$eligible&&$state==='pending',
        'can_suspend'=>$admin&&in_array($state,['publish','pending'],true),
        'can_pending'=>$admin&&in_array($state,['publish','draft'],true)&&trim($p->post_title)!==''&&trim(wp_strip_all_tags($p->post_content))!=='',
        'can_reactivate'=>$admin&&$state==='suspended'&&marked_here($p)];
}
function queue($filter,$page){
    $user=wp_get_current_user();
    if(!moderator($user))return fail();
    if(!is_string($filter)||!isset(LABELS[$filter])||!is_scalar($page)||!preg_match('/^[1-9][0-9]{0,2}$|^1000$/D',(string)$page))return fail(422);
    if($filter!=='pending'&&!manager())return fail();
    $skip=((int)$page-1)*20;$items=[];$last=[];
    // Apply object permissions before pagination. Ordinary posts and private ads never count.
    for($n=1; ;$n++){
        $q=new \WP_Query(['post_type'=>['post','mv_listing'],'has_password'=>false,'mv_skip_rewrite'=>true,
            'post_status'=>$filter==='suspended'?['draft','pending','publish']:$filter,
            'orderby'=>'ID','order'=>'ASC','posts_per_page'=>100,'paged'=>$n,'ignore_sticky_posts'=>true,
            'no_found_rows'=>true,'update_post_term_cache'=>false]);
        $ids=wp_list_pluck($q->posts,'ID');
        if($last===$ids)break;
        $last=$ids;
        foreach($q->posts as $p){
            if(!allowed($p)||state($p)!==$filter)continue;
            if($skip>0){$skip--;continue;}
            $items[]=['id'=>(int)$p->ID,'title'=>wp_strip_all_tags($p->post_title),'state'=>$filter,
                'suspended'=>$filter==='suspended','author'=>get_the_author_meta('display_name',$p->post_author)];
            if(count($items)>20)break 2;
        }
        if(count($ids)<100)break;
    }
    return ['items'=>array_slice($items,0,20),'actor'=>get_current_user_id(),'more'=>count($items)>20,'can_manage'=>manager()];
}
// WordPress timestamps are second-granularity. A suspend/reactivate cycle can restore
// the same native revision within one second. Bind clients to the last decision as well.
function revision($post){
    $native=uma156_revision($post);
    $history=get_post_meta($post->ID,AUDIT,true);
    if(!$history||!is_array($history))return $native;
    return hash('sha256',$native.'|'.wp_json_encode(end($history)));
}
function listing_change($id,$action,$revision){
    global $wpdb;
    if(!manager()||!isset(ACTIONS[$action])||!is_string($revision)||!$id)return fail();
    $lock='uma-edit-'.get_current_blog_id().'-'.$id;
    if(!$wpdb->get_var($wpdb->prepare('SELECT GET_LOCK(%s, 2)',$lock)))return fail(409);
    try{
        clean_post_cache($id);
        $p=get_post($id);
        if(!allowed($p))return fail();
        if(!hash_equals(revision($p),$revision))return fail(409);
        $caps=rights($p);
        if(!$caps['can_'.$action])return fail(412);
        $actor=get_current_user_id();
        $target=$action==='suspend'?'draft':'pending';
        $owner=(int)$p->post_author;
        $stamp=['actor'=>$actor,'owner'=>$owner,'when'=>time()];
        $old=get_post_meta($id,MARK,true);
        // Keep the suspension in force while moving to pending, including through any site filters.
        $permit=static function($value,$post)use($id,$owner,$actor){
            return (int)($post['ID']??0)===$id&&($post['post_status']??'')==='pending'&&
                (int)($post['post_author']??0)===$owner&&get_current_user_id()===$actor&&manager();
        };
        if($action==='reactivate')add_filter('uma175_authorized_reactivation',$permit,10,2);
        try{$result=wp_update_post(['ID'=>$id,'post_status'=>$target],true);}
        finally{if($action==='reactivate')remove_filter('uma175_authorized_reactivation',$permit,10);}
        clean_post_cache($id);
        $new=get_post($id);
        if(is_wp_error($result)||!$result||!listing($new)||(int)$new->post_author!==$owner||$new->post_status!==$target)return fail(503);
        if($action==='suspend'){
            if(suspended($id))return fail(409);
            $stamp['revision']=uma156_revision($new);
            if(!add_post_meta($id,MARK,$stamp,true))return fail(503);
            if(!update_post_meta($id,'mv_suspended','1')||!marked_here($new)){
                delete_post_meta($id,MARK,$stamp);
                return fail(503);
            }
        }elseif($action==='reactivate'){
            if(get_post_meta($id,MARK,true)!==$old||get_post_meta($id,'mv_suspended',false)!==['1']||
               !delete_post_meta($id,'mv_suspended','1')||!delete_post_meta($id,MARK,$old))return fail(503);
        }
        $expected=$action==='suspend'?'suspended':'pending';
        if(state($new)!==$expected)return fail(503);
        $log=get_post_meta($id,AUDIT,true);
        $log=is_array($log)?array_slice($log,-19):[];
        $log[]=['change'=>wp_generate_uuid4(),'actor'=>$actor,'when'=>time(),'from'=>$caps['state'],'to'=>$expected,'intent'=>$action];
        if(!update_post_meta($id,AUDIT,$log))return fail(503);
        update_post_meta($id,'_edit_last',$actor);
        do_action('uma156_listing_updated',$id,$actor,$action);
        clean_post_cache($id);
        $new=get_post($id);
        if(!allowed($new)||(int)$new->post_author!==$owner||$new->post_status!==$target||state($new)!==$expected)return fail(503);
        return rights($new)+uma156_edit_data($new)+['saved'=>true];
    }finally{$wpdb->get_var($wpdb->prepare('SELECT RELEASE_LOCK(%s)',$lock));}
}
// Do not let a classic editor or another route publish an ad under suspension.
add_filter('wp_insert_post_empty_content',static function($empty,$post){
    $id=(int)($post['ID']??0);
    if(!$id||!in_array($post['post_type']??'',['mv_listing','post'],true))return $empty;
    if(metadata_exists('post',$id,MARK))return $empty||!apply_filters('uma175_authorized_reactivation',false,$post);
    if(!in_array($post['post_status']??'',['publish','future'],true))return $empty;
    return $empty||(function_exists('uma156_listing')&&uma156_listing($id)&&get_post_meta($id,'mv_suspended',true));
},PHP_INT_MAX,2);

add_filter('pre_trash_post',static function($result,$post){
    return metadata_exists('post',$post->ID,MARK)?false:$result;
},PHP_INT_MAX,2);

function edit($r,$original){
    $id=(int)($r->get_url_params()['id']??0);
    $p=$id?get_post($id):null;
    if(!allowed($p))return fail();
    $write=$r->get_method()==='POST';
    $intent=$write?$r->get_param('intent'):'';
    $expected=$r->get_param('revision');
    if($write){
        if(!is_string($intent))return fail(422);
        foreach(['post_author','owner','author','user_id','role','post_status','status','meta_input'] as $key)
            if($r->has_param($key))return fail(422);
        if(isset(ACTIONS[$intent])){
            $out=listing_change($id,$intent,$r->get_param('revision'));
            return is_wp_error($out)?$out:uma153_response($out);
        }
        if(!in_array($intent,['approve','save'],true)||($intent==='approve'&&!can_publish($p)))return fail();
        if(suspended($id)||restricted($p))return fail(412);
        if(!is_string($expected)||!hash_equals(revision($p),$expected))return fail(409);
        $r=clone $r;
        $r->set_param('revision',uma156_revision($p));
    }
    $owner=(int)$p->post_author;
    // The bridge still owns the edit lock, revision, HTML checks and approval. Recheck inside its lock.
    $guard=static function($empty,$post)use($id,$owner,$intent,$expected){
        if((int)($post['ID']??0)!==$id)return $empty;
        $fresh=get_post($id);
        return $empty||!allowed($fresh)||(int)$fresh->post_author!==$owner||(int)($post['post_author']??0)!==$owner
            ||!hash_equals(revision($fresh),$expected)||suspended($id)||restricted($fresh)||($intent==='approve'&&!rights($fresh)['can_publish']);
    };
    if($write)add_filter('wp_insert_post_empty_content',$guard,PHP_INT_MAX,2);
    try{$response=$original($r);}finally{if($write)remove_filter('wp_insert_post_empty_content',$guard,PHP_INT_MAX);}
    if(!$response instanceof \WP_REST_Response||$response->get_status()!==200)return $response;
    $d=$response->get_data();
    $p=get_post($id);
    if(!allowed($p)||(int)$p->post_author!==$owner||!is_array($d)||(int)($d['id']??0)!==$id||
       (int)($d['actor']??0)!==get_current_user_id()||($d['revision']??null)!==uma156_revision($p))return fail(409);
    if($intent==='approve'&&($p->post_status!=='publish'||suspended($id)||restricted($p)))return fail(412);
    $caps=rights($p);
    $caps['can_publish']=$caps['can_publish']&&($d['can_publish']??false)===true;
    if(!$caps['can_publish']&&$p->post_status==='pending')$caps['publication_hold']='review';
    $response->set_data($caps+$d);
    return $response;
}
function receipt($r,$original,$uid){
    $write=$r->get_method()==='POST';
    if($write){
        foreach(['post_author','author','user_id','owner','actor','role','post_status','status','post_id','meta_input','mv_suspended','approved','publish_posts'] as $field)
            if($r->has_param($field))return fail(422);
        if(!current_user_can('edit_posts')&&!current_user_can('edit_listings')&&!current_user_can('edit_anuncios'))return fail();
    }
    $guard=static function($empty,$post)use($uid){
        if(!in_array($post['post_type']??'',['post','mv_listing'],true))return $empty;
        $id=(int)($post['ID']??0);
        if($id&&((int)get_post_field('post_author',$id)!==$uid||suspended($id)))return true;
        return $empty||!available(wp_get_current_user())||get_current_user_id()!==$uid||(int)($post['post_author']??0)!==$uid;
    };
    // Native Marketplace remains responsible for validating media, quotas, payment and duplicate receipts.
    $review=static function($data)use($uid){
        if(in_array($data['post_type']??'',['post','mv_listing'],true)&&(int)$data['post_author']===$uid&&
            in_array($data['post_status'],['publish','future'],true)){
            $type=get_post_type_object($data['post_type']);
            if(!$type||!current_user_can($type->cap->publish_posts))$data['post_status']='pending';
        }
        return $data;
    };
    if($write){
        add_filter('wp_insert_post_empty_content',$guard,PHP_INT_MAX,2);
        add_filter('wp_insert_post_data',$review,PHP_INT_MAX);
    }
    try{$out=$original($r);}finally{
        if($write){
            remove_filter('wp_insert_post_empty_content',$guard,PHP_INT_MAX);
            remove_filter('wp_insert_post_data',$review,PHP_INT_MAX);
        }
    }
    if(is_wp_error($out))return $out;
    $response=rest_ensure_response($out);
    if($response->get_status()>=400)return $response;
    $d=$response->get_data();
    if(!is_array($d))return fail(503);
    foreach(['owner','user_id','actor','post_author'] as $key)if(isset($d[$key])&&positive($d[$key])!==$uid)return fail();
    if(!empty($d['post_id'])){
        $id=positive($d['post_id']);
        $post=$id?get_post($id):null;
        if(!$post||(int)$post->post_author!==$uid||!listing($post))return fail();
        $d['listing_state']=state($post);
        $response->set_data($d);
    }
    return $response;
}
function private_route($kind,$r,$original){
    $user=wp_get_current_user();$uid=(int)$user->ID;
    if(!$uid)return fail();
    if($kind==='profile'){
        if($r->get_method()==='POST'&&!available($user))return fail();
        $out=$original($r);
        if(!$out instanceof \WP_REST_Response||$out->get_status()!==200)return $out;
        $d=$out->get_data();
        if(!is_array($d)||(int)($d['owner']??0)!==$uid)return fail();
        $d['moderate']=($d['moderate']??false)===true&&moderator($user);
        $d['can_manage']=$d['moderate']&&manager();
        $d['studio']=studio($user)&&($d['studio']??true)===true;
        if(!available($user)){$d['edit']=false;$d['approval']='blocked';}
        $out->set_data($d);
        return $out;
    }
    if(!available($user))return fail();
    if($kind==='submission')return receipt($r,$original,$uid);
    if($kind==='moderation'){
        $data=queue($r->get_param('state')??'pending',$r->get_param('page')??1);
        return is_wp_error($data)?$data:uma153_response($data);
    }
    if($kind==='edit')return edit($r,$original);
    if($kind==='trash'){
        $id=(int)($r->get_url_params()['id']??0);
        $p=$id?get_post($id):null;
        if(!listing($p)||(int)$p->post_author!==$uid||suspended($id)||!current_user_can('delete_post',$id))return fail();
        return $original($r);
    }
    $out=$original($r);
    if(!$out instanceof \WP_REST_Response||$out->get_status()!==200)return $out;
    $d=$out->get_data();
    if(!is_array($d)||(int)($d['owner']??0)!==$uid||!is_array($d['items']??null))return fail();
    foreach($d['items'] as $index=>$row){
        $id=positive($row['id']??null);
        $p=$id?get_post($id):null;
        if(!$p||(int)$p->post_author!==$uid||$p->post_password!=='')return fail();
        if(($d['kind']??'ads')==='directories')continue;
        if(!uma156_listing($id))return fail();
        if(suspended($id))$row['state']='suspended';
        if(!allowed($p)||suspended($id)||restricted($p))$row['edit']=false;
        if(!listing($p)||suspended($id)||!current_user_can('delete_post',$id))$row['trash']=false;
        $d['items'][$index]=$row;
    }
    $out->set_data($d);
    return $out;
}
// Keep the installed permission_callback. No new login, credential parser or alternate submission endpoint.
function routes($routes){
    if(!function_exists('uma_windows_as_user')||!function_exists('uma_windows_bearer_permission')||
       !function_exists('uma156_listing')||!function_exists('uma156_edit_data')||!function_exists('uma153_response'))return $routes;
    $known=['/uma-flutter/v1/moderation'=>'moderation','/uma-flutter/v1/account/profile'=>'profile',
        '/uma-flutter/v1/account/dashboard'=>'dashboard','/uma-flutter/v1/listings/(?P<id>[1-9][0-9]{0,14})/edit'=>'edit',
        '/uma-flutter/v1/listings/(?P<id>[1-9][0-9]*)/trash'=>'trash'];
    foreach($routes as $route=>$entries){
        $kind=$known[$route]??(str_starts_with($route,'/uma-windows/v1/submissions/(?P<')?'submission':null);
        if(!$kind)continue;
        foreach($entries as $n=>$entry){
            if(!is_array($entry)||!is_callable($entry['permission_callback']??null)||!is_callable($entry['callback']??null))continue;
            $original=$entry['callback'];
            $routes[$route][$n]['callback']=static function($r)use($original,$kind){
                return uma_windows_as_user($r,static function()use($r,$original,$kind){
                    $out=private_route($kind,$r,$original);
                    if($out instanceof \WP_REST_Response)$out->header('Cache-Control','private, no-store');
                    return $out;
                });
            };
        }
    }
    return $routes;
}
add_filter('rest_endpoints',__NAMESPACE__.'\\routes',120);
// A cached Marketplace payload must not continue serving a listing after moderation.
function public_ad($row,$expected=0){
    if(!is_array($row)||($row['status']??null)!=='publish')return false;
    $id=positive($row['id']??null);
    if(!$id||($expected&&$id!==$expected))return false;
    $post=get_post($id);
    return $post&&$post->post_status==='publish'&&$post->post_password===''&&!suspended($id)
        && !get_post_meta($id,'mv_archived',true)&&!get_post_meta($id,'mv_expired',true)
        && !get_user_meta($post->post_author,'mv_marketplace_manual_blocked',true)
        && (!function_exists('uma156_expired')||!uma156_expired($id))
        && (!function_exists('uma156_listing')||uma156_listing($id));
}
// Cache only the ordered IDs. A negative ID means that the source page still contains a
// withdrawn ad. Never reuse another request's card, media URLs or authentication data.
function page_ids($rows){
    $ids=[];
    foreach($rows as $row){
        $id=is_array($row)?positive($row['id']??null):0;
        if(!$id)return null;
        $ids[]=$id;
    }
    if(!$ids)return [];
    _prime_post_caches(array_unique($ids),false,true);
    $owners=[];
    foreach($ids as $id)if($p=get_post($id))$owners[]=(int)$p->post_author;
    if($owners)update_meta_cache('user',array_unique($owners));
    foreach($rows as $n=>$row)if(!public_ad($row))$ids[$n]=-$ids[$n];
    return $ids;
}
function public_page($request,$first,$number,$total){
    $current=(int)($first['pagination']['page']??1);
    if($current===$number)$body=$first;
    else{
        // Internal dispatch preserves route authentication and all source query filters.
        // It does not invoke rest_post_dispatch, so photo moderation runs once on the final slice.
        $sub=clone $request;
        $sub->set_method('GET');
        $sub->set_param('page',$number);
        $out=rest_do_request($sub);
        if(!$out instanceof \WP_REST_Response||$out->get_status()!==200)return null;
        $payload=$out->get_data();
        if(!is_array($payload)||($payload['success']??true)!==true||!is_array($payload['data']??null))return null;
        $body=$payload['data'];
    }
    $pg=$body['pagination']??null;
    if(!is_array($pg)||($pg['page']??null)!==$number||($pg['total']??null)!==$total||
       !is_bool($pg['has_next']??null)||!is_array($body['items']??null))return null;
    $rows=array_values($body['items']);
    if(!$rows&&$pg['has_next'])return null;
    $ids=page_ids($rows);
    return $ids===null?null:[$ids,$rows,$pg['has_next']];
}
function repaginate($request,$body){
    $pg=$body['pagination']??null;
    $rows=array_values($body['items']);
    if(!isset($pg)){
        $body['items']=array_values(array_filter($rows,__NAMESPACE__.'\\public_ad'));
        return $body;
    }
    if(!is_array($pg)||!is_int($pg['total']??null)||$pg['total']<0)return null;
    $page=positive($pg['page']??1);
    $total=$pg['total'];
    if(!$page||$page!==positive($request->get_param('page')??1))return null;
    if($page===1&&$total===count($rows)&&empty($pg['has_next'])){
        $ids=page_ids($rows);
        if($ids===null)return null;
        $items=[];
        foreach($ids as $k=>$id)if($id>0)$items[]=$rows[$k];
        $count=count($items);
        $size=max(1,$total);
    }else{
        $size=positive($pg['per_page']??$request->get_param('per_page')??0);
        if(!$size||$size>500||$page>64||$total>32000)return null;
        $params=$request->get_query_params();
        unset($params['page']);
        ksort($params);
        $scope=hash('sha256',wp_json_encode([get_current_blog_id(),get_current_user_id(),
            get_option('uma157_rev_listings',''),get_locale(),$params,$total,$size]));
        // Bound transient storage even when a visitor changes arbitrary search parameters.
        $key='uma175_pages_'.$scope[0];
        $source=public_page($request,$body,$page,$total);
        if($source===null)return null;
        // Always recheck the complete source on page one, including time-based expirations.
        $stored=$page>1?get_transient($key):false;
        $map=($stored['scope']??null)===$scope?($stored['pages']??[]):[];
        if(!is_array($map)||($map[$page]??null)!==$source[0])$map=[];
        for($pass=0;$pass<2;$pass++){
            if(!$map){
                $seen=[];
                for($i=1;$i<=64;$i++){
                    $part=$page===$i?$source:public_page($request,$body,$i,$total);
                    if($part===null)return null;
                    $map[$i]=$part[0];
                    foreach($part[0] as $signed){
                        $id=abs($signed);
                        if(isset($seen[$id]))return null;
                        $seen[$id]=true;
                    }
                    if(!$part[2])break;
                }
                if($part[2]||count($seen)!==$total)return null;
                set_transient($key,['scope'=>$scope,'pages'=>$map],45);
            }
            $offset=($page-1)*$size;
            $items=[];$count=0;
            foreach($map as $i=>$ids){
                $pick=[];
                foreach($ids as $index=>$signed){
                    if($signed<=0)continue;
                    if($count>=$offset&&$count<$offset+$size)$pick[]=$index;
                    $count++;
                }
                if(!$pick)continue;
                $part=$i===$page?$source:public_page($request,$body,$i,$total);
                if(!$part||$part[0]!==$ids){
                    delete_transient($key);
                    $map=[];
                    continue 2;
                }
                foreach($pick as $index)$items[]=$part[1][$index];
            }
            break;
        }
        if(!$map)return null;
    }
    $pages=(int)ceil($count/$size);
    $pg['page']=$page;
    $pg['total']=$count;
    $pg['has_next']=$page<$pages;
    foreach(['total_pages','pages'] as $key)if(isset($pg[$key]))$pg[$key]=$pages;
    if(isset($pg['has_previous']))$pg['has_previous']=$page>1;
    if(array_key_exists('next_page',$pg))$pg['next_page']=$pg['has_next']?$page+1:null;
    $body['pagination']=$pg;
    $body['items']=$items;
    return $body;
}
function public_guard($response,$server,$request){
    if(!$response instanceof \WP_REST_Response||$response->get_status()!==200||
       !in_array($request->get_method(),['GET','HEAD'],true)||
       !preg_match('~^/uma/v1/listings(?:/([1-9][0-9]{0,14}))?/?$~D',$request->get_route(),$route))return $response;
    $data=$response->get_data();
    if(!is_array($data)||!is_array($data['data']??null)||($data['success']??true)!==true)return $response;
    $response->header('Cache-Control','private, no-store');
    if(isset($route[1])){
        if(!public_ad($data['data'],(int)$route[1])){
            $response->set_status(404);
            $response->set_data(['success'=>false,'message'=>'Anuncio no disponible.']);
        }
    }elseif(is_array($data['data']['items']??null)){
        $data['data']=repaginate($request,$data['data']);
        if($data['data']===null){
            $response->set_status(503);
            $response->set_data(['success'=>false,'message'=>'El catálogo cambió. Actualiza la consulta.']);
            return $response;
        }
        $response->set_data($data);
    }
    return $response;
}
add_filter('rest_post_dispatch',__NAMESPACE__.'\\public_guard',0,3);
// Let the original moderation plugin verify the native revision first.
add_filter('rest_request_after_callbacks',static function($out,$handler,$r){
    if(!$out instanceof \WP_REST_Response||$out->get_status()!==200||
        !preg_match('~^/uma-flutter/v1/listings/([1-9][0-9]{0,14})/edit/?$~D',$r->get_route(),$match))return $out;
    $data=$out->get_data();
    if(!is_array($data)||!isset($data['can_edit'])||!function_exists('uma156_revision'))return $out;
    $p=get_post((int)$match[1]);
    if(!$p||($data['revision']??null)!==uma156_revision($p))return fail(409);
    $data['revision']=revision($p);
    $out->set_data($data);
    return $out;
},125,3);
function link($state='pending',$page=1){
    return add_query_arg(['page'=>'uma175-anuncios','estado'=>$state,'pagina'=>$page],admin_url('tools.php'));
}
function page(){
    if(!moderator(wp_get_current_user()))wp_die('Sin permiso.','UMA',['response'=>403]);
    echo '<div class="wrap"><h1>Anuncios UMA</h1>';
    if(!function_exists('uma156_listing')||!function_exists('uma156_edit_data')){
        echo '<p>Activa el complemento compatible UMA Flutter 2027 para revisar los anuncios.</p></div>';return;
    }
    $filter=isset($_GET['estado'])&&is_string($_GET['estado'])?sanitize_key(wp_unslash($_GET['estado'])):'pending';
    $page=isset($_GET['pagina'])&&is_string($_GET['pagina'])?(int)$_GET['pagina']:1;
    $data=queue($filter,$page);
    if(is_wp_error($data))wp_die(esc_html($data->get_error_message()),'UMA',['response'=>$data->get_error_data()['status']]);
    echo '<p>El propietario puede enviar anuncios propios. La aprobación exige permiso editorial sobre cada anuncio. Reactivar devuelve el anuncio a pendientes.</p>';
    echo '<p>Tu acceso a UMA Estudio · '.(studio(wp_get_current_user())?'Autorizado por el puente':'Sin confirmación del puente').'</p>';
    if(manager()){
        echo '<p>';
        foreach(LABELS as $key=>$label)echo '<a class="button '.($key===$filter?'button-primary':'').'" href="'.esc_url(link($key)).'">'.esc_html($label).'</a> ';
        echo '</p>';
    }
    echo '<h2>'.esc_html(LABELS[$filter]).'</h2>';
    if(!$data['items'])echo '<p>No hay anuncios disponibles en esta página.</p>';
    foreach($data['items'] as $item){
        $id=$item['id'];$p=get_post($id);
        if(!allowed($p)||state($p)!==$filter)continue;
        $caps=rights($p);$revision=revision($p);
        echo '<section class="card" style="max-width:850px"><h3>#'.$id.' · '.esc_html($item['title']).'</h3>';
        echo '<p>'.esc_html($item['author']).'</p><p>'.esc_html(wp_trim_words(wp_strip_all_tags($p->post_content),45)).'</p>';
        if($filter==='pending'&&$caps['can_publish']){
            echo '<p>La aprobación final se realiza en Gestionar moderación o desde el editor autorizado.</p>';
            if($url=get_edit_post_link($id))echo '<p><a class="button" href="'.esc_url($url).'">Abrir editor</a></p>';
        }elseif(!array_filter(array_intersect_key($caps,array_flip(['can_suspend','can_pending','can_reactivate'])))){
            echo '<p>Solo lectura. Comprueba los permisos, los bloqueos comerciales y la vigencia.</p>';
        }
        foreach(ACTIONS as $op=>$label){
            if(!$caps['can_'.$op])continue;
            echo '<form method="post" action="'.esc_url(admin_url('admin-post.php')).'" style="display:inline-block;padding-right:8px">';
            foreach(['action'=>'uma175_listing','listing'=>$id,'revision'=>$revision,'intent'=>$op] as $key=>$value)
                echo '<input type="hidden" name="'.esc_attr($key).'" value="'.esc_attr($value).'">';
            wp_nonce_field("uma175_$id-".$op.'-'.$revision);
            echo '<button class="button" type="submit">'.esc_html($label).'</button></form>';
        }
        $log=get_post_meta($id,AUDIT,true);
        if(manager()&&is_array($log)&&$log){
            echo '<details><summary>Últimas decisiones de Centro UMA</summary><ul>';
            foreach(array_reverse($log) as $entry)echo '<li>'.esc_html(wp_date('Y-m-d H:i',(int)$entry['when']).' · #'.(int)$entry['actor'].' · '.(ACTIONS[$entry['intent']]??'')).'</li>';
            echo '</ul></details>';
        }
        echo '</section>';
    }
    if($page>1)echo '<a class="button" href="'.esc_url(link($filter,$page-1)).'">Anterior</a> ';
    if($data['more'])echo '<a class="button" href="'.esc_url(link($filter,$page+1)).'">Siguiente</a>';
    echo '</div>';
}
add_action('admin_menu',static function(){
    add_management_page('Anuncios UMA','Anuncios UMA','edit_others_posts','uma175-anuncios',__NAMESPACE__.'\\page');
});
add_action('admin_post_uma175_listing',static function(){
    if(($_SERVER['REQUEST_METHOD']??'')!=='POST'||!manager()||!function_exists('uma156_edit_data'))wp_die('Sin permiso.','UMA',['response'=>403]);
    $id=positive($_POST['listing']??null);$op=$_POST['intent']??null;$rev=$_POST['revision']??null;
    if(!$id||!is_string($op)||!isset(ACTIONS[$op])||!is_string($rev)||!preg_match('/^[0-9a-f]{64}$/D',$rev))wp_die('Revisa la ficha.','UMA',['response'=>422]);
    check_admin_referer("uma175_$id-".$op.'-'.$rev);
    $result=listing_change($id,$op,$rev);
    if(is_wp_error($result))wp_die(esc_html($result->get_error_message()),'UMA',['response'=>$result->get_error_data()['status']]);
    wp_safe_redirect(link($result['state']),303);exit;
});
