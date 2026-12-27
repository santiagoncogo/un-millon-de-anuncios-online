<?php
/**
 * Plugin Name: UMA Flutter 2027
 * Description: Interfaz unificada Flutter y borrado reversible de anuncios propios.
 * Version: 2.0.14.2
 */
defined('ABSPATH') || exit;
require_once __DIR__.'/extensions.php';
require_once __DIR__.'/jobs.php';
require_once __DIR__.'/campaigns.php';
require_once __DIR__.'/profile.php';
require_once __DIR__.'/mobility.php';
require_once __DIR__.'/inbox157.php';
require_once __DIR__.'/directory.php';
require_once __DIR__.'/reactions.php';
require_once __DIR__.'/updates157.php';
add_action('template_redirect', function () {
    $route=uma156_route();
    if ($route==='')return;
    $mode = isset($_GET['uma2027']) && is_string($_GET['uma2027']) ? sanitize_key(wp_unslash($_GET['uma2027'])) : '';
    if ($mode === 'classic') return;
    $preview = $mode === 'flutter';
    $active = get_option('uma_flutter_home_enabled', '0') === '1';
    if (!$preview && !$active) return;
    if (!defined('DONOTCACHEPAGE')) define('DONOTCACHEPAGE', true);
    do_action('litespeed_control_set_nocache','UMA Flutter bootstrap');
    $index = __DIR__ . '/app/index.html';
    if (!is_readable($index)) return;
    nocache_headers();
    header('Cache-Control: private, no-cache, no-store, must-revalidate');
    if ($preview) header('X-Robots-Tag: noindex, nofollow');
    header('Content-Type: text/html; charset=UTF-8');
    if (($_GET['vista'] ?? '') === 'movil') {
        echo '<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>UMA · comprobación móvil</title><style>html,body{margin:0;background:#dcece2;display:grid;place-items:center;min-height:100vh}iframe{width:min(390px,100vw);height:min(844px,100vh);border:1px solid #08703e;border-radius:14px;background:white}</style></head><body><iframe title="UMA vista móvil 390 × 844" src="'.esc_url(add_query_arg('uma2027','flutter',remove_query_arg('vista'))).'" ></iframe></body></html>';
        exit;
    }
    $html = file_get_contents($index);
    if (!$preview) $html = str_replace('</head>', '<link rel="canonical" href="'.esc_url(home_url(wp_parse_url($_SERVER['REQUEST_URI'],PHP_URL_PATH))).'"></head>', $html);
    $nonce = is_user_logged_in() ? wp_create_nonce('wp_rest') : '';
    $google = function_exists('uma1500_social_configured') && function_exists('uma1500_social_start_url') && uma1500_social_configured('google') ? uma1500_social_start_url('google') : '';
    echo str_replace('</head>', '<meta name="uma-route" content="'.esc_attr($route).'"><meta name="uma-rest-nonce" content="'.esc_attr($nonce).'"><meta name="uma-google-start" content="'.esc_attr($google).'"></head>', $html);
    exit;
}, -1);
add_action('admin_menu', function(){
    add_options_page('UMA Flutter','UMA Flutter','manage_options','uma-flutter-home',function(){
        if(!current_user_can('manage_options'))return;
        echo '<div class="wrap"><h1>Portada UMA Flutter</h1><p>Activa la portada y las rutas compatibles con la interfaz unificada. WordPress, las rutas y las publicaciones se conservan. Para volver, desmarca esta opción o abre <code>/?uma2027=classic</code>.</p><form method="post" action="options.php">';
        settings_fields('uma_flutter_home'); 
        echo '<p><label><input type="checkbox" name="uma_flutter_home_enabled" value="1" '.checked(get_option('uma_flutter_home_enabled','0'),'1',false).'> Usar Flutter en la portada y rutas compatibles</label></p>';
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
                if(!$post || !uma156_listing($id) || (int)$post->post_author!==get_current_user_id() || !current_user_can('delete_post',$id)) return new WP_Error('uma_denied','Anuncio no disponible o sin permiso.',['status'=>403]);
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
        'seats'=>(int)$meta('seats'),'vehicle'=>trim($str($meta('brand')).' '.$str($meta('model'))),
        'location'=>['city'=>$str($meta('city_label')),'country'=>'Guinea Ecuatorial'],
        'route'=>['origin'=>$str($meta('route_origin')),'destination'=>$str($meta('route_destination'))],
        'service_kind'=>$str($meta('service_kind')), 'service_zone'=>$str($meta('service_zone')), 'schedule'=>$str($meta('schedule')), 'company_linked'=>(int)$meta('company_id')>0&&get_post_status((int)$meta('company_id'))==='publish', 'categories'=>$categories,'images'=>$images,'public_contact'=>['whatsapp'=>$wa],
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
// Generate a fresh social nonce in the active browser session, including
// after logout. The target is always the theme's own Google handler.
function uma_flutter_google_start() {
    nocache_headers();
    if(!uma_flutter_origin_ok() || (($_SERVER['HTTP_SEC_FETCH_SITE']??'')!=='same-origin' && !wp_get_referer()) ||
        !function_exists('uma1500_social_start_url') || !function_exists('uma1500_social_configured') || !uma1500_social_configured('google')){
        wp_die('Google no disponible.', '', ['response'=>403]);
    }
    // Never turn an uncomplicated login into an account-link operation.
    if(is_user_logged_in())wp_die('Ya tienes una sesión activa. Vuelve a UMA.', '', ['response'=>409]);
    $window=$_GET['uma_window']??'';
    if(!is_string($window)||!preg_match('/^[a-f0-9]{32}$/D',$window))wp_die('Solicitud no válida.', '', ['response'=>400]);
    $url=html_entity_decode(uma1500_social_start_url('google'),ENT_QUOTES,'UTF-8');
    wp_safe_redirect(add_query_arg('uma_window',$window,$url));
    exit;
}
add_action('admin_post_nopriv_uma_flutter_google_start','uma_flutter_google_start');
add_action('admin_post_uma_flutter_google_start','uma_flutter_google_start');
// The theme uses wp_safe_redirect for PKCE. Permit only Google's exact host
// for the verified anonymous Google start handler, never for other redirects.
add_filter('allowed_redirect_hosts',static function($hosts,$host){
    if($host==='accounts.google.com' && doing_action('admin_post_nopriv_uma1500_social_start') &&
       ($_GET['provider']??'')==='google' && is_string($_GET['_wpnonce']??null) &&
       wp_verify_nonce(wp_unslash($_GET['_wpnonce']),'uma1500_social_start_google')){
        $hosts[]='accounts.google.com';
    }
    return $hosts;
},10,2);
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
                    // Keep the same response for unknown or mail-less accounts.
                    // Never send a reset to a partial phone match or synthetic address.
                    $found=get_user_by(is_email($user)?'email':'login',$user);
                    if(!$found && function_exists('mv_find_user_by_identifier') && preg_match('/^\+?[0-9 ()-]{6,24}$/D',$user)){
                        $candidate=mv_find_user_by_identifier($user);
                        if($candidate instanceof WP_User){
                            $digits=static function($v){
                                $n=preg_replace('/[^0-9]/','',(string)$v);
                                return preg_replace('/^(?:00)?240(?=[0-9]{9}$)/','',$n);
                            };
                            $wanted=$digits($user);
                            foreach(['mv_phone','telefono','billing_phone','phone','mv_whatsapp','whatsapp','phone_number'] as $field){
                                if(strlen($wanted)>=6 && $digits(get_user_meta($candidate->ID,$field,true))===$wanted){$found=$candidate;break;}
                            }
                        }
                    }
                    if($found instanceof WP_User && is_email($found->user_email) && !preg_match('/\.local$/i',$found->user_email)){
                        $sent=retrieve_password($found->user_login);
                        if(is_wp_error($sent))do_action('uma_flutter_recovery_error',$sent->get_error_code());
                    }
                    $out=new WP_REST_Response(['success'=>true]);$out->header('Cache-Control','private, no-store');return $out;
                }
                $password=isset($data['password'])&&is_string($data['password'])?$data['password']:'';
                if(!$password||strlen($password)>256)return new WP_Error('uma_fields','Revisa los campos.',['status'=>400]);
                if($action==='register'){
                    $name=$str('nombre');$phone=$str('telefono');$email=$str('email');
                    if(($data['consent']??false)!==true||strlen($password)<8||strlen($name)<2||strlen($name)>150||!preg_match('/^\+?[0-9 ()-]{6,24}$/D',$phone)||!preg_match('/^[0-9]{6,15}$/D',preg_replace('/[^0-9]/','',$phone))||($email!==''&&(!is_email($email)||strlen($email)>254)))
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

// Native v153: use the active theme's existing moderated WhatsApp and transport records.
function uma153_response($data) {
    $r=new WP_REST_Response($data);$r->header('Cache-Control','private, no-store');return $r;
}
function uma153_short($v,$max=200) {if(!is_scalar($v))return '';$clean=sanitize_text_field((string)$v);return function_exists('mb_substr')?mb_substr($clean,0,$max):wp_html_excerpt($clean,$max,'');}
function uma157_valid_contact_number($value) {
    return is_string($value) && preg_match('/^\+?[0-9 ()-]{6,40}$/D',$value)
        && preg_match('/^[0-9]{6,15}$/D',preg_replace('/[^0-9]/','',$value));
}
function uma157_valid_service_date($value) {
    if($value==='')return true;
    return is_string($value) && preg_match('/^(\d{4})-(\d{2})-(\d{2})$/D',$value,$parts)
        && checkdate((int)$parts[2],(int)$parts[3],(int)$parts[1]);
}
function uma153_wa_url($raw,$type) {
    if(!function_exists('uma_v2082_validate_whatsapp_url')||!is_string($raw))return '';
    $url=uma_v2082_validate_whatsapp_url($raw,$type);if(!$url)return '';
    $p=wp_parse_url($url);if(!empty($p['user'])||!empty($p['pass'])||(!empty($p['port'])&&(int)$p['port']!==443))return '';
    return 'https://'.strtolower($p['host']).rtrim($p['path'],'/');
}
add_action('rest_api_init',function(){
    register_rest_route('uma-flutter/v1','/community',[
      'methods'=>'GET','permission_callback'=>'__return_true','callback'=>function(){
        if(!function_exists('uma_v2084_categories'))return new WP_Error('uma_unavailable','Comunidad no disponible',['status'=>503]);
        $items=[];$seen=[];
        foreach(['channel','group'] as $type){
          $approved_key='uma2084_approved_'.$type;
          $users=get_users(['number'=>500,'fields'=>['ID','display_name'],'orderby'=>'display_name','order'=>'ASC','meta_query'=>['relation'=>'OR',['key'=>$approved_key,'compare'=>'EXISTS'],['key'=>'uma2082_wa_directory_public','value'=>'1']]]);
          foreach($users as $u){
            $a=get_user_meta($u->ID,$approved_key,true);
            if(is_array($a)&&(!empty($a['disabled'])||(!empty($a['expires_at'])&&(int)$a['expires_at']<=time())))continue;
            $legacy='1'===(string)get_user_meta($u->ID,'uma2082_wa_directory_public',true);
            $raw=is_array($a)&&!empty($a['url'])?$a['url']:($legacy?get_user_meta($u->ID,'mv_whatsapp_'.$type,true):'');
            $url=uma153_wa_url($raw,$type);if(!$url||isset($seen[$url]))continue;
            $seen[$url]=true;$items[]=['type'=>$type,'url'=>$url,'title'=>uma153_short($u->display_name,140),'category'=>uma153_short($a['category']??'Otros'),'description'=>uma153_short($a['description']??'',300)];
          }
          if(function_exists('mv_marketplace_listing_post_types')&&function_exists('uma_v2086_get_listing_wa')){
            $types=mv_marketplace_listing_post_types();
            if(is_array($types)&&$types){
              $q=new WP_Query(['post_type'=>$types,'post_status'=>'publish','has_password'=>false,'posts_per_page'=>150,'no_found_rows'=>true,'meta_query'=>['relation'=>'OR',['key'=>'_uma_whatsapp_'.$type,'compare'=>'EXISTS'],['key'=>'_uma_whatsapp_link','compare'=>'EXISTS']]]);
              foreach($q->posts as $p){$url=uma153_wa_url(uma_v2086_get_listing_wa($p->ID,$type),$type);if(!$url||isset($seen[$url]))continue;$seen[$url]=true;$items[]=['type'=>$type,'url'=>$url,'title'=>uma153_short(get_the_title($p),140),'category'=>function_exists('uma_v2086_listing_category')?uma153_short(uma_v2086_listing_category($p->ID)):'Otros','description'=>uma153_short(wp_trim_words(get_the_excerpt($p),22),300),'image'=>get_the_post_thumbnail_url($p,'medium')?:''];}
            }
          }
        }
        return uma153_response(['items'=>$items,'categories'=>uma_v2084_categories()]);
    }]);
    register_rest_route('uma-flutter/v1','/community/mine',[
      'methods'=>'GET','permission_callback'=>function($r){return function_exists('uma_windows_bearer_permission')?uma_windows_bearer_permission($r):new WP_Error('uma_bridge','Servicio no disponible',['status'=>503]);},'callback'=>function($r){return uma_windows_as_user($r,function(){
        $items=[];foreach(['channel','group'] as $type){$uid=get_current_user_id();$a=get_user_meta($uid,'uma2084_approved_'.$type,true);$p=get_user_meta($uid,'uma2084_pending_'.$type,true);
          if(is_array($a)&&!empty($a['url']))$items[]=['type'=>$type,'status'=>!empty($a['disabled'])||(!empty($a['expires_at'])&&(int)$a['expires_at']<=time())?'inactive':'approved','category'=>uma153_short($a['category']??''),'url'=>uma153_wa_url($a['url'],$type)];
          if(is_array($p)&&!empty($p['url']))$items[]=['type'=>$type,'status'=>'pending','category'=>uma153_short($p['category']??''),'url'=>uma153_wa_url($p['url'],$type)];
        }return uma153_response(['items'=>$items]);
      });}]);
    register_rest_route('uma-flutter/v1','/community/submit',[
      'methods'=>'POST','permission_callback'=>function($r){return function_exists('uma_windows_bearer_permission')?uma_windows_bearer_permission($r):new WP_Error('uma_bridge','Servicio no disponible',['status'=>503]);},'callback'=>function($r){return uma_windows_as_user($r,function()use($r){
        if(!function_exists('uma_v2084_categories'))return new WP_Error('uma_unavailable','Comunidad no disponible',['status'=>503]);
        $type=uma153_short($r['type'],12);if(!in_array($type,['channel','group'],true))return new WP_Error('uma_invalid','Tipo inválido',['status'=>400]);
        $url=uma153_wa_url($r['url'],$type);$cat=uma153_short($r['category']);$desc=uma153_short($r['description'],300);
        if(!$url||!in_array($cat,uma_v2084_categories(),true))return new WP_Error('uma_invalid','Enlace o categoría inválidos',['status'=>400]);
        $key='uma2084_pending_'.$type;$uid=get_current_user_id();$old=get_user_meta($uid,$key,true);
        if(is_array($old)&&!empty($old['url'])){if(uma153_wa_url($old['url'],$type)===$url)return uma153_response(['status'=>'pending']);return new WP_Error('uma_pending','Ya hay una solicitud pendiente',['status'=>409]);}
        $ok=add_user_meta($uid,$key,['url'=>$url,'category'=>$cat,'description'=>$desc,'submitted'=>current_time('mysql')],true);
        if(!$ok)return new WP_Error('uma_pending','No se confirmó el guardado',['status'=>409]);
        return uma153_response(['status'=>'pending']);
      });}]);
    register_rest_route('uma-flutter/v1','/transport/request',[
      'methods'=>'POST','permission_callback'=>function($r){return function_exists('uma_windows_bearer_permission')?uma_windows_bearer_permission($r):new WP_Error('uma_bridge','Servicio no disponible',['status'=>503]);},'callback'=>function($r){return uma_windows_as_user($r,function()use($r){
        if(!post_type_exists(uma156_transport_type('request'))||!function_exists('uma_transport_categories'))return new WP_Error('uma_unavailable','Transporte no disponible',['status'=>503]);
        $uid=get_current_user_id();$uuid=uma153_short($r['uuid'],36);
        $name=uma153_short($r['name'],100);$phone=uma153_short($r['phone'],40);$desc=uma153_short($r['description'],2500);$cat=sanitize_key(uma153_short($r['category'],40));$date=$r['date']??'';
        if(!preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/D',$uuid)||!$name||!$phone||!$desc||$r['consent']!==true||!isset(uma_transport_categories()[$cat])||!uma157_valid_contact_number($phone)||!uma157_valid_service_date($date))return new WP_Error('uma_invalid','Completa campos y consentimiento',['status'=>400]);
        $existing=get_posts(['post_type'=>uma156_transport_type('request'),'post_status'=>'private','author'=>$uid,'meta_key'=>'_uma153_uuid','meta_value'=>$uuid,'numberposts'=>1,'fields'=>'ids']);
        if($existing)return uma153_response(['id'=>(int)$existing[0],'status'=>'new']);
        $lock='uma153_req_'.hash('sha256',$uid.'|'.$uuid);
        if(!add_option($lock,'processing','','no'))return new WP_Error('uma_pending','Solicitud en curso, consulta Mi cuenta',['status'=>409]);
        $recent=get_posts(['post_type'=>uma156_transport_type('request'),'post_status'=>'private','author'=>$uid,'date_query'=>[['after'=>'1 hour ago']],'numberposts'=>8,'fields'=>'ids']);
        if(count($recent)>=8){delete_option($lock);return new WP_Error('uma_rate','Demasiadas solicitudes',['status'=>429]);}
        $id=wp_insert_post(['post_type'=>uma156_transport_type('request'),'post_status'=>'private','post_title'=>'Solicitud: '.$name.' · '.current_time('d/m/Y'),'post_content'=>wp_slash($desc),'post_author'=>$uid,'meta_input'=>['_uma153_uuid'=>$uuid,'uma_transport_request_status'=>'new','uma_transport_request_category'=>$cat,'uma_transport_request_phone'=>$phone,'uma_transport_request_date'=>$date,'uma_transport_request_capacity'=>uma153_short($r['capacity'],80),'uma_transport_request_budget'=>uma153_short($r['budget'],80),'uma_transport_request_origin'=>uma153_short($r['origin'],200),'uma_transport_request_destination'=>uma153_short($r['destination'],200)]],true);
        if(is_wp_error($id)||!$id){delete_option($lock);return new WP_Error('uma_failed','No se confirmó el registro',['status'=>503]);}
        $related=absint($r['transport_id']??0);if($related&&get_post_type($related)==='uma_transport'&&get_post_status($related)==='publish'){update_post_meta($id,'uma_transport_request_transport_id',$related);update_post_meta($id,'uma_transport_request_transport_title',get_the_title($related));}
        // The persisted UUID is now the idempotency record; delete the temporary lock.
        delete_option($lock);
        if(function_exists('mv_uman_notify_staff'))mv_uman_notify_staff('transport_request_created',['title'=>'Nueva solicitud de transporte','intro'=>'Se ha recibido una solicitud de transporte pendiente de revisión.','cta_label'=>'Revisar solicitudes','cta_url'=>admin_url('edit.php?post_type='.uma156_transport_type('request')),'post_id'=>(int)$id,'context'=>'transporte']);
        else wp_mail(get_option('admin_email'),'Nueva solicitud de transporte en Un Millón de Anuncios','Consulta el panel de transporte para gestionar la nueva solicitud.');
        return uma153_response(['id'=>(int)$id,'status'=>'new']);
      });}]);
    register_rest_route('uma-flutter/v1','/transport/requests/mine',[
      'methods'=>'GET','permission_callback'=>function($r){return function_exists('uma_windows_bearer_permission')?uma_windows_bearer_permission($r):new WP_Error('uma_bridge','Servicio no disponible',['status'=>503]);},'callback'=>function($r){return uma_windows_as_user($r,function(){
        $items=[];$q=get_posts(['post_type'=>uma156_transport_type('request'),'post_status'=>'private','author'=>get_current_user_id(),'numberposts'=>50]);
        foreach($q as $p)$items[]=['id'=>(int)$p->ID,'title'=>uma153_short($p->post_title),'description'=>uma153_short($p->post_content,2500),'status'=>uma153_short(get_post_meta($p->ID,'uma_transport_request_status',true)),'origin'=>uma153_short(get_post_meta($p->ID,'uma_transport_request_origin',true)),'destination'=>uma153_short(get_post_meta($p->ID,'uma_transport_request_destination',true)),'capacity'=>uma153_short(get_post_meta($p->ID,'uma_transport_request_capacity',true)),'date'=>uma153_short(get_post_meta($p->ID,'uma_transport_request_date',true))];
        return uma153_response(['items'=>$items]);
      });}]);
});

// Native registration uses the existing CPTs, taxonomy and geographical hierarchy.
function uma153_transport_owner($id,$type,$uid) {
    return $id>0&&get_post_type($id)===$type&&(int)get_post_field('post_author',$id)===$uid&&in_array(get_post_status($id),['publish','pending','draft','private'],true);
}
add_action('rest_api_init',function(){
    $guard=static function($r){return function_exists('uma_windows_bearer_permission')?uma_windows_bearer_permission($r):new WP_Error('uma_bridge','Servicio no disponible',['status'=>503]);};
    register_rest_route('uma-flutter/v1','/transport/options',[
       'methods'=>'GET','permission_callback'=>'__return_true','callback'=>function($r){
         if(!function_exists('uma_transport_geo_children')||!function_exists('uma_transport_categories'))return new WP_Error('uma_unavailable','Geografía no disponible',['status'=>503]);
         $parent=absint($r['parent']??0);$type=sanitize_key(uma153_short($r['type'],30));
         if(!in_array($type,['region','province','district','municipality'],true))return new WP_Error('uma_invalid','Tipo inválido',['status'=>400]);
         $rows=uma_transport_geo_children($parent,[$type]);$items=[];
         foreach($rows as $row)$items[]=['id'=>(int)$row['id'],'name'=>uma153_short($row['name']),'parent_id'=>(int)$row['parent_id']];
         return uma153_response(['items'=>$items,'categories'=>uma_transport_categories()]);
       }]);
    register_rest_route('uma-flutter/v1','/transport/registrations',[
       'methods'=>'GET','permission_callback'=>$guard,'callback'=>function($r){return uma_windows_as_user($r,function(){
          $items=[];foreach(['uma_transport'=>'vehicle','uma_transport_driver'=>'driver',uma156_transport_type('company')=>'company'] as $post_type=>$kind){
            $q=get_posts(['post_type'=>$post_type,'post_status'=>['publish','pending','draft','private'],'author'=>get_current_user_id(),'numberposts'=>50]);foreach($q as $p)$items[]=['id'=>(int)$p->ID,'kind'=>$kind,'title'=>uma153_short($p->post_title,140),'status'=>$p->post_status];
          }return uma153_response(['items'=>$items]);
       });}]);
    register_rest_route('uma-flutter/v1','/transport/register',[
       'methods'=>'POST','permission_callback'=>$guard,'callback'=>function($r){return uma_windows_as_user($r,function()use($r){
          $kind=uma153_short($r['kind'],12);$types=['vehicle'=>'uma_transport','company'=>uma156_transport_type('company'),'driver'=>'uma_transport_driver'];if(!isset($types[$kind])||!post_type_exists($types[$kind]))return new WP_Error('uma_invalid','Registro no disponible',['status'=>400]);
          $uid=get_current_user_id();$uuid=uma153_short($r['uuid'],36);$name=uma153_short($r['name'],140);$desc=uma153_short($r['description'],2500);
          $phone=uma153_short($r['phone'],40);$wa=uma153_short($r['whatsapp'],40);
          if(!preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/D',$uuid)||!$name||(!$desc&&$kind!=='driver')||!in_array($r['consent'],[true,'true','1',1],true)||($kind==='company'&&!$wa)||($kind==='driver'&&!$phone))return new WP_Error('uma_invalid','Completa los campos obligatorios',['status'=>400]);
          foreach([$phone,$wa] as $number)if($number!==''&&!uma157_valid_contact_number($number))return new WP_Error('uma_invalid','Teléfono inválido',['status'=>400]);
          $existing=get_posts(['post_type'=>$types[$kind],'post_status'=>['pending','publish','draft','private'],'author'=>$uid,'meta_key'=>'_uma153_uuid','meta_value'=>$uuid,'numberposts'=>1,'fields'=>'ids']);
          if($existing)return uma153_response(['id'=>(int)$existing[0],'status'=>get_post_status($existing[0])]);
          $meta=['_uma153_uuid'=>$uuid];$geo=[];$cat='';
          if($kind==='vehicle'){
            if(!function_exists('uma_transport_categories')||!function_exists('uma_transport_geo_get'))return new WP_Error('uma_unavailable','Transporte no disponible',['status'=>503]);
            $cat=sanitize_key(uma153_short($r['category'],40));if(!isset(uma_transport_categories()[$cat]))return new WP_Error('uma_invalid','Categoría inválida',['status'=>400]);
            $parent=0;foreach(['region','province','district','municipality'] as $type){$id=absint($r[$type.'_id']??0);$row=uma_transport_geo_get($id);if(!$row||$row['type']!==$type||($parent&&(int)$row['parent_id']!==$parent))return new WP_Error('uma_location','Selecciona la ubicación completa',['status'=>400]);$parent=$id;$geo[]=$row['name'];$meta['uma_transport_'.$type.'_id']=$id;}
            $meta['uma_transport_city_label']=implode(', ',$geo);$meta['uma_transport_gps_optin']='0';$meta['uma_transport_featured']='0';
            foreach(['brand','model','year','color','seats','load_capacity','plate','registration_number','vehicle_identification_number','availability','price_type','whatsapp','phone','route_origin','route_destination','event_type','load_dimensions','moving_helpers','service_kind','service_zone','schedule'] as $k){$v=uma153_short($r[$k]??'',150);if($v!=='')$meta['uma_transport_'.$k]=$v;}
            $price=uma153_short($r['price'],32);if($price!==''){if(!is_numeric($price)||(float)$price<0)return new WP_Error('uma_invalid','Precio inválido',['status'=>400]);$meta['uma_transport_price_value']=(float)$price;$meta['uma_transport_price_label']=number_format_i18n((float)$price,0).' XAF';}
          }elseif($kind==='company'){
            $type=uma153_short($r['company_type'],100);if(!$type)return new WP_Error('uma_invalid','Indica el tipo de empresa',['status'=>400]);
            $meta['uma_transport_type']=$type;
            foreach(['whatsapp','phone','email','website','company_registration_number','company_tax_id'] as $k)$meta['uma_transport_'.$k]=$k==='website'?esc_url_raw(uma153_short($r[$k]??'',200)):uma153_short($r[$k]??'',200);
          }else{
            foreach(['phone','whatsapp','email','license','id_number','license_expiry'] as $k)$meta['uma_transport_driver_'.$k]=uma153_short($r[$k]??'',150);
          }
          foreach(['company_id'=>uma156_transport_type('company'),'driver_id'=>'uma_transport_driver','transport_id'=>'uma_transport'] as $key=>$post_type){$id=absint($r[$key]??0);if(!$id)continue;if(!uma153_transport_owner($id,$post_type,$uid))return new WP_Error('uma_owner','Registro no autorizado',['status'=>403]);
             if($kind==='vehicle'&&in_array($key,['company_id','driver_id'],true))$meta['uma_transport_'.$key]=$id;
             if($kind==='driver'&&in_array($key,['company_id','transport_id'],true))$meta['uma_transport_driver_'.$key]=$id;
          }
          $files=$r->get_file_params();$image=$files['transport_image']??null;
          if($kind==='vehicle'&&!$image)return new WP_Error('uma_photo','Añade una foto del transporte',['status'=>400]);
          if($image){if(!is_array($image)||!isset($image['tmp_name'],$image['size'],$image['name'])||$image['size']>8*1024*1024||!is_uploaded_file($image['tmp_name'])||!in_array(wp_get_image_mime($image['tmp_name']),['image/jpeg','image/png','image/webp'],true))return new WP_Error('uma_photo','Fotografía no válida (máximo 8 MB)',['status'=>400]);}
          $lock='uma153_reg_'.hash('sha256',$uid.'|'.$uuid);
          if(!add_option($lock,'processing','','no'))return new WP_Error('uma_pending','Registro en curso',['status'=>409]);
          $recent=get_posts(['post_type'=>$types[$kind],'post_status'=>['pending','publish','draft','private'],'author'=>$uid,'date_query'=>[['after'=>'1 hour ago']],'numberposts'=>8,'fields'=>'ids']);
          if(count($recent)>=8){delete_option($lock);return new WP_Error('uma_rate','Demasiados registros',['status'=>429]);}
          $id=wp_insert_post(['post_type'=>$types[$kind],'post_status'=>'pending','post_title'=>wp_slash($name),'post_content'=>wp_slash($desc),'post_author'=>$uid,'meta_input'=>$meta],true);
          if(is_wp_error($id)||!$id){delete_option($lock);return new WP_Error('uma_failed','No se confirmó el registro',['status'=>503]);}
          if($kind==='vehicle'){$term=term_exists($cat,'uma_transport_category');if(!$term){wp_delete_post($id,true);delete_option($lock);return new WP_Error('uma_category','Categoría no disponible',['status'=>503]);}$result=wp_set_object_terms($id,[(int)(is_array($term)?$term['term_id']:$term)],'uma_transport_category');if(is_wp_error($result)){wp_delete_post($id,true);delete_option($lock);return $result;}}
          if($image){require_once ABSPATH.'wp-admin/includes/file.php';require_once ABSPATH.'wp-admin/includes/media.php';require_once ABSPATH.'wp-admin/includes/image.php';$_FILES['uma153_photo']=$image;$att=media_handle_upload('uma153_photo',$id,[],['test_form'=>false,'mimes'=>['jpg|jpeg'=>'image/jpeg','png'=>'image/png','webp'=>'image/webp']]);unset($_FILES['uma153_photo']);if(is_wp_error($att)){wp_delete_post($id,true);delete_option($lock);return new WP_Error('uma_photo','No se pudo guardar la foto',['status'=>503]);}set_post_thumbnail($id,$att);if($kind==='driver')update_post_meta($id,'uma_transport_driver_public_photo',(int)$att);}
          delete_option($lock);
          wp_mail(get_option('admin_email'),'Nuevo registro de transporte pendiente','El nuevo registro requiere revisión en el panel de UMA: '.admin_url('post.php?post='.$id.'&action=edit'));
          return uma153_response(['id'=>(int)$id,'status'=>'pending']);
       });}]);
});
