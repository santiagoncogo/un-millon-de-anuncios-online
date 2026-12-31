<?php
// Base desechable, sin claves del sitio, sin correo, sin red y sin acceso a WordPress de producción.
if(PHP_SAPI!=='cli'||!is_file(__DIR__.'/solo-uma-qa')||!is_file(__DIR__.'/wordpress/wp-settings.php')
   || is_file(__DIR__.'/wordpress/wp-config.php') || function_exists('mail') || ini_get('allow_url_fopen')
   || !preg_match('~^/tmp/uma-wp\.[A-Za-z0-9]{8}$~D',__DIR__))exit(11);
$phase=$argv[1]??'';
if(!in_array($phase,['preparar','normal','probar','restaurar'],true))exit(12);
define('ABSPATH',__DIR__.'/wordpress/');
define('DB_NAME','qa_uma');
define('DB_USER','root');
define('DB_PASSWORD','');
define('DB_HOST','localhost:'.__DIR__.'/db.sock');
define('DB_CHARSET','utf8mb4');
define('DB_COLLATE','');
define('WP_HOME','https://uma.invalid');
define('WP_SITEURL',WP_HOME);
define('WP_ENVIRONMENT_TYPE','local');
define('DISABLE_WP_CRON',true);
define('DISALLOW_FILE_MODS',true);
define('WP_HTTP_BLOCK_EXTERNAL',true);
define('AUTOMATIC_UPDATER_DISABLED',true);
define('WP_DISABLE_FATAL_ERROR_HANDLER',true);
define('WP_DEBUG',true);
define('WP_DEBUG_DISPLAY',true);
define('WP_USE_THEMES',false);
if($phase==='preparar')define('WP_INSTALLING',true);
$table_prefix='local_';
$_SERVER+=['SERVER_NAME'=>'uma.invalid','SERVER_PORT'=>443,'HTTP_HOST'=>'uma.invalid','HTTPS'=>'on',
  'REQUEST_URI'=>'/','REMOTE_ADDR'=>'127.0.0.1','SERVER_PROTOCOL'=>'HTTP/1.1','REQUEST_METHOD'=>'GET'];
