<?php
if (PHP_SAPI!=='cli') exit;
require getcwd().'/uma-native/test/forms157/fake-wp.php';
class WP_REST_Request extends Req {
 function __construct($method,$path){parent::__construct($method,[]);}
 function set_header($k,$v){}
 function set_body($v){$this->fields=json_decode($v,true);}
}
function metadata_exists($kind,$id,$key){return isset($GLOBALS['metaP'][$id][$key]);}
function add_post_meta($id,$key,$v,$unique){if($unique&&metadata_exists('post',$id,$key))return false;return update_post_meta($id,$key,$v);}
function delete_user_meta($id,$key){unset($GLOBALS['meta'][$id][$key]);}
require getcwd().'/uma-web/uma-flutter-2027/uma-flutter-2027.php';
require getcwd().'/uma-web/theme-build/uma-flutter-2027-theme/functions.php';
do_action('rest_api_init');
$n=0;
function call159($path,$body=null,$status=200){
 global $routes,$n;
 $route=$routes['uma-flutter/v1/'.$path];$req=new Req(is_null($body)?'GET':'POST',$body??[]);
 $result=$route['permission_callback']($req);
 if($result===true)$result=$route['callback']($req);
 $actual=is_wp_error($result)?$result->data['status']:$result->status;
 if($actual!==$status)throw new Exception("expected $status got $actual $path");
 if($actual===200&&($result->headers['Cache-Control']??'')!=='private, no-store') throw new Exception('Cache control');
 $n++;
 return $result->data;
}
$profile='account/profile';$link='transport/link';
$uid=0;call159($profile,null,401);call159($link,[],401);
$uid=10;$p=call159($profile);if($p['owner']!==10||$p['photo']!==''||!isset($p['photo_revision']))throw new Exception('profile');
$fields=['name'=>'Malabo','city'=>'Malabo','revision'=>$p['revision']];
call159($profile,['owner'=>11]+$fields,422);
call159($profile,['photo'=>'','photo_revision'=>'stale']+$fields,409);
call159($profile,['photo'=>str_repeat('a',480001),'photo_revision'=>$p['photo_revision']]+$fields,413);
if(!uma159_photo_supported())call159($profile,['photo'=>'bad','photo_revision'=>$p['photo_revision']]+$fields,503);
if($users[10]!== 'Usuario prueba')throw new Exception('partial mutation');
$meta[10]['_uma159_account_photo_1']='private';
$p=call159($profile);
$uid=11;if(call159($profile)['photo']!=='')throw new Exception('leak');$uid=10;
$wpdb->busy=true;call159($profile,['photo'=>'','photo_revision'=>$p['photo_revision']]+$fields,409);$wpdb->busy=false;
$p=call159($profile,['photo'=>'','photo_revision'=>$p['photo_revision']]+$fields);
if($p['photo']!==''||$p['name']!=='Malabo')throw new Exception('removal');
call159($profile,$fields,409);$fields['revision']=$p['revision'];$fields['name']='Bata';
if(call159($profile,$fields)['name']!=='Bata')throw new Exception('legacy profile update');
$type=uma156_transport_type('company');
foreach([[10,'uma_transport',10,'publish'],[11,$type,10,'publish'],[12,$type,10,'publish'],[13,$type,11,'publish'],[14,$type,10,'pending'],[15,'uma_transport',11,'publish']] as [$id,$kind,$author,$state])$posts[$id]=new WP_Post($id,$kind,$author,'test','body',$state);
$b=['transport_id'=>10,'company_id'=>11];
call159($link,['company_id'=>10]+$b,422);call159($link,['transport_id'=>'10']+$b,422);call159($link,['extra'=>'x']+$b,422);
call159($link,['company_id'=>13]+$b,403);call159($link,['company_id'=>14]+$b,403);call159($link,['transport_id'=>15]+$b,403);
$wpdb->busy=true;call159($link,$b,503);$wpdb->busy=false;
$meta[10]['mv_marketplace_manual_blocked']='1';call159($link,$b,403);$meta[10]['mv_marketplace_manual_blocked']='0';
if(metadata_exists('post',10,'uma_transport_company_id'))throw new Exception('unexpected association');
$r=call159($link,$b);
if($r!==['owner'=>10,'transport_id'=>10,'company_id'=>11,'linked'=>true]||get_post_meta(10,'uma_transport_company_id',true)!==11)throw new Exception('link');
if($r!==call159($link,$b))throw new Exception('retry');
call159($link,['company_id'=>12]+$b,409);
if(get_post_meta(10,'uma_transport_company_id',true)!==11||$alerts)throw new Exception('unexpected effect');
echo "$n synthetic REST calls passed. GD enabled: ".(uma159_photo_supported()?'yes':'no')."\n";
