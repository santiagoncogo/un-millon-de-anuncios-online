<?php
/** Only for a disposable, network-isolated WordPress fixture. Never register as a plugin. */
if(PHP_SAPI!=='cli'||!defined('ABSPATH')||!defined('UMA175_DISPOSABLE')||UMA175_DISPOSABLE!==true||
   !defined('WP_HTTP_BLOCK_EXTERNAL')||!WP_HTTP_BLOCK_EXTERNAL||!defined('DISABLE_WP_CRON')||!DISABLE_WP_CRON||
   !in_array(wp_parse_url(home_url(),PHP_URL_HOST),['127.0.0.1','localhost','uma.invalid'],true)||
   !function_exists('UMA\Permisos175\rights')||function_exists('uma_windows_as_user'))exit(10);
$n=0;
function test175($ok,$label){
    if(!$ok)throw new RuntimeException("FALLO · $label");
    ++$GLOBALS['n'];
}
if(!function_exists("uma_windows_as_user")){
function uma_windows_bearer_permission($r){return get_current_user_id()?true:new WP_Error('denied','',['status'=>401]);}
function uma_windows_as_user($r,$fn){return $fn();}
}
class UMA_Studio_Downloads131{
    static $permit=true;
    static function staff($user){return self::$permit;}
    static function reader(){return wp_get_current_user();}
}
require_once WP_PLUGIN_DIR.'/uma-flutter-2027/uma-flutter-2027.php';
require_once WP_PLUGIN_DIR.'/uma-moderacion/uma-moderacion.php';
test175(UMA\Revision2027\respaldo(),'fuente del complemento verificada');
UMA\Revision2027\iniciar();
test175(has_filter('rest_endpoints','UMA\Revision2027\envolver')===100,'moderación activa');
register_post_type('mv_listing',['public'=>true,'capability_type'=>'post','map_meta_cap'=>true]);
$tag=substr(wp_generate_uuid4(),0,8);
// Permit reruns in a single disposable fixture without mixing older records into this run.
add_action('pre_get_posts',static function($query){
    if($query->get('mv_skip_rewrite')&&$query->get('posts_per_page')===100)
        $query->set('post__in',$GLOBALS['local_ads']??[0]);
});
function actor175($role,$caps=[]){
    $id=wp_insert_user(['role'=>$role,'user_login'=>'qa-'.$role.'-'.$GLOBALS['tag'].'-'.wp_rand(10,999),'user_pass'=>wp_generate_password(40)]);
    test175(!is_wp_error($id),'crear cuenta ficticia');
    $account=get_userdata($id);
    foreach($caps as $cap)$account->add_cap($cap);
    return $id;
}
function ad175($owner,$status='pending',$type='post',$market=true){
    $id=wp_insert_post(['post_type'=>$type,'post_author'=>$owner,'post_status'=>$status,
        'post_title'=>'Prueba local '.$GLOBALS['tag'],'post_content'=>'Descripción de prueba.'],true);
    if(!$id||is_wp_error($id))throw new RuntimeException('No se creó la ficha de prueba');
    if($market)update_post_meta($id,'mv_is_marketplace','1');
    $GLOBALS['local_ads'][]=$id;
    return $id;
}
function call175($path,$expected=200,$body=null,$params=[],$prefix='uma-flutter'){
    $r=new WP_REST_Request($body===null?'GET':'POST',"/$prefix/v1/$path");
    if($body!==null){$r->set_header('Content-Type','application/json');$r->set_body(wp_json_encode($body));}
    $r->set_query_params($params);
    $out=rest_do_request($r);
    test175($out->get_status()===$expected,$path.' '.($body['intent']??'').' HTTP '.$out->get_status().' esperado '.$expected);
    if($expected===200)test175(str_contains($out->get_headers()['Cache-Control']??'','no-store'),'respuesta privada');
    return $out->get_data();
}
function edit175($id,$expected=200){return call175("listings/$id/edit",$expected);}
function action175($d,$intent,$expected=200){
    $payload=['intent'=>$intent,'revision'=>$d['revision']];
    if(in_array($intent,['save','approve'],true))$payload+=['title'=>$d['title'],'content'=>$d['content']];
    return call175('listings/'.$d['id'].'/edit',$expected,$payload);
}
function items175($state){return array_column(call175('moderation',200,null,['state'=>$state])['items'],'id');}
// Only this fixture supplies the external submission and Studio services.
add_action('rest_api_init',static function(){
    register_rest_route('uma-windows/v1','/submissions/(?P<uuid>[a-f0-9-]+)',[
        'methods'=>['GET','POST'],'permission_callback'=>'uma_windows_bearer_permission','callback'=>static function($r){
            ++$GLOBALS['receipt_calls'];
            $id=$GLOBALS['receipt_id']??ad175(get_current_user_id(),'publish');
            return new WP_REST_Response(['state'=>'received','post_id'=>$id]);
        },
    ]);
});
$receipt_calls=0;$caps=['upload_files','edit_posts','edit_listings','edit_anuncios'];
$a=actor175('subscriber',$caps);$b=actor175('subscriber',$caps);$editor=actor175('editor');$admin=actor175('administrator');
$submissions='submissions/'.wp_generate_uuid4();
wp_set_current_user(0);call175('moderation',401);call175($submissions,401,[],[],'uma-windows');
foreach([$a,$editor,$admin] as $uid){
    wp_set_current_user($uid);
    $p=call175('account/profile');
    test175($p['owner']===$uid&&$p['moderate']===($uid!==$a)&&$p['studio']===($uid!==$a)&&$p['can_manage']===($uid===$admin),'capacidades por identidad');
    $_SERVER['HTTPS']='on';
    test175((bool)UMA\Descargas171\authorized()===($uid!==$a),'Studio y HTTPS');
    test175((bool)UMA\Descargas171\authorized(true)===($uid!==$a),'descarga clásica y HTTPS');
    $manifest=[['app'=>'studio','availability'=>'private','package'=>'online.uma.studio','platform'=>'android']];
    test175((bool)UMA\Centro168\visible_versions($manifest)===($uid!==$a),'control por perfil del manifiesto mixto');
    $_SERVER['HTTPS']='off';
    test175(!UMA\Descargas171\authorized(true),'sin información de equipo en HTTP');
    UMA_Studio_Downloads131::$permit=false;
    test175(!call175('account/profile')['studio'],'veto del puente');
    UMA_Studio_Downloads131::$permit=true;
    $d=call175($submissions,200,['title'=>'Anuncio propio'],[],'uma-windows');
    test175((int)get_post_field('post_author',$d['post_id'])===$uid&&$d['listing_state']===($uid===$a?'pending':'publish'),'publicar con cuenta propia');
    $before=$receipt_calls;
    foreach(['owner','post_status','user_id','post_author','role','meta_input'] as $key)call175($submissions,422,[$key=>$b],[],'uma-windows');
    test175($before===$receipt_calls,'no invocar el puente con campos reservados');
    $receipt_id=ad175($b);
    call175($submissions,403,null,[],'uma-windows');unset($receipt_id);
    update_user_meta($uid,'mv_marketplace_manual_blocked','1');
    $p=call175('account/profile');
    call175('account/profile',403,['name'=>'Bloqueado']);
    test175(!$p['moderate']&&!$p['studio']&&!$p['can_manage']&&!$p['edit'],'bloqueo de identidad');
    call175($submissions,403,['title'=>'Anuncio bloqueado'],[],'uma-windows');call175('moderation',403);
    delete_user_meta($uid,'mv_marketplace_manual_blocked');
}
foreach(['post','mv_listing'] as $type){
    wp_set_current_user($admin);
    $id=ad175($a,'pending',$type);$ordinary=ad175($a,'pending','post',false);
    $draft=ad175($a,'draft',$type);
    wp_set_current_user($b);edit175($id,403);call175("listings/$id/trash",403,[]);
    wp_set_current_user($a);call175('moderation',403);
    $d=edit175($id);test175(!$d['can_publish']&&!$d['can_suspend']&&!$d['can_pending'],'sin autoaprobación');
    call175("listings/$id/edit",422,['post_author'=>$b,'intent'=>'save','revision'=>$d['revision']]);
    action175($d,'save');foreach(['approve','suspend','pending','reactivate'] as $action)action175($d,$action,403);
    wp_set_current_user($editor);$pending=items175('pending');
    test175(in_array($id,$pending,true)&&!in_array($ordinary,$pending,true),'filtrar anuncios editoriales');
    edit175($ordinary,403);call175('moderation',403,null,['state'=>'suspended']);
    $d=edit175($id);test175($d['can_publish']&&!$d['can_suspend'],'editor puede aprobar');
    action175($d,'suspend',403);
    $user=get_userdata($editor);$user->add_cap('publish_posts',false);wp_set_current_user(0);wp_set_current_user($editor);
    test175(!edit175($id)['can_publish'],'capacidad revocada');
    action175($d,'approve',403);$user->remove_cap('publish_posts');wp_set_current_user(0);wp_set_current_user($editor);
    $published=action175($d,'approve');test175($published['state']==='publish','aprobación confirmada');
    wp_set_current_user($admin);
    test175(in_array($id,items175('publish'),true),'cola publicada');
    $published=edit175($id);$pending=action175($published,'pending');
    test175($pending['state']==='pending'&&get_post_status($id)==='pending','pasar a pendientes');
    action175($published,'suspend',409);
    $suspended=action175($pending,'suspend');
    test175($suspended['state']==='suspended'&&$suspended['can_reactivate']&&get_post_status($id)==='draft'&&
        in_array($id,items175('suspended'),true)&&!in_array($id,items175('draft'),true),'suspensión sin publicación');
    $stale=['id'=>$id,'status'=>'publish','title'=>'Título','images'=>[]];
    $request=new WP_REST_Request('GET','/uma/v1/listings/'.$id);
    $response=UMA\Permisos175\public_guard(new WP_REST_Response(['data'=>$stale]),null,$request);
    test175($response->get_status()===404&&!isset($response->get_data()['data']),'retiro de ficha pública obsoleta');
    $request=new WP_REST_Request('GET','/uma/v1/listings');
    $response=UMA\Permisos175\public_guard(new WP_REST_Response(['data'=>['items'=>[$stale]]]),null,$request);
    test175($response->get_data()['data']['items']===[],'retiro del catálogo obsoleto');
    test175(is_wp_error(wp_update_post(['ID'=>$id,'post_status'=>'publish'],true)),'edición clásica protegida');
    wp_set_current_user($a);
    test175(is_wp_error(wp_update_post(['ID'=>$id,'post_title'=>'Cambio no autorizado'],true)),'propietario no modifica una suspensión');
    test175(wp_trash_post($id)===false,'la papelera no evita la suspensión');
    test175(!edit175($id)['can_edit'],'editor de solo lectura');
    $row=array_values(array_filter(call175('account/dashboard')['items'],static fn($it)=>$it['id']===$id))[0];
    test175($row['state']==='suspended'&&!$row['edit']&&!$row['trash'],'solo lectura propietario');
    action175($suspended,'save',412);action175($suspended,'reactivate',403);
    wp_set_current_user($admin);
    update_post_meta($id,'mv_expired','1');action175($suspended,'reactivate',412);delete_post_meta($id,'mv_expired');
    $reactivated=action175($suspended,'reactivate');
    test175($reactivated['can_publish']&&$reactivated['state']==='pending'&&!get_post_meta($id,'mv_suspended',true),'reactivar para revisión');
    action175($suspended,'reactivate',409);
    action175($pending,'approve',409);
    $fresh=action175($reactivated,'save');
    test175($fresh['can_publish']&&$fresh['revision']===edit175($id)['revision'],'guardar tras reactivar sin perder revisión');
    $reactivated=$fresh;
    test175(count(get_post_meta($id,'_uma175_moderation',true))===3,'historial');
    foreach(['mv_requires_payment','mv_archived','mv_expired','mv_paid_request_pending','mv_suspended'] as $flag){
        update_post_meta($id,$flag,'1');
        test175(!edit175($id)['can_publish'],'bloqueo comercial o externo');
        action175($reactivated,'approve',412);delete_post_meta($id,$flag);
    }
    test175(action175($reactivated,'approve')['state']==='publish','aprobación final tras reactivación');
    update_post_meta($draft,'mv_suspended','1');
    $foreign=edit175($draft);test175(!$foreign['can_reactivate'],'bloqueo externo sin permiso');
    action175($foreign,'reactivate',412);
    delete_post_meta($draft,'mv_suspended');
    $sent=action175(edit175($draft),'pending');
    test175($sent['state']==='pending','enviar borrador a revisión');
    wp_update_post(['ID'=>$draft,'post_author'=>$b]);
    action175($sent,'suspend',409);
    wp_set_current_user($a);edit175($draft,403);
}
wp_set_current_user($admin);call175('moderation',422,null,['state'=>'private']);call175('moderation',422,null,['page'=>'-1']);
ob_start();UMA\Permisos175\page();$html=ob_get_clean();
test175(str_contains($html,'uma175_listing')&&str_contains($html,'name="_wpnonce"')&&str_contains($html,'Pendientes'),'panel y formularios protegidos');
// An old Marketplace cache can retain withdrawn ads after an editorial transition.
$seed=[];
for($i=0;$i<7;$i++)$seed[]=['id'=>ad175($a,'publish'),'status'=>'publish','title'=>'Tarjeta '.$i,'images'=>[]];
$remoteCalls=0;$broken=false;
register_rest_route('uma/v1','/listings',[
    'methods'=>'GET','permission_callback'=>'__return_true','callback'=>static function($r)use(&$seed,&$remoteCalls,&$broken){
        ++$remoteCalls;
        if($r['scope']!=='qa')return new WP_Error('invalid','',['status'=>403]);
        $size=(int)$r['per_page'];$n=(int)$r['page'];$total=count($seed);
        if($broken&&$n===2)$total++;
        $part=array_slice($seed,($n-1)*$size,$size);
        return new WP_REST_Response(['success'=>true,'data'=>['items'=>$part,'pagination'=>[
            'total'=>$total,'page'=>$n,'has_next'=>$n*$size<$total,'per_page'=>$size,'total_pages'=>(int)ceil($total/$size),
        ]]]);
    }
],true);
function filtered175($page,$expected=200){
    $r=new WP_REST_Request('GET','/uma/v1/listings');
    $r->set_query_params(['page'=>$page,'per_page'=>2,'scope'=>'qa']);
    $out=UMA\Permisos175\public_guard(rest_do_request($r),null,$r);
    test175($out->get_status()===$expected,'estado del catálogo paginado');
    return $out->get_data()['data']??null;
}
function pages175($expected){
    $ids=[];$count=count($expected);$pages=max(1,(int)ceil($count/2));
    for($n=1;$n<=$pages;$n++){
        $part=filtered175($n);$pg=$part['pagination'];
        test175($pg['page']===$n&&$pg['total']===$count&&$pg['has_next']===($n<$pages),'total estable y siguiente página');
        test175($pg['total_pages']===(int)ceil($count/2)&&(!$pg['has_next']||count($part['items'])===2),'sin páginas vacías intermedias');
        $ids=array_merge($ids,array_column($part['items'],'id'));
    }
    test175($ids===$expected,'sin pérdidas, duplicados ni anuncios retirados');
}
$all=array_column($seed,'id');
pages175($all);
wp_update_post(['ID'=>$all[2],'post_status'=>'pending']);
pages175([$all[0],$all[1],$all[3],$all[4],$all[5],$all[6]]);
wp_update_post(['ID'=>$all[3],'post_status'=>'draft']);
pages175([$all[0],$all[1],$all[4],$all[5],$all[6]]);
$broken=true;test175(filtered175(1,503)===null,'rechazar un total remoto incoherente');$broken=false;
foreach($all as $id)update_post_meta($id,'mv_suspended','1');
pages175([]);
echo "WordPress · $n comprobaciones correctas\n";
