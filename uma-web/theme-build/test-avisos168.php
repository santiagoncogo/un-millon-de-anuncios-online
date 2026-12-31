<?php
// CLI, datos ficticios en memoria, sin conexión ni credenciales de WordPress.
if (PHP_SAPI!=='cli' || defined('ABSPATH')) exit(2);
define('ABSPATH',__DIR__.'/'); define('ARRAY_A','ARRAY_A');
class WP_REST_Response {
    public $body,$status,$headers;
    function __construct($body,$status,$headers){$this->body=$body;$this->status=$status;$this->headers=$headers;}
}
class Request168 {
    public $data,$method='POST',$json=true,$query=[];
    function get_json_params(){return $this->data;}
    function get_query_params(){return $this->query;}
    function get_method(){return $this->method;}
    function is_json_content_type(){return $this->json;}
    function get_body(){return json_encode($this->data);}
}
$wpdb=new class {
    function prepare($sql,$id,$uid){return [$id,$uid,$sql];}
    function get_row($args,$fmt){return strpos($args[2],'FROM inbox168 ')!==false ? ($GLOBALS['service']??null) : $GLOBALS['job'];}
};
function add_action($hook,$f){if ($hook==='rest_api_init') $f();}
function register_rest_route($ns,$suffix,$opts){$GLOBALS['registered']=[$ns.$suffix,$opts['methods'],$opts['callback']];}
function do_action(...$x){}
function is_ssl(){return $GLOBALS['https'];}
function get_current_user_id(){return $GLOBALS['actor'];}
function is_user_logged_in(){return get_current_user_id()>0;}
function get_user_meta($uid,$key,$single){return $GLOBALS['records'];}
function get_post_meta($id,$key,$single){return $GLOBALS['flags'][$key]??'';}
function get_post($id){return $GLOBALS['post'];}
function get_gmt_from_date($date){return $date;}
function user_can(...$args){return false;}
function home_url($p){return 'https://local.invalid'.$p;}
function wp_strip_all_tags($s){return strip_tags($s);}
function strip_shortcodes($s){return preg_replace('/\[[^\]]+\]/','',$s);}
function uma167_public_post($p){return $p->post_status==='publish';}
function uma167_ready(){return true;}
function uma167_allowed($job,$row){return $GLOBALS['allowed'];}
function uma157_inbox_rows($uid,$items){
    $ids=[];
    foreach($items as $i=>$item) if(empty($item['hidden'])) $ids[$i]=hash('sha256',json_encode([$uid,$item]));
    return $ids;
}
function umawn_table($name){return $name;}
function umawn_preview($title,$body,$url){
    $plain=static function($v){return trim(html_entity_decode(strip_tags($v),ENT_QUOTES|ENT_HTML5,'UTF-8'));};
    $title=$plain($title);$body=$plain($body);
    return ['title'=>$title,'body'=>$body!==''?$body:$title,
        'url'=>umawn_same_origin_url(strpos($url,'/')===0?home_url($url):$url)];
}
function umawn_job_preview($j){return json_decode($j['preview'],true);}
function umawn_preview_signature($j){return str_repeat('0',64);}
function umawn_has_delivery_consent($r){return $GLOBALS['consent'];}
function umawn_session_valid($uid,$v){return $GLOBALS['valid'];}
function umawn_request_origin(){return $GLOBALS['origin'];}
function umawn_current_binding(){return ['session_hash'=>$GLOBALS['bound'],'user_id'=>get_current_user_id()];}
function umawn_device($id){return $GLOBALS['row'];}
function umawn_owned_device($d){
    return $d['device_id']===$GLOBALS['device'] && $d['secret']===str_repeat('0',64)?$GLOBALS['row']:false;
}
function umawn_same_origin_url($url){return strpos($url,home_url('/'))===0?$url:home_url('/notificaciones/');}
require __DIR__.'/uma-flutter-2027-theme/avisos168.php';

