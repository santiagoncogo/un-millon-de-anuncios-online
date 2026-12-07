<?php
defined('ABSPATH') || exit;

function uma_windows_dependencies() {
    if (!function_exists('uma_android_submit_rest') || !function_exists('uma_android_uuid')) {
        return uma_windows_error('offline_plugin_required', 'Activa UMA Android · Sincronización offline 1.0.7 o una versión compatible.', 503);
    }
    return true;
}

function uma_windows_inner_request($method, $route, $body = array(), $files = array()) {
    $inner = new WP_REST_Request($method, $route);
    $inner->set_header('X-WP-Nonce', wp_create_nonce('wp_rest'));
    $inner->set_body_params($body);
    $inner->set_file_params($files);
    return rest_do_request($inner);
}

function uma_windows_account($request) {
    return uma_windows_as_user($request, function () {
        $ready = uma_windows_dependencies();
        if (is_wp_error($ready)) return $ready;
        // Choose by registered capability, never by the response status. A V2
        // denial, failure or malformed response must not trigger an older route.
        $routes = rest_get_server()->get_routes();
        $route = isset($routes['/uma-offline/v2/account'])
            ? '/uma-offline/v2/account' : '/uma-offline/v1/account';
        return uma_windows_inner_request('GET', $route);
    });
}

function uma_windows_submission_status($request) {
    return uma_windows_as_user($request, function () use ($request) {
        $ready = uma_windows_dependencies();
        if (is_wp_error($ready)) return $ready;
        $uuid = $request->get_url_params()['uuid'] ?? '';
        if (!uma_android_uuid($uuid)) return uma_windows_error('invalid_uuid', 'Identificador no válido.', 400);
        return uma_windows_inner_request('GET', '/uma-offline/v1/submissions/' . $uuid);
    });
}

function uma_windows_allowed_fields() {
    return array('title', 'content', 'excerpt', 'category_id', 'subcategory_id', 'mv_condition', 'mv_price', 'mv_currency',
        'mv_is_offer', 'mv_original_price', 'mv_offer_price', 'mv_country', 'mv_city', 'mv_address', 'mv_google_maps_url',
        'mv_phone', 'mv_whatsapp', 'mv_email', 'needs_flyer', 'flyer_details', 'flyer_images', 'mv_tags', '_uma_whatsapp',
        '_uma_whatsapp_group', '_uma_whatsapp_channel', '_uma_facebook', '_uma_instagram', '_uma_tiktok', '_uma_links_public',
        'mv_accept_responsibility', 'uma_original_language', 'mv_social_form');
}

// Restrict structure, not business rules: the existing publisher validates fields, quotas and files.
function uma_windows_submission_body($request) {
    $source = $request->get_body_params();
    $body = array();
    foreach (uma_windows_allowed_fields() as $name) {
        if (!array_key_exists($name, $source)) continue;
        if (!is_scalar($source[$name]) || strlen((string) $source[$name]) > 100000) {
            return uma_windows_error('invalid_field', 'Un campo no tiene un formato válido.', 400);
        }
        $body[$name] = (string) $source[$name];
    }
    if (strlen(wp_json_encode($body)) > 300000) return uma_windows_error('oversize', 'El formulario supera el tamaño permitido.', 413);
    ksort($body);
    return $body;
}

function uma_windows_file_fingerprints($files) {
    $out = array();
    $count = 0;
    $total = 0;
    ksort($files);
    foreach ($files as $field => $file) {
        if (!in_array($field, array('featured_image', 'gallery', 'videos'), true) || !is_array($file)) {
            return uma_windows_error('invalid_upload', 'Archivo adjunto no válido.', 400);
        }
        $multiple = isset($file['tmp_name']) && is_array($file['tmp_name']);
        $paths = $multiple ? $file['tmp_name'] : array($file['tmp_name'] ?? '');
        $errors = $multiple ? ($file['error'] ?? array()) : array($file['error'] ?? UPLOAD_ERR_NO_FILE);
        if (!is_array($errors) || count($paths) !== count($errors)) return uma_windows_error('invalid_upload', 'Archivo adjunto no válido.', 400);
        foreach ($paths as $index => $path) {
            $error = $errors[$index] ?? UPLOAD_ERR_NO_FILE;
            if ((int) $error === UPLOAD_ERR_NO_FILE) continue;
            if ((int) $error !== UPLOAD_ERR_OK || !is_string($path) || !is_uploaded_file($path)) {
                return uma_windows_error('invalid_upload', 'No se ha recibido correctamente un archivo adjunto.', 400);
            }
            $size = filesize($path);
            $total += $size;
            if (++$count > 12 || $size > wp_max_upload_size() || $total > 100 * 1024 * 1024) {
                return uma_windows_error('upload_limit', 'Los archivos superan el límite de subida.', 413);
            }
            $digest = hash_file('sha256', $path);
            if ($digest === false) return uma_windows_error('invalid_upload', 'No se ha podido verificar un archivo adjunto.', 400);
            $out[$field][] = $digest;
        }
    }
    return $out;
}

function uma_windows_submit($request) {
    return uma_windows_as_user($request, function ($auth) use ($request) {
        $ready = uma_windows_dependencies();
        if (is_wp_error($ready)) return $ready;
        if (!isset(rest_get_server()->get_routes()['/mv-news/v1/publish'])) {
            return uma_windows_error('publisher_required', 'El tema activo debe proporcionar /mv-news/v1/publish.', 503);
        }
        $uuid = $request->get_url_params()['uuid'] ?? '';
        if (!uma_android_uuid($uuid)) return uma_windows_error('invalid_uuid', 'Identificador no válido.', 400);
        $body = uma_windows_submission_body($request);
        if (is_wp_error($body)) return $body;
        $files = $request->get_file_params();
        $fingerprints = uma_windows_file_fingerprints($files);
        if (is_wp_error($fingerprints)) return $fingerprints;
        $fingerprint = hash('sha256', wp_json_encode(array('fields' => $body, 'files' => $fingerprints)));
        $fingerprint_key = 'uma_win_payload_' . hash('sha256', $auth['user_id'] . ':' . $uuid);
        if (!add_option($fingerprint_key, $fingerprint, '', false)) {
            $previous = get_option($fingerprint_key);
            if (!is_string($previous) || !hash_equals($previous, $fingerprint)) {
                return uma_windows_error('payload_conflict', 'Este identificador ya corresponde a otro contenido. Conserva el borrador y revisa el envío.', 409);
            }
        }
        // Server-created nonces are introduced only after the bearer principal was validated.
        $body['action'] = 'mv_news_publish';
        $body['uma_android_request'] = $uuid;
        $body['uma_android_nonce'] = wp_create_nonce('wp_rest');
        $body['mv_news_nonce'] = wp_create_nonce('mv_news_publish_action');
        $body['_wp_http_referer'] = '/publicar/';
        $response = uma_windows_inner_request('POST', '/uma-offline/v1/submissions/' . $uuid, $body, $files);
        if (!is_wp_error($response) && $response->get_status() < 300) {
            $receipt = $response->get_data();
            if (is_array($receipt) && ($receipt['state'] ?? '') === 'received' && !empty($receipt['post_id'])
                && (int) get_post_field('post_author', $receipt['post_id']) === (int) $auth['user_id']) {
                $post_id = (int) $receipt['post_id'];
                $state = get_post_status($post_id);
                uma_windows_record_notice($auth['user_id'], 'submission|' . $uuid, 'submission_received', 'Anuncio recibido',
                    get_the_title($post_id) . ' · ' . uma_windows_state_label($state), $post_id, $state);
            }
        }
        return $response;
    });
}
