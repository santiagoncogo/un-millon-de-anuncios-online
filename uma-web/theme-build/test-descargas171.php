<?php
/** Standalone rendering tests. No WordPress, user sessions or HTTP requests. */
namespace UMA\Centro168 {
    function file_get_contents($name){
        if(basename($name)!=='firmantes.json')throw new \Exception('Archivo inesperado');
        $pins=json_decode(\file_get_contents($name),true);
        // Windows has no approved production pin yet. An ephemeral fixture exercises the UI.
        if(empty($GLOBALS['realPins']))$pins['windows']=[str_repeat('e',64)];
        return json_encode($pins);
    }
}
namespace {
if(PHP_SAPI!=='cli')exit;
define('ABSPATH',__DIR__.'/');
use function UMA\Descargas171\{catalog,render,labels};
use function UMA\Centro168\distribution_panel;
function add_action(...$args){}
function add_filter(...$args){}
function get_option($key,$fallback){return $GLOBALS['options'][$key]??$fallback;}
function get_transient($key){return $GLOBALS['catalog']??['schema'=>1,'releases'=>[]];}
function wp_create_nonce($key){return 'nonce-'.$key;}
function check_admin_referer($key){
    if(($_POST['_wpnonce']??null)!==wp_create_nonce($key))throw new RuntimeException('nonce');
}
function wp_die($msg,$title,$args){throw new RuntimeException((string)$args['response']);}
function wp_safe_redirect($target,$status){throw new RuntimeException('redirect'.$status);}
function update_option($key,$value,$autoload){$GLOBALS['options'][$key]=$value;}
function delete_transient($key){$GLOBALS['deleted'][]=$key;}
class WP_REST_Response{
    function __construct(public $data,public $status,public $headers){}
    function get_data(){return $this->data;}
    function get_status(){return $this->status;}
    function set_data($d){$this->data=$d;}
    function header($key,$value){$this->headers[$key]=$value;}
}
function is_user_logged_in(){return false;}
function is_ssl(){return false;}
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
        'signer'=>$p==='windows'?str_repeat('e',64):'02c951bc19508a76dbb8aedb0828f84ff055906492d1ce63e73f9ad82cd2f918',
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
$old=sample171('android',174);$new=sample171('android',175);
$win=sample171('windows',175);$private=sample171('android',171,'studio');
$other=array_replace($new,['sha256'=>str_repeat('f',64)]);
UMA171_Distribution::$team=[$private,$old];
if(($argv[1]??null)==='render'){
    $mode=$argv[2]??'empty';
    if($mode==='large')UMA171_Distribution::$public=[array_replace($new,['size'=>134217729])];
    if($mode==='verify'){
        UMA171_Distribution::$public=[array_replace($new,['size'=>5,'sha256'=>hash('sha256','UMA72')]),$win];
    }
    if($mode==='hold'){$GLOBALS['options'][UMA\Centro168\HOLD_OPTION]=['android'=>true];UMA171_Distribution::$public=[$new,$win];}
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
check171(substr_count($html,'href="https://github.com/')===1,'Separación de catálogos');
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
check171(str_contains($panel,'2.0.32 (175)')&&str_contains($panel,'Sin instalador publicado')&&UMA171_Distribution::$calls===1,'Resumen sin archivos privados');
check171(str_contains($panel,'Pausar Android')&&str_contains($panel,'Pausar Windows')&&str_contains($panel,'nonce-uma172_distribution'),'Controles del gestor');
check171(str_contains($panel,'catálogo de actualizaciones difieren'),'Diferencia entre ofertas');
$fields=array_flip(['platform','version','code','size','date','notes','status','signer','sha256','url']);
$GLOBALS['catalog']=['schema'=>1,'releases'=>[array_intersect_key($new,$fields),array_intersect_key($win,$fields)]];
UMA171_Distribution::$public=[$new,$win];
ob_start();distribution_panel();$panel=ob_get_clean();
check171(substr_count($panel,'La oferta coincide')===2,'Acuerdo entre ofertas');
check171(UMA\Centro168\downloads()->data===$GLOBALS['catalog'],'Catálogo nativo');
$realPins=true;
check171(!isset(catalog(false,'es')[0]['uma']['windows']),'No habilitar firmantes ausentes');
$realPins=false;
foreach(['signer'=>str_repeat('f',64),'size'=>536870913,'notes'=>"<a>","url"=>"https://other.invalid"] as $field=>$bad){
    UMA171_Distribution::$public=[array_replace($new,[$field=>$bad]),$old,$win];
    [$data,,$issues]=catalog(false,'es');
    check171(isset($issues['uma']['android'])&&!isset($data['uma']['android'])&&$data['uma']['windows']===$win,'Sin degradación por '.$field);
}
UMA171_Distribution::$public=[$new,$win];
foreach(UMA\Descargas171\NAMES as $lang=>$language){
    $html=page171(false,'uma',$lang);
    check171(str_contains($html,labels($lang)['verify'])&&str_contains($html,labels($lang)['manual'])&&
        str_contains($html,'download="UMA-2.0.32-Android.apk"')&&str_contains($html,'download="UMA-2.0.32-Setup-x64.exe"'),'Descarga directa y verificación en '.$language);
}
function request172($method,$op,$platform,$nonce,$manager,$expected){
    $GLOBALS['manager']=$manager;
    $_SERVER['REQUEST_METHOD']=$method;
    $_POST=['operation'=>$op,'platform'=>$platform,'_wpnonce'=>$nonce];
    try{UMA\Centro168\manage_downloads();throw new Exception('Falta redirección');}
    catch(RuntimeException $e){check171($e->getMessage()===$expected,'Resultado esperado '.$expected);}
}
$nonce=wp_create_nonce('uma172_distribution');
request172('POST','pause','android',$nonce,false,'403');
request172('GET','pause','android',$nonce,true,'403');
request172('POST','pause','android','incorrecto',true,'nonce');
request172('POST','pause','play',$nonce,true,'400');
request172('POST','add','android',$nonce,true,'400');
check171(UMA\Centro168\holds()===[]&&empty($deleted),'Sin efectos tras órdenes inválidas');
request172('POST','pause','android',$nonce,true,'redirect303');
check171(UMA\Centro168\holds()===['android']&&count($deleted)===1,'Pausa y caducidad de caché');
[$data,$flags]=catalog((object)['ID'=>99],'es');
check171(!isset($data['uma']['android'])&&$data['uma']['windows']===$win&&$data['studio']['android']===$private,'Pausa independiente de Studio');
check171(str_contains(page171(),labels('es')['hold']),'Texto de pausa');
check171(array_column(UMA\Centro168\downloads()->data['releases'],'platform')===['windows'],'Pausa de la consulta nativa');
$request=new class{function get_route(){return '/uma-centro/v1/versiones';}};
$playRow=array_replace($new,['channel'=>'play']);
$response=new WP_REST_Response(['schema'=>1,'releases'=>[$private,$new,$win,$playRow],'news'=>[1]],200,[]);
UMA\Centro168\filter_versions($response,null,$request);
check171($response->data['releases']===[$win,$playRow]&&$response->data['news']===[1],'Mantener Play y noticias sin exponer Studio a los visitantes');
request172('POST','refresh','',$nonce,true,'redirect303');
check171(UMA\Centro168\holds()===['android']&&count($deleted)===2,'Nueva consulta sin reanudar');
request172('POST','resume','android',$nonce,true,'redirect303');
check171(UMA\Centro168\holds()===[]&&count(UMA\Centro168\downloads()->data['releases'])===2,'Recuperar catálogo');
check171(UMA\Centro168\visible_versions([$new,$new,$win,$old])===[$new,$win],'Ofertas duplicadas en la API');
check171(UMA\Centro168\visible_versions([$new,$other,$old,$win])===[$win],'Bloqueo de conflictos en la API');
check171(UMA\Centro168\visible_versions([array_replace($new,['signer'=>'']),$old,$playRow])===[$playRow],'Sin firmante ni degradación en la API');
$history=UMA\Centro168\journal();
check171(count($history)===3&&array_column($history,'event')===['resume','refresh','pause'],'Las acciones inválidas quedan fuera del registro');
check171(array_keys($history[0]['channels'])===['android']&&$history[0]['channels']['android']['state']==='verified','Reanudar solo registra la plataforma seleccionada');
check171($history[1]['channels']['android']['state']==='paused'&&$history[1]['channels']['windows']['state']==='verified','Consulta simultánea con pausa independiente');
check171(!str_contains(json_encode($history),'https')&&!str_contains(json_encode($history),'studio')&&!str_contains(json_encode($history),'nonce'),'Historial sin enlaces ni datos de sesión');
$baseline=$GLOBALS['catalog'];
$GLOBALS['catalog']='offline';
request172('POST','refresh','',$nonce,true,'redirect303');
check171(UMA\Centro168\journal()[0]['channels']['android']['state']==='unreachable','El fallo de red no se confunde con una retirada');
check171(UMA\Centro168\downloads()->status===503&&UMA\Centro168\downloads()->data['releases']===[],'Sin publicación desde el historial');
ob_start();distribution_panel();$panel=ob_get_clean();
check171(str_contains($panel,'Última coincidencia registrada')&&str_contains($panel,$new['sha256']),'Última coincidencia visible al gestor');
$GLOBALS['catalog']=$baseline;
$GLOBALS['manager']=false;
ob_start();UMA\Centro168\audit_panel();check171(ob_get_clean()==='','El historial exige privilegios');
$history=UMA\Centro168\journal();
UMA\Centro168\record_check('refresh',null);
check171(UMA\Centro168\journal()===$history,'El registro exige gestión');
$GLOBALS['manager']=true;
foreach([['different',[$old]],['rejected',[$new,$other]],['verified',[$new]]] as [$expected,$rows]){
    UMA171_Distribution::$public=$rows;
    UMA\Centro168\record_check('refresh',null);
    check171(UMA\Centro168\journal()[0]['channels']['android']['state']===$expected,'Diagnóstico de '.$expected);
}
$realPins=true;
$GLOBALS['catalog']=['schema'=>1,'releases'=>[]];
UMA171_Distribution::$public=[];
UMA\Centro168\record_check('refresh',null);
$channels=UMA\Centro168\journal()[0]['channels'];
check171($channels['android']['state']==='missing'&&$channels['windows']['state']==='missing_pin','Canal vacío y canal sin firmante');
$realPins=false;
for($i=0;$i<30;$i++)UMA\Centro168\record_check('refresh',null);
check171(count(UMA\Centro168\journal())===24,'Historial acotado');
$bad=['event'=>'pause','time'=>1,'channels'=>['android'=>['state'=>'<script>error</script>']]];
$GLOBALS['options'][UMA\Centro168\AUDIT_OPTION]=[$bad,false,[],null,'corrupto'];
ob_start();UMA\Centro168\audit_panel();$panel=ob_get_clean();
check171(!str_contains($panel,'<script>')&&str_contains($panel,'Aún no hay'),'Ignorar eventos dañados');
echo "Descargas, versiones y administración · $checked pruebas correctas\n";
}
