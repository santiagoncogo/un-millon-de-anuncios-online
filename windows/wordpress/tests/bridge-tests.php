<?php
/**
 * Isolated regression tests for security and delegation invariants.
 * Uses the actual bridge and Android submission handler with a minimal WordPress
 * harness. Does not contact a server or prove production theme/media compatibility.
 * Run: php windows/wordpress/tests/bridge-tests.php
 */
define('ABSPATH', __DIR__ . '/stub/');
define('DAY_IN_SECONDS', 86400);
define('HOUR_IN_SECONDS', 3600);
define('ARRAY_A', 'ARRAY_A');
$options = $transients = $userMeta = $actions = array();
$currentUser = 0;
$posts = array();
$publisherCalls = 0;
$publisherAllowed = true;
$capturedInner = null;
$users = array();
$registeredRoutes = array('/mv-news/v1/publish' => true);
$accountRequests = array();
$accountV1Response = new stdClass();
$accountV2Response = new stdClass();
foreach (array(7, 8) as $id) $users[$id] = (object) array('ID' => $id, 'display_name' => 'Test ' . $id,
    'user_login' => 'test' . $id, 'user_email' => 'test' . $id . '@example.test', 'user_pass' => 'test-hash-' . $id,
    'user_status' => 0, 'roles' => array('subscriber'));

