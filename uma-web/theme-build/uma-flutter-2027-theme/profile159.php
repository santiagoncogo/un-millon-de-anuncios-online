<?php
defined('ABSPATH') || exit;

// A small re-encoded thumbnail stays in private account data. Never assign a
// public attachment URL, trust a client path, or store originals or EXIF.
function uma159_photo_supported() {
    return function_exists('imagecreatefromstring') && function_exists('imagejpeg')
        && function_exists('imagecreatetruecolor') && defined('IMG_PNG')
        && defined('IMG_JPG') && (imagetypes() & IMG_PNG) && (imagetypes() & IMG_JPG);
}
function uma159_photo_clean($input) {
    if (!is_string($input)) return uma156_problem(422);
    if ($input === '') return ''; // Explicit removal.
    if (strlen($input) > 480000) return uma156_problem(413);
    if (!uma159_photo_supported()) return uma156_problem(503);
    $bytes = base64_decode($input, true);
    if (!$bytes || substr($bytes, 0, 8) !== "\x89PNG\r\n\x1a\n") return uma156_problem(422);
    $size = @getimagesizefromstring($bytes);
    if (!$size || $size[2] !== IMAGETYPE_PNG || $size[0] < 1 || $size[1] < 1
        || $size[0] > 256 || $size[1] > 256) return uma156_problem(422);
    $inputImage = @imagecreatefromstring($bytes);
    if (!$inputImage) return uma156_problem(422);
    $flat = imagecreatetruecolor($size[0], $size[1]);
    if (!$flat) return uma156_problem(503);
    imagefill($flat, 0, 0, imagecolorallocate($flat, 255, 255, 255));
    if (!imagecopy($flat, $inputImage, 0, 0, 0, 0, $size[0], $size[1])) return uma156_problem(422);
    ob_start();
    try {
        $written = @imagejpeg($flat, null, 83);
        $jpg = ob_get_contents();
    } finally {
        ob_end_clean();
    }
    if (!$written || !$jpg || strlen($jpg) > 98304) return uma156_problem(422);
    return base64_encode($jpg);
}
function uma159_photo_profile($r) {
    $uid = get_current_user_id();
    if (!$uid || !current_user_can('read')) return uma156_problem(403);
    $write = $r->get_method() === 'POST';
    $body = $write ? $r->get_json_params() : [];
    if (!is_array($body)) return uma156_problem(422);
    $photoChange = $write && array_key_exists('photo', $body);
    $key = '_uma159_account_photo_' . get_current_blog_id();
    $photoRevision = static fn($p) => hash('sha256', $uid . '|' . $p);
    $guard = 'uma-avatar-' . get_current_blog_id() . '-' . $uid;
    global $wpdb;
    if ($photoChange && !$wpdb->get_var($wpdb->prepare('SELECT GET_LOCK(%s, 2)', $guard))) return uma156_problem(409);
    try {
        if ($photoChange) {
            clean_user_cache($uid);
            $self = uma156_account_summary($uid);
            if (!$self || !$self['edit']) return uma156_problem(403);
            if (!is_string($body['photo_revision'] ?? null) || !is_string($body['revision'] ?? null)
                || !hash_equals($self['revision'], $body['revision'])
                || !hash_equals($photoRevision((string)get_user_meta($uid, $key, true)), $body['photo_revision'])) return uma156_problem(409);
            $next = uma159_photo_clean($body['photo']);
            if (is_wp_error($next)) return $next;
            // Preserve the original strict profile validation, owner lock and
            // conflict check. Older clients keep exactly the same write path.
            unset($body['photo'], $body['photo_revision']);
            $r = new WP_REST_Request('POST', '/uma-flutter/v1/account/profile');
            $r->set_header('Content-Type', 'application/json');
            $r->set_body(wp_json_encode($body));
        }
        $reply = uma156_self_profile($r);
        if (is_wp_error($reply)) return $reply;
        $data = $reply->get_data();
        if ((int)($data['owner'] ?? 0) !== $uid) return uma156_problem(403);
        if ($photoChange) {
            if ($next === '') delete_user_meta($uid, $key);
            else update_user_meta($uid, $key, $next);
        }
        $photo = (string)get_user_meta($uid, $key, true);
        if ($photoChange && !hash_equals($next, $photo)) return uma156_problem(409);
        $data['photo'] = $photo;
        $data['photo_revision'] = $photoRevision($photo);
        $data['photo_edit'] = !empty($data['edit']) && uma159_photo_supported();
        return uma153_response($data);
    } finally {
        if ($photoChange) $wpdb->get_var($wpdb->prepare('SELECT RELEASE_LOCK(%s)', $guard));
    }
}
add_action('rest_api_init', static function() {
    foreach (['uma156_self_profile','uma156_account_summary','uma156_problem','uma153_response',
              'uma_windows_bearer_permission','uma_windows_as_user'] as $fn) if (!function_exists($fn)) return;
    register_rest_route('uma-flutter/v1','/account/profile', [
        'methods' => ['GET','POST'],
        'permission_callback' => static fn($r) => uma_windows_bearer_permission($r),
        'callback' => static fn($r) => uma_windows_as_user($r, static fn() => uma159_photo_profile($r)),
    ], true);
}, 30);