$_COOKIE=$_POST=$_GET=$_REQUEST=[];
$n=0;$correo=0;$externo=0;
function exigir($b,$k){if(!$b)throw new RuntimeException('FALLO en '.$GLOBALS['phase'].' · '.$k);++$GLOBALS['n'];}
function wp_mail(...$none){$GLOBALS['correo']++;return false;}
function wp_salt(...$none){return '';}
function wp_generate_password(...$none){return '';}
function wp_hash_password(...$none){throw new RuntimeException('No se admiten contraseñas');}
function wp_set_auth_cookie(...$none){throw new RuntimeException('No se admiten sesiones');}
// Solo se simula la autenticación del puente. Roles, capacidades y persistencia son de WordPress.
function uma_windows_bearer_permission($r){return get_current_user_id()?true:new WP_Error('denied','',['status'=>401]);}
function uma_windows_as_user($r,$fn){return $fn();}
require ABSPATH.'wp-includes/plugin.php';
add_filter('pre_http_request',static function(){++$GLOBALS['externo'];return new WP_Error('offline','');},PHP_INT_MAX);
add_filter('pre_schedule_event','__return_false');
add_filter('pre_reschedule_event','__return_false');
add_action('init',static function(){
    register_post_type('mv_listing',['public'=>true,'capability_type'=>'post','map_meta_cap'=>true]);
});
require ABSPATH.'wp-settings.php';
require_once ABSPATH.'wp-admin/includes/plugin.php';
$original='uma-flutter-2027/uma-flutter-2027.php';
$addon='uma-moderacion/uma-moderacion.php';
function api($method,$path,$data=[]){
    $r=new WP_REST_Request($method,'/uma-flutter/v1/'.$path);
    foreach($data as $k=>$v)$r->set_param($k,$v);
    return rest_do_request($r);
}
function cola($page=1){
    $r=api('GET','moderation',['page'=>$page]);
    exigir($r->get_status()===200,'Cola accesible');
    return array_column($r->get_data()['items'],'id');
}
// Peticiones de los tres clientes. El transporte no crea sesiones ni usa credenciales.
function cliente_uma($canal,$method,$ruta,$data=[]){
    $r=new WP_REST_Request($method,'/uma-flutter/v1/'.$ruta);
    $r->set_header('X-UMA-Client',$canal);
    $r->set_header('Accept','application/json');
    $r->set_header('Cache-Control','no-store');
    if($method==='GET')$r->set_query_params($data);
    else{
        $r->set_header('Content-Type','application/json');
        $r->set_body(wp_json_encode($data));
    }
    return rest_do_request($r);
}
function probar_cliente($canal,$uid,$tipo){
    global $wpdb;
    $antes=$GLOBALS['n'];
    $rol=$uid===32?'editor':'administrador '.array_search($uid,[0,31,34,35,36,37,38],true);
    $caso="$canal · $rol · $tipo";
    wp_set_current_user($uid);
    $id=anuncio_qa($tipo);
    $original='<p>Evento de prueba con <strong>formato</strong> y acentos.</p>';
    exigir(wp_update_post(['ID'=>$id,'post_content'=>$original])===$id,$caso.' preparar');
    $ruta='listings/'.$id.'/edit';
    $q=cliente_uma($canal,'GET','moderation',['page'=>'1']);
    exigir($q->get_status()===200 && $q->get_data()['actor']===$uid &&
        in_array($id,array_column($q->get_data()['items'],'id'),true),$caso.' pendiente para el actor');
    $r=cliente_uma($canal,'GET',$ruta);
    $v=$r->get_data();
    exigir($r->get_status()===200 && $v['actor']===$uid && $v['id']===$id,$caso.' actor de la ficha');
    exigir($v['state']==='pending' && $v['can_publish']===true && !empty($v['revision']),$caso.' botón habilitado');
    exigir($v['rich']===true && $v['content']===wp_strip_all_tags($original),$caso.' descripción legible');
    $json=['revision'=>$v['revision'],'title'=>$v['title'],'content'=>$v['content'],'intent'=>'approve'];
    $eventos=0;
    $contar=static function($nuevo,$viejo,$post)use($id,&$eventos){
        if($post->ID===$id && $viejo==='pending' && $nuevo==='publish')++$eventos;
    };
    add_action('transition_post_status',$contar,10,3);
    $ok=cliente_uma($canal,'POST',$ruta,$json);
    $out=$ok->get_data();
    exigir($ok->get_status()===200 && $out['saved']===true && $out['id']===$id && $out['actor']===$uid,$caso.' respuesta confirmada');
    exigir($out['state']==='publish' && $out['can_publish']===false && $out['revision']!==$v['revision'],$caso.' estado y revisión nuevos');
    $repeticion=cliente_uma($canal,'POST',$ruta,$json);
    remove_action('transition_post_status',$contar,10);
    exigir($repeticion->get_status()===409 && $eventos===1,$caso.' un solo cambio al pulsar dos veces');
    $fila=$wpdb->get_row($wpdb->prepare("SELECT post_status,post_content FROM {$wpdb->posts} WHERE ID=%d",$id));
    exigir($fila->post_status==='publish' && $fila->post_content===$original,$caso.' persistencia y formato');
    $q=cliente_uma($canal,'GET','moderation',['page'=>'1']);
    exigir($q->get_status()===200 && !in_array($id,array_column($q->get_data()['items'],'id'),true),$caso.' fuera de la cola');
    $otro=wp_set_current_user($uid===31?32:31);
    $segunda=cliente_uma($canal==='web'?'windows':'web','GET',$ruta)->get_data();
    exigir($segunda['state']==='publish' && $segunda['can_publish']===false && $segunda['actor']===$otro->ID,$caso.' otro moderador ve el cambio');
    wp_set_current_user(0);
    exigir(is_post_publicly_viewable(get_post($id)) && get_posts(['post_type'=>$tipo,'post_status'=>'publish','fields'=>'ids','post__in'=>[$id]])===[$id],$caso.' consulta pública');
    exigir(cliente_uma($canal,'GET',$ruta)->get_status()===401,$caso.' edición cerrada sin sesión');
    echo 'REST · '.$caso.' · '.($GLOBALS['n']-$antes)." comprobaciones superadas\n";
}
// Comprobar los permisos efectivos, además del nombre del rol.
// Los cambios de capacidades solo afectan al usuario ficticio en la base desechable.
function comprobar_permisos_uma($ids){
    $inicio=$GLOBALS['n'];
    exigir(has_action('admin_menu','UMA\\Revision2027\\menu')!==false,'Menú de revisión registrado');
    foreach([31,32] as $uid){
        wp_set_current_user($uid);
        exigir(current_user_can('edit_others_posts') && current_user_can('publish_posts'),'Moderador con permisos de publicación');
        $acciones=\UMA\Revision2027\acciones([],get_post($ids['draft']));
        exigir(isset($acciones['uma_revision']) && strpos($acciones['uma_revision'],'uma-revision-2027')!==false,'Acceso a la revisión de un borrador válido');
        exigir(!\UMA\Revision2027\acciones([],get_post($ids['blocked'])),'Sin acceso rápido a borradores caducados');
        $_GET['anuncio']=(string)$ids['post'];
        ob_start();
        try{\UMA\Revision2027\pantalla();}finally{$html=ob_get_clean();unset($_GET['anuncio']);}
        exigir(strpos($html,'Pendiente de revisión')!==false && strpos($html,'Enviar a pendientes')===false,'Consulta de pendiente desde Herramientas');
        exigir(get_post_status($ids['draft'])==='draft' && get_post_status($ids['post'])==='pending','Consultar no altera estados');
    }
    $autor=wp_set_current_user(33);
    $autor->add_cap('edit_posts');$autor->add_cap('edit_listings');
    $id=$ids['post'];$ruta='listings/'.$id.'/edit';
    try{
        exigir(current_user_can('edit_post',$id) && !current_user_can('edit_others_posts'),'Puede editar su anuncio sin ser moderador');
        foreach(['web','android','windows'] as $canal){
            $cola=cliente_uma($canal,'GET','moderation',['page'=>'1']);
            exigir($cola->get_status()===403,$canal.' cola reservada a moderadores');
            $ficha=cliente_uma($canal,'GET',$ruta);
            $p=$ficha->get_data();
            exigir($ficha->get_status()===200 && $p['can_publish']===false,$canal.' autor sin botón de aprobación');
            $json=['revision'=>$p['revision'],'title'=>$p['title'],'content'=>$p['content'],'intent'=>'approve'];
            exigir(cliente_uma($canal,'POST',$ruta,$json)->get_status()===403 && get_post_status($id)==='pending',$canal.' se rechaza la autoaprobación');
        }
    }finally{$autor->remove_cap('edit_posts');$autor->remove_cap('edit_listings');}
    $editor=wp_set_current_user(32);
    $editor->add_cap('publish_posts',false);
    try{
        exigir(current_user_can('edit_others_posts') && !current_user_can('publish_posts'),'Editor con publicación restringida');
        exigir(in_array($id,cola(),true),'Puede revisar sin publicar');
        $r=api('GET',$ruta);
        exigir($r->get_status()===200 && $r->get_data()['can_publish']===false,'La ficha refleja la restricción');
        exigir(editar($id)->get_status()===403 && get_post_status($id)==='pending','El servidor aplica la restricción');
    }finally{$editor->remove_cap('publish_posts');}
    exigir(current_user_can('publish_posts') && api('GET',$ruta)->get_data()['can_publish']===true,'Recuperación del permiso original del editor de pruebas');
    echo 'Permisos efectivos y revisión en el escritorio · '.($GLOBALS['n']-$inicio)." comprobaciones superadas\n";
}
// La ficha y la escritura respetan las mismas restricciones. No se alteran las fechas.
function comprobar_decision_lectura(){
    $ini=$GLOBALS['n'];
    foreach (['web','android','windows'] as $canal) {
        wp_set_current_user(31);
        $id=anuncio_qa('post');
        $ruta='listings/'.$id.'/edit';
        $texto="<p>Ejemplo &amp; demostración.<br>Otro párrafo.</p>\n<p>Contenido de prueba.</p>";
        $t="Artículo de prueba con apóstrofo y comillas";
        exigir(wp_update_post(['ID'=>$id,'post_content'=>$texto,'post_title'=>$t])===$id,'Preparación de entrada con varios párrafos');
        $fin=time()+30*DAY_IN_SECONDS;
        update_post_meta($id,'mv_expires_at',(string)$fin);
        $r=cliente_uma($canal,'GET',$ruta);
        $original=$r->get_data();
        exigir($r->get_status()===200 && $original['can_publish']===true && $original['rich']===true,'Pendiente reconocido por el puente');
        $headers=array_change_key_case($r->get_headers(),CASE_LOWER);
        exigir(strpos($headers['cache-control']??'','no-store')!==false,'Ficha privada sin caché');
        $datos=['title'=>$original['title'],'content'=>$original['content'],'revision'=>$original['revision'],'intent'=>'approve'];
        foreach(['mv_archived','mv_suspended','mv_expired'] as $flag) {
            update_post_meta($id,$flag,'1');
            $read=cliente_uma($canal,'GET',$ruta);
            $data=$read->get_data();
            exigir($read->get_status()===200 && $data['can_publish']===false && $data['publication_hold']==='review','No ofrecer aprobación bloqueada');
            $write=cliente_uma($canal,'POST',$ruta,$datos);
            exigir($write->get_status()===412 && get_post_status($id)==='pending','El envío anterior tampoco permite publicar');
            $save=$datos;$save['intent']='save';
            $guardada=cliente_uma($canal,'POST',$ruta,$save);
            $estado=$guardada->get_data();
            exigir($guardada->get_status()===200 && $estado['saved']===true && $estado['state']==='pending'
                && $estado['can_publish']===false && $estado['publication_hold']==='review',
                'Guardar un cambio tampoco habilita aprobar una ficha bloqueada');
            $datos['revision']=$estado['revision'];
            delete_post_meta($id,$flag);
        }
        $past=(string)(time()-3600);
        update_post_meta($id,'mv_expires_at',$past);
        exigir(cliente_uma($canal,'GET',$ruta)->get_data()['can_publish']===false,'Se respeta el vencimiento');
        exigir(cliente_uma($canal,'POST',$ruta,$datos)->get_status()===412 && get_post_meta($id,'mv_expires_at',true)===$past,'Nunca renovar al aprobar');
        // Restituir exclusivamente la fecha de la prueba desechable.
        update_post_meta($id,'mv_expires_at',(string)$fin);
        $alterado=$datos;$alterado['content'].=' cambio no permitido';
        exigir(cliente_uma($canal,'POST',$ruta,$alterado)->get_status()===422 && get_post_status($id)==='pending','Conservar el formato ante un cambio no permitido');
        $save=$datos;$save['intent']='save';
        exigir(cliente_uma($canal,'POST',$ruta,$save)->get_status()===200 && get_post_status($id)==='pending','Guardar conserva el estado pendiente');
        $fresh=cliente_uma($canal,'GET',$ruta)->get_data();
        $datos['revision']=$fresh['revision'];
        $ok=cliente_uma($canal,'POST',$ruta,$datos);
        $after=cliente_uma($canal,'GET',$ruta);
        exigir($ok->get_status()===200 && $after->get_status()===200 && $after->get_data()['state']==='publish' && $ok->get_data()['revision']===$after->get_data()['revision'],'Confirmación por segunda lectura');
        exigir(get_post_meta($id,'mv_expires_at',true)===(string)$fin && get_post($id)->post_content===$texto,'Vigencia y formato intactos');
        exigir(cliente_uma($canal,'POST',$ruta,$datos)->get_status()===409,'Sin doble aprobación');
    }
    echo 'Confirmación, formato y vigencia · '.($GLOBALS['n']-$ini)." comprobaciones superadas\n";
}
function casos_de_estado(){
    $inicio=$GLOBALS['n'];
    wp_set_current_user(31);
    $id=anuncio_qa('post');
    $key=\UMA\DiagnosticoModeracion\KEY;
    $resumen=\UMA\DiagnosticoModeracion\resumen($id);
    exigir($resumen['filtros'] && $resumen['reconocido'] && !$resumen['vencido'],'Código de moderación y vigencia');
    update_user_meta(33,'mv_marketplace_manual_blocked','1');
    exigir(in_array('Bloqueo manual del autor',\UMA\DiagnosticoModeracion\resumen($id)['marcas'],true),'Marca del autor consultada en su cuenta');
    delete_user_meta(33,'mv_marketplace_manual_blocked');
    exigir(count($resumen['filas'])===6,'Seis administradores ficticios');
    foreach($resumen['filas'] as $checks)exigir($checks===[true,true,true],'Permisos sobre el registro');
    exigir(\UMA\DiagnosticoModeracion\comenzar($id),'Activar observación para un solo ID');
    wp_set_current_user(32);
    exigir(\UMA\DiagnosticoModeracion\resumen($id)===[] && !\UMA\DiagnosticoModeracion\comenzar($id),'El editor no tiene acceso al diagnóstico');
    wp_set_current_user(31);
    $_GET['anuncio']=(string)$id;
    ob_start();
    try{\UMA\DiagnosticoModeracion\pantalla();}finally{$html=ob_get_clean();unset($_GET['anuncio']);}
    exigir(strpos($html,'Publicar este tipo')!==false && strpos($html,'Ejemplo ficticio')===false,'Pantalla sin contenido del anuncio');
    $otro=anuncio_qa('post');
    exigir(get_transient($key)['eventos']===[],'Sin datos de otro anuncio');
    $veto=static function($data,$args)use($id){
        if((int)($args['ID']??0)===$id && $data['post_status']==='publish')$data['post_status']='draft';
        return $data;
    };
    add_filter('wp_insert_post_data',$veto,90,2);
    try{$r=editar($id);}finally{remove_filter('wp_insert_post_data',$veto,90);}
    exigir($r->get_status()===412 && get_post_status($id)==='draft','Cambio inmediato señalado');
    $events=get_transient($key)['eventos'];
    exigir(!empty(array_filter($events,static function($row){return $row[3]==='publish' && $row[4]==='draft';})),'El filtro cambió el estado solicitado');
    exigir(!empty(array_filter($events,static function($row){return $row[3]==='pending' && $row[4]==='draft';})),'Transición real a borrador');
    exigir(strpos(wp_json_encode($events),'Ejemplo ficticio')===false,'Sin textos de anuncios en el registro');
    \UMA\DiagnosticoModeracion\borrar();
    exigir(!get_transient($key),'Registro temporal eliminado');
    exigir(\UMA\DiagnosticoModeracion\comenzar($otro),'Observar una segunda operación');
    exigir(editar($otro)->get_status()===200 && get_post_status($otro)==='publish','Publicación confirmada antes del vencimiento simulado');
    // Representa un cambio posterior. No se incorpora el motor Marketplace al laboratorio.
    update_post_meta($otro,'mv_expired','1');
    wp_update_post(['ID'=>$otro,'post_status'=>'draft']);
    $pairs=[];
    foreach(get_transient($key)['eventos'] as $e)if($e[2]==='Transición en WordPress')$pairs[]=[$e[3],$e[4]];
    exigir($pairs===[['pending','publish'],['publish','draft']],'Se distingue un cambio posterior de un veto inmediato');
    exigir(in_array('mv_expired',\UMA\DiagnosticoModeracion\resumen($otro)['marcas'],true),'Marca de caducidad visible');
    \UMA\DiagnosticoModeracion\borrar();
    $restaurado=anuncio_qa('post');
    exigir(editar($restaurado)->get_status()===200 && get_post_status($restaurado)==='publish','Publicar antes de la papelera');
    exigir((bool)wp_trash_post($restaurado) && get_post_status($restaurado)==='trash','Papelera en laboratorio');
    exigir((bool)wp_untrash_post($restaurado) && get_post_status($restaurado)==='draft','Restaurar en WordPress devuelve el registro a borrador');
    exigir(!get_transient($key),'La observación no se reanuda sola');
    echo 'Diagnóstico, permisos, guardado, caducidad simulada y papelera · '.($GLOBALS['n']-$inicio)." comprobaciones superadas\n";
}
function editar($id,$intent='approve',$revision=null){
    $p=get_post($id);
    return api('POST','listings/'.$id.'/edit',['intent'=>$intent,'revision'=>$revision??uma156_revision($p),
        'title'=>$p->post_title,'content'=>$p->post_content]);
}
// Datos sintéticos. Se modelan el contrato de caducidad y los dos mensajes
// antiguos, sin incorporar código del sitio ni reproducir registros reales.
function mv_mkt_log_approval($n,$old,$p) {
    if ($n!=='publish'||$old==='publish'||!get_post_meta($p->ID,'mv_is_marketplace',true)) return;
    if (!get_post_meta($p->ID,'mv_duration_days',true)) update_post_meta($p->ID,'mv_duration_days','30');
    if (!get_post_meta($p->ID,'mv_expires_at',true)) update_post_meta($p->ID,'mv_expires_at',time()+30*DAY_IN_SECONDS);
}
function mv_moderation_handle_editorial_approve(){throw new RuntimeException('No debe actuar dos veces el controlador de 30 días');}
function mv_strict_core_approve_listing_callback(){
    $id=(int)$_POST['post_id'];
    wp_update_post(['ID'=>$id,'post_status'=>'publish'],true);
    $GLOBALS['envio_ajax']++;
}
function prueba_pendiente($cat){
    $id=anuncio_qa('post');
    wp_set_post_terms($id,[$cat],'category');
    return $id;
}
// Caso mínimo. Una consulta de categorías por slug vuelve al filtro que la originó.
// Se limita la profundidad para reproducir el fallo sin agotar memoria.
function probar_categorias_uma(){
    global $wp_filter;
    $inicio=$GLOBALS['n'];
    $fake=__DIR__.'/fixture';
    if (!mkdir($fake.'/inc',0700,true)) throw new RuntimeException('Fallo al crear tema sintético');
    $php=<<<'TEMA'
<?php
function mv_v1060_category_tree(){
    $term=get_term_by('slug','categoria-publica','category');
    return $term?[(int)$term->term_id]:[];
}
function mv_v1061_public_category_ids(){
    if(++$GLOBALS['nivel']>4)throw new RuntimeException('bucle de categorías');
    try{return mv_v1060_category_tree();}finally{--$GLOBALS['nivel'];}
}
add_filter('get_terms_args',static function($args,$tax){
    if (is_admin()&&($_GET['page']??null)==='gestion-anuncios'&&in_array('category',(array)$tax,true)){
        $args['include']=mv_v1061_public_category_ids();
    }
    return $args;
},999,2);
TEMA;
    $cat=wp_insert_term('Categoría pública','category',['slug'=>'categoria-publica']);
    $priv=wp_insert_term('Categoría interna','category',['slug'=>'categoria-interna']);
    exigir(is_array($cat)&&is_array($priv),'Dos categorías sintéticas');
    $f=$fake.'/inc/mv-v1061-final-integrity.php';
    file_put_contents($f,$php);
    define('MV_THEME_PATH',$fake);
    require $f;
    $GLOBALS['nivel']=0;
    $prev=$GLOBALS['current_screen']??null;
    $GLOBALS['current_screen']=new class {public function in_admin(){return true;}};
    $antes=clone $wp_filter['get_terms_args'];
    $args=['taxonomy'=>'category','hide_empty'=>false,'fields'=>'ids'];
    $_GET['page']='gestion-anuncios';
    $bucle=false;
    try{get_terms($args);}catch(RuntimeException $e){$bucle=$e->getMessage()==='bucle de categorías';}
    exigir($bucle,'El caso original vuelve a entrar al consultar por slug');
    $GLOBALS['nivel']=0;
    $otro=static function($v,$tax){++$GLOBALS['llamadas_ajenas'];return $v;};
    $GLOBALS['llamadas_ajenas']=0;
    add_filter('get_terms_args',$otro,999,2);
    exigir(has_action('after_setup_theme','UMA\\Revision2027\\proteger_categorias')===100,'Protección registrada antes de init');
    \UMA\Revision2027\proteger_categorias();
    $visibles=get_terms($args);
    exigir($visibles===[(int)$cat['term_id']],'La categoría interna sigue excluida');
    exigir($GLOBALS['nivel']===0&&$GLOBALS['llamadas_ajenas']>=2,'Sin bucle y con los otros filtros');
    exigir(get_term_by('slug','categoria-publica','category')->term_id==$cat['term_id'],'El selector encuentra por slug');
    exigir(!is_wp_error(get_terms(['taxonomy'=>'post_tag','hide_empty'=>false])),'Otras taxonomías intactas');
    $_GET['page']='otra-pantalla';
    exigir(in_array($priv['term_id'],get_terms($args)),'No hay restricción adicional en otra pantalla');
    unset($_GET['page']);
    $wp_filter['get_terms_args']=$antes;
    $GLOBALS['current_screen']=$prev;
    echo 'Reentrada de categorías en el gestor · '.($GLOBALS['n']-$inicio)." comprobaciones superadas\n";
}

