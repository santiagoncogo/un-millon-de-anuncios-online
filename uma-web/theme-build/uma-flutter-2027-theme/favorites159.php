<?php
defined('ABSPATH') || exit;

// The parent stores up to 300 listing IDs in mv_favorites on each account.
// The toggle's "count" is that account's list size, never a listing total.
// Reuse that authoritative store. Only the aggregate leaves the database.
function uma159_fav_invalidate($meta_id, $user_id, $key) {
    if ($key === 'mv_favorites') wp_cache_set_last_changed('uma159_favorite_counts');
}
foreach (['added_user_meta','updated_user_meta','deleted_user_meta'] as $event) {
    add_action($event, 'uma159_fav_invalidate', 10, 3);
}

function uma159_fav_count($id, $refresh = false) {
    global $wpdb;
    if (!is_int($id) || $id < 1 || !isset($wpdb->usermeta, $wpdb->users)) return null;
    $group = 'uma159_favorite_counts';
    $stamp = wp_cache_get_last_changed($group);
    $key = $stamp . ':' . $id;
    $cached = wp_cache_get($key, $group);
    if (!$refresh && is_int($cached) && $cached >= 0) return $cached;

    // Anchor the pattern to the opening array. Match whole index/value pairs
    // so an ID cannot accidentally match an index, substring or nested value.
    // The parent writes integer values. Also accept exact legacy decimal strings.
    $pattern = '^a:[0-9]+:[{](i:[0-9]+;(i:[0-9]+;|s:[0-9]+:"[0-9]+";))*i:[0-9]+;(i:'
             . $id . ';|s:' . strlen((string)$id) . ':"' . $id . '";)';
    $sql = $wpdb->prepare(
        "SELECT COUNT(DISTINCT m.user_id) FROM {$wpdb->usermeta} AS m
         INNER JOIN {$wpdb->users} AS u ON u.ID = m.user_id
         WHERE m.meta_key = %s AND m.meta_value REGEXP %s",
        'mv_favorites', $pattern
    );
    $value = $wpdb->get_var($sql);
    if ($wpdb->last_error !== '' || !is_numeric($value)) return null;
    $total = (int)$value;
    if ($total < 0) return null;
    wp_cache_set($key, $total, $group, 45);
    return $total;
}

function uma159_public_favorites($reply, $server, $request) {
    if ($request->get_method() !== 'GET' ||
        !preg_match('~^/uma/v1/listings/([1-9][0-9]{0,14})/?$~D', $request->get_route(), $match) ||
        !($reply instanceof WP_REST_Response) || $reply->get_status() !== 200 ||
        !function_exists('mv_get_user_favorites') || !function_exists('uma156_listing')) return $reply;

    $body = $reply->get_data();
    $item = $body['data'] ?? null;
    if (!is_array($item) || ($body['success'] ?? true) !== true ||
        (string)($item['id'] ?? '') !== $match[1] || !array_key_exists('favorites', $item) ||
        !is_numeric($item['favorites']) || ($item['status'] ?? 'publish') !== 'publish') return $reply;

    $id = (int)$match[1];
    $post = get_post($id);
    if (!$post || $post->post_status !== 'publish' || $post->post_password !== '' ||
        !uma156_listing($id) || (function_exists('uma156_expired') && uma156_expired($id))) return $reply;
    foreach (['mv_archived','mv_suspended','mv_expired'] as $flag)
        if (get_post_meta($id, $flag, true)) return $reply;
    try {
        $total = uma159_fav_count($id, $request->has_param('_uma_refresh'));
    } catch (Throwable $e) {
        return $reply;
    }
    if ($total === null) return $reply;
    $body['data']['favorites'] = $total;
    $reply->set_data($body);
    $reply->header('Cache-Control','private, no-cache, no-store, must-revalidate');
    return $reply;
}
add_filter('rest_post_dispatch', 'uma159_public_favorites', 95, 3);
