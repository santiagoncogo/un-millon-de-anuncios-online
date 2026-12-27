<?php
/**
 * Plugin Name: UMA Flutter 2027 - Vista previa
 * Description: Interfaz unificada Flutter y borrado reversible de anuncios propios.
 * Version: 2.0.8.2
 */
defined('ABSPATH') || exit;
add_action('template_redirect', function () {
    if (is_admin() || !is_front_page() || is_feed() || is_preview() || is_customize_preview() || $_SERVER['REQUEST_METHOD'] !== 'GET') return;
    $mode = isset($_GET['uma2027']) && is_string($_GET['uma2027']) ? sanitize_key(wp_unslash($_GET['uma2027'])) : '';
    if ($mode === 'classic') return;
    $preview = $mode === 'flutter';
    $active = get_option('uma_flutter_home_enabled', '0') === '1';
    if (!$preview && !$active) return;
    // Do not intercept WordPress action, search or registration query routes.
    if (!$preview) foreach (array_keys($_GET) as $key) {
        if (!preg_match('/^(utm_[a-z_]+|gclid|fbclid|vista)$/D', $key)) return;
    }
    if (!$preview && wp_parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) !== wp_parse_url(home_url('/'), PHP_URL_PATH)) return;
    if (!defined('DONOTCACHEPAGE')) define('DONOTCACHEPAGE', true);
    do_action('litespeed_control_set_nocache','UMA Flutter bootstrap');
    $index = __DIR__ . '/app/index.html';
    if (!is_readable($index)) return;
    nocache_headers();
    if ($preview) header('X-Robots-Tag: noindex, nofollow');
    header('Content-Type: text/html; charset=UTF-8');
    if (($_GET['vista'] ?? '') === 'movil') {
        echo '<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>UMA · comprobación móvil</title><style>html,body{margin:0;background:#dcece2;display:grid;place-items:center;min-height:100vh}iframe{width:min(390px,100vw);height:min(844px,100vh);border:1px solid #08703e;border-radius:14px;background:white}</style></head><body><iframe title="UMA vista móvil 390 × 844" src="/?uma2027=flutter"></iframe></body></html>';
        exit;
    }
    $html = file_get_contents($index);
    if (!$preview) $html = str_replace('</head>', '<link rel="canonical" href="'.esc_url(home_url('/')).'"></head>', $html);
    $nonce = is_user_logged_in() ? wp_create_nonce('wp_rest') : '';
    $google = function_exists('uma1500_social_configured') && function_exists('uma1500_social_start_url') && uma1500_social_configured('google') ? uma1500_social_start_url('google') : '';
    echo str_replace('</head>', '<meta name="uma-rest-nonce" content="'.esc_attr($nonce).'"><meta name="uma-google-start" content="'.esc_attr($google).'"></head>', $html);
    exit;
}, -1);
add_action('admin_menu', function(){
    add_options_page('UMA Flutter','UMA Flutter','manage_options','uma-flutter-home',function(){
        if(!current_user_can('manage_options'))return;
        echo '<div class="wrap"><h1>Portada UMA Flutter</h1><p>Activar sustituye solamente la portada pública. WordPress, las rutas y las publicaciones se conservan. Para volver, desmarca esta opción o abre <code>/?uma2027=classic</code>.</p><form method="post" action="options.php">';
        settings_fields('uma_flutter_home'); 
        echo '<p><label><input type="checkbox" name="uma_flutter_home_enabled" value="1" '.checked(get_option('uma_flutter_home_enabled','0'),'1',false).'> Usar Flutter en la página principal</label></p>';
        submit_button();echo '</form><p><a href="'.esc_url(home_url('/?uma2027=flutter')).'">Abrir vista previa</a></p></div>';
    });
});
add_action('admin_init',function(){
    register_setting('uma_flutter_home','uma_flutter_home_enabled',[
        'type'=>'string','default'=>'0','sanitize_callback'=>static function($v){return $v==='1'?'1':'0';}
    ]);
});
add_action('rest_api_init', function () {
    register_rest_route('uma-flutter/v1', '/session', [
        'methods'=>'POST','permission_callback'=>function($r){
            if (!is_ssl() || !is_user_logged_in() || !wp_verify_nonce($r->get_header('X-WP-Nonce'),'wp_rest'))
                return new WP_Error('uma_auth','Sesión de WordPress requerida.', ['status'=>401]);
            return true;
        },
        'callback'=>function(){
            if (!function_exists('uma_windows_user_fingerprint') || !function_exists('uma_windows_profile')) return new WP_Error('uma_bridge','Servicio no disponible.',['status'=>503]);
            $user = wp_get_current_user();
            if (!$user->ID || (int)$user->user_status !== 0 || (is_multisite()&&!is_user_member_of_blog($user->ID))) return new WP_Error('uma_auth','Cuenta no disponible.',['status'=>403]);
            // Short-lived browser bearer; only its hash is stored. No token sent to anonymous visitors.
            $token='uw1_'.rtrim(strtr(base64_encode(random_bytes(32)),'+/','-_'),'=');
            $record=['user_id'=>(int)$user->ID,'created'=>time(),'expires'=>time()+3600,'device_name'=>'UMA Flutter Web','fingerprint'=>uma_windows_user_fingerprint($user),'revoked'=>false];
            if (!add_option('uma_win_token_'.hash('sha256',$token),$record,'',false)) return new WP_Error('uma_storage','No se pudo emitir sesión.',['status'=>503]);
            $r=new WP_REST_Response(['token'=>$token,'expires_at'=>$record['expires'],'profile'=>uma_windows_profile($user)]);
            $r->header('Cache-Control','private, no-store');return $r;
        }
    ]);
    register_rest_route('uma-flutter/v1', '/listings/(?P<id>[1-9][0-9]*)/trash',[
        'methods'=>'POST','permission_callback'=>function($r){return function_exists('uma_windows_bearer_permission')?uma_windows_bearer_permission($r):new WP_Error('uma_bridge','Servicio no disponible.',['status'=>503]);},
        'callback'=>function($r){
            return uma_windows_as_user($r,function()use($r){
                $id=(int)$r['id'];$post=get_post($id);
                if(!$post || $post->post_type!=='mv_listing' || (int)$post->post_author!==get_current_user_id() || !current_user_can('delete_post',$id)) return new WP_Error('uma_denied','Anuncio no disponible o sin permiso.',['status'=>403]);
                if(!defined('EMPTY_TRASH_DAYS') || EMPTY_TRASH_DAYS<=0) return new WP_Error('uma_trash_off','Papelera no habilitada.',['status'=>409]);
                if($post->post_status!=='trash'&&!wp_trash_post($id))return new WP_Error('uma_trash_failed','No se confirmó la retirada.',['status'=>503]);
                $out=new WP_REST_Response(['id'=>$id,'status'=>'trash']);$out->header('Cache-Control','private, no-store');return $out;
            });
        }
    ]);
});

