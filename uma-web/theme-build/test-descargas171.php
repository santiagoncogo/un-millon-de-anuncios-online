<?php
/** Standalone rendering tests. No WordPress, user sessions or HTTP requests. */
if(PHP_SAPI!=='cli')exit;
define('ABSPATH',__DIR__.'/');
use function UMA\Descargas171\{catalog,render,labels};
use function UMA\Centro168\distribution_panel;
function add_action(...$args){}
function is_user_logged_in(){return false;}
function current_user_can($role){return $role==='manage_options' && !empty($GLOBALS['manager']);}
function esc_html($s){return htmlspecialchars($s,ENT_QUOTES,'UTF-8');}
function esc_attr($s){return esc_html($s);}
function esc_url($s){return esc_html($s);}
function number_format_i18n($n,$digits){return number_format($n,$digits,',','.');}
function home_url($path){return 'https://uma.invalid'.$path;}
function admin_url($path,$protocol='https'){return home_url('/wp-admin/'.$path);}
function get_stylesheet_directory_uri(){return home_url('/theme');}
function add_query_arg($params,$url){return $url.'?'.http_build_query($params);}
function check171($v,$message){
    if(!$v)throw new RuntimeException($message);
    $GLOBALS['checked']++;
}
function sample171($p,$code,$app='uma'){
    $v='2.0.'.($code-143);$public=$app==='uma';
    $url=$public?'https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download/v'.$v.'/UMA-'.$v.'-'.($p==='android'?'Android.apk':'Setup-x64.exe')
        :admin_url('admin-post.php').'?action=uma171_file&platform='.$p.'&code='.$code;
    return [
        'app'=>$app,'platform'=>$p,'code'=>$code,'version'=>$v,'channel'=>'direct','status'=>'published',
        'package'=>$public?'com.unmillondeanuncios.app':'online.uma.studio',
        'availability'=>$public?'public':'private','format'=>$p==='android'?'apk':'exe',
        'signer'=>'02c951bc19508a76dbb8aedb0828f84ff055906492d1ce63e73f9ad82cd2f918',
        'date'=>'2026-12-31','size'=>14508928,'sha256'=>str_repeat('a',64),'url'=>$url,
        'notes'=>'Prueba local de versiones y descargas.',
    ];
}
class UMA171_Distribution{
    static $public=[], $team=[], $calls=0, $fail=false;
    static $flags=['play'=>'closed','join'=>true,'testers'=>true,'days'=>7];
    static function manifest($user,$options){
        if($user)self::$calls++;
        if(self::$fail==='network')throw new RuntimeException('offline');
        if(self::$fail==='invalid')return ['schema'=>1,'releases'=>'broken'];
        return ['schema'=>1,'releases'=>$user?self::$team:self::$public,'prompts'=>self::$flags];
    }
}
require __DIR__.'/uma-flutter-2027-theme/centro168.php';
require __DIR__.'/uma-flutter-2027-theme/descargas171.php';
function page171($staff=false,$app='uma',$lang='es',$panel='android'){
    ob_start();render($staff?(object)['ID'=>99]:false,$app,$lang,$panel);return ob_get_clean();
}
$old=sample171('android',170);$new=sample171('android',171);
$win=sample171('windows',169);$private=sample171('android',171,'studio');
$other=array_replace($new,['sha256'=>str_repeat('f',64)]);
UMA171_Distribution::$team=[$private,$old];
if(($argv[1]??null)==='render'){
    $mode=$argv[2]??'empty';
    if($mode==='available')UMA171_Distribution::$public=[$new,$old,$win];
    if($mode==='conflict')UMA171_Distribution::$public=[$new,$other,$win];
    if($mode==='offline')UMA171_Distribution::$fail='network';
    if($mode==='admin'){
        $GLOBALS['manager']=true;distribution_panel();exit;
    }
    echo page171($mode==='team',$argv[3]??'uma',$argv[4]??'es',$argv[5]??'');exit;
}
$checked=0;
foreach([[$old,$new,$win],[$new,$old,$win],[$new,$new,$win],[$old,array_replace($old,['size'=>2]),$new,$win]] as $rows){
    UMA171_Distribution::$public=$rows;
    [$data,,$issues]=catalog(false,'es');
    check171($data['uma']['android']===$new&&$data['uma']['windows']===$win,'Orden de versiones');
    check171(empty($issues['uma']),'Una versión anterior no bloquea la actual');
}
foreach([[$new,$old,$other],[$new,$other,$new],[$other,$new,$old],[$new,array_replace($new,['size'=>7])]] as $bad){
    UMA171_Distribution::$public=array_merge($bad,[$win]);
    [$data,,$issues]=catalog(false,'es');
    check171(!isset($data['uma']['android'])&&$data['uma']['windows']===$win&&$issues['uma']['android'],'Conflicto de instaladores');
}
foreach(['code'=>0,'size'=>'12','format'=>'aab','sha256'=>[],'version'=>false,'url'=>'https://other.invalid/','package'=>'online.uma.studio','availability'=>'private','channel'=>'play','date'=>false,'notes'=>[]] as $key=>$v){
    UMA171_Distribution::$public=[array_replace($new,[$key=>$v]),$private];
    check171(catalog(false,'es')[0]===['uma'=>[],'studio'=>[]],'Metadato inválido '.$key);
}
UMA171_Distribution::$public=[];
$html=page171(false,'studio','es','windows');
check171(!str_contains($html,'id="studio"')&&!str_contains($html,'uma171_file')&&UMA171_Distribution::$calls===0,'Visita pública');
check171(str_contains($html,'data-current="uma"')&&str_contains($html,'platform=windows'),'Plataforma preservada');
check171(substr_count($html,labels('es')['wait'])===2,'Sin instaladores');
check171(str_contains($html,UMA\Descargas171\TEST_LINK),'Participación en prueba');
UMA171_Distribution::$public=[array_replace($new,['date'=>'2026-02-30'])];
check171(empty(catalog(false,'es')[0]['uma']),'Fecha inexistente');
foreach(['network','invalid'] as $cause){
    UMA171_Distribution::$fail=$cause;
    $html=page171();
    check171(substr_count($html,labels('es')['retry'])===2,'Falta de confirmación');
    check171(!str_contains($html,'id="invite"')&&!str_contains($html,'.apk"'),'Sin falsas ofertas');
}
UMA171_Distribution::$fail=false;
UMA171_Distribution::$public=[$new,$private];
$html=page171(true,'studio');
check171(str_contains($html,'data-current="studio"')&&str_contains($html,'uma171_file')&&UMA171_Distribution::$calls===1,'Panel privado');
check171(substr_count($html,'Android.apk')===1,'Separación de catálogos');
foreach(['open','closed','production','none'] as $play){
    UMA171_Distribution::$flags['play']=$play;
    check171(str_contains(page171(),'id="invite"')===in_array($play,['open','closed'],true),'Canal '.$play);
}
foreach(UMA\Descargas171\NAMES as $lang=>$name){
    $html=page171(false,'uma',$lang,'windows');
    check171(str_contains($html,'lang="'.$lang.'"')&&str_contains($html,labels($lang)['copy'])&&str_contains($html,labels($lang)['wait']),'Textos en '.$lang);
}
ob_start();distribution_panel();check171(ob_get_clean()==='','Sin privilegios de gestión');
$GLOBALS['manager']=true;
ob_start();distribution_panel();$panel=ob_get_clean();
check171(str_contains($panel,'2.0.28 (171)')&&str_contains($panel,'Sin instalador publicado')&&UMA171_Distribution::$calls===1,'Resumen sin archivos privados');
echo "Descargas, versiones y administración · $checked pruebas correctas\n";