$tests=0;
function check168($yes,$name){if(!$yes)throw new Exception($name);++$GLOBALS['tests'];}
function expect168($ok,$label){
    $r=uma168_android_preview($GLOBALS['req']);
    check168($r->status===($ok?200:403)&&strpos($r->headers['Cache-Control'],'no-store')!==false&&
      ($ok?$r->body['success']===true:$r->body===['success'=>false]),$label);
    return $r->body;
}
$actor=0;$consent=$allowed=$https=$valid=$origin=true;
$device=substr(hash('sha256','uma-android/'.str_repeat('0',32)),0,32);
$bound='session-A';
$joint=['device_id'=>$device,'user_id'=>42,'session_hash'=>$bound,'token_hash'=>'token-A'];
$row=$initialRow=$joint+['platform'=>'android','enabled'=>1,'private_enabled'=>1,'expires_at'=>time()+90];
$preview=umawn_preview('<b>Anuncio revisado</b>','Detalles &amp; estado','/cuenta/');
$job=$initialJob=$joint+['id'=>19,'kind'=>'private','event'=>'listing_approved','post_id'=>11,'status'=>'accepted',
    'preview'=>json_encode($preview),'created_at'=>time()-100,'updated_at'=>time()-5];
$post=(object)['ID'=>11,'post_author'=>42,'post_title'=>'Título actual','post_status'=>'publish','post_type'=>'post',
    'post_password'=>'','post_content'=>'[texto] <p>Descripción</p> pública.','post_excerpt'=>''];
$req=new Request168();
$params=$req->data=['installation_id'=>str_repeat('0',32),'installation_secret'=>str_repeat('0',64),'proof'=>str_repeat('0',64),'job'=>'19'];
$records=[];$flags=[];
check168($registered===['uma-live/v1/android-preview','POST','uma168_android_preview'],'route');
$out=expect168(true,'normal');
check168($out===['success'=>true,'user_id'=>'42','job'=>'19','title'=>'Anuncio revisado','body'=>'Detalles & estado','url'=>home_url('/cuenta/')],'minimal response');
foreach(['installation_id'=>str_repeat('1',32),'installation_secret'=>str_repeat('1',64),'proof'=>str_repeat('2',64),
    'job'=>'20','user_id'=>42] as $k=>$v){$req->data=[$k=>$v]+$params;expect168(false,'input '.$k);}
foreach(['019',19,[],str_repeat('9',19)] as $v){$req->data=['job'=>$v]+$params;expect168(false,'job ID');}
$req->data=$params;
foreach(['platform'=>'web','user_id'=>99,'device_id'=>'other','token_hash'=>'other','enabled'=>0,'private_enabled'=>0,
    'session_hash'=>'closed','expires_at'=>time()-1] as $k=>$v){$row=[$k=>$v]+$initialRow;expect168(false,'device '.$k);}
$row=$initialRow;
foreach(['kind'=>'public','user_id'=>91,'device_id'=>'other','token_hash'=>'other','session_hash'=>'other',
    'status'=>'failed','created_at'=>time()-90000,'updated_at'=>time()-950] as $k=>$v){$job=[$k=>$v]+$initialJob;expect168(false,'queue '.$k);}