// Only published public transport fields, matching the existing public service page.
function uma_flutter_public_transport($post) {
    $id = (int)$post->ID;
    $meta = static function($key) use ($id) { return get_post_meta($id, 'uma_transport_'.$key, true); };
    $str = static function($val) { return is_scalar($val) ? wp_strip_all_tags((string)$val) : ''; };
    $cats = wp_get_post_terms($id,'uma_transport_category');
    $categories = [];
    if (!is_wp_error($cats)) foreach ($cats as $cat) $categories[]=['id'=>(int)$cat->term_id,'name'=>$cat->name,'slug'=>$cat->slug];
    $image_ids = [(int)get_post_thumbnail_id($id)];
    $gallery = $meta('gallery');
    if (is_array($gallery)) foreach ($gallery as $item) {
        if (is_numeric($item)) $image_ids[]=(int)$item;
        elseif (is_array($item) && isset($item['id'])) $image_ids[]=(int)$item['id'];
    }
    $images=[];
    foreach(array_slice(array_unique(array_filter($image_ids)),0,12) as $img){
        $url=wp_get_attachment_image_url($img,'full');
        if($url && strpos($url,home_url('/'))===0) $images[]=['url'=>$url,'full_url'=>$url];
    }
    $wa=$str($meta('whatsapp'));
    if(function_exists('uma_transport_normalize_phone')) $wa=uma_transport_normalize_phone($wa);
    $wa=preg_replace('/[^0-9]/','',$wa);
    $author=get_user_by('id',$post->post_author);
    return ['id'=>$id,'transport_service'=>true,'status'=>'publish','url'=>get_permalink($id),
        'title'=>$str(get_the_title($id)),'description'=>$str($post->post_content),'excerpt'=>$str($post->post_excerpt),
        'price'=>is_numeric($meta('price_value'))?(float)$meta('price_value'):null,'currency'=>'XAF',
        'price_label'=>$str($meta('price_label')),'availability'=>$str($meta('availability')),
        'vehicle'=>trim($str($meta('brand')).' '.$str($meta('model'))),
        'location'=>['city'=>$str($meta('city_label')),'country'=>'Guinea Ecuatorial'],
        'route'=>['origin'=>$str($meta('route_origin')),'destination'=>$str($meta('route_destination'))],
        'categories'=>$categories,'images'=>$images,'public_contact'=>['whatsapp'=>$wa],
        'author'=>['name'=>$author?$author->display_name:''],'published_at'=>get_post_time('c',true,$post),
        'updated_at'=>get_post_modified_time('c',true,$post)];
}
add_action('rest_api_init',function(){
    $reply=static function($data){$r=new WP_REST_Response(['success'=>true,'data'=>$data]);$r->header('Cache-Control','no-store');return $r;};
    register_rest_route('uma-flutter/v1','/transport/services',[
        'methods'=>'GET','permission_callback'=>'__return_true','callback'=>static function($r)use($reply){
            $page=max(1,min(20,(int)($r['page']??1)));
            $q=new WP_Query(['post_type'=>'uma_transport','post_status'=>'publish','has_password'=>false,'posts_per_page'=>24,'paged'=>$page,'orderby'=>'ID','order'=>'ASC','ignore_sticky_posts'=>true]);
            return $reply(['items'=>array_map('uma_flutter_public_transport',$q->posts),'pagination'=>['page'=>$page,'total'=>(int)$q->found_posts,'has_next'=>$page<(int)$q->max_num_pages]]);
        }
    ]);
    register_rest_route('uma-flutter/v1','/transport/services/(?P<id>[1-9][0-9]*)',[
        'methods'=>'GET','permission_callback'=>'__return_true','callback'=>static function($r)use($reply){
            $p=get_post((int)$r['id']);
            if(!$p||$p->post_type!=='uma_transport'||$p->post_status!=='publish'||$p->post_password!=='')return new WP_Error('uma_not_found','Servicio no disponible',['status'=>404]);
            return $reply(uma_flutter_public_transport($p));
        }
    ]);
});

