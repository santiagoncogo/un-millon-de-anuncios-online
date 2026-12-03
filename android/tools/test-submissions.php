<?php
// Standalone regression test. No network, users, uploads, or WordPress data are touched.
define('ABSPATH', __DIR__);
$actions = array();
$options = array();
function add_action($name,$fn,$priority=10,$args=1) { global $actions; $actions[$name][]=$fn; }
function add_filter($name,$fn) { add_action($name,$fn); }
function get_current_user_id() { return 7; }
function sanitize_text_field($v) { return strip_tags($v); }
function wp_unslash($v) { return $v; }
function wp_verify_nonce($v,$name) { return $v==='example'; }
function get_option($k,$default=false) { global $options; return $options[$k]??$default; }
function add_option($k,$v,$unused='',$autoload=false) { global $options; if(isset($options[$k]))return false; $options[$k]=$v;return true; }
function update_option($k,$v,$autoload=false) { global $options; $options[$k]=$v;return true; }
function wp_send_json_success($row,$status) { throw new RuntimeException($row['state']); }
function wp_send_json_error($row,$status) { throw new RuntimeException('invalid'); }
function wp_parse_url($v,$key) { return parse_url($v,$key); }
function wp_html_excerpt($v,$n) { return substr($v,0,$n); }
function expect($ok) { if(!$ok) throw new RuntimeException('Unexpected receipt'); }
require __DIR__.'/../wordpress/uma-android-offline/uma-android-offline.php';
$id='f50d2a74-b838-44af-85a7-c10818f5b732';
$key=uma_android_request_key(7,$id);expect($key!==uma_android_request_key(8,$id));
$_POST=array('uma_android_request'=>$id,'mv_news_nonce'=>'example','uma_android_nonce'=>'example');
$reserve=$actions['admin_post_mv_news_publish'][0];
$reserve();expect(get_option($key)['state']==='processing');
$filter=$actions['wp_insert_post_data'][0];
update_option('uma_android_private_trial',array('owner'=>7,'until'=>time()+500));
expect($filter(array('post_type'=>'post','post_author'=>7,'post_status'=>'publish'))['post_status']==='pending');
expect($filter(array('post_type'=>'post','post_author'=>8,'post_status'=>'pending'))['post_status']==='pending');
try {$reserve();throw new RuntimeException('accepted duplicate');}catch(RuntimeException $e){expect($e->getMessage()==='processing');}
$save=$actions['wp_after_insert_post'][0];
$post=(object)array('post_author'=>8,'post_type'=>'post','post_status'=>'pending');
$save(99,$post,false);expect(get_option($key)['state']==='processing');
$post->post_author=7;$save(21,$post,false);expect(get_option($key)['post_id']===21);
try {$reserve();throw new RuntimeException('duplicate');}catch(RuntimeException $e){expect($e->getMessage()==='received');}
$_POST['uma_android_request']='21c0d9a1-bee2-4651-ad4b-fe2744aa9f29';
$reserve();$redirect='https://example.test/publicar/?mv_notice=error&mv_message=Falta+un+campo';
foreach ($actions['wp_redirect'] as $callback) $redirect=$callback($redirect);
expect(get_option(uma_android_request_key(7,$_POST['uma_android_request']))['state']==='rejected');
echo "OK: reservation, owner, retry, receipt and rejection\n";