function probar_panel(){
    global $wpdb;
    $inicial=$GLOBALS['n'];
    $res=wp_insert_term('Mercado de prueba','category');
    $cat=(int)(is_wp_error($res)?$res->get_error_data():$res['term_id']);
    exigir($cat>0,'Categoría local');
    add_action('transition_post_status','mv_mkt_log_approval',10,3);
    add_action('admin_post_mv_mod_approve_editorial','mv_moderation_handle_editorial_approve');
    add_action('wp_ajax_mv_approve_marketplace_listing','mv_strict_core_approve_listing_callback');
    $campos=['mv_duration_days'=>'30','mv_editorial_submitted'=>'1','mv_show_in_hero'=>'1','mv_show_in_recent'=>'1'];
    foreach([31,32] as $actor){
        wp_set_current_user($actor);
        $id=prueba_pendiente($cat);
        $t=time();
        $ok=\UMA\Revision2027\aprobar_formulario($id,$campos);
        exigir($ok===true && get_post_status($id)==='publish','Panel confirma publicación');
        $vence=(int)get_post_meta($id,'mv_expires_at',true);
        exigir($vence>=$t+30*DAY_IN_SECONDS && $vence<=time()+30*DAY_IN_SECONDS,'30 días al publicarse');
        exigir(get_post_meta($id,'mv_show_in_hero',true)==='1' && get_post_meta($id,'mv_featured',true)==='0','Opciones editoriales');
        exigir(is_wp_error(\UMA\Revision2027\aprobar_formulario($id,$campos)) && (int)get_post_meta($id,'mv_expires_at',true)===$vence,'Segundo clic no renueva');
        $id=prueba_pendiente($cat);
        $fecha=(string)(time()+22*DAY_IN_SECONDS);
        update_post_meta($id,'mv_expires_at',$fecha);
        exigir(\UMA\Revision2027\aprobar_formulario($id,$campos)===true && get_post_meta($id,'mv_expires_at',true)===$fecha,'Respetar fecha previa');
        foreach(['pending','draft'] as $veto){
            $id=prueba_pendiente($cat);
            $f=static function($d,$args)use($id,$veto){
                if((int)($args['ID']??0)===$id&&$d['post_status']==='publish')$d['post_status']=$veto;
                return $d;
            };
            add_filter('wp_insert_post_data',$f,99,2);
            $r=\UMA\Revision2027\aprobar_formulario($id,$campos);
            remove_filter('wp_insert_post_data',$f,99);
            exigir(is_wp_error($r)&&$r->get_error_data()['status']===412&&get_post_status($id)===$veto,'Sin aprobación ficticia ni segundo intento');
            exigir(!get_post_meta($id,'mv_show_in_hero',true)&&!get_post_meta($id,'mv_expires_at',true),'No iniciar caducidad ni promoción al fallar');
        }
        foreach(['mv_paid_request_pending','mv_requires_payment','mv_archived','mv_expired','mv_suspended'] as $clave){
            $id=prueba_pendiente($cat);
            update_post_meta($id,$clave,'1');
            exigir(is_wp_error(\UMA\Revision2027\aprobar_formulario($id,$campos))&&get_post_status($id)==='pending','Respetar restricción en panel');
            exigir(editar($id,'approve')->get_status()===412&&get_post_status($id)==='pending','Respetar restricción desde Flutter');
        }
    }
    $id=prueba_pendiente($cat);
    wp_set_current_user(33);
    exigir(is_wp_error(\UMA\Revision2027\aprobar_formulario($id,$campos))&&get_post_status($id)==='pending','Autor sin permiso de publicación');
    wp_set_current_user(31);
    $ajeno=anuncio_qa('post','pending',false);
    exigir(is_wp_error(\UMA\Revision2027\aprobar_formulario($ajeno,$campos)) && get_post_status($ajeno)==='pending','Excluir entrada ordinaria');
    update_user_meta(33,'mv_marketplace_manual_blocked','1');
    exigir(is_wp_error(\UMA\Revision2027\aprobar_formulario($id,$campos)) && editar($id)->get_status()===412,'Bloqueo manual del autor');
    delete_user_meta(33,'mv_marketplace_manual_blocked');
    register_post_type('mv_paid_pub_request',['public'=>false]);
    $req=wp_insert_post(['post_type'=>'mv_paid_pub_request','post_title'=>'Validación especial','post_status'=>'pending']);
    update_post_meta($req,'mv_pp_listing_id',$id);
    exigir(is_wp_error(\UMA\Revision2027\aprobar_formulario($id,$campos))&&get_post_status($id)==='pending','Solicitud vinculada de pago');
    exigir(editar($id)->get_status()===412,'Pago no omitido por el cliente');
    unregister_post_type('mv_paid_pub_request');
    $id=prueba_pendiente($cat);
    $fallo=static function($msg,$title,$args){throw new RuntimeException('detenido');};
    $die=static function()use($fallo){return $fallo;};
    add_filter('wp_die_handler',$die);
    $_SERVER['REQUEST_METHOD']='POST';
    $_POST=$_REQUEST=$campos+['post'=>(string)$id,'_wpnonce'=>'incorrecto','action'=>'mv_mod_approve_editorial'];
    $paro=false;
    try{do_action('admin_post_mv_mod_approve_editorial');}catch(RuntimeException $e){$paro=$e->getMessage()==='detenido';}
    exigir($paro&&get_post_status($id)==='pending','Formulario sin autorización de sesión rechazado');
    $destino=static function($url,$codigo){throw new RuntimeException($codigo===303&&strpos($url,'mv_mod_result=approved')!==false?'confirmado':'incorrecto');};
    add_filter('wp_redirect',$destino,10,2);
    $_POST['_wpnonce']=$_REQUEST['_wpnonce']=wp_create_nonce('mv_mod_editorial_'.$id);
    $paso=false;
    try{do_action('admin_post_mv_mod_approve_editorial');}catch(RuntimeException $e){$paso=$e->getMessage()==='confirmado';}
    exigir($paso && get_post_status($id)==='publish','Formulario con sesión y anuncio válidos');
    remove_filter('wp_redirect',$destino,10);
    add_filter('wp_doing_ajax','__return_true');
    add_filter('wp_die_ajax_handler',$die);
    foreach([true,false] as $deny){
        $id=prueba_pendiente($cat);
        $_POST=$_REQUEST=['post_id'=>(string)$id,'_nonce'=>wp_create_nonce('mv_approve_listing')];
        $f=static function($d,$args)use($id,$deny){
            if($deny&&(int)($args['ID']??0)===$id)$d['post_status']='pending';
            return $d;
        };
        $GLOBALS['envio_ajax']=0;
        add_filter('wp_insert_post_data',$f,99,2);
        ob_start();
        try{do_action('wp_ajax_mv_approve_marketplace_listing');}catch(RuntimeException $e){if($e->getMessage()!=='detenido')throw $e;}
        $out=json_decode(ob_get_clean(),true);
        remove_filter('wp_insert_post_data',$f,99);
        exigir($deny?($GLOBALS['envio_ajax']===0&&($out['success']??true)===false&&get_post_status($id)==='pending'):
            ($GLOBALS['envio_ajax']===1&&get_post_status($id)==='publish'),'AJAX comprueba el resultado');
    }
    $_POST=$_REQUEST=[];$_SERVER['REQUEST_METHOD']='GET';
    remove_filter('wp_doing_ajax','__return_true');
    remove_filter('wp_die_handler',$die);remove_filter('wp_die_ajax_handler',$die);
    foreach(['POST','PUT','PATCH'] as $op)foreach(['draft','pending','publish'] as $estado){
        $id=anuncio_qa('post',$estado);
        foreach([false,true] as $publicar){
            $rq=new WP_REST_Request($op,'/uma/v1/listings/'.$id);
            $rq->set_header('Content-Type','application/json');
            $rq->set_body(wp_json_encode($publicar?['status'=>'publish']:['title'=>'Prueba']));
            $response=new WP_REST_Response(['success'=>true,'message'=>'Borrador guardado.','data'=>['id'=>$id,'status'=>'draft']],200);
            $r=apply_filters('rest_request_after_callbacks',$response,[],$rq);
            $body=$r->get_data();
            exigir($body['data']['status']===$estado&&get_post_status($id)===$estado,'El guardado legado describe el estado real');
            exigir(($estado==='draft')===(strpos($body['message'],'Borrador')!==false),'Mensaje de borrador solo si corresponde');
            $conflicto=$publicar&&$estado!=='publish';
            exigir($r->get_status()===($conflicto?409:200)&&$body['success']===!$conflicto,'Sin aprobación implícita');
        }
    }
    remove_action('transition_post_status','mv_mkt_log_approval',10);
    echo 'Panel editorial, AJAX, estado anterior y 30 días · '.($GLOBALS['n']-$inicial)." comprobaciones superadas\n";
}

