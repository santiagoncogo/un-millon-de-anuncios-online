<?php
if(PHP_SAPI!=='cli')exit;
require __DIR__.'/fake-wp.php';
require $argv[1].'/uma-flutter-2027.php';
do_action('rest_api_init');
$n=0;$fail=0;
function check($condition,$label){global $n,$fail;$n++;if(!$condition)$fail++; echo ($condition?'OK':'FALLO')." $label\n";}
function status($r){return $r instanceof WP_Error?$r->data['status']:$r->status;}
function keyv4($i){return '12345678-1234-4000-8000-'.sprintf('%012d',$i);}
function req($path,$fields=[],$method='POST',$files=[],$json=true){
 global $routes;
 foreach($routes as $name=>$route){
 if(preg_match('~^'.$name.'$~D','uma-flutter/v1'.$path,$params)){
 if(!in_array($method,preg_split('/\s*,\s*/',implode(',',(array)$route['methods']))))throw new Exception("Método $path");
 $q=new Req($method,$fields,array_intersect_key($params,['id'=>true]),$files,$json);$guard=($route['permission_callback'])($q);
 if($guard!==true)return $guard;
 return ($route['callback'])($q);
 }}
 throw new Exception("Ruta $path");
}
$uid=0;
foreach(['/jobs/profile','/jobs/submit','/account/profile','/transport/request','/transport/register','/transport/availability','/directories/create','/listings/1/edit','/listings/1/trash','/community/submit'] as $path){
 check(in_array(status(req($path)),[401,403],true),"Permiso anónimo denegado (adaptador) $path");
}
$uid=10;
$posts[1]=new WP_Post(1,'mv_listing',10,'Inicial','Texto','publish');
$posts[2]=new WP_Post(2,'mv_listing',11,'Otro','Texto','pending');
$posts[3]=new WP_Post(3,'mv_listing',10,'Artículo','<b>Texto</b>','publish');
$posts[4]=new WP_Post(4,'uma_transport',10,'Toyota 500 XAF','Taxi','publish');
$posts[5]=new WP_Post(5,'uma_transport',11,'Otro taxi','Taxi','publish');
$api='/account/profile';
$p=req($api,[],'GET');
check($p->data['owner']===10&&$p->headers['Cache-Control']==='private, no-store','Perfil propio y caché privada');
$b=['revision'=>$p->data['revision'],'name'=>'Prueba dos','city'=>'Malabo'];
check(status(req($api,$b+['owner'=>11]))===422,'Perfil descarta campos de identidad extra');
check(status(req($api,['name'=>'A']+$b))===422,'Perfil rechaza nombre demasiado corto');
$wpdb->busy=true;check(status(req($api,$b))===409,'Perfil rechaza guardado concurrente');$wpdb->busy=false;
$r=req($api,$b);
check($r->data['name']==='Prueba dos'&&$r->data['city']==='Malabo'&&$r->data['revision']!==$b['revision'],'Perfil cambia la revisión tras actualizarse');
check(status(req($api,$b))===409,'Perfil evita sobrescribir una revisión nueva');
$api='/jobs/profile';$j=req($api,[],'GET')->data['profile'];
check(!array_diff(['profession','specialty','experience','availability','mode','city','bio','public','revision'],array_keys($j))&&$j['public']==='0','Talento privado de inicio con claves para el cliente');
$r=req($api,['profession'=>'Diseño','public'=>'1','bio'=>'Ejemplo']+$j);
check($r->data['profile']['public']==='1'&&end($writes)==='uma_talent_profile_public','Talento visible solo al terminar de guardar');
check(status(req($api,$j))===409,'Talento rechaza revisión obsoleta');
$writes=[];$r=req($api,['public'=>'0','bio'=>'Otro texto']+$r->data['profile']);
check($r->data['profile']['public']==='0'&&$writes[0]==='uma_talent_profile_public','Talento se oculta antes de escribir datos');
$api='/jobs/submit';
$j=['title'=>'Oferta local','description'=>'Ensayo','currency'=>'XAF','mode'=>'Presencial','uuid'=>keyv4(1),'location'=>'Malabo','contact_authorized'=>'0'];
foreach([['deadline'=>'2027-02-30'],['phone'=>'+000000000'],['email'=>'correo','contact_authorized'=>'1'],['currency'=>'X'],['title'=>''],['mode'=>''],['uuid'=>'123']] as $bad)
 check(status(req($api,$bad+$j))===400,'Empleo inválido rechazado por '.array_key_first($bad));
