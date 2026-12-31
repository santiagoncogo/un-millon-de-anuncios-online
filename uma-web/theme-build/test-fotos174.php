<?php
/** Stand-alone API fixtures, without WordPress writes or network access. */
if(PHP_SAPI!=='cli')exit;
define('ABSPATH',__DIR__.'/');
use function UMA\Fotos174\{attachment,filter_response,positive,state};
use const UMA\Fotos174\{RECORD,POLICY};
function check174($ok,$name){if(!$ok)throw new RuntimeException($name);$GLOBALS['n']++;}
function add_action(...$a){}
function add_filter(...$a){}
function do_action(...$a){}
function update_meta_cache(...$a){}
function get_option($key,$default){return $GLOBALS['options'][$key]??$default;}
function get_post($id){return $GLOBALS['posts'][$id]??null;}
function get_post_meta($id,$key,$single){return $GLOBALS['meta'][$id][$key]??'';}
function metadata_exists($type,$id,$key){return array_key_exists($key,$GLOBALS['meta'][$id]??[]);}
function get_post_thumbnail_id($id){return 12;}
function is_post_publicly_viewable($id){return true;}
function wp_get_attachment_url($id){return home_url('/uploads/'.$id.'.png');}
function home_url($path){return 'https://uma.invalid'.$path;}
function wp_get_attachment_metadata($id,$unused){return ['sizes'=>['thumb'=>['file'=>$id.'-150x150.png']]];}
function wp_json_encode($obj){return json_encode($obj);}
class WP_REST_Response{
    function __construct(public $data,public $status=200,public $headers=[]){}
    function get_data(){return $this->data;}
    function set_data($body){$this->data=$body;}
    function get_status(){return $this->status;}
    function header($key,$value){$this->headers[$key]=$value;}
}
class Request174{
    function __construct(public $route,public $method){}
    function get_route(){return $this->route;}
    function get_method(){return $this->method;}
}
require __DIR__.'/uma-flutter-2027-theme/fotos174.php';
$n=0;
$posts=[1=>(object)['post_type'=>'post','post_status'=>'publish','post_password'=>'','post_author'=>1]];
foreach([12,13,14] as $id)$posts[$id]=(object)['post_type'=>'attachment','post_status'=>'inherit','post_parent'=>1,
    'post_password'=>'','post_mime_type'=>'image/png','post_modified_gmt'=>'2026-01-01 13:45:32'];
