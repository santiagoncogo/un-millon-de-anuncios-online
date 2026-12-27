<?php
// Adaptadores en memoria. Sin WordPress, red o identidad real.
if(PHP_SAPI!=='cli')exit;
const EMPTY_TRASH_DAYS=30, ARRAY_A='ARRAY_A', MB_IN_BYTES=1048576;
define('ABSPATH',__DIR__.'/fake/');
$uid=10; $editor=false; $seq=100; $users=[10=>'Usuario prueba',11=>'Otro ejemplo'];
$meta=[]; $posts=[]; $options=[]; $hooks=[]; $routes=[]; $alerts=[]; $writes=[]; $faildb=false; $failtax=false;
class WP_Error {function __construct(public $code,public $message,public $data){}}
class WP_Post {function __construct(public $ID,public $post_type,public $post_author,public $post_title,public $post_content,public $post_status,public $post_password='',public $post_modified_gmt='2026-12-27 18:00:00'){}}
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
function add_filter(...$args){}
function do_action($name,...$args){foreach($GLOBALS['hooks'][$name]??[]as $cb)$cb(...$args);}
function register_rest_route($ns,$path,$route){$GLOBALS['routes'][$ns.$path]=$route;}
function __return_true(){return true;}
function get_current_user_id(){return $GLOBALS['uid'];}
function get_current_blog_id(){return 1;}
function get_userdata($id){return (object)['ID'=>$id,'display_name'=>$GLOBALS['users'][$id],'user_status'=>0];}
function get_user_meta($uid,$key,$single){return $GLOBALS['meta'][$uid][$key]??'';}
function add_user_meta($uid,$key,$value,$one){if(isset($GLOBALS['meta'][$uid][$key]))return false;return update_user_meta($uid,$key,$value);}
function update_user_meta($uid,$key,$value){$GLOBALS['meta'][$uid][$key]=$value;$GLOBALS['writes'][]=$key;return true;}
function wp_update_user($a){$GLOBALS['users'][$a['ID']]=$a['display_name'];return $a['ID'];}
function clean_user_cache(...$args){}
function clean_post_cache(...$args){}
function current_user_can($cap,...$other){return get_current_user_id()&&(!in_array($cap,['edit_others_posts','publish_posts'])||$GLOBALS['editor']);}
function is_user_logged_in(){return (bool)get_current_user_id();}
function is_ssl(){return true;}
function is_wp_error($v){return $v instanceof WP_Error;}
function is_email($s){return filter_var($s,FILTER_VALIDATE_EMAIL);}
function wp_parse_url($url,$part=-1){return parse_url($url,$part);}
function wp_json_encode($data){return json_encode($data);}
function wp_slash($s){return $s;}
function wp_unslash($s){return $s;}
function wp_strip_all_tags($s){return strip_tags($s);}
function wp_html_excerpt($s,$n,$more=''){preg_match_all('/./us',$s,$match);return implode('',array_slice($match[0],0,$n));}
function wp_trim_words($s,$n){return $s;}
function sanitize_text_field($s){return trim(preg_replace('/\s+/',' ',strip_tags($s)));}
function sanitize_textarea_field($s){return trim(strip_tags($s));}
function sanitize_key($s){return preg_replace('/[^a-z0-9_\-]/','',strtolower($s));}
function esc_url_raw($s,...$rest){return $s;}
function wp_is_uuid($s,$v){return (bool)preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/D',$s);}
function wp_generate_uuid4(){return '22222222-1234-4000-8000-000000000001';}
function wp_make_link_relative($url){return substr($url,strlen(home_url('')));}
function absint($n){return abs((int)$n);}
function current_time($fmt){return $fmt==='timestamp'?time():date($fmt==='mysql'?'Y-m-d H:i:s':$fmt);}
function add_option($k,$v,...$args){if(isset($GLOBALS['options'][$k]))return false;$GLOBALS['options'][$k]=$v;return true;}
function get_option($k,$v=''){return $GLOBALS['options'][$k]??$v;}
function delete_option($k){unset($GLOBALS['options'][$k]);}
function update_option($k,$v,...$args){$GLOBALS['options'][$k]=$v;}
function get_post($id){return $GLOBALS['posts'][$id]??null;}
function get_post_type($id){return get_post($id)?->post_type;}
function get_post_status($id){return get_post($id)?->post_status;}
function get_post_field($k,$id){return get_post($id)->$k;}
function get_the_title($id){return get_post($id)->post_title;}
function get_post_meta($id,$key,$single){return $GLOBALS['metaP'][$id][$key]??'';}
function update_post_meta($id,$key,$value){$GLOBALS['metaP'][$id][$key]=$value;do_action('updated_post_meta',1,$id,$key,$value);return true;}
function delete_post_meta($id,$key){unset($GLOBALS['metaP'][$id][$key]);}
function wp_insert_post($p,$err=true){
 if($GLOBALS['faildb'])return new WP_Error('fail','db',['status'=>500]);
 $id=++$GLOBALS['seq']; $GLOBALS['posts'][$id]=new WP_Post($id,$p['post_type'],$p['post_author'],$p['post_title'],$p['post_content'],$p['post_status']);
 $GLOBALS['metaP'][$id]=$p['meta_input']??[]; return $id;
}
function wp_update_post($p,$err=true){if($GLOBALS['faildb'])return false; $post=get_post($p['ID']);foreach($p as $key=>$value)$post->$key=$value;return $post->ID;}
function wp_delete_post($id,$hard){unset($GLOBALS['posts'][$id],$GLOBALS['metaP'][$id]);}
function wp_trash_post($id){return wp_update_post(['ID'=>$id,'post_status'=>'trash']);}
function get_posts($p){
 $rows=[];foreach($GLOBALS['posts'] as $id=>$row){
 if($row->post_author!==$p['author']||$p['post_type']!==$row->post_type||!in_array($row->post_status,(array)$p['post_status'],true))continue;
 if(isset($p['meta_key'])&&get_post_meta($id,$p['meta_key'],true)!==$p['meta_value'])continue;
 $rows[]=($p['fields']??'')==='ids'?$id:$row;
 }return array_slice($rows,0,$p['numberposts']);
}
function wp_revisions_enabled($p){return true;}
function wp_save_post_revision($id){$GLOBALS['revisions'][$id]=clone get_post($id);}
function get_post_type_object($type){return (object)['cap'=>(object)['publish_posts'=>'publish_posts']];}
function has_blocks($post){return false;}
function strip_shortcodes($s){return $s;}
function get_the_author_meta($key,$id){return $GLOBALS['users'][$id];}
function post_type_exists($name){return strlen($name)<=20;}
function taxonomy_exists($s){return true;}
function get_term_by($k,$slug,$type){return (object)['term_id'=>$slug==='empleo'?1:2];}
function wp_set_object_terms($id,$terms,$tax){return $GLOBALS['failtax']?[]:$terms;}
function home_url($s='/'){return 'https://uma.test'.$s;}
function admin_url($s){return home_url('/wp-admin/'.$s);}
function wp_mail(...$arguments){$GLOBALS['alerts'][]='wp_mail';return true;}
function mv_uman_notify_staff($event,$args){$GLOBALS['alerts'][]=$event;}
function uma_windows_bearer_permission($r){return get_current_user_id()?true:new WP_Error('auth','local',['status'=>401]);}
function uma_windows_as_user($r,$operation){return $operation();}
function uma_transport_categories(){return ['taxi'=>'Taxi','autobus'=>'Autobús'];}
function uma_transport_geo_get($id){return $id<1||$id>4?null:['id'=>$id,'name'=>(string)$id,'type'=>['region','province','district','municipality'][$id-1],'parent_id'=>$id-1];}
function number_format_i18n($x,$n){return number_format($x,$n);}
function uma2209_gps_ping($r){$GLOBALS['wpdb']->gps=['latitude'=>$r['latitude'],'longitude'=>$r['longitude'],'updated_at'=>gmdate('Y-m-d H:i:s')];return true;}
function uma2209_gps_table(){return 'local';}
function mv_v1178_countries(){return ['GQ'=>'Guinea Ecuatorial'];}
function mv_v1174_directory_types(){return ['hotel'=>'Hotel','local'=>'Local','clinica'=>'Clínica','farmacia'=>'Farmacia','inmobiliaria'=>'Inmobiliaria'];}
function uma_v2084_categories(){return ['Servicios','Educación'];}
function uma_v2082_validate_whatsapp_url($raw,$type){
 $host=$type==='channel'?'whatsapp.com/channel':'chat.whatsapp.com';return str_starts_with($raw,'https://'.$host.'/')?$raw:'';
}
function uma515_options(){return ['campaign_mode'=>'custom','mobile_images'=>'30,31,32,33,34,35','images'=>'36,37,38'];}
function get_template_directory(){return __DIR__.'/fake';}
function get_template_directory_uri(){return home_url('/theme');}
function wp_attachment_is_image($id){return true;}
function wp_get_attachment_metadata($id){return ['width'=>in_array($id,[35,36,37],true)?1600:1000,'height'=>1000];}
function wp_get_attachment_image_url($id,$size){return home_url('/images/'.($id===32?30:$id).'.webp');}