class WP_Error {
    public $code; public $message; public $data;
    function __construct($code, $message, $data = array()) { $this->code = $code; $this->message = $message; $this->data = $data; }
    function get_error_code() { return $this->code; }
    function get_error_data() { return $this->data; }
}
class WP_REST_Response {
    public $headers = array(); private $data; private $status;
    function __construct($data, $status = 200) { $this->data = $data; $this->status = $status; }
    function header($name, $value) { $this->headers[$name] = $value; }
    function get_data() { return $this->data; }
    function get_status() { return $this->status; }
}
class WP_REST_Request implements ArrayAccess {
    public $method; private $route; private $body = array(); private $files = array(); private $headers = array(); private $url = array();
    function __construct($method = 'POST', $route = '/') {
        $this->method = $method; $this->route = $route;
        if (preg_match('~/submissions/([a-f0-9-]{36})$~', $route, $m)) $this->url['uuid'] = $m[1];
    }
    function set_body_params($body) { $this->body = $body; }
    function set_file_params($files) { $this->files = $files; }
    function get_body_params() { return $this->body; }
    function get_file_params() { return $this->files; }
    function get_url_params() { return $this->url; }
    function get_param($name) { return $this->body[$name] ?? $this->url[$name] ?? null; }
    function set_header($name, $value) { $this->headers[strtolower($name)] = $value; }
    function get_header($name) { return $this->headers[strtolower($name)] ?? ''; }
    function get_route() { return $this->route; }
    #[ReturnTypeWillChange]
    function offsetGet($offset) { return $this->get_param($offset); }
    #[ReturnTypeWillChange]
    function offsetExists($offset) { return $this->get_param($offset) !== null; }
    #[ReturnTypeWillChange]
    function offsetSet($offset, $value) { $this->body[$offset] = $value; }
    #[ReturnTypeWillChange]
    function offsetUnset($offset) { unset($this->body[$offset]); }
}
function add_action($name, $fn, $priority = 10, $args = 1) { global $actions; $actions[$name][] = array($fn, $args); }
function add_filter($name, $fn, $priority = 10, $args = 1) { add_action($name, $fn, $priority, $args); }
function do_action($name, ...$args) { global $actions; foreach ($actions[$name] ?? array() as $item) call_user_func_array($item[0], array_slice($args, 0, $item[1])); }
function register_activation_hook($file, $callback) {}
function register_deactivation_hook($file, $callback) {}
function register_rest_route($namespace, $path, $args) {}
function get_option($key, $default = false) { global $options; return $options[$key] ?? $default; }
function add_option($key, $value, $deprecated = '', $autoload = false) { global $options; if (array_key_exists($key, $options)) return false; $options[$key] = $value; return true; }
function update_option($key, $value, $autoload = false) { global $options; $changed = !isset($options[$key]) || $options[$key] !== $value; $options[$key] = $value; return $changed; }
function delete_option($key) { global $options; unset($options[$key]); }
function get_transient($key) { global $transients; return isset($transients[$key]) && $transients[$key][1] > time() ? $transients[$key][0] : false; }
function set_transient($key, $value, $ttl) { global $transients; $transients[$key] = array($value, time() + $ttl); }
function get_user_meta($id, $key, $single = false) { global $userMeta; return $userMeta[$id][$key] ?? ''; }
function update_user_meta($id, $key, $value) { global $userMeta; $userMeta[$id][$key] = $value; }
function get_user_by($field, $id) { global $users; return $users[$id] ?? false; }
function get_current_user_id() { global $currentUser; return $currentUser; }
function wp_set_current_user($id) { global $currentUser; $currentUser = (int) $id; }
function wp_get_current_user() { return get_user_by('id', get_current_user_id()); }
function is_user_logged_in() { return get_current_user_id() > 0; }
function is_multisite() { return false; }
function is_user_member_of_blog($id) { return true; }
function is_ssl() { return true; }
function home_url($path = '/') { return 'https://example.test' . $path; }
function admin_url($path = '') { return 'https://example.test/wp-admin/' . $path; }
function add_query_arg($args, $url) { return $url . '?' . http_build_query($args); }
function wp_salt($scheme) { return 'isolated-test-salt-' . $scheme; }
function sanitize_text_field($value) { return trim(strip_tags($value)); }
function sanitize_key($value) { return preg_replace('/[^a-z0-9_-]/', '', strtolower($value)); }
function wp_strip_all_tags($value) { return strip_tags($value); }
function wp_html_excerpt($value, $length) { return substr($value, 0, $length); }
function wp_parse_url($url, $part) { return parse_url($url, $part); }
function wp_json_encode($value) { return json_encode($value); }
function wp_unslash($value) { return $value; }
function absint($value) { return abs((int) $value); }
function is_wp_error($value) { return $value instanceof WP_Error; }
function rest_ensure_response($value) { return $value instanceof WP_REST_Response ? $value : new WP_REST_Response($value); }
function wp_create_nonce($action) { return 'testnonce:' . get_current_user_id() . ':' . $action; }
function wp_verify_nonce($nonce, $action) { return hash_equals(wp_create_nonce($action), $nonce); }
function wp_max_upload_size() { return 25000000; }
function wp_is_post_revision($id) { return false; }
function get_post_field($field, $id) { global $posts; return $posts[$id]->$field ?? ''; }
function get_post_status($id) { return get_post_field('post_status', $id); }
function get_the_title($id) { return get_post_field('post_title', $id); }
function get_post_thumbnail_id($id) { return 1; }
function get_permalink($id) { return 'https://example.test/anuncio/' . $id; }
function rest_get_server() { return new class { function get_routes() { global $registeredRoutes; return $registeredRoutes; } }; }
function rest_do_request($request) {
    global $publisherCalls, $publisherAllowed, $capturedInner, $posts, $accountRequests, $accountV1Response, $accountV2Response;
    if (!get_current_user_id()) return new WP_REST_Response(array('message' => 'Unauthenticated'), 401);
    $route = $request->get_route();
    if ($route === '/uma-offline/v1/account' || $route === '/uma-offline/v2/account') {
        $accountRequests[] = array('route' => $route, 'user_id' => get_current_user_id(), 'nonce' => $request->get_header('X-WP-Nonce'));
        $response = $route === '/uma-offline/v2/account' ? $accountV2Response : $accountV1Response;
        if ($response instanceof Exception) throw $response;
        return $response;
    }
    if ($route === '/mv-news/v1/publish') {
        $publisherCalls++;
        $capturedInner = $request;
        if (!$publisherAllowed) return new WP_REST_Response(array('message' => 'Plan no disponible'), 403);
        $id = 100 + $publisherCalls;
        $post = (object) array('ID' => $id, 'post_author' => get_current_user_id(), 'post_status' => 'pending', 'post_type' => 'mv_listing', 'post_title' => $request->get_param('title'));
        $posts[$id] = $post;
        do_action('wp_after_insert_post', $id, $post, false);
        return new WP_REST_Response(array('post_id' => $id), 200);
    }
    if (strpos($route, '/uma-offline/v1/submissions/') === 0) {
        if ($request->method === 'POST') return uma_android_submit_rest($request);
        $uuid = $request->get_url_params()['uuid'];
        return new WP_REST_Response(get_option(uma_android_request_key(get_current_user_id(), $uuid), array('state' => 'unseen')));
    }
    return new WP_REST_Response(array('message' => 'Unknown route'), 404);
}
require dirname(__DIR__, 3) . '/android/wordpress/uma-android-offline/uma-android-offline.php';
require dirname(__DIR__) . '/uma-windows-bridge/uma-windows-bridge.php';

