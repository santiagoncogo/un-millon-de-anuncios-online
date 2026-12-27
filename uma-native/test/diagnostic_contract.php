<?php
// No network. Test that directed delivery and acknowledgement are distinct.
function check156($ok){if(!$ok)throw new RuntimeException('Diagnostic contract failed');}
class WP_Error {function __construct(...$args){}}
class Test156Envelope {
 public function __construct(public $data){}
 function get_json_params(){return $this->data;}
 function header($k,$v){check156(str_contains($v,'no-store'));}
}
function register_rest_route($ns,$p,$args){$GLOBALS['ep'][$p]=$args['callback'];}
function rest_ensure_response($d){return new Test156Envelope($d);}
function get_option($k,$f=[]){return $GLOBALS['opts'][$k]??$f;}
function get_transient($k){return $GLOBALS['tmp'][$k]??false;}
function set_transient($k,$v,$ttl){$GLOBALS['tmp'][$k]=$v;}
function add_option($k,$v,...$args){if(isset($GLOBALS['opts'][$k]))return false;$GLOBALS['opts'][$k]=$v;return true;}
function uma2320_sa_data(){return ['project_id'=>'uma-local-fixture'];}
function uma2320_access_token(){return 'fixture';}
function wp_schedule_single_event(...$args){}
function is_wp_error($r){return $r instanceof WP_Error;}
function wp_json_encode($v){return json_encode($v);}
function wp_remote_post($address,$params){
 check156($address==='https://fcm.googleapis.com/v1/projects/uma-local-fixture/messages:send');
 $GLOBALS['outbox'][]=json_decode($params['body'],true)['message'];
 return 200;
}
function wp_remote_retrieve_response_code($r){return $r;}
require __DIR__.'/../../uma-web/uma-push-diagnostics/uma-push-diagnostics.php';
$setup=end($GLOBALS['rest156']);$setup();
$bind=$ep['/pair'];$ack=$ep['/receipt'];
$device=str_repeat('unit-only-',5);$req=new Test156Envelope(['token'=>$device]);
check156(is_wp_error($bind($req)));
$opts['uma2320_fcm_tokens']=[hash('sha256',$device)=>['token'=>$device]];
$parsed=$bind($req)->data;
check156(strlen($parsed['code'])===12 && $parsed['expires_in']===900 && is_wp_error($bind($req)));
$key=uma155_diag_key('pair',$parsed['code']);$ready=get_transient($key);
for($i=0;$i<2;$i++)uma155_diag_send($parsed['code'],$key,$ready);
$msg=$outbox[0];
check156(count($outbox)===1 && $msg['token']===$device && !isset($msg['topic']) && $msg['data']['uma_kind']==='device_test' && $msg['android']['ttl']==='120s');
check156(get_transient($key)['state']==='accepted' && !isset(get_transient($key)['receipt_status']));
foreach(['bogus','posted','failed'] as $v){
 $answer=$ack(new Test156Envelope(['receipt'=>$msg['data']['receipt'],'status'=>$v]));
 check156(is_wp_error($answer)===($v==='bogus'));
}
check156(get_transient($key)['receipt_status']==='posted');
echo "UMA directed push contract OK (offline fixture, no remote delivery)\n";
