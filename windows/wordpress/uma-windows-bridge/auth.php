<?php
defined('ABSPATH') || exit;

function uma_windows_secret() {
    return rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '=');
}

function uma_windows_profile($user) {
    return array('id' => (int) $user->ID, 'name' => $user->display_name,
        'slug' => $user->user_login, 'email' => $user->user_email, 'roles' => array_values($user->roles));
}

function uma_windows_user_fingerprint($user) {
    $epoch = (string) get_user_meta($user->ID, 'uma_windows_auth_epoch', true);
    return hash_hmac('sha256', $user->user_pass . '|' . (int) $user->user_status . '|' . $epoch, wp_salt('auth'));
}

// A coarse, short-lived abuse limit. REMOTE_ADDR is used; untrusted forwarding headers are ignored.
function uma_windows_rate_limit($name, $maximum, $window) {
    $address = $_SERVER['REMOTE_ADDR'] ?? 'unknown';
    $key = 'uma_win_rate_' . hash_hmac('sha256', $name . '|' . $address, wp_salt('nonce'));
    $record = get_transient($key);
    if (!is_array($record) || $record['until'] <= time()) $record = array('count' => 0, 'until' => time() + $window);
    if ($record['count'] >= $maximum) return false;
    $record['count']++;
    set_transient($key, $record, max(1, $record['until'] - time()));
    return true;
}

function uma_windows_auth_start($request) {
    if (!uma_windows_rate_limit('start', 10, 600)) {
        return uma_windows_error('rate_limited', 'Espera unos minutos antes de iniciar otra conexión.', 429);
    }
    $name = $request->get_param('device_name');
    if ($name !== null && (!is_string($name) || strlen($name) > 256)) return uma_windows_error('invalid_device', 'Nombre de dispositivo no válido.', 400);
    $name = substr(sanitize_text_field($name ?: 'Un Millón de Anuncios para Windows'), 0, 80);
    $expires = time() + UMA_WINDOWS_DEVICE_TTL;
    for ($attempt = 0; $attempt < 3; $attempt++) {
        $secret = uma_windows_secret();
        $hash = hash('sha256', $secret);
        $raw_code = strtoupper(bin2hex(random_bytes(5)));
        $code = substr($raw_code, 0, 5) . '-' . substr($raw_code, 5);
        $code_key = 'uma_win_code_' . hash('sha256', $code);
        $record = array('expires' => $expires, 'device_name' => $name, 'user_code' => $code, 'created' => time());
        if (!add_option('uma_win_device_' . $hash, $record, '', false)) continue;
        if (!add_option($code_key, array('device_hash' => $hash, 'expires' => $expires), '', false)) {
            delete_option('uma_win_device_' . $hash);
            continue;
        }
        $uri = add_query_arg(array('action' => 'uma_windows_authorize', 'user_code' => $code), admin_url('admin-post.php'));
        return uma_windows_response(array('device_code' => $secret, 'user_code' => $code,
            'verification_uri' => $uri, 'expires_in' => UMA_WINDOWS_DEVICE_TTL, 'interval' => 5));
    }
    return uma_windows_error('storage_unavailable', 'No se ha podido iniciar la autorización.', 503);
}

function uma_windows_lookup_code($code) {
    if (!is_string($code) || !preg_match('/^[A-F0-9]{5}-[A-F0-9]{5}$/D', $code)) return false;
    $lookup = get_option('uma_win_code_' . hash('sha256', $code));
    if (!is_array($lookup) || (int) ($lookup['expires'] ?? 0) <= time() || !is_string($lookup['device_hash'] ?? null)) return false;
    $record = get_option('uma_win_device_' . $lookup['device_hash']);
    if (!is_array($record) || (int) ($record['expires'] ?? 0) <= time() || !is_string($record['user_code'] ?? null)
        || !hash_equals($record['user_code'], $code)) return false;
    return array('hash' => $lookup['device_hash'], 'record' => $record);
}

