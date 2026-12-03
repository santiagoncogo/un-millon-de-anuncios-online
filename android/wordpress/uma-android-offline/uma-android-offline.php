<?php
/**
 * Plugin Name: UMA Android · Sincronización offline
 * Description: Estado privado de los envíos de la aplicación y versión del contenido público.
 * Version: 1.0.0
 * Requires PHP: 7.4
 */
defined('ABSPATH') || exit;

function uma_android_request_key($uid, $uuid) {
    return 'uma_android_req_' . hash('sha256', $uid . ':' . $uuid);
}
function uma_android_uuid($raw) {
    return is_string($raw) && preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/D', $raw);
}
function uma_android_private_response($value) {
    $r = rest_ensure_response($value);
    $r->header('Cache-Control', 'private, no-store');
    return $r;
}
function uma_android_version() {
    $theme = wp_get_theme()->get('Version');
    $probe = (int) get_option('uma_android_probe', 0);
    $revision = get_option('uma_android_content_revision', 'initial');
    return array('theme' => $theme, 'revision' => hash('sha256', $theme . ':' . $revision . ':' . $probe),
        'probe' => $probe, 'submission_protocol' => 1);
}
add_action('rest_api_init', function () {
    register_rest_route('uma-offline/v1', '/version', array('methods' => 'GET', 'permission_callback' => '__return_true',
        'callback' => function () { $r = rest_ensure_response(uma_android_version()); $r->header('Cache-Control', 'no-cache'); return $r; }));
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
        echo '<div class="wrap"><h1>Sincronización Android</h1><p>Revisión del recurso de prueba: <strong>' . esc_html((string)get_option('uma_android_probe',0)) . '</strong></p><form method="post">';
        wp_nonce_field('uma_android_probe');
        submit_button('Actualizar el recurso de prueba','secondary','uma_probe');
        echo '</form></div>';
    });
});
