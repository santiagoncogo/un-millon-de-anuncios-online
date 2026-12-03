<?php
/**
 * Plugin Name: UMA Android · Sincronización offline
 * Description: Estado privado de los envíos de la aplicación y versión del contenido público.
 * Version: 1.0.7
 * Requires PHP: 7.4
 */
defined('ABSPATH') || exit;
require_once __DIR__ . '/notice-reads.php';
require_once __DIR__ . '/google-signin.php';
require_once __DIR__ . '/firebase-credentials.php';
require_once __DIR__ . '/public-push.php';
// A static file served by the web server takes precedence.
add_action('parse_request', function () {
    if (wp_parse_url($_SERVER['REQUEST_URI'] ?? '', PHP_URL_PATH) !== '/.well-known/assetlinks.json') return;
    if (!in_array($_SERVER['REQUEST_METHOD'] ?? '', array('GET','HEAD'), true)) return;
    status_header(200);
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: public, max-age=3600');
    if ($_SERVER['REQUEST_METHOD'] === 'GET') readfile(__DIR__ . '/assetlinks.json');
    exit;
}, 0);

function uma_android_request_key($uid, $uuid) {
    return 'uma_android_req_' . hash('sha256', $uid . ':' . $uuid);
}
function uma_android_uuid($raw) {
    return is_string($raw) && preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/D', $raw);
}
function uma_android_private_response($value) {
    do_action('litespeed_control_set_nocache','Private Android account');
    $r = rest_ensure_response($value);
    $r->header('Cache-Control', 'private, no-store');
    return $r;
}
function uma_android_version() {
    $theme = wp_get_theme()->get('Version');
    $probe = (int) get_option('uma_android_probe', 0);
    $revision = get_option('uma_android_content_revision', 'initial');
    return array('theme' => $theme, 'revision' => hash('sha256', $theme . ':' . $revision . ':' . $probe),
        'probe' => $probe, 'submission_protocol' => 2, 'plugin' => '1.0.7');
}
function uma_android_submit_rest($r) {
    $uid=get_current_user_id();$id=$r->get_url_params()['uuid'];
    if (!uma_android_uuid($id) || $id!==$r->get_param('uma_android_request') ||
        !wp_verify_nonce((string)$r->get_header('X-WP-Nonce'),'wp_rest') ||
        !wp_verify_nonce((string)$r->get_param('mv_news_nonce'),'mv_news_publish_action'))
        return new WP_Error('invalid_submission','Sesión de publicación no válida.',array('status'=>403));
    if (!isset(rest_get_server()->get_routes()['/mv-news/v1/publish']))
        return new WP_Error('form_unavailable','El formulario de WordPress no está disponible.',array('status'=>503));
    $key=uma_android_request_key($uid,$id);
    if (!add_option($key,array('state'=>'processing','time'=>time()),'',false)) return uma_android_private_response(get_option($key));
    $GLOBALS['uma_android_submission']=array('owner'=>$uid,'key'=>$key);
    try {
        $inner=new WP_REST_Request('POST','/mv-news/v1/publish');
        $inner->set_header('X-WP-Nonce',$r->get_header('X-WP-Nonce'));
        $inner->set_body_params($r->get_body_params());$inner->set_file_params($r->get_file_params());
        $answer=rest_do_request($inner);
        $result=$answer->get_data();$row=get_option($key);
        $post_id=absint($row['post_id']??($result['post_id']??0));
        if($post_id && (int)get_post_field('post_author',$post_id)===$uid) {
            $qa=get_option('uma_android_private_trial',array());
            if((int)($qa['owner']??0)===$uid && (int)($qa['until']??0)>=time())wp_update_post(array('ID'=>$post_id,'post_status'=>'draft'));
            $row=array('state'=>'received','post_id'=>$post_id,'post_status'=>get_post_status($post_id),'featured_image'=>(bool)get_post_thumbnail_id($post_id),'time'=>time());
        } elseif($answer->get_status()>=400 && $answer->get_status()<500) {
            $row=array('state'=>'rejected','message'=>wp_html_excerpt(wp_strip_all_tags((string)($result['message']??'')),240),'time'=>time());
        }
        update_option($key,$row,false);
        return uma_android_private_response($row);
    } finally {unset($GLOBALS['uma_android_submission']);}
}
add_action('rest_api_init', function () {
    register_rest_route('uma-offline/v1', '/version', array('methods' => 'GET', 'permission_callback' => '__return_true',
        'callback' => function () { do_action('litespeed_control_set_nocache','Android content revision'); $r = rest_ensure_response(uma_android_version()); $r->header('Cache-Control', 'no-store'); return $r; }));
    register_rest_route('uma-offline/v1', '/submissions/(?P<uuid>[a-f0-9-]{36})', array('methods' => 'GET',
        'permission_callback' => 'is_user_logged_in', 'callback' => function ($r) {
            if (!uma_android_uuid($r['uuid'])) return new WP_Error('invalid_uuid', 'Identificador no válido.', array('status' => 400));
            $row = get_option(uma_android_request_key(get_current_user_id(), $r['uuid']), array('state' => 'unseen'));
            return uma_android_private_response($row);
        }));
    register_rest_route('uma-offline/v1', '/account', array('methods' => 'GET', 'permission_callback' => 'is_user_logged_in',
        'callback' => function () {
            $uid = get_current_user_id();
            $u = wp_get_current_user();
            $out = array('id' => $uid, 'name' => $u->display_name, 'slug' => $u->user_login, 'email' => $u->user_email, 'roles' => array_values($u->roles));
            $qa = get_option('uma_android_private_trial',array());
            if ((int)($qa['owner']??0)===$uid && (int)($qa['until']??0)>time()) $out['private_test_until']=(int)$qa['until'];
            foreach (array('listings' => array('mv_listing','post'), 'requests' => array('mv_pub_request','mv_plan_request'), 'bookings' => array('mv_booking','uma_booking')) as $section => $types) {
                $types = array_values(array_filter($types, 'post_type_exists'));
                if (!$types) continue;
                $q = new WP_Query(array('post_type' => $types,'author' => $uid,'post_status' => array('publish','pending','draft','private','future'),
                    'posts_per_page' => 40,'no_found_rows' => true,'ignore_sticky_posts' => true,'update_post_term_cache' => false,'update_post_meta_cache' => false));
                $out[$section] = array();
                foreach ($q->posts as $post) {
                    if ((int) $post->post_author !== $uid || $post->post_password !== '') continue;
                    $out[$section][] = array('id' => $post->ID,'title' => wp_strip_all_tags($post->post_title),'state' => $post->post_status,
                        'url' => $post->post_status === 'publish' ? get_permalink($post) : '');
                }
            }
            if (current_user_can('edit_others_posts') && post_type_exists('mv_listing')) {
                $out['moderation'] = array('pending' => (int) wp_count_posts('mv_listing','readable')->pending);
            }
            return uma_android_private_response($out);
        }));
    register_rest_route('uma-offline/v1','/submissions/(?P<uuid>[a-f0-9-]{36})',array(
        'methods'=>'POST','permission_callback'=>'is_user_logged_in','callback'=>'uma_android_submit_rest'));
});
// Reserve the request before the site's existing form handler validates the plan and publishes.
// An uncertain request keeps its reservation. Automatic retries can only query its result.
add_action('admin_post_mv_news_publish', function () {
    if (!isset($_POST['uma_android_request'])) return;
    $uuid = sanitize_text_field(wp_unslash($_POST['uma_android_request']));
    $uid = get_current_user_id();
    if (!$uid || !uma_android_uuid($uuid) || empty($_POST['mv_news_nonce']) ||
        !wp_verify_nonce(sanitize_text_field(wp_unslash($_POST['mv_news_nonce'])), 'mv_news_publish_action') || !isset($_POST['uma_android_nonce']) ||
        !wp_verify_nonce(sanitize_text_field(wp_unslash($_POST['uma_android_nonce'])), 'wp_rest')) {
        wp_send_json_error(array('state' => 'invalid'), 403);
    }
    $key = uma_android_request_key($uid, $uuid);
    if (!add_option($key, array('state' => 'processing','time' => time()), '', false)) {
        wp_send_json_success(get_option($key), 200);
    }
    $GLOBALS['uma_android_submission'] = array('owner'=>$uid, 'key'=>$key);
}, -1000);
// A site administrator may reserve one subscriber's next Android submission as a private QA draft.
add_filter('wp_insert_post_data', function ($data) {
    if (empty($GLOBALS['uma_android_submission']) || !in_array($data['post_type'],array('post','mv_listing'),true)) return $data;
    $owner = $GLOBALS['uma_android_submission']['owner'];
    $qa = get_option('uma_android_private_trial',array());
    if ((int) $data['post_author']===$owner && (int) ($qa['owner']??0)===$owner && (int) ($qa['until']??0)>=time()) {
        if($data['post_status']==='publish')$data['post_status']='pending';
    }
    return $data;
}, PHP_INT_MAX);
add_action('wp_after_insert_post', function ($id, $post, $update) {
    if ($update || empty($GLOBALS['uma_android_submission'])) return;
    $request = $GLOBALS['uma_android_submission'];
    if ((int) $post->post_author !== $request['owner'] || !in_array($post->post_type, array('post','mv_listing'), true)
        || !in_array($post->post_status, array('publish','pending','draft','future','private'), true)) return;
    update_option($request['key'], array('state' => 'received','post_id' => (int) $id,'post_status' => $post->post_status,'time' => time()), false);
    unset($GLOBALS['uma_android_submission']);
}, 10, 3);
add_filter('wp_redirect', function ($url) {
    if (empty($GLOBALS['uma_android_submission'])) return $url;
    $query = array();
    parse_str((string) wp_parse_url($url, PHP_URL_QUERY), $query);
    if (isset($query['mv_notice']) && $query['mv_notice'] === 'error') {
        $key = $GLOBALS['uma_android_submission']['key'];
        $message = sanitize_text_field(rawurldecode((string) ($query['mv_message'] ?? '')));
        update_option($key,array('state'=>'rejected','message'=>wp_html_excerpt($message,240),'time'=>time()),false);
        unset($GLOBALS['uma_android_submission']);
    }
    return $url;
});
function uma_android_content_changed($id) {
    if (wp_is_post_revision($id) || get_post_status($id) !== 'publish') return;
    update_option('uma_android_content_revision', wp_generate_uuid4(), false);
}
add_action('save_post', 'uma_android_content_changed');
add_action('transition_post_status', function($new,$old,$post) {
    if ($old==='publish' && $new!==$old) update_option('uma_android_content_revision',wp_generate_uuid4(),false);
},10,3);
add_action('admin_menu', function () {
    add_management_page('Sincronización Android','Sincronización Android','manage_options','uma-android-sync',function () {
        if (isset($_POST['uma_probe'])) {
            check_admin_referer('uma_android_probe');
            update_option('uma_android_probe', ((int)get_option('uma_android_probe',0))+1, false);
        }
        if (isset($_POST['uma_trial'])) {
            check_admin_referer('uma_android_private_trial');
            $email=sanitize_email(wp_unslash($_POST['uma_trial_email']??''));
            $u=$email ? get_user_by('email',$email) : false;
            if ($u && in_array('subscriber',$u->roles,true) && !user_can($u,'edit_others_posts')) {
                update_option('uma_android_private_trial',array('owner'=>(int)$u->ID,'until'=>time()+1800),false);
                echo '<div class="notice notice-success"><p>Ensayo privado activado durante 30 minutos para la cuenta indicada.</p></div>';
            } else {
                echo '<div class="notice notice-error"><p>Selecciona una cuenta de ensayo de tipo suscriptor.</p></div>';
            }
        }
        echo '<div class="wrap"><h1>Sincronización Android</h1><p>Revisión del recurso de prueba: <strong>' . esc_html((string)get_option('uma_android_probe',0)) . '</strong></p><form method="post">';
        wp_nonce_field('uma_android_probe');
        submit_button('Actualizar el recurso de prueba','secondary','uma_probe');
        echo '</form><h2>Ensayo de envío privado</h2><p>Durante 30 minutos, los anuncios enviados desde Android por el suscriptor indicado se guardarán como borradores en WordPress. Se aplican las reglas habituales del formulario.</p><form method="post"><label>Correo del suscriptor de prueba <input type="email" name="uma_trial_email" required></label>';
        wp_nonce_field('uma_android_private_trial');
        submit_button('Activar ensayo privado','secondary','uma_trial');
        echo '</form></div>';
    });
});