// The first POST decision wins atomically; another account cannot replace the approval.
function uma_windows_record_approval($code, $user_id, $approved) {
    $lookup = uma_windows_lookup_code($code);
    $user = $user_id ? get_user_by('id', $user_id) : false;
    if (!$lookup || !$user) return false;
    return add_option('uma_win_approval_' . $lookup['hash'], array(
        'user_id' => (int) $user_id, 'approved' => (bool) $approved,
        'fingerprint' => uma_windows_user_fingerprint($user),
        'expires' => $lookup['record']['expires'],
    ), '', false);
}

function uma_windows_authorize_page() {
    if (!uma_windows_secure_transport()) wp_die('Esta conexión requiere HTTPS.', 'Conectar Windows', array('response' => 403));
    $code = isset($_REQUEST['user_code']) && is_string($_REQUEST['user_code']) ? strtoupper(wp_unslash($_REQUEST['user_code'])) : '';
    $url = add_query_arg(array('action' => 'uma_windows_authorize', 'user_code' => $code), admin_url('admin-post.php'));
    if (!is_user_logged_in()) {
        wp_safe_redirect(wp_login_url($url));
        exit;
    }
    nocache_headers();
    header('X-Frame-Options: DENY');
    header("Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'");
    header('Referrer-Policy: no-referrer');
    if (!uma_windows_rate_limit('approval-' . get_current_user_id(), 30, 300)) {
        wp_die('Espera unos minutos antes de volver a intentarlo.', 'Conectar Windows', array('response' => 429));
    }
    $lookup = uma_windows_lookup_code($code);
    if (!$lookup) wp_die('La solicitud ha caducado. Inicia otra conexión desde la aplicación.', 'Conectar Windows', array('response' => 410));
    if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'POST') {
        check_admin_referer('uma_windows_authorize_' . $code);
        $decision = isset($_POST['decision']) && is_string($_POST['decision']) ? $_POST['decision'] : '';
        if (!in_array($decision, array('approve', 'deny'), true)) wp_die('Decisión no válida.', 'Conectar Windows', array('response' => 400));
        if ($decision === 'approve' && ($_POST['confirm'] ?? '') !== '1') {
            wp_die('Confirma que el código coincide con el que muestra tu aplicación.', 'Conectar Windows', array('response' => 400));
        }
        $saved = uma_windows_record_approval($code, get_current_user_id(), $decision === 'approve');
        if (!$saved) wp_die('Esta solicitud ya fue atendida o ha caducado.', 'Conectar Windows', array('response' => 409));
        $message = $decision === 'approve' ? 'Conexión autorizada. Vuelve a la aplicación de Windows.' : 'Conexión rechazada. Puedes cerrar esta página.';
        wp_die(esc_html($message), 'Conectar Windows', array('response' => 200));
    }
    if (get_option('uma_win_approval_' . $lookup['hash'])) {
        wp_die('Esta solicitud ya fue atendida. Vuelve a Windows.', 'Conectar Windows', array('response' => 200));
    }
    $user = wp_get_current_user();
    $html = '<h1>Conectar Un Millón de Anuncios para Windows</h1>';
    $html .= '<p>Autoriza únicamente la conexión que acabas de iniciar en tu ordenador.</p>';
    $html .= '<p>Cuenta: <strong>' . esc_html($user->display_name) . '</strong> (' . esc_html($user->user_email) . ')</p>';
    $html .= '<p>Dispositivo: <strong>' . esc_html($lookup['record']['device_name']) . '</strong></p>';
    $html .= '<p>Código: <strong style="font-size:1.5em;letter-spacing:.15em">' . esc_html($code) . '</strong></p>';
    $html .= '<p>La aplicación podrá consultar tu cuenta, leer tus avisos y enviar los anuncios que marques para publicación. Se aplicarán tus permisos y las reglas del sitio. Puedes revocar la conexión desde tu perfil.</p>';
    $html .= '<form method="post" action="' . esc_url($url) . '">' . wp_nonce_field('uma_windows_authorize_' . $code, '_wpnonce', false, false);
    $html .= '<p><label><input type="checkbox" name="confirm" value="1"> El código coincide con el que muestra mi aplicación.</label></p>';
    $html .= '<p><button type="submit" name="decision" value="approve">Autorizar Windows</button> <button type="submit" name="decision" value="deny">Rechazar</button></p></form>';
    wp_die($html, 'Conectar Windows', array('response' => 200));
}
add_action('admin_post_uma_windows_authorize', 'uma_windows_authorize_page');
add_action('admin_post_nopriv_uma_windows_authorize', 'uma_windows_authorize_page');

