<?php
defined('ABSPATH') || exit;

// The legacy theme reader expects JSON. Keep the stored account encrypted and limit
// decryption to the Firebase sender's credential reader.
function uma_android_sender_option($stored) {
    if (!is_string($stored) || strpos($stored, 'gcm1:') !== 0 || !function_exists('openssl_decrypt')) return $stored;
    $stack = debug_backtrace(DEBUG_BACKTRACE_IGNORE_ARGS, 9);
    if (!in_array('uma2320_sa_json', array_column($stack, 'function'), true)) return $stored;
    $bytes = base64_decode(substr($stored, 5), true);
    if ($bytes === false || strlen($bytes) <= 28) return $stored;
    $json = openssl_decrypt(substr($bytes, 28), 'aes-256-gcm', hash('sha256', wp_salt('secure_auth'), true),
        OPENSSL_RAW_DATA, substr($bytes, 0, 12), substr($bytes, 12, 16), 'uma-fcm');
    return $json === false ? $stored : $json;
}
add_filter('option_uma2320_fcm_service_account', 'uma_android_sender_option');

function uma_android_keep_sender_encrypted($value, $previous) {
    if (!is_string($value) || strpos($value, 'gcm1:') === 0 || $value === '') return $value;
    $account = json_decode($value, true);
    if (!is_array($account) || empty($account['private_key']) || empty($account['client_email'])
        || empty($account['project_id']) || !function_exists('openssl_encrypt')) return $previous;
    $iv = random_bytes(12);
    $tag = '';
    $cipher = openssl_encrypt($value, 'aes-256-gcm', hash('sha256', wp_salt('secure_auth'), true),
        OPENSSL_RAW_DATA, $iv, $tag, 'uma-fcm');
    return $cipher === false ? $previous : 'gcm1:' . base64_encode($iv . $tag . $cipher);
}
add_filter('pre_update_option_uma2320_fcm_service_account', 'uma_android_keep_sender_encrypted', 10, 2);