$checks = 0;
function expect($condition, $label) { global $checks; if (!$condition) throw new RuntimeException($label); $checks++; }
function request($body = array(), $token = '', $route = '/') {
    $r = new WP_REST_Request('POST', $route); $r->set_body_params($body);
    if ($token !== '') $r->set_header('Authorization', 'Bearer ' . $token);
    return $r;
}
function clear_poll($secret) { global $transients; unset($transients['uma_win_poll_' . hash('sha256', $secret)]); }
function connect_test_user($id) {
    $start = uma_windows_auth_start(request(array('device_name' => 'Equipo de prueba')))->get_data();
    expect(uma_windows_record_approval($start['user_code'], $id, true), 'approval persisted');
    $result = uma_windows_auth_poll(request(array('device_code' => $start['device_code'])))->get_data();
    expect($result['status'] === 'approved', 'approval polled');
    return array($start, $result);
}

$start = uma_windows_auth_start(request(array('device_name' => '<b>Windows de prueba</b>')))->get_data();
expect(strlen($start['device_code']) === 43, '256-bit device secret');
expect(strpos($start['verification_uri'], $start['device_code']) === false, 'verification URL does not disclose device secret');
expect(strpos(serialize($options), $start['device_code']) === false, 'plaintext device secret is not stored');
expect(uma_windows_auth_poll(request(array('device_code' => $start['device_code'])))->get_data()['status'] === 'pending', 'no automatic approval');
expect(uma_windows_record_approval($start['user_code'], 7, true), 'first account approves');
expect(!uma_windows_record_approval($start['user_code'], 8, true), 'second account cannot replace approval');
clear_poll($start['device_code']);
$approved = uma_windows_auth_poll(request(array('device_code' => $start['device_code'])))->get_data();
$token7 = $approved['token'];
expect($approved['profile']['id'] === 7, 'token is bound to approving account');
expect(strpos(serialize($options), $token7) === false, 'plaintext access token is not stored');
clear_poll($start['device_code']);
expect(uma_windows_auth_poll(request(array('device_code' => $start['device_code'])))->get_data()['token'] === $token7, 'lost poll response is safely retryable');
expect(uma_windows_bearer_permission(request(array(), $token7)) === true, 'valid bearer accepted');
expect(is_wp_error(uma_windows_authenticate(request(array(), 'uw1_' . str_repeat('A', 43)))), 'forged bearer rejected');

// V2 is preferred only when registered; failures never fall back to V1.
wp_set_current_user(8);
$accountV1Response = new WP_REST_Response(array('id' => 7, 'name' => 'Cuenta legado'), 200);
$accountV2Response = new WP_REST_Response(array('protocol_version' => 2, 'account_schema' => 1, 'user_id' => 7, 'sections' => array()), 200);
$accountRequests = array();
$legacyAccount = uma_windows_account(request(array(), $token7));
expect($legacyAccount === $accountV1Response && count($accountRequests) === 1 && $accountRequests[0]['route'] === '/uma-offline/v1/account', 'V1 is used only when V2 is not registered');
expect($accountRequests[0]['user_id'] === 7 && $accountRequests[0]['nonce'] === 'testnonce:7:wp_rest' && get_current_user_id() === 8, 'account delegation uses bearer principal and restores outer principal');
$registeredRoutes['/uma-offline/v2/account'] = true;
$accountRequests = array();
$modernAccount = uma_windows_account(request(array(), $token7));
expect($modernAccount === $accountV2Response && count($accountRequests) === 1 && $accountRequests[0]['route'] === '/uma-offline/v2/account', 'registered V2 account route is preferred unchanged');
foreach (array(401, 403, 404, 500) as $status) {
    $accountV2Response = new WP_REST_Response(array('message' => 'V2 denied or unavailable'), $status);
    $accountRequests = array();
    $failure = uma_windows_account(request(array(), $token7));
    expect($failure === $accountV2Response && $failure->get_status() === $status && count($accountRequests) === 1 && $accountRequests[0]['route'] === '/uma-offline/v2/account' && get_current_user_id() === 8, 'V2 error ' . $status . ' cannot downgrade account permissions');
}
$accountV2Response = new WP_REST_Response(array('malformed' => true), 200);
$accountRequests = array();
expect(uma_windows_account(request(array(), $token7)) === $accountV2Response && count($accountRequests) === 1, 'malformed V2 remains V2 for client validation and never downgrades');
$accountV2Response = new WP_Error('v2_account_denied', 'Denied', array('status' => 403));
$accountRequests = array();
expect(uma_windows_account(request(array(), $token7)) === $accountV2Response && count($accountRequests) === 1 && get_current_user_id() === 8, 'V2 WordPress error is preserved without fallback');
$accountV2Response = new RuntimeException('synthetic account error');
try { uma_windows_account(request(array(), $token7)); throw new RuntimeException('Expected account exception was not propagated'); }
catch (RuntimeException $error) { expect($error->getMessage() === 'synthetic account error' && get_current_user_id() === 8, 'V2 exception restores the outer account'); }
unset($registeredRoutes['/uma-offline/v2/account']);