function uma_windows_auth_poll($request) {
    if (!uma_windows_rate_limit('poll', 180, 60)) return uma_windows_error('rate_limited', 'Espera un momento antes de consultar la conexión.', 429);
    $secret = $request->get_param('device_code');
    if (!is_string($secret) || !preg_match('/^[A-Za-z0-9_-]{43}$/D', $secret)) return uma_windows_error('invalid_device_code', 'Código de conexión no válido.', 400);
    $hash = hash('sha256', $secret);
    $device = get_option('uma_win_device_' . $hash);
    if (!is_array($device) || (int) ($device['expires'] ?? 0) <= time()) return uma_windows_response(array('status' => 'expired'));
    if (get_transient('uma_win_poll_' . $hash)) {
        $response = uma_windows_response(array('status' => 'pending', 'error' => 'slow_down', 'interval' => 5), 429);
        $response->header('Retry-After', '5');
        return $response;
    }
    set_transient('uma_win_poll_' . $hash, 1, 5);
    $approval = get_option('uma_win_approval_' . $hash);
    if (!is_array($approval)) return uma_windows_response(array('status' => 'pending', 'interval' => 5));
    if (!$approval['approved']) return uma_windows_response(array('status' => 'expired', 'reason' => 'authorization_declined'));
    $user = get_user_by('id', $approval['user_id']);
    if (!$user || (int) $user->user_status !== 0 || !is_string($approval['fingerprint'] ?? null)
        || !hash_equals($approval['fingerprint'], uma_windows_user_fingerprint($user))
        || (is_multisite() && !is_user_member_of_blog($user->ID))) {
        return uma_windows_response(array('status' => 'expired', 'reason' => 'account_unavailable'));
    }
    // Derivation makes polling idempotent after a lost response; only the hash is persisted.
    $token = 'uw1_' . rtrim(strtr(base64_encode(hash_hmac('sha256', 'uma-windows-v1|' . $secret, wp_salt('auth'), true)), '+/', '-_'), '=');
    $key = 'uma_win_token_' . hash('sha256', $token);
    $record = array('user_id' => (int) $user->ID, 'created' => time(), 'expires' => time() + UMA_WINDOWS_TOKEN_TTL,
        'device_name' => $device['device_name'], 'fingerprint' => uma_windows_user_fingerprint($user), 'revoked' => false);
    if (!add_option($key, $record, '', false)) {
        $record = get_option($key);
        if (!is_array($record) || (int) $record['user_id'] !== (int) $user->ID || $record['expires'] <= time()
            || !empty($record['revoked']) || !is_string($record['fingerprint'] ?? null)
            || !hash_equals($record['fingerprint'], uma_windows_user_fingerprint($user))) {
            return uma_windows_response(array('status' => 'expired', 'reason' => 'authorization_revoked'));
        }
    }
    return uma_windows_response(array('status' => 'approved', 'token' => $token, 'expires_at' => $record['expires'], 'profile' => uma_windows_profile($user)));
}

