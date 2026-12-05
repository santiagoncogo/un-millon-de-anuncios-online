<?php
defined('ABSPATH') || exit;

function uma_windows_notices_install() {
    if (get_option('uma_windows_notice_schema') === '1') return;
    global $wpdb;
    require_once ABSPATH . 'wp-admin/includes/upgrade.php';
    $table = $wpdb->prefix . 'uma_windows_notices';
    dbDelta("CREATE TABLE $table (
        id bigint(20) unsigned NOT NULL AUTO_INCREMENT,
        user_id bigint(20) unsigned NOT NULL,
        event_key char(64) NOT NULL,
        type varchar(40) NOT NULL,
        title varchar(200) NOT NULL,
        body text NOT NULL,
        url text NOT NULL,
        post_id bigint(20) unsigned NOT NULL DEFAULT 0,
        state varchar(32) NOT NULL DEFAULT '',
        created_at datetime NOT NULL,
        read_at datetime NULL,
        PRIMARY KEY  (id),
        UNIQUE KEY owner_event (user_id,event_key),
        KEY owner_cursor (user_id,id),
        KEY created (created_at)
    ) " . $wpdb->get_charset_collate() . ';');
    if ($wpdb->get_var($wpdb->prepare('SHOW TABLES LIKE %s', $wpdb->esc_like($table))) === $table) {
        update_option('uma_windows_notice_schema', '1', false);
    }
}

function uma_windows_record_notice($user_id, $event, $type, $title, $body, $post_id = 0, $state = '') {
    if (!$user_id || get_option('uma_windows_notice_schema') !== '1') return false;
    global $wpdb;
    $table = $wpdb->prefix . 'uma_windows_notices';
    $url = $post_id && get_post_status($post_id) === 'publish' ? get_permalink($post_id) : '';
    $url = is_string($url) && wp_parse_url($url, PHP_URL_HOST) === wp_parse_url(home_url('/'), PHP_URL_HOST) ? $url : '';
    $result = $wpdb->query($wpdb->prepare(
        "INSERT INTO $table (user_id,event_key,type,title,body,url,post_id,state,created_at) VALUES (%d,%s,%s,%s,%s,%s,%d,%s,UTC_TIMESTAMP()) ON DUPLICATE KEY UPDATE event_key=VALUES(event_key)",
        $user_id, hash('sha256', $event), substr(sanitize_key($type), 0, 40),
        wp_html_excerpt(wp_strip_all_tags($title), 200), wp_html_excerpt(wp_strip_all_tags($body), 1500),
        $url, $post_id, substr(sanitize_key($state), 0, 32)
    ));
    return $result !== false;
}

function uma_windows_state_label($state) {
    $labels = array('publish' => 'publicado', 'pending' => 'pendiente de moderación', 'draft' => 'borrador',
        'private' => 'privado', 'future' => 'programado', 'trash' => 'eliminado');
    if (isset($labels[$state])) return $labels[$state];
    $status = get_post_status_object($state);
    return $status ? wp_strip_all_tags($status->label) : sanitize_key($state);
}

// These are actual WordPress transitions. No payment or moderation outcome is inferred.
add_action('transition_post_status', function ($new, $old, $post) {
    if ($new === $old || !in_array($post->post_type, array('mv_listing', 'post'), true) || !(int) $post->post_author) return;
    if (wp_is_post_revision($post->ID) || $new === 'auto-draft' || !get_user_by('id', $post->post_author)) return;
    $event = 'state|' . $post->ID . '|' . $old . '|' . $new . '|' . $post->post_modified_gmt;
    uma_windows_record_notice((int) $post->post_author, $event, 'listing_status', 'Estado de tu anuncio',
        $post->post_title . ' · ' . uma_windows_state_label($new), (int) $post->ID, $new);
}, 30, 3);