$meta=[1=>['mv_is_marketplace'=>'1','mv_gallery_ids'=>['13',['id'=>14]]]];
$images=[];
foreach([12,13,14] as $id)$images[$id]=['id'=>$id,'url'=>home_url('/uploads/'.$id.'-150x150.png')];
$item=['id'=>1,'status'=>'publish','images'=>array_values($images),'price'=>5000];
function response174($item,$route='/uma/v1/listings/1',$method='GET',$status=200){
    $data=$route==='/uma/v1/listings'?['items'=>[$item],'pagination'=>['total'=>1]]:$item;
    return filter_response(new WP_REST_Response(['success'=>true,'data'=>$data],$status),null,new Request174($route,$method));
}
function images174($item){return response174($item)->data['data']['images'];}
function decision174($id,$state){
    $a=attachment(1,$id);
    return ['state'=>$state,'stamp'=>$a['stamp'],'urls'=>array_map(static fn($u)=>hash('sha256',$u),$a['urls'])];
}
foreach(['01',0,-1,'1x',[],true,'12.3'] as $id)check174(positive($id)===0,'Identificador no válido');
check174(images174($item)===$item['images'],'Compatibilidad heredada');
foreach(['pending','rejected','draft','private'] as $value){
    $copy=$item;$copy['images'][0]['moderation_status']=$value;
    check174(array_column(images174($copy),'id')===[13,14],'La fuente sigue teniendo prioridad');
}
foreach([['state'=>'pending'],['blocked'=>'YES'],['hidden'=>'on'],['removed'=>true]] as $restriction){
    $copy=$item;$copy['images'][]=$restriction+$images[12];
    check174(array_column(images174($copy),'id')===[13,14],'Bloquear duplicados del original en revisión');
}
$meta[1][RECORD]=[12=>decision174(12,'approved'),13=>decision174(13,'pending')];
$detail=response174($item);
$feed=response174($item,'/uma/v1/listings');
check174($feed->data['data']['items'][0]===$detail->data['data'],'Misma visibilidad en ficha y lista');
check174($feed->data['data']['pagination']===['total'=>1]&&$detail->data['data']['price']===5000,'Conservar campos de negocio');
check174(str_contains($detail->headers['Cache-Control'],'no-store'),'No reutilizar respuesta moderada');
check174(array_column(images174($item),'id')===[12,14],'Ocultar revisión');
$meta[1][RECORD][13]=decision174(13,'rejected');
check174(array_column(images174($item),'id')===[12,14],'Ocultar rechazo');
$copy=$item;unset($copy['images'][1]['id']);
check174(count(images174($copy))===2,'Ocultar miniatura sin identificador');
$copy=$item;$copy['images'][1]['id']=44;
check174(count(images174($copy))===2,'No recuperar una URL rechazada por otro adjunto');
$options[POLICY]='1';
check174(array_column(images174($item),'id')===[12]&&images174($item)[0]['moderation_status']==='approved','Solo la aprobada');
check174(response174($item)->data['data']['image_approval_required']===true,'Indicador de política');
$copy=$item;$copy['images'][2]['moderation_status']='approved';
check174(array_column(images174($copy),'id')===[12],'La respuesta de origen no concede permisos');
foreach(['url','full_url','original_url','full'] as $key){
    $copy=$item;$copy['images'][0][$key]=home_url('/uploads/otra.png');
    check174(images174($copy)===[],'Vinculación a '.$key);
}
$copy=$item;$copy['images'][0]['sizes']=['full'=>['url'=>home_url('/otra.png')]];
check174(images174($copy)===[],'Rechazar una segunda URL no autorizada');
$copy=$item;$copy['images'][0]['visible']=false;
check174(images174($copy)===[],'Aprobar no activa fotos ocultas');
$copy=$item;$copy['status']='pending';
check174(images174($copy)===[],'Anuncio pendiente');
check174(response174($item,'/uma/v1/listings/2')->data['data']['images']===[],'Detalle incoherente');
foreach(['post_password'=>'hidden','post_status'=>'draft'] as $key=>$value){
    $old=$posts[1]->$key;$posts[1]->$key=$value;
    check174(images174($item)===[],'No autorizado '.$key);
    $posts[1]->$key=$old;
}
foreach(['post_parent'=>99,'post_password'=>'pw','post_status'=>'trash','post_modified_gmt'=>'2026-03-01 08:00:00'] as $key=>$value){
    $old=$posts[12]->$key;$posts[12]->$key=$value;
    check174(images174($item)===[],'Invalidar adjunto '.$key);
    $posts[12]->$key=$old;
}
foreach(['mv_suspended','mv_expired','mv_archived','mv_paid_request_pending'] as $flag){
    $meta[1][$flag]=1;check174(images174($item)===[],'Bloqueo '.$flag);unset($meta[1][$flag]);
}
check174(response174($item,'/uma/v1/listings/1','POST')->data['data']===$item,'No cambiar escrituras');
check174(response174($item,'/uma/v1/listings/1','GET',403)->data['data']===$item,'No cambiar respuestas de error');
check174(response174($item,'/uma-flutter/v1/moderation')->data['data']===$item,'Cola privada independiente');
check174(response174($item,'/uma/v1/listings/1','HEAD')->data['data']['images']===images174($item),'Cabeceras y GET coherentes');
$copy=$item+['image'=>'exterior','gallery'=>['externa'],'thumbnail_url'=>'externa','photos'=>['externa']];
$trimmed=response174($copy)->data['data'];
check174(!array_intersect(['image','gallery','thumbnail_url','photos'],array_keys($trimmed)),'Sin portadas alternativas no revisadas');
unset($options[POLICY],$meta[1][RECORD]);
foreach(['mv_suspended','mv_archived','mv_expired','mv_requires_payment','mv_paid_request_pending'] as $key){
    $meta[1][$key]='1';check174(images174($item)===[],'Bloqueo en modo heredado '.$key);unset($meta[1][$key]);
}
foreach([['visible'=>false],['approval'=>false,'review_status'=>'pending'],['mv_suspended'=>true]] as $flags)
    check174(images174($item+$flags)===[],'Respetar visibilidad del anuncio');
$copy=$item+['image_approval_required'=>true,'featured_image'=>'foto'];
check174(images174($copy)===[]&&!isset(response174($copy)->data['data']['featured_image']),'Política estricta del servicio anterior');
$meta[1][RECORD]='malformed';
check174(images174($item)===[],'No confiar en metadatos dañados');
echo "Fotos del carrusel · $n pruebas correctas\n";
