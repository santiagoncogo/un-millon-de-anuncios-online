<?php
// Ejecutar exclusivamente en PHP CLI aislado con la carpeta del complemento.
if (PHP_SAPI !== 'cli' || defined('ABSPATH')) exit(9);
define('ABSPATH', __DIR__ . '/');
$hooks = $meta = $records = [];
$role = 'administrator';
$lock = true;
$fail = false;
$checks = 0;
function ok($v,$label) {
    global $checks;
    if (!$v) {fwrite(STDERR, 'FALLO · ' . $label . PHP_EOL); exit(1);}
    echo 'OK · ' . $label . PHP_EOL;
    $checks++;
}
class WP_Error {
    public $data;
    function __construct($code,$msg,$data) {$this->data=$data;}
}
class WP_REST_Response {
    public $data;
    function __construct($data){$this->data=$data;}
    function get_data(){return $this->data;}
    function get_status(){return 200;}
    function header($k,$v){}
}
class Req {
    public $method='POST', $action='approve';
    function get_param($key){return $this->action;}
    function get_method(){return $this->method;}
    function get_route(){return '/uma-flutter/v1/listings/12/edit';}
}
class QueryTest {
    public $query=['post_type'=>'mv_listing','post_status'=>'pending','posts_per_page'=>20,'has_password'=>false,'orderby'=>'ID'];
    public $vars=[];
    function set($k,$v){$this->vars[$k]=$v;}
}
class DBTest {
    public $posts='wp_posts', $postmeta='wp_postmeta', $released=0;
    function prepare($sql,...$args){return vsprintf($sql,$args);}
    function get_var($s){
        if (strpos($s,'RELEASE_LOCK')!==false) $this->released++;
        return (int)$GLOBALS['lock'];
    }
}
$wpdb=new DBTest;
function register_activation_hook($file,$cb){}
function get_option($k,$v=false){return $GLOBALS['options'][$k]??$v;}
class WP_Query {
    public $posts = [];
    function __construct($a){$this->posts=array_values($GLOBALS['records']);}
}
function add_action($k,$cb,$pr=10,$args=1){$GLOBALS['hooks'][$k]=$cb;}
function add_filter(...$args){add_action(...$args);}
function remove_action($k,$cb,$pr){unset($GLOBALS['hooks'][$k]);}
function remove_filter(...$args){remove_action(...$args);}
function current_user_can($perm,$id=0){
    return in_array($GLOBALS['role'],['administrator','editor'],true) && $id!==99;
}
function clean_post_cache($id){}
function is_wp_error($r){return $r instanceof WP_Error;}
function wp_strip_all_tags($s){return strip_tags($s);}
function get_current_blog_id(){return 1;}
function get_post($id){return $GLOBALS['records'][$id]??null;}
function get_post_status($id){return get_post($id)->post_status;}
function get_user_meta($id,$key,$one){return '';}
function post_type_exists($type){return $type!=='mv_paid_pub_request';}
function get_post_meta($id,$k,$one){return $GLOBALS['meta'][$id][$k]??'';}
function uma156_expired($id){return get_post_meta($id,'past',true);}
function uma156_listing($id){return !empty($GLOBALS['legacy'][$id])||get_post($id)->post_type==='mv_listing'||get_post_meta($id,'mv_is_marketplace',true)==='1';}
function uma156_revision($p){return $p->post_status.'-'.$p->ID;}
function wp_update_post($data,$err){
    if (!$GLOBALS['fail'])get_post($data['ID'])->post_status=$data['post_status'];
    return $data['ID'];
}
require __DIR__.'/uma-moderacion/uma-moderacion.php';
use function UMA\Revision2027\{a_revision,tramitar,comprobar,envolver};
$p=(object)['ID'=>12,'post_author'=>8,'post_type'=>'post','post_status'=>'draft','post_password'=>'','post_title'=>'Ejemplo','post_content'=>'Contenido'];
$records[12]=$p;
ok(!a_revision($p),'Entrada ordinaria excluida');
$meta[12]['mv_is_marketplace']='1';
foreach(['administrator','editor','subscriber',''] as $role) {
    ok(a_revision($p)===in_array($role,['administrator','editor'],true),'Permiso '.($role?:'sin sesión'));
}
$role='editor';
foreach(['mv_suspended','mv_archived','mv_rejected_at','mv_expired','past'] as $flag) {
    $meta[12][$flag]='1';
    ok(!a_revision($p),'Protección '.$flag);
    unset($meta[12][$flag]);
}
$p->post_password='reservado';
ok(!a_revision($p),'Protección de contenido restringido');
$p->post_password='';
$p->ID=99;$p->post_type='mv_listing';$records[99]=$p;
ok(!a_revision($p),'Sin permiso individual');
$p->ID=12;
ok(a_revision($p),'Anuncio nativo');
$lock=false;
ok(is_wp_error(tramitar(12,'draft-12')) && $p->post_status==='draft','Edición concurrente');
$lock=true;
ok(is_wp_error(tramitar(12,'antigua')) && $p->post_status==='draft','Revisión antigua');
$fail=true;
ok(is_wp_error(tramitar(12,'draft-12')) && $p->post_status==='draft','Cambio no aplicado');
$fail=false;
ok(tramitar(12,'draft-12')===true && $p->post_status==='pending','Borrador individual a pendiente');
ok(is_wp_error(tramitar(12,'draft-12')) && $p->post_status==='pending','Sin doble envío');
ok($wpdb->released===3,'Liberación de bloqueos');
$r=new Req();
$res=new WP_REST_Response(['id'=>12,'saved'=>true,'state'=>'publish']);
ok(is_wp_error(comprobar($res,[],$r)),'La base sigue pendiente');
$p->post_status='publish';
ok(comprobar($res,[],$r)===$res,'Publicación confirmada');
$res->data['state']='draft';
ok(is_wp_error(comprobar($res,[],$r)),'Respuesta incoherente');
$r->action='save';
ok(comprobar($res,[],$r)===$res,'Guardar permanece separado');
$r->action='approve';
$err=new WP_Error('denied','', ['status'=>403]);
ok(comprobar($err,[],$r)===$err,'Se conserva la denegación');
$r->method='GET';
$url='/uma-flutter/v1/moderation';
$guard=static function(){return false;};
$cb=static function($r){
    $q=new QueryTest();
    $GLOBALS['hooks']['pre_get_posts']($q);
    $otro=new QueryTest();
    $otro->query['post_status']='draft';
    $GLOBALS['hooks']['pre_get_posts']($otro);
    ok(empty($otro->vars),'Otra consulta queda intacta');
    return $q->vars;
};
$role='editor';$p->post_status='pending';$records=[12=>$p];
$old=clone $p;$old->ID=15;$old->post_type='post';$legacy[15]=true;$records[15]=$old;
$normal=clone $old;$normal->ID=16;$records[16]=$normal;
$bad=clone $p;$bad->ID=99;$records[99]=$bad;
foreach (['GET',['GET'],['GET'=>true]] as $m) {
    $routes=envolver([$url=>[['methods'=>$m,'callback'=>$cb,'permission_callback'=>$guard]]]);
    ok($routes[$url][0]['permission_callback']===$guard,'Se conserva la autenticación');
    $vars=$routes[$url][0]['callback']($r);
    ok($vars['post_type']===['mv_listing','post'] && $vars['mv_skip_rewrite'],'Cola mixta de moderación');
    ok($vars['post__in']===[12,15],'Solo anuncios autorizados, incluidos los heredados');
    ok(!isset($hooks['pre_get_posts']),'Filtro retirado');
}
$records=[16=>$normal];
$vars=$routes[$url][0]['callback']($r);
ok($vars['post__in']===[0],'Una cola vacía no revela otras entradas');
$role='subscriber';
$vars=$routes[$url][0]['callback']($r);
ok(!$vars,'Sin ampliación para suscriptores');
$role='editor';$records=[12=>$p];$p->post_status='draft';
$options['uma_android_private_trial']=['owner'=>8,'until'=>time()+60];
ok(!a_revision($p),'Se conserva el borrador de pruebas privado');
$options=[];$meta[12]['mv_rejected_at']='fecha';$p->post_status='publish';
$res->data['state']='publish';$r->method='POST';
ok(comprobar($res,[],$r)===$res,'No confundir un motivo histórico con un rechazo vigente');
echo 'Comprobaciones superadas · '.$checks.PHP_EOL;
