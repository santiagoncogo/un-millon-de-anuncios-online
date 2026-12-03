<?php
defined('ABSPATH') || exit;

function uma_android_reads_install() {
    global $wpdb;
    if (get_option('uma_android_reads_schema') === '1') return;
    require_once ABSPATH . 'wp-admin/includes/upgrade.php';
    $table = $wpdb->prefix . 'uma_android_reads';
    dbDelta("CREATE TABLE $table (
        user_id bigint(20) unsigned NOT NULL,
        notice char(64) NOT NULL,
        read_at datetime NOT NULL,
        PRIMARY KEY  (user_id,notice),
        KEY recent (user_id,read_at)
    ) " . $wpdb->get_charset_collate() . ';');
    if ($wpdb->get_var($wpdb->prepare('SHOW TABLES LIKE %s', $wpdb->esc_like($table))) === $table) {
        update_option('uma_android_reads_schema', '1', false);
    }
}
add_action('plugins_loaded', 'uma_android_reads_install');

function uma_android_sync_reads($request) {
    global $wpdb;
    $uid = get_current_user_id();
    $query = $request->get_param('query');
    $seen = $request->get_param('seen');
    foreach (array($query, $seen) as $ids) {
        if (!is_array($ids) || count($ids) > 160) return new WP_Error('invalid_ids', 'Lista no válida.', array('status'=>400));
        foreach ($ids as $id) {
            if (!is_string($id) || !preg_match('/^[a-f0-9]{64}$/D', $id)) return new WP_Error('invalid_id', 'Identificador no válido.', array('status'=>400));
        }
    }
    $table = $wpdb->prefix . 'uma_android_reads';
    $failure = new WP_Error('retry', 'No se ha confirmado la sincronización.', array('status'=>503));
    if ($seen) {
        $values = array();
        foreach (array_unique($seen) as $id) $values[] = $wpdb->prepare('(%d,%s,UTC_TIMESTAMP())', $uid, $id);
        if (false === $wpdb->query("INSERT INTO $table (user_id,notice,read_at) VALUES " . implode(',', $values) . ' ON DUPLICATE KEY UPDATE notice=VALUES(notice)')) return $failure;
        $wpdb->query($wpdb->prepare("DELETE FROM $table WHERE user_id=%d AND read_at < UTC_TIMESTAMP() - INTERVAL 180 DAY", $uid));
    }
    $ids = array_values(array_unique(array_merge($seen, $query)));
    $read = array();
    if ($ids) {
        $format = implode(',', array_fill(0, count($ids), '%s'));
        $sql = $wpdb->prepare("SELECT notice FROM $table WHERE user_id=%d AND notice IN ($format)", array_merge(array($uid), $ids));
        $read = $wpdb->get_col($sql);
        if ($wpdb->last_error) return $failure;
    }
    return uma_android_private_response(array('user_id'=>$uid,'read'=>$read));
}
add_action('rest_api_init', function () {
    register_rest_route('uma-offline/v1', '/notice-reads', array('methods'=>'POST',
        'permission_callback'=>function ($request) {
            return is_user_logged_in() && wp_verify_nonce($request->get_header('X-WP-Nonce'), 'wp_rest');
        }, 'callback'=>'uma_android_sync_reads'));
});