function uma_windows_notices($request) {
    return uma_windows_as_user($request, function ($auth) use ($request) {
        if (get_option('uma_windows_notice_schema') !== '1') return uma_windows_error('notices_unavailable', 'La tabla de avisos todavía no está disponible.', 503);
        $after = $request->get_param('after');
        $after = $after === null ? '0' : $after;
        if ((!is_string($after) && !is_int($after)) || !preg_match('/^[0-9]{1,18}$/D', (string) $after)) {
            return uma_windows_error('invalid_cursor', 'Cursor no válido.', 400);
        }
        $limit = $request->get_param('limit');
        $limit = $limit === null ? 50 : $limit;
        if ((!is_int($limit) && !is_string($limit)) || !ctype_digit((string) $limit) || (int) $limit < 1 || (int) $limit > 100) {
            return uma_windows_error('invalid_limit', 'El límite debe estar entre 1 y 100.', 400);
        }
        $limit = (int) $limit;
        global $wpdb;
        $table = $wpdb->prefix . 'uma_windows_notices';
        $rows = $wpdb->get_results($wpdb->prepare(
            "SELECT id,type,title,body,url,post_id,state,created_at,read_at FROM $table WHERE user_id=%d AND id>%d ORDER BY id ASC LIMIT %d",
            $auth['user_id'], $after, $limit + 1
        ), ARRAY_A);
        if ($wpdb->last_error) return uma_windows_error('notices_unavailable', 'No se ha podido leer el historial.', 503);
        $more = count($rows) > $limit;
        $items = array();
        foreach (array_slice($rows, 0, $limit) as $row) {
            $items[] = array('id' => (string) $row['id'], 'type' => $row['type'], 'title' => $row['title'], 'body' => $row['body'],
                'url' => $row['url'], 'post_id' => (int) $row['post_id'], 'state' => $row['state'],
                'created_at' => str_replace(' ', 'T', $row['created_at']) . 'Z',
                'time' => strtotime($row['created_at'] . ' UTC'), 'read' => $row['read_at'] !== null);
        }
        $cursor = $items ? $items[count($items) - 1]['id'] : (string) $after;
        return uma_windows_response(array('user_id' => (int) $auth['user_id'], 'items' => $items,
            'next_cursor' => $cursor, 'has_more' => $more, 'server_time' => time(), 'retention_days' => 180));
    });
}

function uma_windows_notice_ids($value) {
    if (!is_array($value) || count($value) > 160) return false;
    $ids = array();
    foreach ($value as $id) {
        if ((!is_string($id) && !is_int($id)) || !preg_match('/^[1-9][0-9]{0,17}$/D', (string) $id)) return false;
        $ids[] = (string) $id;
    }
    return array_values(array_unique($ids));
}

function uma_windows_notice_reads($request) {
    return uma_windows_as_user($request, function ($auth) use ($request) {
        if (get_option('uma_windows_notice_schema') !== '1') return uma_windows_error('notices_unavailable', 'La tabla de avisos todavía no está disponible.', 503);
        $ids = uma_windows_notice_ids($request->get_param('ids'));
        $query = uma_windows_notice_ids($request->get_param('query') ?? array());
        if ($ids === false || $query === false) return uma_windows_error('invalid_ids', 'Lista de avisos no válida.', 400);
        global $wpdb;
        $table = $wpdb->prefix . 'uma_windows_notices';
        if ($ids) {
            $holders = implode(',', array_fill(0, count($ids), '%d'));
            $sql = $wpdb->prepare("UPDATE $table SET read_at=COALESCE(read_at,UTC_TIMESTAMP()) WHERE user_id=%d AND id IN ($holders)", array_merge(array($auth['user_id']), $ids));
            if ($wpdb->query($sql) === false) return uma_windows_error('retry', 'No se confirmó la lectura de los avisos.', 503);
        }
        $all = array_values(array_unique(array_merge($ids, $query)));
        $read = array();
        if ($all) {
            $holders = implode(',', array_fill(0, count($all), '%d'));
            $sql = $wpdb->prepare("SELECT id FROM $table WHERE user_id=%d AND read_at IS NOT NULL AND id IN ($holders)", array_merge(array($auth['user_id']), $all));
            $read = $wpdb->get_col($sql);
            if ($wpdb->last_error) return uma_windows_error('retry', 'No se confirmó la lectura de los avisos.', 503);
        }
        return uma_windows_response(array('user_id' => (int) $auth['user_id'], 'read' => array_map('strval', $read)));
    });
}