foreach(['uma_service_notice','uma_studio_activity'] as $event){$job=['event'=>$event]+$initialJob;expect168(false,'restricted');}
function uma235541_notice_table(){return 'inbox168';}
function wp_json_encode($v){return json_encode($v);}
function umawn_service_source_valid($n){return $GLOBALS['sourceValid']??false;}
function umawn_android_notice_id($uid,$item){return hash('sha256',json_encode([$uid,$item]));}
foreach(['Nuevo aviso en tu cuenta','Tienes un nuevo aviso en tu cuenta.','New account notification','Nouvelle notification de compte','Nova notificação da conta','你的账户有新通知','إشعار جديد لحسابك'] as $v){
    check168(uma168_field($v,105)==='','texto de transporte');
}
$job=['preview'=>json_encode(['title'=>'Nuevo aviso en tu cuenta','body'=>'Entra en Un Millón de Anuncios para consultar tus notificaciones.'])]+$initialJob;
$out=expect168(true,'normalizar el texto de reserva');
check168($out['title']==='Título actual' && $out['body']==='Descripción pública.','usar la ficha autorizada');
$sourceValid=true;
foreach(['sol-test','transporte-test'] as $key){
    $baseKey='uma-service|'.hash('sha256',wp_json_encode([42,$key]));
    $job=['event'=>'uma_service_notice','dedupe_key'=>hash('sha256','private|'.$baseKey.'|'.$device.'|')]+$initialJob;
    $item=['title'=>'<b>Solicitud confirmada</b>','description'=>'Consulta la hora de recogida','uma_event'=>$key,'href'=>'https://other.invalid/'];
    $service=$initialService=['id'=>11,'user_id'=>42,'event_key'=>$key,'read_at'=>null,'created_at'=>gmdate('Y-m-d H:i:s',time()-50),'payload'=>json_encode($item)];
    $out=expect168(true,'servicio privado');
    check168($out['title']==='Solicitud confirmada' && $out['body']==='Consulta la hora de recogida' &&
        $out['url']===home_url('/notificaciones/') && $out['inbox_id']===umawn_android_notice_id(42,$item),'sin vista heredada ni URL ajena');
    foreach(['user_id'=>41,'id'=>12,'read_at'=>'2026-12-30','event_key'=>'otro','created_at'=>'2019-05-05','payload'=>'{}'] as $field=>$value){
        $service=[$field=>$value]+$initialService;expect168(false,'origen '.$field);
    }
    $service=$initialService;$sourceValid=false;expect168(false,'omitido');$sourceValid=true;
    $actor=42;$row['platform']='web';
    check168(uma168_resolve(['job'=>'19','proof'=>$params['proof']],'web')===[],'solo canal de servicio permitido');
    $actor=0;$row=$initialRow;
    $job['dedupe_key']=str_repeat('0',64);expect168(false,'evento no vinculado');
}
$service=null;
foreach(['es','en','fr','pt','zh','ar'] as $locale){
    $label=uma168_service_label($locale);
    check168(array_keys($label)===['title','body','url'] && $label['title']!=='' && $label['body']!=='' &&
        $label['url']===home_url('/notificaciones/') && $label===uma168_service_label($locale.'_XX'),'service '.$locale);
}
check168(uma168_service_label('xx')===uma168_service_label('es'),'fixed fallback');
$job=['status'=>'sending']+$initialJob;expect168(true,'accepted race');
foreach([512,513] as $length){
    $url=str_pad(home_url('/'),$length,'a');
    $job=['preview'=>json_encode(['url'=>$url]+$preview)]+$initialJob;
    check168(expect168(true,'URL '.$length)['url']===($length===512?$url:home_url('/notificaciones/')),'URL limit');
}
$job=$initialJob;
foreach(['valid','allowed','consent','https'] as $k){$GLOBALS[$k]=false;expect168(false,$k);$GLOBALS[$k]=true;}
$req->query=['x'=>'1'];expect168(false,'no query body');$req->query=[];
$req->method='GET';expect168(false,'POST only');$req->method='POST';
$req->json=false;expect168(false,'json only');$req->json=true;
$actor=94;expect168(false,'actor mismatch');$actor=0;
$post->post_author=99;expect168(false,'owner');$post->post_author=42;
$post->post_password='protected';expect168(false,'protected');$post->post_password='';
$records=[['date'=>gmdate('Y-m-d H:i:s',$job['created_at']),'post_id'=>11,'title'=>'<b>Anuncio revisado</b>',
    'body'=>'Detalles &amp; estado','href'=>'/cuenta/']];
check168((expect168(true,'single inbox')['inbox_id']??'')===uma157_inbox_rows(42,$records)[0],'normalized match');
$base=$records[0];
foreach(['date'=>gmdate('Y-m-d H:i:s',$job['created_at']-61),'body'=>'Otro','post_id'=>13,'href'=>'/otra/'] as $k=>$v){
    $records=[[$k=>$v]+$base];check168(!isset(expect168(true,'mismatch '.$k)['inbox_id']),'reject '.$k);
}
$records=[$base,['href'=>$preview['url']]+$base];check168(!isset(expect168(true,'duplicate inbox')['inbox_id']),'ambiguous');
$records=[$records[0]+['hidden'=>true]];check168(!isset(expect168(true,'hidden inbox')['inbox_id']),'not visible');
$web=['job'=>'19','proof'=>$params['proof']];
$row['platform']='web';$actor=42;
check168(uma168_resolve($web,'web')['user_id']==='42','web account');
$bound='other';check168(!uma168_resolve($web,'web'),'web session');$bound='session-A';
$origin=false;check168(!uma168_resolve($web,'web'),'web origin');$origin=true;
$actor=0;check168(!uma168_resolve($web,'web'),'web signed out');
check168(uma168_public($post)===['title'=>'Título actual','body'=>'Descripción pública.'],'public copy');
$flags['mv_expired']=1;check168(!uma168_public($post),'expired');
$flags=[];$post->post_status='draft';check168(!uma168_public($post),'draft');
echo "Avisos UMA · $tests comprobaciones locales superadas\n";