function uma_windows_authenticate($request) {
    if (!uma_windows_secure_transport()) return uma_windows_error('https_required', 'Esta operación requiere HTTPS.', 403);
    $header = $request->get_header('authorization');
    if (!is_string($header) || !preg_match('/^Bearer (uw1_[A-Za-z0-9_-]{43})$/Di', $header, $matches)) {
        return uma_windows_error('unauthorized', 'Conecta de nuevo tu cuenta de Windows.', 401);
    }
    $key = 'uma_win_token_' . hash('sha256', $matches[1]);
    $record = get_option($key);
    if (!is_array($record) || !empty($record['revoked']) || (int) ($record['expires'] ?? 0) <= time()) {
        return uma_windows_error('unauthorized', 'La conexión ha caducado o fue revocada.', 401);
    }
    $user = get_user_by('id', $record['user_id']);
    if (!$user || (int) $user->user_status !== 0 || !is_string($record['fingerprint'] ?? null)
        || !hash_equals($record['fingerprint'], uma_windows_user_fingerprint($user))
        || (is_multisite() && !is_user_member_of_blog($user->ID))) {
        return uma_windows_error('unauthorized', 'Vuelve a autorizar tu cuenta.', 401);
    }
    $record['key'] = $key;
    return $record;
}

function uma_windows_bearer_permission($request) {
    $auth = uma_windows_authenticate($request);
    return is_wp_error($auth) ? $auth : true;
}

function uma_windows_as_user($request, $callback) {
    $auth = uma_windows_authenticate($request);
    if (is_wp_error($auth)) return $auth;
    $previous = get_current_user_id();
    wp_set_current_user($auth['user_id']);
    try { return $callback($auth); }
    finally { wp_set_current_user($previous); }
}

function uma_windows_auth_revoke($request) {
    $auth = uma_windows_authenticate($request);
    if (is_wp_error($auth)) return $auth;
    $key = $auth['key'];
    unset($auth['key']);
    $auth['revoked'] = true;
    if (!update_option($key, $auth, false)) return uma_windows_error('storage_unavailable', 'No se confirmó la revocación.', 503);
    return uma_windows_response(array('revoked' => true));
}

function uma_windows_rotate_user_authorizations($user_id) {
    if ($user_id) update_user_meta((int) $user_id, 'uma_windows_auth_epoch', bin2hex(random_bytes(16)));
}
add_action('wp_set_password', function ($unused_password, $user_id) {
    uma_windows_rotate_user_authorizations($user_id);
}, 10, 2);
add_action('after_password_reset', function ($user) {
    uma_windows_rotate_user_authorizations($user->ID);
}, 10, 1);

// Browser revocation remains available even after the Windows computer is lost.
function uma_windows_profile_connections($user) {
    if ((int) $user->ID !== get_current_user_id()) return;
    echo '<h2>Un Millón de Anuncios para Windows</h2><p>Puedes revocar todas las conexiones de Windows de tu cuenta. Tus sesiones web no se cerrarán.</p>';
    echo '<p><label><input type="checkbox" name="uma_windows_revoke_all" value="1"> Revocar las conexiones de Windows al guardar este perfil</label></p>';
    wp_nonce_field('uma_windows_revoke_all_' . $user->ID, 'uma_windows_revoke_nonce');
}
add_action('show_user_profile', 'uma_windows_profile_connections');
add_action('personal_options_update', function ($user_id) {
    if ((int) $user_id !== get_current_user_id() || ($_POST['uma_windows_revoke_all'] ?? '') !== '1') return;
    if (!isset($_POST['uma_windows_revoke_nonce']) || !is_string($_POST['uma_windows_revoke_nonce'])
        || !wp_verify_nonce(wp_unslash($_POST['uma_windows_revoke_nonce']), 'uma_windows_revoke_all_' . $user_id)) return;
    // Invalidates existing tokens and approvals that have not yet been polled.
    uma_windows_rotate_user_authorizations($user_id);
    global $wpdb;
    $names = $wpdb->get_col($wpdb->prepare("SELECT option_name FROM {$wpdb->options} WHERE option_name LIKE %s", $wpdb->esc_like('uma_win_token_') . '%'));
    foreach ($names as $name) {
        $record = get_option($name);
        if (is_array($record) && (int) ($record['user_id'] ?? 0) === (int) $user_id) {
            $record['revoked'] = true;
            update_option($name, $record, false);
        }
    }
});
