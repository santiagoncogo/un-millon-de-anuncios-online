<?php
defined('ABSPATH') || exit;
function uma156_listing($id) {
    $p=get_post($id);
    if(!$p)return false;
    if(function_exists('mv_native_is_listing'))return mv_native_is_listing($id);
    if(function_exists('uma_marketplace_lifecycle_is_listing'))return uma_marketplace_lifecycle_is_listing($p);
    return $p->post_type==='mv_listing'||($p->post_type==='post'&&get_post_meta($id,'mv_is_marketplace',true)==='1');
}
function uma156_expired($id){
    if(function_exists('mv_listing_is_expired'))return mv_listing_is_expired($id);
    if(function_exists('mv_native_is_expired'))return mv_native_is_expired($id);
    $raw=get_post_meta($id,'mv_expires_at',true);
    if(is_numeric($raw))$ts=(int)$raw;
    elseif(is_string($raw)&&trim($raw)!==''){$ts=strtotime(trim($raw).' UTC');if(!$ts)return true;}
    elseif(function_exists('uma_marketplace_lifecycle_expiration'))$ts=uma_marketplace_lifecycle_expiration($id);
    else $ts=0;
    return $ts>0 && $ts<=time();
}
function uma156_route() {
    if (is_admin() || is_feed() || is_preview() || is_customize_preview() || is_embed() || is_404() || ($_SERVER['REQUEST_METHOD']??'')!=='GET') return '';
    $path=wp_parse_url($_SERVER['REQUEST_URI']??'/',PHP_URL_PATH);
    if (!is_string($path)||substr($path,0,2)==='//'||strpos($path,'..')!==false) return '';
    $path=trailingslashit($path);
    $args=[];
    foreach($_GET as $key=>$value){
        if(!is_string($value)||strlen($value)>400)return '';
        if(preg_match('/^(uma2027|mv_lang|utm_[a-z_]+|gclid|fbclid|vista)$/D',$key))continue;
        if(!in_array($key,['categoria','tipo','sector','id','s','q','ciudad','pais','modalidad','fecha','usuario','profesion','experiencia','salario','contrato','disponibilidad','lugar','provincia','ubicacion','palabra','origen','destino','pasajeros'],true))return '';
        $args[$key]=sanitize_text_field(wp_unslash($value));
    }
    if(is_singular()&&get_queried_object_id()&&get_post_field('post_password',get_queried_object_id())!=='')return '';
    if(is_category())return '/categorias/?id='.(int)get_queried_object_id();
    if(is_search())return '/buscar/?s='.rawurlencode(get_search_query(false));
    if(is_singular(['mv_listing','post','uma_transport'])){
        $id=get_queried_object_id();
        if(get_post_status($id)!=='publish')return '';
        if(get_post_type($id)==='uma_transport')return '/anuncios/?type=transport&id='.(int)$id;
        if(uma156_listing($id))return '/anuncios/?id='.(int)$id;
        return '';
    }
    // Keep all administrative, payment, OAuth and unknown plugin endpoints outside the router.
    $native=explode(' ','directorio-empresarial empresas catalogos clinicas directorios-clinicas farmacias directorios-farmacias canales-y-redes contactar-publicidad solicitud-publicidad planes-de-pago publicidad espacios-publicitarios tarifas-comerciales publica-tu-negocio categorias directorios crear-directorio comunidad-whatsapp canales-de-whatsapp grupos-de-whatsapp vincular-canal-whatsapp vincular-grupo-whatsapp publicar publicar-anuncio transporte empleos buscar-empleo buscar-talento mi-perfil-talento publicar-empleo perfil mi-cuenta mis-anuncios acceder notificaciones anuncios planes planes-publicacion video-stock publicacion aplicacion publicar-transporte vincular-transporte registrar-conductor-transporte registrar-empresa-transporte solicitar-transporte buscar-taxi buscar-autobus buscar-mudanzas transporte-mercancias empresas-de-transporte buscar-transporte buscar-transporte-avanzado explorar-transportes transporte-cerca-de-mi comparar-transportes rutas-de-transporte transporte-para-eventos solicitar-publicidad editar-anuncio panel-admin-publicaciones app-recordatorios app-almacenamiento inmobiliarias educacion tiendas-productos');
    if(!is_front_page() && (!is_page()||get_post_status(get_queried_object_id())!=='publish'||!in_array(trim($path,'/'),$native,true)))return '';
    return ($path==='/'?'/':$path).($args?'?'.http_build_query($args,'','&',PHP_QUERY_RFC3986):'');
}
function uma156_problem($status){return new WP_Error('uma_update','No se confirmó la operación.',['status'=>$status]);}
function uma156_revision($p){return hash('sha256',wp_json_encode([$p->ID,$p->post_modified_gmt,$p->post_title,$p->post_content,$p->post_status,$p->post_author]));}
function uma156_edit_data($p){
    $rich=wp_strip_all_tags($p->post_content)!==$p->post_content || has_blocks($p) || strpos($p->post_content,'[')!==false;
    $last=(int)get_post_meta($p->ID,'_edit_last',true);
    return ['id'=>(int)$p->ID,'title'=>$p->post_title,'actor'=>get_current_user_id(),'content'=>$rich?wp_strip_all_tags(strip_shortcodes($p->post_content)):$p->post_content,'rich'=>$rich,'revision'=>uma156_revision($p),'state'=>$p->post_status,'last_editor'=>$last&&current_user_can('edit_others_posts')?get_the_author_meta('display_name',$last):'','can_publish'=>$p->post_status==='pending'&&current_user_can('edit_others_posts')&&current_user_can(get_post_type_object($p->post_type)->cap->publish_posts)];
}
function uma156_edit($r){
    global $wpdb;
    $id=(int)$r->get_url_params()['id'];$write=$r->get_method()==='POST';
    $lock='uma-edit-'.get_current_blog_id().'-'.$id;
    if($write && !$wpdb->get_var($wpdb->prepare('SELECT GET_LOCK(%s, 2)',$lock)))return uma156_problem(409);
    try{
        if($write)clean_post_cache($id);
        $p=get_post($id);$uid=get_current_user_id();
        if(!$uid||!$p||!uma156_listing($id)||$p->post_password!==''||!in_array($p->post_status,['pending','publish','draft'],true)||!current_user_can('edit_post',$id)||((int)$p->post_author!==$uid&&!current_user_can('edit_others_posts')))return uma156_problem(403);
        $data=uma156_edit_data($p);
        if(!$write)return uma153_response($data);
        if(!is_string($r['revision'])||!hash_equals($data['revision'],$r['revision']))return uma156_problem(409);
        $intent=$r['intent'];
        if(!in_array($intent,['save','approve'],true)||($intent==='approve'&&!$data['can_publish']))return uma156_problem(403);
        if(!is_string($r['title'])||!is_string($r['content']))return uma156_problem(422);
        $title=sanitize_text_field($r['title']);$content=$r['content'];
        if($title===''||strlen($title)>1000||strlen($content)>200000||trim($content)==='')return uma156_problem(422);
        $post=['ID'=>$id,'post_title'=>$title];
        if($content!==$data['content']){
            if($data['rich']||strpos($content,'[')!==false||wp_strip_all_tags($content)!==$content)return uma156_problem(422);
            $post['post_content']=sanitize_textarea_field($content);
        }
        if($intent==='approve')$post['post_status']='publish';
        elseif($p->post_status==='publish'&&!current_user_can(get_post_type_object($p->post_type)->cap->publish_posts))$post['post_status']='pending';
        if(wp_revisions_enabled($p))wp_save_post_revision($id);
        $ok=wp_update_post(wp_slash($post),true);
        if(!$ok||is_wp_error($ok))return uma156_problem(503);
        update_post_meta($id,'_edit_last',$uid);
        do_action('uma156_listing_updated',$id,$uid,$intent);
        return uma153_response(uma156_edit_data(get_post($id))+['saved'=>true]);
    }finally{if($write)$wpdb->get_var($wpdb->prepare('SELECT RELEASE_LOCK(%s)',$lock));}
}
add_action('rest_api_init',function(){
    register_rest_route('uma-flutter/v1','/publication/categories',['methods'=>'GET','permission_callback'=>'__return_true','callback'=>function(){
        return function_exists('mv_v1060_category_tree')?uma153_response(['items'=>mv_v1060_category_tree()]):uma156_problem(503);
    }]);
    register_rest_route('uma-flutter/v1','/page',['methods'=>'GET','permission_callback'=>'__return_true','callback'=>function($r){
        $path=$r->get_param('path');
        if(!is_string($path)||!in_array($path,['/contacto/','/privacidad/','/terminos/','/ayuda-transporte/','/transporte-legal/','/aviso-legal/','/cookies/','/seguridad/','/sobre-nosotros/','/centro-de-informacion/','/nuestros-servicios/','/contacto-legal/','/metodos-de-pago/','/roles-permisos/','/servicios-digitales/'],true))return uma156_problem(404);
        $p=get_page_by_path(trim($path,'/'),OBJECT,['page']);
        if(!$p||$p->post_status!=='publish'||$p->post_password!==''||!is_post_publicly_viewable($p))return uma156_problem(404);
        // Do not execute embedded forms, private shortcodes, block callbacks or scripts.
        $body=wp_strip_all_tags(preg_replace('#</(?:h[1-6]|p|li|div)>|<br\s*/?>#i',"\n",strip_shortcodes($p->post_content)));
        $rows=array_values(array_filter(array_map('trim',preg_split('/[\r\n]+/',html_entity_decode($body,ENT_QUOTES,'UTF-8')))));
        return uma153_response(['title'=>get_the_title($p),'paragraphs'=>$rows]);
    }]);
    $guard=static function($r){return function_exists('uma_windows_bearer_permission')&&function_exists('uma_windows_as_user')?uma_windows_bearer_permission($r):uma156_problem(503);};
    register_rest_route('uma-flutter/v1','/listings/(?P<id>[1-9][0-9]{0,14})/edit',['methods'=>['GET','POST'],'permission_callback'=>$guard,'callback'=>function($r){return uma_windows_as_user($r,function()use($r){return uma156_edit($r);});}]);
    register_rest_route('uma-flutter/v1','/moderation',['methods'=>'GET','permission_callback'=>$guard,'callback'=>function($r){return uma_windows_as_user($r,function()use($r){
        if(!current_user_can('edit_others_posts'))return uma156_problem(403);
        $page=max(1,min(1000,(int)$r['page']));
        $q=new WP_Query(['post_type'=>'mv_listing','post_status'=>'pending','has_password'=>false,'posts_per_page'=>20,'paged'=>$page,'orderby'=>'ID','order'=>'ASC']);
        $out=[];foreach($q->posts as $p)if(current_user_can('edit_post',$p->ID)&&uma156_listing($p->ID))$out[]=['id'=>$p->ID,'title'=>$p->post_title,'author'=>get_the_author_meta('display_name',$p->post_author)];
        return uma153_response(['items'=>$out,'actor'=>get_current_user_id(),'more'=>$page<$q->max_num_pages]);
    });}]);
});