function anuncio_qa($kind,$state='pending',$isAd=true){
    $id=wp_insert_post(['post_type'=>$kind,'post_content'=>'Ejemplo ficticio','post_title'=>'Caso de prueba',
      'post_status'=>$state,'post_author'=>33],true);
    if(is_wp_error($id)||!$id)throw new RuntimeException('No se pudo preparar el anuncio ficticio');
    if($kind==='post'&&$isAd)update_post_meta($id,'mv_is_marketplace','1');
    return $id;
}
if($phase==='preparar'){
    require_once ABSPATH.'wp-admin/includes/upgrade.php';
    make_db_current_silent();populate_options();populate_roles();
    update_option('blog_public','0');update_option('default_pingback_flag',0);
    update_option('siteurl',WP_HOME);update_option('home',WP_HOME);
    wp_installing(false);
    foreach([31=>'administrator',32=>'editor',33=>'subscriber',34=>'administrator',35=>'administrator',36=>'administrator',37=>'administrator',38=>'administrator'] as $id=>$role){
        exigir($wpdb->insert($wpdb->users,['ID'=>$id,'user_login'=>'qa'.$id,'user_pass'=>'','display_name'=>$role,
         'user_nicename'=>'qa'.$id,'user_registered'=>'2026-01-01 00:00:00'])===1,'Identidad ficticia');
        update_user_meta($id,$wpdb->prefix.'capabilities',[$role=>true]);
    }
    wp_set_current_user(31);
    exigir(current_user_can('activate_plugins'),'Administrador de pruebas');
    exigir(!is_wp_error(activate_plugin($original)),'UMA Flutter original');
}elseif($phase==='normal'){
    wp_set_current_user(31);
    exigir(is_plugin_active($original) && !is_plugin_active($addon),'Estado de partida');
    $ids=[];
    foreach(['post','mv_listing'] as $tipo)$ids[$tipo]=anuncio_qa($tipo);
    $ids['normal']=anuncio_qa('post','pending',false);
    $ids['draft']=anuncio_qa('post','draft');
    $ids['blocked']=anuncio_qa('post','draft');
    update_post_meta($ids['blocked'],'mv_expired','1');
    update_option('prueba_uma',$ids);
    exigir(cola()===[$ids['mv_listing']],'Reproducir la omisión de post con el original');
    exigir(!is_wp_error(activate_plugin($addon)),'Activación del complemento adicional');
    exigir(!is_wp_error(activate_plugin('uma-diagnostico-moderacion/uma-diagnostico-moderacion.php')),'Activación opcional del diagnóstico');
    exigir(\UMA\DiagnosticoModeracion\comenzar($ids['post']),'Preparar el observador para la siguiente petición');
    $src=file_get_contents(WP_PLUGIN_DIR.'/uma-flutter-2027/extensions.php');
    $key='uma27_copia_moderacion_'.hash('sha256',$src);
    $raw=$wpdb->get_var($wpdb->prepare("SELECT option_value FROM {$wpdb->options} WHERE option_name=%s",$key));
    exigir(maybe_unserialize($raw)['archivo']===$src,'Respaldo de la fuente idéntico en MySQL');
    exigir(get_post_status($ids['draft'])==='draft' && get_post_status($ids['post'])==='pending','Instalar no cambia anuncios');
}elseif($phase==='probar'){
    require_once __DIR__.'/centro168.php';
    require_once __DIR__.'/editorial169.php';
    require_once __DIR__.'/studio169.php';
    $antes_centro=$GLOBALS['n'];
    wp_set_current_user(0);
    $pins=\UMA\Centro168\pins();
    exigir(\UMA\Centro168\trusted($pins) && !empty($pins['android']) && empty($pins['windows']),'Firmante directo Android, Windows en espera');
    $cache='uma168_dl_'.substr(hash('sha256',\UMA\Centro168\BRANCH.json_encode($pins)),0,22);
    // Use the exact validated shape from an isolated empty catalog. No network or live installers.
    foreach([['offline',503],[['schema'=>1,'releases'=>[]],200]] as [$catalogo,$http]){
        set_transient($cache,$catalogo,60);
        $desc=rest_do_request(new WP_REST_Request('GET','/uma-centro/v1/descargas'));
        exigir($desc->get_status()===$http && $desc->get_data()===['schema'=>1,'releases'=>[]],'No se ofrecen binarios sin verificar ni estando sin conexión');
    }
    delete_transient($cache);
    $guia=rest_do_request(new WP_REST_Request('GET','/uma-centro/v1/bienvenida'));
    exigir($guia->get_status()===200 && $guia->get_data()===['schema'=>1,'slides'=>[]],'Bienvenida sin borradores ni invitaciones ficticias');
    foreach([0,33,32,31] as $cuenta){
        wp_set_current_user($cuenta);
        ob_start();
        \UMA\Centro168\admin_page();
        $panel=ob_get_clean();
        ob_start();
        \UMA\Editorial169\page();
        $editorial=ob_get_clean();
        exigir(in_array($cuenta,[31,32],true) ? strpos($editorial,'Estado editorial UMA')!==false : $editorial==='','Cuenta editorial en escritorio');
        exigir($cuenta===31?(strpos($panel,'Centro UMA')!==false && strpos($panel,'Moderación')!==false):$panel==='','Acceso restringido al panel central');
    }
    echo 'Centro UMA · '.($GLOBALS['n']-$antes_centro)." comprobaciones superadas\n";
    $ids=get_option('prueba_uma');
    exigir(is_plugin_active($original) && is_plugin_active($addon),'Ambos activos');
    comprobar_permisos_uma($ids);
    wp_set_current_user(0);
    exigir(api('GET','moderation',['page'=>1])->get_status()===401,'Sin sesión');
    wp_set_current_user(33);
    exigir(api('GET','moderation',['page'=>1])->get_status()===403,'Sin rol');
    exigir(editar($ids['post'])->get_status()===403,'Suscriptor no aprueba');
    wp_set_current_user(32);
    exigir(cola()===[$ids['post'],$ids['mv_listing']],'Cola de editor');
    exigir(editar($ids['draft'])->get_status()===403,'No aprobar un borrador');
    foreach(['blocked','draft'] as $k){
        $id=$ids[$k];$out=\UMA\Revision2027\tramitar($id,uma156_revision(get_post($id)));
        exigir($k==='draft'?($out===true&&get_post_status($id)==='pending'):(is_wp_error($out)&&get_post_status($id)==='draft'),'Envío a revisión '.$k);
    }
    foreach([31,32] as $uid)foreach(['post','mv_listing'] as $kind){
        wp_set_current_user($uid);
        $id=anuncio_qa($kind);
        exigir(in_array($id,cola(),true),'Entrada visible');
        exigir(editar($id,'approve','desfasada')->get_status()===409,'Revisión antigua rechazada');
        exigir(editar($id,'save')->get_status()===200 && get_post_status($id)==='pending','Guardar no publica');
        $answer=editar($id);
        exigir($answer->get_status()===200 && $answer->get_data()['state']==='publish','Aprobación explícita');
        exigir($wpdb->get_var($wpdb->prepare("SELECT post_status FROM {$wpdb->posts} WHERE ID=%d",$id))==='publish','Confirmar MySQL');
        exigir(!in_array($id,cola(),true),'Desaparece de pendientes');
        wp_set_current_user(0);
        exigir(is_post_publicly_viewable(get_post($id)) && in_array($id,get_posts(['post_type'=>$kind,'post_status'=>'publish','fields'=>'ids','post__in'=>[$id]]),true),'Visible en la consulta pública');
    }
    foreach(['web','android','windows'] as $canal){
        foreach([31,34,35,36,37,38,32] as $uid)foreach(['post','mv_listing'] as $tipo)probar_cliente($canal,$uid,$tipo);
    }
    wp_set_current_user(32);
    $id=anuncio_qa('post');update_post_meta($id,'mv_suspended','1');
    exigir(editar($id)->get_status()===412 && get_post_status($id)==='pending','Bloqueo previo de suspensión');
    $id=anuncio_qa('post');
    $cambio=static function($data,$args)use($id){
      if((int)($args['ID']??0)===$id && $data['post_status']==='publish')$data['post_status']='draft';
      return $data;
    };
    add_filter('wp_insert_post_data',$cambio,90,2);
    exigir(editar($id)->get_status()===412 && get_post_status($id)==='draft','Sin falso positivo');
    remove_filter('wp_insert_post_data',$cambio,90);
    comprobar_decision_lectura();
    casos_de_estado();
    exigir(get_post_status($ids['normal'])==='pending','Entrada ordinaria sin cambios');
    for($i=0;$i<22;$i++)anuncio_qa('post');
    $uno=cola(1);$dos=cola(2);
    exigir(count($uno)===20 && count($dos)>0 && !array_intersect($uno,$dos),'Páginas disjuntas');
    probar_panel();
    probar_categorias_uma();
    wp_set_current_user(31);
    deactivate_plugins('uma-diagnostico-moderacion/uma-diagnostico-moderacion.php');
    deactivate_plugins($addon,true);
    exigir(!is_plugin_active($addon) && is_plugin_active($original),'Solo se retira la extensión');
}else{
    wp_set_current_user(31);$ids=get_option('prueba_uma');
    exigir(!is_plugin_active($addon)&&is_plugin_active($original),'Retorno al estado inicial');
    exigir(cola()===[$ids['mv_listing']],'Cola inicial tras retirar la corrección');
    exigir(!function_exists('UMA\\Revision2027\\iniciar'),'Sin filtros residuales');
}
exigir($correo===0,'Sin correos');
echo "WordPress $wp_version · $phase · $n comprobaciones superadas · correo $correo · HTTP interceptado $externo\n";