// Same-origin browser session renewal and native account access. Never store the
// user's password, OAuth credential or recovery request body in this plugin.
function uma_flutter_origin_ok() {
    if (!is_ssl()) return false;
    $origin = isset($_SERVER['HTTP_ORIGIN']) ? rtrim((string)$_SERVER['HTTP_ORIGIN'],'/') : '';
    $home = wp_parse_url(home_url('/'));
    $expected = $home['scheme'].'://'.$home['host'].(isset($home['port'])?':'.$home['port']:'');
    if ($origin !== '' && $origin !== $expected) return false;
    $fetch = $_SERVER['HTTP_SEC_FETCH_SITE'] ?? '';
    return $fetch === '' || $fetch === 'same-origin' || $fetch === 'none';
}
function uma_flutter_account_limit($action) {
    $ip = (string)($_SERVER['REMOTE_ADDR'] ?? 'unknown');
    $key = 'uma_fa_'.substr(hash_hmac('sha256',$action.'|'.$ip,wp_salt('nonce')),0,40);
    $max = $action === 'login' ? 6 : 3;
    $count = (int)get_transient($key);
    if ($count >= $max) return false;
    set_transient($key,$count+1,$action === 'login' ? 300 : 600);
    return true;
}
function uma_flutter_account_token($user,$web) {
    if (!($user instanceof WP_User) || !$user->ID || (int)$user->user_status !== 0 || (is_multisite()&&!is_user_member_of_blog($user->ID)))
        return new WP_Error('uma_auth','Cuenta no disponible.',['status'=>403]);
    if (!function_exists('uma_windows_user_fingerprint') || !function_exists('uma_windows_profile'))
        return new WP_Error('uma_bridge','Servicio no disponible.',['status'=>503]);
    $token='uw1_'.rtrim(strtr(base64_encode(random_bytes(32)),'+/','-_'),'=');
    $now=time();
    $ttl=$web?3600:min(30*DAY_IN_SECONDS,defined('UMA_WINDOWS_TOKEN_TTL')?(int)UMA_WINDOWS_TOKEN_TTL:30*DAY_IN_SECONDS);
    $rec=['user_id'=>(int)$user->ID,'created'=>$now,'expires'=>$now+$ttl,'device_name'=>$web?'UMA Flutter Web':'UMA Flutter','fingerprint'=>uma_windows_user_fingerprint($user),'revoked'=>false];
    if (!add_option('uma_win_token_'.hash('sha256',$token),$rec,'',false)) return new WP_Error('uma_storage','Sesión no disponible.',['status'=>503]);
    $r=new WP_REST_Response(['token'=>$token,'expires_at'=>$rec['expires'],'profile'=>uma_windows_profile($user)]);
    $r->header('Cache-Control','private, no-store');return $r;
}
add_action('wp_ajax_uma_flutter_session_nonce',function(){
    nocache_headers();header('Cache-Control: private, no-store');
    if (!uma_flutter_origin_ok() || !is_user_logged_in()) wp_send_json(['success'=>false],401);
    wp_send_json(['nonce'=>wp_create_nonce('wp_rest')]);
});
add_action('wp_ajax_nopriv_uma_flutter_session_nonce',function(){
    nocache_headers();header('Cache-Control: private, no-store');wp_send_json(['success'=>false],401);
});
add_action('rest_api_init',function(){
    foreach(['login','register','recover'] as $action){
        register_rest_route('uma-flutter/v1','/account/'.$action,[
            'methods'=>'POST','permission_callback'=>function(){
                return uma_flutter_origin_ok()?true:new WP_Error('uma_origin','Acceso no permitido.',['status'=>403]);
            },
            'callback'=>function($r)use($action){
                if(!uma_flutter_account_limit($action))return new WP_Error('uma_rate','Intenta más tarde.',['status'=>429]);
                $data=$r->get_json_params();
                if(!is_array($data)||strlen($r->get_body())>8192)return new WP_Error('uma_fields','Revisa los campos.',['status'=>400]);
                $str=static function($k)use($data){return isset($data[$k])&&is_string($data[$k])?trim($data[$k]):'';};
                $user=$str('usuario');
                if($action==='recover'){
                    if(!$user||strlen($user)>254)return new WP_Error('uma_fields','Revisa los campos.',['status'=>400]);
                    if (function_exists('mv_find_user_by_identifier')) {
                        $found=mv_find_user_by_identifier($user);
                        if($found instanceof WP_User) $user=$found->user_login;
                    }
                    retrieve_password($user);
                    $out=new WP_REST_Response(['success'=>true]);$out->header('Cache-Control','private, no-store');return $out;
                }
                $password=isset($data['password'])&&is_string($data['password'])?$data['password']:'';
                if(!$password||strlen($password)>256)return new WP_Error('uma_fields','Revisa los campos.',['status'=>400]);
                if($action==='register'){
                    $name=$str('nombre');$phone=$str('telefono');$email=$str('email');
                    if(($data['consent']??false)!==true||strlen($password)<8||strlen($name)<2||strlen($name)>150||!preg_match('/^\+?[0-9 ()-]{6,24}$/D',$phone)||($email!==''&&(!is_email($email)||strlen($email)>254)))
                        return new WP_Error('uma_fields','Revisa los campos.',['status'=>400]);
                    $route='/msv/v1/registro';$fields=['nombre'=>$name,'telefono'=>$phone,'email'=>$email,'password'=>$password];
                }else{
                    if(!$user||strlen($user)>254)return new WP_Error('uma_fields','Revisa los campos.',['status'=>400]);
                    $route='/msv/v1/login';$fields=['usuario'=>$user,'password'=>$password];
                }
                // Delegate to the original registered REST handlers, including
                // their validation, permissions, cookies, identity and roles.
                $inner=new WP_REST_Request('POST',$route);
                $inner->set_header('Content-Type','application/json');
                $inner->set_body(wp_json_encode($fields));
                $result=rest_do_request($inner);
                $body=$result->get_data();
                if($result->get_status()>=400||!is_array($body)||empty($body['success'])||empty($body['user_id'])||(int)$body['user_id']!==get_current_user_id())
                    return new WP_Error('uma_access','No se confirmó el acceso.',['status'=>$action==='register'?409:401]);
                $u=wp_get_current_user();
                if($action==='register'&&!in_array('subscriber',(array)$u->roles,true))return new WP_Error('uma_role','Cuenta no disponible.',['status'=>403]);
                return uma_flutter_account_token($u,$r->get_header('X-UMA-Client')==='web');
            }
        ]);
    }
});

add_action('rest_api_init',function(){
    register_rest_route('uma-flutter/v1','/account/logout',[
        'methods'=>'POST','permission_callback'=>function($r){
            return uma_flutter_origin_ok()&&is_user_logged_in()&&wp_verify_nonce($r->get_header('X-WP-Nonce'),'wp_rest')?true:new WP_Error('uma_auth','Sesión requerida.',['status'=>401]);
        },
        'callback'=>function(){wp_logout();$out=new WP_REST_Response(['success'=>true]);$out->header('Cache-Control','private, no-store');return $out;}
    ]);
});
