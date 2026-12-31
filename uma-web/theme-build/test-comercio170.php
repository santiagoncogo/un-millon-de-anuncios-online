<?php
// CLI only. Synthetic roles and storage. No credentials, remote calls or WordPress mutations.
use UMA\Comercio170 as C;
if(PHP_SAPI!=='cli'||defined('ABSPATH'))exit(2);
define('ABSPATH',__DIR__.'/');
$count=0;$uid=11;$blog=3;$root=true;$caps=['manage_options'=>true,'edit_theme_options'=>true];
$db=[];$hooks=[];$pages=[];$writes=0;$fail=false;
function check170($test){global $count;if(!$test)throw new RuntimeException('Comprobación '.($count+1));++$count;}
function add_action($event,$callback,$priority=10){$GLOBALS['hooks'][$event]=$callback;}
function register_rest_route($ns,$path,$args){$GLOBALS['route']=[$ns.$path,$args];}
function add_theme_page(...$args){$GLOBALS['pages'][]=$args;}
function get_current_user_id(){return $GLOBALS['uid'];}
function get_current_blog_id(){return $GLOBALS['blog'];}
function is_super_admin($id){return $GLOBALS['root'];}
function current_user_can($cap){return $GLOBALS['caps'][$cap]??false;}
function wp_hash($data,$scheme){return hash('sha256',$scheme.$data);}
function wp_verify_nonce($value,$action){return $value==='demo-'.$action;}
function wp_nonce_field($action,$name,$ref){echo '<input name="'.$name.'" value="demo-'.$action.'">';}
function admin_url($path){return 'https://portal.invalid/wp-admin/'.$path;}
function esc_html($v){return htmlspecialchars($v);}
function esc_attr($v){return esc_html($v);}
function esc_url($v){return esc_html($v);}
function selected($a,$b,$display){return $a===$b?' selected="selected"':'';}
function submit_button($text,$type,$name,$wrap){echo '<button>'.esc_html($text).'</button>';}
function wp_die($message,$title,$args){throw new RuntimeException('Restringido',$args['response']);}
function get_option($key,$default){return $GLOBALS['db'][$key]??$default;}
function add_option($key,$value,$unused,$autoload){if(isset($GLOBALS['db'][$key]))return false;$GLOBALS['db'][$key]=$value;return true;}
function delete_option($key){unset($GLOBALS['db'][$key]);}
function update_option($key,$value,$autoload){
    ++$GLOBALS['writes'];if($GLOBALS['fail'])return false;
    if($key!==C\OPTION||$autoload!==false)throw new RuntimeException('Opción no permitida');
    $GLOBALS['db'][$key]=$value;return true;
}
class WP_REST_Response{function __construct(public $data,public $status,public $headers){}}
require __DIR__.'/uma-flutter-2027-theme/comercio170.php';
function form170($a='1',$b='0'){
    $r=(string)C\state()['revision'];
    return ['action'=>C\ACTION,'revision'=>$r,'compare'=>$a,'search'=>$b,'_uma170_nonce'=>'demo-'.C\ACTION.'_'.$r];
}
function public170($a,$b){
    $response=($GLOBALS['route'][1]['callback'])();
    check170($response->status===200 && str_contains($response->headers['Cache-Control'],'no-store'));
    check170($response->data===['schema'=>1,'compare'=>$a,'search'=>$b]);
}
check170(count($hooks)===3 && isset($hooks['admin_post_'.C\ACTION]) && is_callable($hooks['admin_post_'.C\ACTION]));
$hooks['rest_api_init']();
check170($route[0]==='uma-centro/v1/comercio' && $route[1]['methods']==='GET' && $route[1]['permission_callback']==='__return_true');
public170(false,false);$form=form170();
foreach(['guest','ordinary','manage_options','edit_theme_options'] as $case){
    if($case==='guest')$uid=0;elseif($case==='ordinary')$root=false;else $caps[$case]=false;
    $hooks['admin_menu']();check170(!$pages && C\save('POST',$form)===403);
    try{C\screen();check170(false);}catch(RuntimeException $e){check170($e->getCode()===403);}
    public170(false,false);
    $uid=11;$root=true;$caps=['manage_options'=>true,'edit_theme_options'=>true];
}
$hooks['admin_menu']();check170(count($pages)===1 && $pages[0][3]===C\PAGE);
ob_start();($pages[0][4])();$html=ob_get_clean();
foreach(['name="compare"','name="search"','name="action"','name="revision"','name="_uma170_nonce"','admin-post.php'] as $s)check170(str_contains($html,$s));
check170(substr_count($html,'<select')===2&&substr_count($html,'value="0" selected')===2);
foreach(['GET','PUT','DELETE'] as $m)check170(C\save($m,$form)===405);
foreach(['compare','search'] as $field)foreach([1,0,false,true,null,'','on','yes','2',['1']] as $bad)
    check170(C\save('POST',array_replace($form,[$field=>$bad]))===400);
foreach(['pay','checkout','role','redirect_to','price'] as $k)check170(C\save('POST',$form+[$k=>'1'])===400);
foreach(['action','compare','search','revision','_uma170_nonce'] as $k){$bad=$form;unset($bad[$k]);check170(C\save('POST',$bad)===400);}
foreach(['bad',null,[]] as $n)check170(C\save('POST',array_replace($form,['_uma170_nonce'=>$n]))===403);
check170(!$db&&$writes===0);
$db[C\OPTION.'_lock']=1;check170(C\save('POST',$form)===409);unset($db[C\OPTION.'_lock']);
foreach([['1','0'],['0','1'],['1','1'],['0','0']] as [$a,$b]){
    $input=form170($a,$b);check170(C\save('POST',$input)===200);
    public170($a==='1',$b==='1');check170(C\save('POST',$input)===409);
    check170(array_keys($db)===[C\OPTION]);
}
check170(C\save('POST',form170('0','0'))===200 && $writes===4);
$fail=true;check170(C\save('POST',form170())===500 && !isset($db[C\OPTION.'_lock']));$fail=false;public170(false,false);
check170(C\save('POST',form170())===200);$saved=$db[C\OPTION];$blog=4;public170(false,false);$blog=3;
foreach([null,0,'on',[],['compare'=>true,'search'=>true],$saved+['extra'=>1],array_replace($saved,['compare'=>false]),array_replace($saved,['revision'=>'1']),array_replace($saved,['seal'=>'invalid'])] as $row){
    $db[C\OPTION]=$row;public170(false,false);
}
$db[C\OPTION]=$saved;public170(true,false);
echo "$count comprobaciones de comercio superadas. Sin conexiones ni envíos.\n";
