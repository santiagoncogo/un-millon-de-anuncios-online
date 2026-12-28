<?php
// php uma-web/test-installed-play.php — no accounts, WordPress or network needed.
if (PHP_SAPI !== 'cli') exit;
define('ABSPATH', __DIR__.'/');
const HOME = '/uma-hybrid/v1/home', REVS = '/uma-flutter/v1/revisions';
const ANDROID = 'Dart/3.8 (dart:io)';
const CHROME = 'Mozilla/5.0 (Linux; Android 15; Pixel) Chrome/133.0 Mobile Safari/537.36';
const WV = 'Mozilla/5.0 (Linux; Android 12; Device; wv) Version/4.0 Chrome/124.0 Mobile';
const RELEASE = 'UMA 2.0.21 ya está en la prueba cerrada de Google Play. Pulsa «Actualizar».';
function check_play($ok, $msg) {
    if (!$ok) throw new RuntimeException($msg);
    echo "OK  $msg\n";
}
class WP_REST_Response {
    public $headers = ['Vary'=>'Origin'];
    function __construct(public $data, public $status=200) {}
    function get_data(){return $this->data;}
    function set_data($value){$this->data=$value;}
    function get_status(){return $this->status;}
    function header($key,$value,$replace=true){
        if (!$replace && isset($this->headers[$key])) $value=$this->headers[$key].', '.$value;
        $this->headers[$key]=$value;
    }
}
class PlayRequest {
    function __construct(public $route,public $agent,public $package='',public $method='GET') {}
    function get_route(){return $this->route;}
    function get_method(){return $this->method;}
    function get_header($key){return ['user-agent'=>$this->agent,'x-requested-with'=>$this->package][strtolower($key)]??null;}
}
function add_filter($name,$cb,$priority=10,$args=1){
    if ($name==='rest_post_dispatch' && $args===3) $GLOBALS['filters'][$priority][]=$cb;
}
function add_action(...$args){}
function do_action(...$args){}
function get_option($name,$default=null){return $GLOBALS['options'][$name]??$default;}
function sanitize_text_field($s){return trim(strip_tags($s));}
require __DIR__.'/uma-hybrid/uma-hybrid.php';
require __DIR__.'/theme-build/uma-flutter-2027-theme/installed-play.php';
ksort($filters);
function dispatch_play($route,$agent,$package='',$method='GET',$response=null){
    $request=new PlayRequest($route,$agent,$package,$method);
    $response ??= $route===REVS
        ? new WP_REST_Response(['success'=>true,'data'=>['listings'=>str_repeat('a',32)]])
        : uma161_feed();
    foreach ($GLOBALS['filters'] as $group) foreach ($group as $callback) {
        $response=$callback($response,null,$request);
    }
    return $response;
}
$options=['uma161_revision'=>str_repeat('b',32),'uma161_home'=>[
    'notice'=>RELEASE,'invitations'=>true,'securityBuild'=>172,'accent'=>'blue','recent'=>7
]];
$web=uma161_feed()->data;
$native=$web;
$native['data']['notice']='';
$native['data']['invitations']=false;
foreach ([CHROME, WV, 'Mozilla/5.0 (iPhone)', 'Mozilla/5.0 (Windows NT 10.0)', ''] as $ua) {
    $response=dispatch_play(HOME,$ua);
    check_play($response->data===$web && str_contains($response->headers['Cache-Control'],'no-store'),
        'Web retains announcement and settings: '.($ua?:'unknown browser'));
}
check_play(dispatch_play(HOME,WV,'com.unmillondeanuncios.app.fake')->data===$web,'Unrelated WebView stays on web');
foreach ([[ANDROID,''],[WV,'com.unmillondeanuncios.app'],[WV,'com.unmillondeanuncios.app.local'],
          [WV.' UMAAndroid/2.0.22',''],[WV.' UMA/2.0.23','']] as [$ua,$pkg]) {
    $response=dispatch_play(HOME,$ua,$pkg);
    check_play($response->data===$native,'Only Play banner and delayed invitation suppressed: '.$ua.' '.$pkg);
    check_play(str_contains($response->headers['Cache-Control'],'no-store') &&
        $response->headers['Vary']==='Origin, User-Agent, X-Requested-With','No shared app content, preserve Origin');
}
check_play(dispatch_play(HOME,CHROME)->data===$web && $options['uma161_home']['notice']===RELEASE,'App response leaves web settings untouched');
foreach (['UMA 2.0.23 (166) para Android ya está en Google Play.',
          '¿Ya participas en la prueba de UMA? Abre Google Play y pulsa Actualizar.',
          'Actualización disponible en Google Play'] as $text) {
    $options['uma161_home']['notice']=$text;
    check_play(dispatch_play(HOME,ANDROID)->data===$native,'Play release excluded: '.$text);
}
foreach (['Horario de atención','Actualiza tu perfil de UMA.','El acceso con Google Play se restableció.',''] as $text) {
    $options['uma161_home']['notice']=$text;
    $expected=$native;
    $expected['data']['notice']=$text;
    check_play(dispatch_play(HOME,ANDROID)->data===$expected,'Other home messages preserved: '.$text);
}
$options['uma161_home']['notice']=RELEASE;
check_play(dispatch_play(HOME,ANDROID,'','HEAD')->data===$native,'HEAD follows GET');
foreach (['/uma-flutter/v1/notifications','/uma/v1/app/config','/uma-flutter/v1/listings'] as $route) {
    check_play(dispatch_play($route,ANDROID)->data===$web,'Unrelated route unchanged: '.$route);
}
check_play(dispatch_play(HOME,ANDROID,'','POST')->data===$web,'Writes untouched');
check_play(dispatch_play(HOME,ANDROID,'','GET',new WP_REST_Response($web,403))->data===$web,'Errors untouched');
$probe=dispatch_play(REVS,ANDROID);
$marker=$probe->data['data']['home'];
check_play(preg_match('/^[a-f0-9]{32}$/D',$marker) && $marker!==$options['uma161_revision']
    && $marker===dispatch_play(REVS,ANDROID)->data['data']['home'],'One stable app refresh after policy change');
check_play($probe->data['data']['listings']===str_repeat('a',32)
    && str_contains($probe->headers['Cache-Control'],'no-store')
    && dispatch_play(REVS,CHROME)->data['data']['home']===$options['uma161_revision'],'No changes to web marker or other sections');
$options['uma161_revision']=str_repeat('c',32);
check_play(dispatch_play(REVS,ANDROID)->data['data']['home']!==$marker,'Later edits still refresh the app');
$missing=new WP_REST_Response(['success'=>true,'data'=>[]]);
uma_installed_play_response($missing,null,new PlayRequest(REVS,ANDROID));
check_play(!isset($missing->data['data']['home']),'No invented revision if plugin is missing');
