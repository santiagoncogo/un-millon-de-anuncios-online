<?php
// Adaptadores en memoria. Sin WordPress, red o identidad real.
if(PHP_SAPI!=='cli')exit;
const EMPTY_TRASH_DAYS=30, ARRAY_A='ARRAY_A', MB_IN_BYTES=1048576;
define('ABSPATH',__DIR__.'/fake/');
$uid=10; $editor=false; $seq=100; $users=[10=>'Usuario prueba',11=>'Otro ejemplo'];
$meta=[]; $posts=[]; $options=[]; $hooks=[]; $routes=[]; $alerts=[]; $writes=[]; $faildb=false; $failtax=false;
class WP_Error {function __construct(public $code,public $message,public $data){}}
class WP_Post {public $post_date="2026-01-01";function __construct(public $ID,public $post_type,public $post_author,public $post_title,public $post_content,public $post_status,public $post_password='',public $post_modified_gmt='2026-12-27 18:00:00'){}}
class WP_REST_Response {
 public $headers=[];
 function __construct(public $data,public $status=200){}
 function header($key,$value){$this->headers[$key]=$value;}
 function get_status(){return $this->status;}
 function get_data(){return $this->data;}
}
class Req extends ArrayObject {
 function __construct(public $method,public $fields,public $params=[],public $files=[],public $json=true){parent::__construct($params+$fields);}
 function offsetGet($key):mixed{return $this->offsetExists($key)?parent::offsetGet($key):null;}
 function get_method(){return $this->method;}
 function get_json_params(){return $this->fields;}
 function get_body_params(){return $this->fields;}
 function get_param($k){return $this[$k];}
 function get_file_params(){return $this->files;}
 function get_url_params(){return $this->params;}
 function is_json_content_type(){return $this->json;}
 function get_header($k){return $k==='Authorization'&&get_current_user_id()?'local':'';}
}
class Db {
 public $busy=false,$gps=[],$last_error='';
 function prepare($q,...$args){return $q;}
 function get_var($q){return str_contains($q,'GET_LOCK')&&$this->busy?0:1;}
 function delete($table,$filter,$format){$this->gps=[];return 1;}
 function get_row($q,$out){return $this->gps;}
}
$wpdb=new Db;
function add_action($k,$cb,...$rest){$GLOBALS['hooks'][$k][]=$cb;}
function do_action($name,...$args){foreach($GLOBALS['hooks'][$name]??[]as $cb)$cb(...$args);}
function register_rest_route($ns,$path,$route){$GLOBALS['routes'][$ns.$path]=$route;}
function __return_true(){return true;}
function get_current_user_id(){return $GLOBALS['uid'];}
function get_current_blog_id(){return 1;}
function get_user_meta($uid,$key,$single){return $GLOBALS['meta'][$uid][$key]??'';}
function update_user_meta($uid,$key,$value){$GLOBALS['meta'][$uid][$key]=$value;$GLOBALS['writes'][]=$key;return true;}
function clean_user_cache(...$args){}
function clean_post_cache(...$args){}
function is_user_logged_in(){return (bool)get_current_user_id();}
function is_ssl(){return true;}
function is_wp_error($v){return $v instanceof WP_Error;}
function is_email($s){return filter_var($s,FILTER_VALIDATE_EMAIL);}
function wp_json_encode($data){return json_encode($data);}
function wp_slash($s){return $s;}
function wp_unslash($s){return $s;}
function wp_strip_all_tags($s){return strip_tags($s);}
function wp_html_excerpt($s,$n,$more=''){preg_match_all('/./us',$s,$match);return implode('',array_slice($match[0],0,$n));}
function sanitize_text_field($s){return trim(preg_replace('/\s+/',' ',strip_tags($s)));}
function sanitize_textarea_field($s){return trim(strip_tags($s));}
function sanitize_key($s){return preg_replace('/[^a-z0-9_\-]/','',strtolower($s));}
function wp_is_uuid($s,$v){return (bool)preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/D',$s);}
function absint($n){return abs((int)$n);}
function current_time($fmt){return $fmt==='timestamp'?time():date($fmt==='mysql'?'Y-m-d H:i:s':$fmt);}
function get_post($id){return $GLOBALS['posts'][$id]??null;}
function get_post_meta($id,$key,$single){return $GLOBALS['metaP'][$id][$key]??'';}
function update_post_meta($id,$key,$value){$GLOBALS['metaP'][$id][$key]=$value;do_action('updated_post_meta',1,$id,$key,$value);return true;}
function wp_insert_post($p,$err=true){
 if($GLOBALS['faildb'])return new WP_Error('fail','db',['status'=>500]);
 $id=++$GLOBALS['seq']; $GLOBALS['posts'][$id]=new WP_Post($id,$p['post_type'],$p['post_author'],$p['post_title'],$p['post_content'],$p['post_status']);
 $GLOBALS['metaP'][$id]=$p['meta_input']??[]; return $id;
}
const DAY_IN_SECONDS=86400;
class WP_REST_Request extends Req {
 function __construct($method){parent::__construct($method,[]);}
 function set_param($k,$v){$this[$k]=$v;}
}
class WP_Query {
 public $posts=[],$found_posts=0;
 function __construct($q) {
  foreach(array_reverse($GLOBALS['posts']) as $p){
   if($p->post_type!==$q['post_type'] || !in_array($p->post_status,$q['post_status'],true))continue;
   if(isset($q['author']) && $p->post_author!==$q['author'])continue;
   if(isset($q['meta_key']) && get_post_meta($p->ID,$q['meta_key'],true)!=$q['meta_value'])continue;
   $this->posts[]=$p;
  }
  $this->found_posts=count($this->posts);
  $this->posts=array_slice($this->posts,(($q['paged']??1)-1)*$q['posts_per_page'],$q['posts_per_page']);
 }
}
function get_option($key,$default=false){return $default;}
function add_filter(...$args){}
function apply_filters($key,$v){return $key==='mv_1065_plan_catalog'?uma_commercial_filter_catalog($v):$v;}
function sanitize_email($v){return filter_var($v,FILTER_SANITIZE_EMAIL);}
function sanitize_title($s){return sanitize_key($s);}
function esc_html($s){return htmlspecialchars($s);}
function get_userdata($uid){
 $role=[1=>'administrator',2=>'editor',10=>'subscriber',11=>'customer'][$uid]??'';
 return (object)['ID'=>$uid,'display_name'=>'Persona '.$uid,'user_email'=>$uid.'@example.test','roles'=>[$role]];
}
function current_user_can($cap,...$args){return get_current_user_id()===1 || (get_current_user_id()===2 && $cap!=='manage_options');}
function post_type_exists($type){return $type==='mv_plan_request';}
function get_post_type_object($type){return post_type_exists($type)?(object)['cap'=>(object)['edit_posts'=>'edit_posts','edit_others_posts'=>'edit_others_posts']]:null;}
function wp_delete_post($id,$hard){unset($GLOBALS['posts'][$id],$GLOBALS['metaP'][$id]);}
function uma_windows_as_user($r,$operate){return $operate();}
function uma_windows_bearer_permission($r){return get_current_user_id()?true:new WP_Error('unauthorized','error',['status'=>401]);}
function mv_uman_push_internal($uid,$title,$body,$href='',$context='general',$post_id=0,$scope=''){
 $GLOBALS['meta'][$uid]['mv_user_notifications'][]=compact('title','body','href','context','post_id','scope')+['status'=>'sent','read'=>0];
}
class UMA_Studio_Identity {static function member($uid){return $uid===1||$uid===2;}}
// Optional integration arguments: local theme and Studio bridge directories.
$theme=$argv[1]??null;
$studio=$argv[2]??null;
if ($theme) {
 require $theme.'/inc/mv-v1065-commercial-plans-social.php';
 require $theme.'/inc/uma-commercial-plans.php';
 require $theme.'/inc/mv-v1127-native-plan-orders.php';
 require $theme.'/inc/mv-v1140-plan-management-sync.php';
} else {
 function mv_v1127_plan_catalog(){
  return ['articulos'=>[['name'=>'Publicación de prueba','price'=>100,'credits_monthly'=>3]],
    'publicidad'=>[['name'=>'Publicidad de prueba','price'=>200,'duration_days'=>30,'web_duration_days'=>30,'campaign_duration_days'=>5]]];
 }
 function uma_commercial_store_plan_snapshot($id,$p,$family,$index){
  update_post_meta($id,'_uma_plan_snapshot',$p+['_family'=>$family,'_index'=>$index]);
  update_post_meta($id,'mv_ad_web_duration_days',$p['web_duration_days']??0);
  update_post_meta($id,'mv_ad_campaign_duration_days',$p['campaign_duration_days']??0);
 }
 function uma_commercial_plan_for_order($id,$fallback){return get_post_meta($id,'_uma_plan_snapshot',true);}
 function uma_commercial_record_active_durations($id,$uid,$plan,$start){}
 function mv_v1140_publication_capacity($family,$index,$plan){return 0;}
}
if ($studio) {
 require $studio.'/management.php';
 require $studio.'/commercial.php';
}
require __DIR__.'/uma-hybrid/plans162.php';
require __DIR__.'/uma-flutter-2027/inbox157.php';
foreach($hooks['rest_api_init'] as $fn) if(is_array($fn)&&$fn[0]===UMA162_Plans::class)$fn();
function check162($ok,$label){if(!$ok)throw new RuntimeException($label);echo "OK $label\n";}
function call162($route,$method='GET',$data=[],$expected=200){
 $spec=$GLOBALS['routes']['uma-flutter/v1/plan-'.$route];
 $req=new Req($method,$data);
 $res=$spec['permission_callback']($req);
 if($res===true)$res=$spec['callback']($req);
 $actual=is_wp_error($res)?$res->data['status']:200;
 check162($expected===$actual,"$method $route $expected (got $actual)".(is_wp_error($res)?' '.$res->message:''));
 if($actual!==200)return [];
 if(empty($res->data['success']) || !str_contains($res->headers['Cache-Control'],'no-store'))throw new RuntimeException('cache or success');
 return $res->data;
}
$uid=0;
$catalog=array_column(call162('catalog')['items'],null,'id');
$pub=$catalog['articulos:0'];$ad=$catalog['publicidad:0'];
check162($pub['type']==='publication'&&$ad['type']==='advertising'&&$ad['campaign_days']>0,'both catalogues, '.count($catalog).' plans');
if($theme)check162(count($catalog)===25,'all original publication and advertising offers');
call162('requests','GET',[],401);
$uid=10;
$order=fn($offer,$n)=>['plan_id'=>$offer['id'],'terms'=>$offer['terms'],'phone'=>'+240 222 000 000',
 'notes'=>'<b>Prueba</b>','request_id'=>'10000000-1234-4111-8111-10000000000'.$n,'price'=>1,'user_id'=>11,'status'=>'active'];
$body=$order($pub,1);
call162('requests','POST',['terms'=>'expired']+$body,409);
call162('requests','POST',['phone'=>'invalid']+$body,422);
call162('requests','POST',$order($ad,2),422);
$wpdb->busy=true;call162('requests','POST',$body,409);$wpdb->busy=false;
$faildb=true;call162('requests','POST',$body,500);$faildb=false;
$row=call162('requests','POST',$body)['item'];$id=$row['id'];
check162($row['price']===$pub['price']&&$row['status']==='pending'&&$row['notes']==='Prueba'&&$posts[$id]->post_author===10
 &&$posts[$id]->post_status==='private'&&isset($meta[10]['mv_user_notifications'])&&!isset($meta[10]['mv_plan_publication_limit']),'private order, original price, no rights, personal notice');
$delivered=$meta[10]['mv_user_notifications'];
check162(count(uma157_inbox_rows(10,$delivered))===1 && $delivered[0]['context']==='plans' && $delivered[0]['href']==='/mis-solicitudes-planes/' && empty($meta[11]['mv_user_notifications']),'owner can read the plan message through the actual mobile inbox');
check162(call162('requests','POST',$body)['duplicate']&&count($posts)===1,'retry is idempotent');
call162('requests','POST',['notes'=>'Other']+$body,409);
call162('requests','POST',$order($pub,2),409);
$withdraw=['action'=>'cancel','id'=>$id,'confirmed'=>true];
$uid=11;
check162(!call162('requests')['items'],'no cross-account reads');
call162('requests','POST',$withdraw,404);
call162('review','GET',[],403);
$uid=2;call162('review','GET',[],403);
$uid=10;
update_post_meta($id,'mv_plan_payment_proof_id',77);
check162(!call162('requests')['items'][0]['can_cancel'],'proof prevents withdrawal');
call162('requests','POST',$withdraw,409);
update_post_meta($id,'mv_plan_payment_proof_id','');
check162(call162('requests','POST',$withdraw)['item']['status']==='cancelled','owner withdrawal');
call162('requests','POST',$withdraw,409);
$adbody=['campaign_title'=>'Campaña']+$order($ad,3);
$advert=call162('requests','POST',$adbody)['item'];
check162($advert['campaign_days']===$ad['campaign_days']&&$advert['web_days']===$ad['web_days'],'separate advertising durations');
$uid=1;
if (!$studio) {
 call162('review','GET',[],403);
 echo "Studio absent. Review fails closed. Supply theme and bridge directories for integration tests.\n";
 exit;
}
$pending=call162('review')['items'][0];
check162($pending['actions']===['activate','reject']&&!$pending['own'],'actual Studio permissions and actions');
$decision=['id'=>$pending['id'],'revision'=>$pending['revision'],'action'=>'activate','confirmed'=>true];
call162('review','POST',$decision,422);
call162('review','POST',['verified'=>true,'revision'=>'stale']+$decision,409);
call162('review','POST',['action'=>'reject']+$decision,422);
check162(call162('review','POST',['action'=>'reject','note'=>'Sin validar']+$decision)['item']['status']==='rejected','Studio rejection');
$uid=10;
$publication=call162('requests','POST',$order($pub,4))['item'];
$uid=1;
$pending=call162('review')['items'][0];
$activation=['id'=>$pending['id'],'revision'=>$pending['revision'],'action'=>'activate','confirmed'=>true,'verified'=>true];
check162(call162('review','POST',$activation)['item']['status']==='active'&&$meta[10]['mv_selected_plan_status']==='active'
 &&$meta[10]['mv_plan_publication_limit']>0&&count($posts)===3,'real Studio activation, no second order');
call162('review','POST',$activation,409);
$uid=10;
call162('requests','POST',$order($pub,5),409);
