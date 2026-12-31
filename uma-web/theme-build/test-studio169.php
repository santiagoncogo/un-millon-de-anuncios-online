<?php
// Standalone CLI checks with local service doubles. No WordPress or network.
if (PHP_SAPI!=='cli' || defined('ABSPATH')) exit(2);
define('ABSPATH',__DIR__.'/');
class UMA_Studio_Push {const CRON='demo';}
function add_action($name,$fn){$GLOBALS['hook']=[$name,$fn];}
function is_admin(){return $GLOBALS['admin'];}
function current_user_can($k){return $k==='manage_options' && $GLOBALS['allowed'];}
function get_current_screen(){return (object)['id'=>$GLOBALS['screen']];}
function uma167_studio_health(){
    ++$GLOBALS['calls'];
    if ($GLOBALS['broken']) throw new RuntimeException('never_print_error_details');
    return $GLOBALS['studio'];
}
function uma167_health(){return new class {function get_data(){return $GLOBALS['portal'];}};}
function wp_next_scheduled($name){return false;}
function esc_html($v){return htmlspecialchars($v,ENT_QUOTES,'UTF-8');}
function esc_url($v){return esc_html($v);}
function menu_page_url($slug,$show){return $slug==='uma-studio-push'?'local/studio':'';}
function home_url($path){return 'https://example.invalid'.$path;}
require (is_file(__DIR__.'/uma-flutter-2027-theme/studio169.php')? __DIR__.'/uma-flutter-2027-theme/studio169.php' : __DIR__.'/studio169.php');
$checks=0;
function pass169($ok){++$GLOBALS['checks'];if(!$ok)throw new RuntimeException('Caso de Estudio '.$GLOBALS['checks']);}
function render169(){ob_start();\UMA\Studio169\panel();return ob_get_clean();}
$admin=$allowed=true;$broken=false;$calls=0;$screen='appearance_page_uma-centro';
$portal=['initialized'=>true,'queue'=>true,'web'=>true,'private'=>true,'fcm'=>'validated','studio_extension'=>true,'studio_native'=>true];
$studio=['compatible'=>true,'configured'=>true,'android_devices'=>1,'bound_browsers'=>2,'web_devices'=>0,'last_check'=>2000,'last_accepted'=>1990,'error'=>''];
function paths169($p=[],$s=[],$cron=true){
    return array_keys(\UMA\Studio169\classify($p+$GLOBALS['portal'],$s+$GLOBALS['studio'],$cron,2000));
}
pass169($hook===['admin_notices','UMA\Studio169\panel']);
pass169(paths169()===['mobile','history','browsers']);
pass169(paths169(['studio_extension'=>false])===['bridge']);
pass169(paths169([],['compatible'=>false])===['bridge']);
foreach ([false,1,null,'true'] as $flag) {
    pass169(paths169(['studio_native'=>$flag])===['sender','browsers']);
    pass169(paths169([],['configured'=>$flag])===['sender','browsers']);
}
foreach (['initialized','queue','web','private'] as $name) pass169(in_array('portal',paths169([$name=>false]),true));
pass169(in_array('validation',paths169(['fcm'=>'attention']),true));
pass169(in_array('register',paths169([],['android_devices'=>0]),true));
pass169(in_array('link',paths169([],['bound_browsers'=>0]),true));
pass169(in_array('legacy',paths169([],['web_devices'=>1]),true));
pass169(in_array('issue',paths169([],['error'=>'rejected']),true));
pass169(in_array('cron',paths169([],[],false),true));
foreach ([0,1099,2001] as $i) pass169(in_array('delay',paths169([],['last_check'=>$i]),true));
pass169(!in_array('delay',paths169([],['last_check'=>1100]),true));
pass169(!in_array('delay',paths169([],['last_check'=>0,'android_devices'=>0,'bound_browsers'=>0]),true));
$allowed=false;pass169(render169()==='' && $calls===0);$allowed=true;
$admin=false;pass169(render169()==='' && $calls===0);$admin=true;
$screen='other';pass169(render169()==='' && $calls===0);
$studio['error']='<b>never_print_error_details</b>';
foreach (['tools_page_uma-studio-push','appearance_page_uma-centro','tools_page_uma167-delivery'] as $screen) {
    $out=render169();
    pass169(strpos($out,'never_print')===false && strpos($out,'registró un error')!==false);
    pass169((strpos($out,'local/studio')!==false)===($screen!=='tools_page_uma-studio-push'));
    pass169(strpos($out,'<form')===false && strpos($out,'<script')===false);
}
$broken=true;$out=render169();pass169(strpos($out,'never_print')===false && strpos($out,'No se pudo comprobar')!==false);
echo "UMA Estudio · $checks controles de diagnóstico superados\n";
