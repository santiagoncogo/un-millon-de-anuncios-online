<?php
if (PHP_SAPI!=='cli')exit;
define('ABSPATH',__DIR__);
ini_set('display_errors','1');
set_error_handler(static function($no,$msg){throw new Exception($msg);});
class WP_REST_Response {
  public $headers=[];
  function __construct(public $data,public $status=200){}
  function get_status(){return $this->status;}
  function get_data(){return $this->data;}
  function set_data($data){$this->data=$data;}
  function header($k,$v){$this->headers[$k]=$v;}
}
class Req {
  function __construct(public $method='GET',public $path='/uma-flutter/v1/campaigns'){}
  function get_route(){return $this->path;}
  function get_method(){return $this->method;}
}
function add_filter($name,$fn,$priority,$arity){if($name==='rest_request_after_callbacks'&&$arity===3)$GLOBALS['filter']=$fn;}
function add_action($name,$fn){if($name==='rest_api_init')$fn();}
function register_rest_route($ns,$path,$h){if('/'.$ns.$path==='/uma-flutter/v1/campaigns')$GLOBALS['handler']=$h;}
function home_url($path='/'){return 'https://uma.test'.$path;}
function wp_get_upload_dir(){return ['baseurl'=>home_url('/wp-content/uploads')];}
function wp_parse_url($s,$mode=-1){return parse_url($s,$mode);}
function absint($v){return abs((int)$v);}
function get_post($id){return $GLOBALS['posts'][$id]??null;}
function get_post_meta($id,$key,$single){return $GLOBALS['meta'][$id][$key]??'';}
function get_post_status($id){$p=get_post($id);if(!$p)return false;if($p->post_status==='inherit')return $p->post_parent?get_post_status($p->post_parent):'publish';return $p->post_status;}
function is_post_publicly_viewable($p){return $p->post_status==='publish'&&$p->post_type==='page';}
function wp_attachment_is_image($id){return (get_post($id)->post_type??'')==='attachment';}
function wp_get_attachment_metadata($id){return $GLOBALS['sizes'][$id]??['width'=>900,'height'=>1600];}
function wp_get_attachment_image_url($id,$size){return $GLOBALS['img'][$id]??home_url('/wp-content/uploads/2026/12/'.$id.'.webp');}
function uma515_options(){return $GLOBALS['conf'];}
function esc_url_raw($url){return $url;}
function sanitize_text_field($s){return strip_tags($s);}
function get_template_directory(){return '/nonexistent';}
function get_template_directory_uri(){return home_url('/theme');}
function get_the_title($id){return get_post($id)->post_title;}
function wp_make_link_relative($url){return substr($url,strlen(home_url('')));}
function check($v,$name){if(!$v)throw new Exception('Failure '.$name);echo "OK $name\n";}
require getcwd().'/uma-web/uma-flutter-2027/campaigns.php';
require __DIR__.'/uma-flutter-2027-theme/campaigns159.php';
$posts=$meta=$img=$sizes=[];
foreach(range(1,39) as $id)$posts[$id]=(object)['ID'=>$id,'post_status'=>'inherit','post_type'=>'attachment','post_parent'=>0,'post_password'=>'','post_title'=>'<b>UMA</b>'];
$conf=['campaign_mode'=>'custom','mobile_images'=>implode(',',range(1,27)).',2,1,1','images'=>'28'];
$sizes[1]=['width'=>500,'height'=>500];$sizes[28]=['width'=>1500,'height'=>500];
$meta[2]['uma_campaign_link']='/empleos/';
$posts[3]->post_status='private';
$posts[4]->post_password='x';
$posts[5]->post_parent=31;$posts[31]->post_type='page';$posts[31]->post_status='publish';$posts[31]->post_password='x';
$posts[6]->post_parent=32;$posts[32]->post_type='page';$posts[32]->post_status='private';
$meta[7]['uma_campaign_link']='https://external.test/';
$meta[8]['uma_campaign_link']='/crm/';
$meta[9]['uma_campaign_link']='/wp-admin/';
$img[10]='https://external.test/img.webp';
$img[11]='https://uma.test/wp-content/uploads/pic.jpg?t=secret';
$img[12]=wp_get_attachment_image_url(1,'large');
$img[13]=wp_get_attachment_image_url(2,'large');
$img[14]=wp_get_attachment_image_url(28,'large');
$meta[15]['uma_campaign_enabled']='0';
$meta[16]['_uma_campaign_active']='no';
$meta[17]['uma_campaign_status']='private';
$meta[18]['uma_campaign_end']='2020-01-01';
$meta[19]['uma_campaign_start']='2099-01-01';
$meta[20]['uma_campaign_link']='/anuncios/?id=3';
$meta[21]['uma_campaign_link']='/transporte/?as=other';
$meta[22]['uma_campaign_link']='//uma.test/empleos/';
$meta[23]['uma_campaign_link']='https://name@uma.test/empleos/';
$posts[24]->post_parent=33;$posts[33]->post_type='internal';$posts[33]->post_status='publish';
$posts[25]->post_parent=34;$posts[34]->post_type='page';$posts[34]->post_status='publish';
$meta[25]['uma_campaign_end']='2099-01-01';
$img[26]='https://uma.test/wp-content/uploads/../secret.jpg';
$posts[27]->post_parent=99;
$res=$handler['callback']();$initial=$res->data;
check(count($initial['square'])===1&&count($initial['wide'])===1,'plugin real conserva cuadrada y horizontal');
foreach ([new Req('POST'),new Req('GET','/not-our-route')] as $request)check($filter(clone $res,$handler,$request)->data===$initial,'no afecta otra ruta o método');
check($filter(clone $res,['callback'=>'other'],new Req)->data===$initial,'no afecta otro manejador');
check($filter(new WP_REST_Response($initial,403),$handler,new Req)->get_status()===403,'no modifica errores');
$extra=$filter(clone $res,$handler,new Req);
check($extra->headers===$res->headers&&$extra->data['wide']===$initial['wide']&&$extra->data['square'][0]===$initial['square'][0],'conserva cabeceras y anuncios originales');
check(array_column($extra->data['square'],'image')===array_map(fn($id)=>wp_get_attachment_image_url($id,'large'),[1,2,25]),'solo añade los dos medios verticales autorizados');
check(array_column($extra->data['square'],'path')===['/planes-publicacion/','/empleos/','/planes-publicacion/'],'enlaces directos');
check($extra->data['square'][1]['title']==='UMA','texto plano');
check($filter(clone $extra,$handler,new Req)->data===$extra->data,'sin duplicados al repetir');
$full=$initial;$full['square']=array_fill(0,59,$full['square'][0]);
check(count($filter(new WP_REST_Response($full),$handler,new Req)->data['square'])===60,'respeta máximo de 60');
$conf['campaign_mode']='default';
check($filter(clone $res,$handler,new Req)->data===$initial,'modo predeterminado sin alterar');
