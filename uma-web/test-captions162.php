<?php
if (PHP_SAPI !== 'cli') exit;
define('ABSPATH',__DIR__);
set_error_handler(static function($n,$msg) {throw new RuntimeException($msg);});
class WP_REST_Response {
    public $headers=[];
    function __construct(public $data,public $status=200) {}
    function header($k,$v) {$this->headers[$k]=$v;}
    function get_status() {return $this->status;}
    function get_data() {return $this->data;}
    function set_data($data) {$this->data=$data;}
}
class Req {
    function __construct(public $method='GET',public $path='/uma-flutter/v1/campaigns') {}
    function get_route(){return $this->path;}
    function get_method(){return $this->method;}
}
function add_filter($name,$fn,$priority=10,$arity=1) {
    if ($name==='rest_request_after_callbacks') $GLOBALS['filters'][$priority]=$fn;
}
function add_action($name,$fn,...$args) {if($name==='rest_api_init') $fn();}
function register_rest_route($namespace,$path,$h) {
    if ($namespace.$path==='uma-flutter/v1/campaigns') $GLOBALS['handler']=$h;
}
function check($ok,$label) {if (!$ok) throw new Exception($label); echo "OK $label\n";}
function get_post($id) {return $GLOBALS['posts'][$id]??null;}
function get_post_status($id) {
    $p=get_post($id);
    if (!$p) return false;
    if ($p->post_status!=='inherit') return $p->post_status;
    return $p->post_parent?get_post_status($p->post_parent):'publish';
}
function is_post_publicly_viewable($p) {return $p->post_status==='publish'&&$p->post_type==='page';}
function get_post_meta($id,$key,$single){return $GLOBALS['meta'][$id][$key]??'';}
function wp_attachment_is_image($id){return (get_post($id)->post_type??'')==='attachment';}
function wp_get_attachment_metadata($id){return ['width'=>[1=>900,28=>2700][$id]??450,'height'=>900];}
function wp_get_attachment_image_url($id,$size) {return $GLOBALS['img'][$id]??home_url('/wp-content/uploads/'.$id.'.webp');}
function wp_get_upload_dir() {return ['baseurl'=>home_url('/wp-content/uploads')];}
function home_url($path='/') {return 'https://uma.test'.$path;}
function wp_parse_url($s,$mode=-1) {return parse_url($s,$mode);}
function wp_make_link_relative($url) {return substr($url,strlen(home_url('')));}
function esc_url_raw($url) {return $url;}
function absint($v) {return abs((int)$v);}
function get_template_directory() {return '/nonexistent';}
function get_template_directory_uri() {return home_url('/theme');}
function sanitize_text_field($s) {return trim(strip_tags($s));}
function get_the_title($id) {return get_post($id)->post_title;}
function uma515_options() {return $GLOBALS['conf'];}
function uma157_changed($key) { $GLOBALS['changedCampaigns'][]=$key; }
require __DIR__.'/uma-flutter-2027/campaigns.php';
require __DIR__.'/theme-build/uma-flutter-2027-theme/campaigns159.php';
require __DIR__.'/uma-hybrid/uma-hybrid.php';
require_once __DIR__.'/uma-hybrid/captions162.php';
$portraitFilter=$filters[10];
check($filters[30]==='uma162_campaign_captions','integra leyendas después de autorizar campañas');
foreach ([1,2,12,13,25,28,34] as $id) $posts[$id]=(object)[
    'ID'=>$id,'post_type'=>'attachment','post_status'=>'inherit','post_parent'=>0,
    'post_title'=>'Oferta','post_password'=>'','post_excerpt'=>'',
];
$posts[34]->post_status='publish'; $posts[34]->post_type='page'; $posts[25]->post_parent=34;
$img[12]=wp_get_attachment_image_url(1,'large');
$img[13]=wp_get_attachment_image_url(2,'large');
$meta[2]['uma_campaign_link']='/empleos/';
$conf=['campaign_mode'=>'custom','mobile_images'=>'1,2,12,13,25','images'=>'28'];
$posts[1]->post_excerpt='Conflicting image';
$posts[2]->post_excerpt='Conflicting portrait';
$posts[25]->post_excerpt='<b>Oferta de hoy</b>'."\u{202e}";
$posts[25]->post_content='No publicar el contenido interno';
$posts[28]->post_excerpt=str_repeat('á',145);
$test = $portraitFilter($handler['callback'](),$handler,new Req());
$copy = $test->get_data();
$expected = $copy;
$expected['square'][2]['caption']='Oferta de hoy';
$expected['wide'][0]['caption']=str_repeat('á',120);
$apply = static fn($reply) => uma162_campaign_captions(clone $reply, $GLOBALS['handler'], new Req());
check($apply($test)->data===$expected,'leyendas públicas, sin duplicados ni otros datos, incluidos vertical y panorámico');
check($apply($apply($test))->data===$expected,'respeta leyendas ya emitidas');
check($apply($test)->headers===$test->headers,'conserva cabeceras');
$conf['mobile_images']='1,2,25';
$posts[1]->post_excerpt='Anuncio cuadrado';
$posts[2]->post_excerpt='Pide información';
$expected['square'][0]['caption']='Anuncio cuadrado';
$expected['square'][1]['caption']='Pide información';
check($apply($test)->data===$expected,'cuadradas y verticales públicas');
foreach ([$posts[1],$posts[34]] as $post) {
    $post->post_password='protected';
    check(!isset($apply($test)->data['square'][$post->ID===1?0:2]['caption']),'adjunto o publicación con contraseña');
    $post->post_password='';
}
$posts[1]->post_status='private';
check(!isset($apply($test)->data['square'][0]['caption']),'adjunto privado');
$posts[1]->post_status='inherit';
$meta[2]['_uma_campaign_end']='2001-01-01';
check(!isset($apply($test)->data['square'][1]['caption']),'campaña caducada');
unset($meta[2]['_uma_campaign_end']);
$meta[2]['uma_campaign_link']='/directorios/';
check(!isset($apply($test)->data['square'][1]['caption']),'destino cambiado');
$meta[2]['uma_campaign_link']='/empleos/';
$conf['mobile_images']='2,25';
check(!isset($apply($test)->data['square'][0]['caption']),'medio no seleccionado');
$conf['mobile_images']='1,2,25';
foreach (['https://external.test/uploads/1.jpg',home_url('/wp-content/uploads/1.jpg?key=secret'),home_url('/wp-content/uploads/../1.jpg')] as $src) {
    $bad=clone $test;
    $img[1]=$bad->data['square'][0]['image']=$src;
    check(!isset($apply($bad)->data['square'][0]['caption']),'URL de medio no autorizada');
}
unset($img[1]);
foreach ([new Req('POST'),new Req('GET','/wrong')] as $req) {
    check(uma162_campaign_captions(clone $test,$handler,$req)->data===$copy,'ruta o método ajeno');
}
check(uma162_campaign_captions(clone $test,['callback'=>'otro'],new Req())->data===$copy,'otro manejador');
check($apply(new WP_REST_Response($copy,403))->data===$copy,'respuesta de error');
$changedCampaigns=[];
uma162_caption_changed(1); uma162_caption_changed(99);
check($changedCampaigns===['campaigns'],'invalida solo campañas seleccionadas');
$conf['campaign_mode']='default';
check($apply($test)->data===$copy,'no modifica el modo predeterminado');