$n0=count($posts);$failtax=true;check(status(req($api,$j))===500&&count($posts)===$n0,'Empleo revierte borrador si falla la categoría');$failtax=false;
$r=req($api,$j,files:[],json:false);$r2=req($api,$j);
check($r->data['id']>0&&$r->data['status']==='pending'&&$r->data['uuid']===$j['uuid'],'Empleo queda en moderación y devuelve justificante');
check($r2->data['existing']&&$r2->data['id']===$r->data['id']&&count($posts)===$n0+1,'Empleo reintentado una sola vez entre campos de formulario y JSON');
$api='/listings/1/edit';$a=req($api,[],'GET')->data;$b=['revision'=>$a['revision'],'title'=>'Actualizado','content'=>'Texto nuevo','intent'=>'save'];
check(status(req('/listings/2/edit',[],'GET'))===403,'Anuncio ajeno bloqueado al usuario habitual');
check(status(req($api,['intent'=>'approve']+$b))===403,'El autor no aprueba su propio anuncio sin permisos');
$rich=req('/listings/3/edit',[],'GET')->data;
check(status(req('/listings/3/edit',['revision'=>$rich['revision']]+$b))===422,'Anuncio enriquecido protegido de edición destructiva');
$r=req($api,$b);
check($r->data['saved']&&$r->data['state']==='pending'&&$revisions[1]->post_title==='Inicial'&&$posts[1]->post_title==='Actualizado','Edición conserva revisión y devuelve a moderación');
check(status(req($api,$b))===409,'Edición obsoleta rechazada');
$uid=11;$editor=true;
$r=req($api,['intent'=>'approve','revision'=>$r->data['revision']]+$b);
check($r->data['state']==='publish'&&$r->data['last_editor']===$users[11],'Editor aprueba y queda identificado');
check(status(req('/listings/1/trash'))===403,'Papelera disponible solo para el autor');
$uid=10;$editor=false;
check(req('/listings/1/trash')->data['status']==='trash'&&get_post_status(1)==='trash'&&req('/listings/1/trash')->data['status']==='trash','Anuncio retirado de forma reversible, reintento idempotente');

$api='/transport/request';
$t=['name'=>'Ensayo','phone'=>'+000 123 456','description'=>'Viaje ficticio','category'=>'taxi','consent'=>true,'date'=>'2028-02-29','budget'=>'500','capacity'=>'1','origin'=>'A','destination'=>'B','transport_id'=>4,'uuid'=>keyv4(2)];
foreach([['name'=>''],['consent'=>false],['category'=>''],['phone'=>'ABC'],['description'=>''],['uuid'=>'abc']] as $bad)
 check(status(req($api,$bad+$t))===400,'Solicitud inválida rechazada por '.array_key_first($bad));
$faildb=true;check(status(req($api,$t))===503,'Solicitud no devuelve éxito si falla la escritura');$faildb=false;
$n0=count($posts);$r=req($api,$t);$id=$r->data['id'];
check($id>0&&get_post_status($id)==='private'&&$r->data['status']==='new'&&get_post_meta($id,'uma_transport_request_transport_id',true)===4,'Solicitud privada vinculada al vehículo publicado');
check(req($api,$t)->data['id']===$id&&count($posts)===$n0+1&&count($alerts)===1,'Solicitud repetida sin duplicar viaje ni aviso');
$list=req('/transport/requests/mine',[],'GET');
check($list->data['items'][0]['origin']==='A'&&$list->data['items'][0]['destination']==='B'&&$list->headers['Cache-Control']==='private, no-store','Mis solicitudes devuelve el itinerario sin caché pública');
$uid=11;check(req('/transport/requests/mine',[],'GET')->data['items']===[],'Mis solicitudes separa las cuentas');$uid=10;
check(status(req($api,['uuid'=>keyv4(20),'phone'=>'------']+$t))===400,'Transporte rechaza teléfono sin cifras');
check(status(req($api,['uuid'=>keyv4(21),'date'=>'2027-02-29']+$t))===400,'Transporte rechaza fecha imposible');
$api='/transport/register';
$v=['name'=>'Ensayo','phone'=>'+000 123 456','whatsapp'=>'','description'=>'Viaje ficticio','category'=>'taxi','consent'=>'true','kind'=>'vehicle','price'=>'500','region_id'=>1,'province_id'=>2,'district_id'=>3,'municipality_id'=>4,'uuid'=>keyv4(3)];
check(req($api,$v)->code==='uma_photo','Servicio sin imagen rechazado');
check(req($api,['municipality_id'=>1]+$v)->code==='uma_location','Servicio sin jerarquía territorial válida rechazado');
check(req($api,['price'=>'-500']+$v)->code==='uma_invalid','Servicio con precio negativo rechazado');
check(status(req($api,['transport_id'=>5,'kind'=>'driver']+$v))===403,'Conductor no enlaza un vehículo ajeno');
$driver=['kind'=>'driver','transport_id'=>4]+$v;
$r=req($api,$driver);
check($r->data['status']==='pending'&&get_post_meta($r->data['id'],'uma_transport_driver_transport_id',true)===4,'Conductor pendiente enlazado al vehículo propio');
check(req($api,$driver)->data['id']===$r->data['id'],'Conductor reintentado sin duplicar');
$company=['kind'=>'company','uuid'=>keyv4(4),'company_type'=>'Empresa de taxis','whatsapp'=>'+000 123 456']+$v;
$r=req($api,$company);check($r->data['status']==='pending'&&get_post_type($r->data['id'])==='uma_transport_compan','Empresa de transporte pendiente con tipo de WordPress compatible');
check(status(req($api,['uuid'=>keyv4(22),'whatsapp'=>'------']+$company))===400,'Empresa rechaza WhatsApp sin cifras');
$api='/transport/availability';$avail=['transport_id'=>4,'availability'=>'Disponible'];
check(status(req($api,['transport_id'=>5]+$avail))===403,'No se cambia disponibilidad de otro conductor');
check(status(req($api,['availability'=>'desconocida']+$avail))===400,'Disponibilidad inválida rechazada');
$pos=['transport_id'=>4,'operation'=>'position','consent'=>true,'active'=>true,'latitude'=>1,'longitude'=>2,'accuracy'=>20];
check(status(req($api,['consent'=>false]+$pos))===400,'GPS rechazado sin consentimiento');
check(status(req($api,['latitude'=>91]+$pos))===400,'GPS rechazado fuera del intervalo');
check(req($api,$avail)->data['availability']==='Disponible','Cambio a disponible confirmado al propietario');
do_action('shutdown');
check(req('/revisions',[],'GET')->data['data']['transport']!==str_repeat('0',32),'Cambio de disponibilidad invalida la revisión de Transporte');
check(req($api,$pos)->data['active']===true,'GPS confirmado en adaptador local');
check(req($api,['availability'=>'Ocupado']+$avail)->data['availability']==='Ocupado'&&$wpdb->gps===[],'Cambio a ocupado limpia posición');
check(status(req($api,$pos))===409,'GPS no se reanuda con servicio ocupado');
check(req($api,['active'=>false]+$pos)->data['active']===false,'Desactivación GPS confirmada');
$api='/directories/create';
$d=['directory_type'=>'hotel','country'=>'GQ','title'=>'Ejemplo','description'=>'Local','region'=>'Bioko Norte','city'=>'Malabo','uuid'=>keyv4(5),'consent'=>'true','featured_image_count'=>'0','gallery_count'=>'0','videos_count'=>'0','specific_1'=>'3 estrellas','specific_5'=>'Parking, Restaurante'];
foreach([['country'=>'ZZ'],['consent'=>false],['specific_1'=>'10 estrellas'],['specific_2'=>'-1'],['website'=>'no_url'],['email'=>'sin_correo'],['city'=>'']] as $bad)
 check(status(req($api,$bad+$d))===400,'Directorio inválido rechazado por '.array_key_first($bad));
