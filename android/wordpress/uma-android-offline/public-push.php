<?php
defined('ABSPATH') || exit;

// Firebase assigns a separate message ID to each delivery. Public WordPress announcements
// need one event identifier across all the customer's Android installations.
function uma_android_public_push($message, $devices, $post) {
    $token = $message['token'] ?? '';
    $device = is_string($token) ? ($devices[hash('sha256', $token)] ?? array()) : array();
    if (strpos($device['agent'] ?? '', 'UMA-Android/') !== 0 || !is_array($message['data'] ?? null)) return $message;
    $data = $message['data'];
    if (!empty($data['user_id']) || isset($data['audience']) && $data['audience'] !== 'public') return $message;
    $notice = $message['notification'] ?? array();
    $title = $data['title'] ?? ($notice['title'] ?? '');
    if ($title === '' || $post->post_status !== 'publish' || !empty($post->post_password)) return $message;
    $message['data'] = array_merge($data, array(
        'title' => (string)$title, 'body' => (string)($data['body'] ?? ($notice['body'] ?? '')),
        'tag' => 'wp-public-' . $post->ID . '-' . substr(hash('sha256', $post->post_date_gmt), 0, 16),
        'audience' => 'public', 'type' => 'new_listing',
    ));
    unset($message['notification']);
    $message['android']['priority'] = 'HIGH';
    return $message;
}

add_filter('http_request_args', function ($args, $url) {
    if ($url !== 'https://fcm.googleapis.com/v1/projects/un-millon-de-anuncios/messages:send'
        || !doing_action('transition_post_status') || !is_string($args['body'] ?? null)) return $args;
    $payload = json_decode($args['body'], true);
    $message = $payload['message'] ?? array();
    $link = $message['data']['url'] ?? '';
    if (!is_string($link) || !$link || empty($message['token']) || wp_parse_url($link, PHP_URL_HOST) !== wp_parse_url(home_url(), PHP_URL_HOST)) return $args;
    if (!in_array('uma2320_send_fcm', array_column(debug_backtrace(DEBUG_BACKTRACE_IGNORE_ARGS, 12), 'function'), true)) return $args;
    static $posts = array();
    if (!array_key_exists($link, $posts)) {
        $id = url_to_postid($link);
        $posts[$link] = $id ? get_post($id) : null;
    }
    $post = $posts[$link];
    if (!$post || !is_post_type_viewable($post->post_type)) return $args;
    $devices = get_option('uma2320_fcm_tokens', array());
    $updated = uma_android_public_push($message, is_array($devices) ? $devices : array(), $post);
    if ($updated !== $message) {
        $payload['message'] = $updated;
        $args['body'] = wp_json_encode($payload);
    }
    return $args;
}, 10, 2);
