<?php
// El enrutador y la base se simulan en memoria. Los callbacks de UMA se cargan del código fuente.
if (PHP_SAPI !== 'cli' || defined('ABSPATH')) exit(1);
define('ABSPATH',__DIR__.'/');
define('WP_PLUGIN_DIR',dirname(__DIR__));
$hooks=$options=$routes=$meta=$posts=[];
$actor='editor'; $tests=0; $revert=false; $blocked=false; $writes=0;
function test($pass,$label) {
    if(!$pass)throw new RuntimeException($label);
    ++$GLOBALS['tests'];
}
function register_activation_hook($name,$cb){$GLOBALS['activate']=$cb;}
function wp_die($msg){throw new Exception($msg);}
function get_file_data($file,$h){
    preg_match('/Version:\s*([0-9.]+)/',file_get_contents($file),$m);return ['version'=>$m[1]??''];
}
function get_option($key,$default=false){return $GLOBALS['options'][$key]??$default;}
function add_option($key,$data,$unused,$autoload){if($GLOBALS['blocked']||$autoload!==false)return false;$GLOBALS['options'][$key]=$data;return true;}
function add_action($name,$cb,$priority=10,$args=1){$GLOBALS['hooks'][$name][$priority][]=$cb;}
function add_filter(...$args){add_action(...$args);}
function remove_action($name,$cb,$priority){
    foreach(($GLOBALS['hooks'][$name][$priority]??[]) as $i=>$test)if($test===$cb)unset($GLOBALS['hooks'][$name][$priority][$i]);
}
function remove_filter(...$args){remove_action(...$args);}
function do_action($name,...$args){foreach(($GLOBALS['hooks'][$name]??[]) as $items)foreach($items as $cb)$cb(...$args);}
function apply_filters($name,$v,...$args){foreach(($GLOBALS['hooks'][$name]??[]) as $items)foreach($items as $cb)$v=$cb($v,...$args);return $v;}
function register_rest_route($ns,$suffix,$cb){$GLOBALS['routes']['/'.$ns.$suffix][]=$cb;}
function get_current_user_id(){return $GLOBALS['actor']?2:0;}
function get_current_blog_id(){return 1;}
function get_the_author_meta(...$args){return 'Prueba';}
function current_user_can($cap,$id=0){return in_array($GLOBALS['actor'],['editor','administrator'],true)&&$id!==9;}
function uma_windows_bearer_permission($r){return get_current_user_id()?true:new WP_Error('access','',['status'=>401]);}
function uma_windows_as_user($r,$cb){return $cb();}
function get_post($id){return $GLOBALS['posts'][$id]??null;}
function get_post_status($id){return get_post($id)->post_status;}
function clean_post_cache($id){}
function get_user_meta($id,$key,$one){return '';}
function post_type_exists($type){return $type!=='mv_paid_pub_request';}
function get_post_meta($id,$key,$one){return $GLOBALS['meta'][$id][$key]??'';}
function update_post_meta($id,$key,$v){$GLOBALS['meta'][$id][$key]=$v;}
function get_post_type_object($t){return (object)['cap'=>(object)['publish_posts'=>'publish_posts']];}
function wp_revisions_enabled($post){return false;}
function wp_slash($v){return $v;}
function wp_json_encode($v){return json_encode($v);}
function wp_strip_all_tags($v){return strip_tags($v);}
function has_blocks($post){return false;}
function sanitize_text_field($v){return trim(strip_tags($v));}
function sanitize_textarea_field($v){return trim(strip_tags($v));}
function wp_update_post($arr,$error) {
    if(apply_filters('wp_insert_post_empty_content',false,$arr))return new WP_Error('denied','',['status'=>400]);
    ++$GLOBALS['writes'];
    $p=get_post($arr['ID']);
    foreach($arr as $field=>$v)$p->$field=$v;
    if($GLOBALS['revert'])$p->post_status='draft';
    return $p->ID;
}
class DB {function prepare($q,$k){return $q;} function get_var($sql){return 1;}}
$wpdb=new DB();
class WP_Error {function __construct(public $code,public $message,public $data){}}
function is_wp_error($x){return $x instanceof WP_Error;}
class WP_REST_Response{
    function __construct(public $data){}
    function get_data(){return $this->data;}
    function get_status(){return 200;}
    function header($key,$value){}
}
function uma153_response($data){return new WP_REST_Response($data);}
class Request extends ArrayObject {
    function __construct(public $verb,public $url,public $id,$args){parent::__construct($args);}
    function get_method(){return $this->verb;}
    function get_route(){return $this->url;}
    function get_param($k){return $this[$k]??null;}
    function get_url_params(){return ['id'=>$this->id];}
}
class WP_Query{
    public $posts=[], $vars=[], $max_num_pages=0;
    function set($k,$v){$this->vars[$k]=$v;}
    function __construct(public $query){
        $this->vars=$query; do_action('pre_get_posts',$this); $v=$this->vars;
        $items=array_values(array_filter($GLOBALS['posts'],static function($p)use($v){
            return $p->post_status===$v['post_status'] && in_array($p->post_type,(array)$v['post_type'],true)
               && $p->post_password==='' && (!isset($v['post__in'])||in_array($p->ID,$v['post__in'],true));
        }));
        $n=$v['posts_per_page']; $this->max_num_pages=ceil(count($items)/$n);
        $this->posts=array_slice($items,($v['paged']-1)*$n,$n);
    }
}
function call_route($id,$args=[],$verb='GET'){
    $path='/uma-flutter/v1/'.($id?'listings/'.$id.'/edit':'moderation');
    foreach(apply_filters('rest_endpoints',$GLOBALS['routes']) as $key=>$handlers) {
        if (!preg_match('~^'.$key.'$~D',$path)) continue;
        $cb=$handlers[0]; $r=new Request($verb,$path,$id,$args);
        $ok=$cb['permission_callback']($r);
        if($ok!==true)return $ok;
        return apply_filters('rest_request_after_callbacks',$cb['callback']($r),$cb,$r);
    }
    throw new RuntimeException('Ruta ausente');
}
function send_approval($id,$rev=null){
    $p=get_post($id);
    return call_route($id,['intent'=>'approve','title'=>$p->post_title,'content'=>$p->post_content,'revision'=>$rev??uma156_revision($p)],'POST');
}
function list_ids($page=1){return array_column(call_route(0,['page'=>$page])->data['items'],'id');}
require WP_PLUGIN_DIR.'/uma-flutter-2027/extensions.php';
require __DIR__.'/uma-moderacion/uma-moderacion.php';
do_action('rest_api_init');
for($i=1;$i<=148;$i++){
    $posts[$i]=(object)['ID'=>$i,'post_author'=>3,'post_title'=>'Prueba '.$i,'post_content'=>'Contenido',
        'post_password'=>'','post_type'=>($i>=109?'mv_listing':'post'),'post_modified_gmt'=>'2026-01-01 00:00:00','post_status'=>'pending'];
}
foreach([1,9,14,15] as $i)$meta[$i]['mv_is_marketplace']='1';
$posts[14]->post_status='draft';$posts[15]->post_password='protegido';
test(!in_array(1,list_ids(),true),'La consulta sin la corrección no recupera entradas de catálogo');
$blocked=true; $refused=false;
try{($GLOBALS['activate'])();}catch(Exception $e){$refused=true;}
test($refused && !$options,'Sin respaldo no se activa');
$blocked=false; ($GLOBALS['activate'])();
test(count($options)===1 && reset($options)['archivo']===file_get_contents(WP_PLUGIN_DIR.'/uma-flutter-2027/extensions.php'),'Copia idéntica');
do_action('wp_loaded');
$actor='';test(call_route(0,['page'=>1])->data['status']===401,'Falta identificación');
$actor='subscriber';test(call_route(0,['page'=>1])->data['status']===403,'Usuario sin rol');
foreach(['administrator','editor'] as $actor){
    $posts[1]->post_status='pending';
    $expected=array_merge([1],range(109,148));
    test(array_merge(list_ids(),list_ids(2),list_ids(3))===$expected,'Tres páginas sin duplicados, sin entradas ordinarias ni protegidas');
    test(call_route(1)->data['can_publish']===true,'El botón de aprobación está habilitado');
    test(send_approval(1,'antigua')->data['status']===409,'Se respeta la versión');
    test(send_approval(14)->data['status']===403,'No aprobar un borrador');
    test(send_approval(9)->data['status']===403,'No aprobar sin capacidad individual');
    test(send_approval(2)->data['status']===403,'No aprobar una entrada normal');
    foreach(['mv_suspended','mv_expired','mv_archived'] as $flag) {
        $meta[1][$flag]='1'; $prev=$writes;
        test(send_approval(1)->data['status']===412 && $writes===$prev,'Bloqueo antes de modificar el anuncio');
        unset($meta[1][$flag]);
    }
    $revert=true;
    test(send_approval(1)->data['status']===412 && get_post_status(1)==='draft','No informar éxito al volver a borrador');
    $revert=false;$posts[1]->post_status='pending';
    $r=send_approval(1);
    test($r->data['state']==='publish' && $r->data['saved']===true && get_post_status(1)==='publish','Pendiente a publicado');
    test(!in_array(1,list_ids(),true),'Salida de la cola');
    test(send_approval(1)->data['status']===403,'Evitar una segunda aprobación');
    $posts[109]->post_status='pending';
    test(send_approval(109)->data['state']==='publish','También se publica un anuncio nativo');
    $posts[109]->post_status='pending';
}
echo "Integración con el código original y dobles · $tests comprobaciones superadas\n";