check(status(req($api,['gallery_count'=>'2']+$d))===422,'Directorio con adjuntos omitidos rechazado');
check(status(req($api,['phone'=>'------','uuid'=>keyv4(23)]+$d))===400,'Directorio rechaza teléfono sin cifras');
$uid=11;
foreach(array_keys(mv_v1174_directory_types())as $i=>$type){
 $args=['directory_type'=>$type,'uuid'=>keyv4(40+$i),'specific_1'=>'','specific_5'=>'']+$d;
 $r=req($api,$args,json:false);
 check(status($r)===200&&$r->data['status']==='pending'&&$r->data['uuid']===$args['uuid']&&req($api,$args)->data['id']===$r->data['id'],'Directorio pendiente y reintento sin duplicar · '.$type);
}
check(status(req($api,$d))===429,'Directorio respeta máximo de registros recientes simulados');$uid=10;
$api='/community/submit';
foreach(['channel'=>'https://whatsapp.com/channel/local','group'=>'https://chat.whatsapp.com/local'] as $type=>$url){
 $form=['type'=>$type,'url'=>$url,'category'=>'Servicios','description'=>'Ejemplo local'];
 check(req($api,$form)->data['status']==='pending'&&req($api,$form)->data['status']==='pending','Comunidad en moderación al repetir el enlace · '.$type);
 check(status(req($api,['url'=>$url.'2']+$form))===409,'Comunidad evita sustituir una petición pendiente · '.$type);
}
foreach(range(30,38)as $id)$posts[$id]=new WP_Post($id,'attachment',$uid,'Banner','','publish');
$posts[31]->post_status='private';
$metaP[33]['uma_campaign_link']='https://external.test/';
$metaP[34]['uma_campaign_link']='/crm/';
$metaP[36]['uma_campaign_link']='/contactar-publicidad/';
$metaP[37]['uma_campaign_link']='/canal-sol/';
$g=req('/campaigns',[],'GET')->data;
check(count($g['square'])===1&&$g['square'][0]['image']===home_url('/images/30.webp'),'Campaña móvil evita repetidas, privadas, externas, CRM y formatos no cuadrados');
check(count($g['wide'])===1&&$g['wide'][0]['path']==='/contactar-publicidad/','Campaña horizontal excluye Canal Sol y formato cuadrado');
echo "TOTAL $n · OK ".($n-$fail)." · FALLOS $fail\n";
exit($fail?1:0);