list($start8, $approved8) = connect_test_user(8);
$token8 = $approved8['token'];
$uuid = 'f50d2a74-b838-44af-85a7-c10818f5b732';
$route = '/uma-windows/v1/submissions/' . $uuid;
$body = array('title' => 'Anuncio de ensayo', 'content' => 'Descripción de ensayo', 'category_id' => '2', 'mv_city' => 'Malabo',
    'mv_phone' => '000000000', 'mv_accept_responsibility' => '1', 'author' => '8', 'mv_news_nonce' => 'client-forgery');
$before = uma_windows_submission_status(request(array(), $token7, $route))->get_data();
expect($before['state'] === 'unseen', 'new submission is unseen');
wp_set_current_user(8);
$receipt = uma_windows_submit(request($body, $token7, $route))->get_data();
expect($receipt['state'] === 'received' && $receipt['post_status'] === 'pending', 'actual original handler receipt is propagated');
expect(get_current_user_id() === 8, 'outer WordPress principal is restored');
expect(get_post_field('post_author', $receipt['post_id']) === 7, 'body cannot choose another author');
expect($capturedInner->get_param('author') === null, 'author field was removed');
expect($capturedInner->get_param('mv_news_nonce') === 'testnonce:7:mv_news_publish_action', 'publisher nonce created server-side for bearer principal');
$count = $publisherCalls;
$retry = uma_windows_submit(request($body, $token7, $route))->get_data();
expect($publisherCalls === $count && $retry['post_id'] === $receipt['post_id'], 'same UUID and payload does not publish twice');
$changed = $body; $changed['title'] = 'Contenido distinto';
expect(uma_windows_submit(request($changed, $token7, $route))->get_error_code() === 'payload_conflict', 'UUID reuse with different payload is rejected');
expect(uma_windows_submission_status(request(array(), $token8, $route))->get_data()['state'] === 'unseen', 'receipt is private to author');

$processing_uuid = '11111111-1111-4111-8111-111111111111';
add_option(uma_android_request_key(7, $processing_uuid), array('state' => 'processing', 'time' => time()));
$processing = uma_windows_submit(request($body, $token7, '/uma-windows/v1/submissions/' . $processing_uuid))->get_data();
expect($processing['state'] === 'processing' && $publisherCalls === $count, 'uncertain reservation is never automatically republished');

$publisherAllowed = false;
$rejection = uma_windows_submit(request($body, $token7, '/uma-windows/v1/submissions/22222222-2222-4222-8222-222222222222'))->get_data();
expect($rejection['state'] === 'rejected' && $rejection['message'] === 'Plan no disponible', 'publisher rejection is preserved');
$publisherAllowed = true;
try { uma_windows_as_user(request(array(), $token7), function () { throw new RuntimeException('expected'); }); }
catch (RuntimeException $error) { expect(get_current_user_id() === 8, 'principal restored on exception'); }

$reads = uma_windows_notice_ids(array('1', 2, '1'));
expect($reads === array('1', '2'), 'notice identifiers normalized');
expect(uma_windows_notice_ids(array('1 OR 1=1')) === false, 'invalid notice identifiers rejected');
expect(uma_windows_notice_ids(array_fill(0, 161, '1')) === false, 'notice batch size limited');
expect(uma_windows_auth_revoke(request(array(), $token7))->get_data()['revoked'], 'token revoked');
expect(is_wp_error(uma_windows_authenticate(request(array(), $token7))), 'revoked token rejected');
clear_poll($start['device_code']);
expect(uma_windows_auth_poll(request(array('device_code' => $start['device_code'])))->get_data()['status'] === 'expired', 'poll cannot resurrect revoked token');
$users[8]->user_pass = 'new-test-password-hash';
expect(is_wp_error(uma_windows_authenticate(request(array(), $token8))), 'password change revokes old token');
clear_poll($start8['device_code']);
expect(uma_windows_auth_poll(request(array('device_code' => $start8['device_code'])))->get_data()['status'] === 'expired', 'password change invalidates uncollected approvals');
echo 'OK: ' . $checks . " isolated assertions (auth, account isolation, nonces, delegation, idempotency, revocation).\n";
