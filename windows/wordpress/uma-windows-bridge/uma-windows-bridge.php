<?php
/**
 * Plugin Name: UMA Windows · Conexión segura
 * Description: Autoriza la aplicación de Windows y conecta sus envíos y avisos con WordPress.
 * Version: 0.1.1
 * Requires at least: 6.0
 * Requires PHP: 7.4
 */
defined('ABSPATH') || exit;

define('UMA_WINDOWS_BRIDGE_VERSION', '0.1.1');
define('UMA_WINDOWS_DEVICE_TTL', 600);
define('UMA_WINDOWS_TOKEN_TTL', 30 * DAY_IN_SECONDS);

require_once __DIR__ . '/auth.php';
require_once __DIR__ . '/notices.php';
require_once __DIR__ . '/api.php';

function uma_windows_response($data, $status = 200) {
    do_action('litespeed_control_set_nocache', 'Private UMA Windows request');
    $response = new WP_REST_Response($data, $status);
    $response->header('Cache-Control', 'private, no-store, max-age=0');
    $response->header('Pragma', 'no-cache');
    $response->header('X-Content-Type-Options', 'nosniff');
    return $response;
}

function uma_windows_error($code, $message, $status) {
    return new WP_Error($code, $message, array('status' => $status));
}

function uma_windows_secure_transport() {
    return is_ssl() && wp_parse_url(home_url('/'), PHP_URL_SCHEME) === 'https';
}

function uma_windows_transport_permission() {
    return uma_windows_secure_transport() ? true : uma_windows_error('https_required', 'La conexión de Windows requiere HTTPS.', 403);
}

function uma_windows_install() {
    uma_windows_notices_install();
    if (!wp_next_scheduled('uma_windows_cleanup')) {
        wp_schedule_event(time() + HOUR_IN_SECONDS, 'daily', 'uma_windows_cleanup');
    }
}
register_activation_hook(__FILE__, 'uma_windows_install');
add_action('plugins_loaded', 'uma_windows_install');
register_deactivation_hook(__FILE__, function () {
    wp_clear_scheduled_hook('uma_windows_cleanup');
});

// No plaintext device secret or access token is stored in these options.
function uma_windows_cleanup() {
    global $wpdb;
    foreach (array('uma_win_device_', 'uma_win_code_', 'uma_win_approval_', 'uma_win_token_') as $prefix) {
        $names = $wpdb->get_col($wpdb->prepare(
            "SELECT option_name FROM {$wpdb->options} WHERE option_name LIKE %s ORDER BY option_id ASC LIMIT 2000",
            $wpdb->esc_like($prefix) . '%'
        ));
        foreach ($names as $name) {
            $record = get_option($name);
            if (is_array($record) && (int) ($record['expires'] ?? 0) < time()) {
                delete_option($name);
            }
        }
    }
    if (get_option('uma_windows_notice_schema') === '1') {
        $table = $wpdb->prefix . 'uma_windows_notices';
        $wpdb->query("DELETE FROM $table WHERE created_at < UTC_TIMESTAMP() - INTERVAL 180 DAY");
    }
}
add_action('uma_windows_cleanup', 'uma_windows_cleanup');

add_action('rest_api_init', function () {
    $ns = 'uma-windows/v1';
    register_rest_route($ns, '/status', array(
        'methods' => 'GET', 'permission_callback' => 'uma_windows_transport_permission',
        'callback' => function () {
            return uma_windows_response(array(
                'version' => UMA_WINDOWS_BRIDGE_VERSION,
                'authentication' => 'device-authorization',
                'submission_protocol' => 2,
                'offline_plugin_available' => function_exists('uma_android_submit_rest'),
                'publisher_available' => isset(rest_get_server()->get_routes()['/mv-news/v1/publish']),
                'notices_available' => get_option('uma_windows_notice_schema') === '1',
                'max_file_bytes' => (int) wp_max_upload_size(),
                'max_total_bytes' => 100 * 1024 * 1024,
                'max_files' => 12,
            ));
        },
    ));
    foreach (array('start' => 'uma_windows_auth_start', 'poll' => 'uma_windows_auth_poll') as $path => $callback) {
        register_rest_route($ns, '/auth/' . $path, array(
            'methods' => 'POST', 'permission_callback' => 'uma_windows_transport_permission', 'callback' => $callback,
        ));
    }
    $routes = array(
        '/account' => array('GET', 'uma_windows_account'),
        '/notices' => array('GET', 'uma_windows_notices'),
        '/notice-reads' => array('POST', 'uma_windows_notice_reads'),
        '/auth/revoke' => array('POST', 'uma_windows_auth_revoke'),
    );
    foreach ($routes as $path => $route) {
        register_rest_route($ns, $path, array(
            'methods' => $route[0], 'permission_callback' => 'uma_windows_bearer_permission', 'callback' => $route[1],
        ));
    }
    register_rest_route($ns, '/submissions/(?P<uuid>[a-f0-9-]{36})', array(
        array('methods' => 'GET', 'permission_callback' => 'uma_windows_bearer_permission', 'callback' => 'uma_windows_submission_status'),
        array('methods' => 'POST', 'permission_callback' => 'uma_windows_bearer_permission', 'callback' => 'uma_windows_submit'),
    ));
});

// Apply privacy headers to errors as well as successful responses in this namespace.
add_filter('rest_post_dispatch', function ($response, $server, $request) {
    if (strpos($request->get_route(), '/uma-windows/v1/') !== 0) return $response;
    $response = rest_ensure_response($response);
    $response->header('Cache-Control', 'private, no-store, max-age=0');
    $response->header('Pragma', 'no-cache');
    return $response;
}, 10, 3);
