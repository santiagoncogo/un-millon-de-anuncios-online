<?php
/**
 * c146 companion endpoints. Reuse the installed Android Google validator and
 * Windows bearer session system. Never accepts a client-supplied user ID.
 */
defined('ABSPATH') || exit;
function uma146_native_dependencies() {
    return function_exists('UMA\\NativeGoogle\\session')
        && function_exists('UMA\\NativeGoogle\\claims_valid')
        && function_exists('uma_windows_authenticate')
        && function_exists('uma_windows_user_fingerprint')
        && function_exists('uma_windows_response');
}
function uma146_private_error($code, $status=503) {
    $r = new WP_REST_Response(array('success'=>false,'code'=>$code), $status);
    $r->header('Cache-Control','private, no-store, max-age=0');
    return $r;
}
function uma146_google_permission($request) {
    if (!uma146_native_dependencies()) return new WP_Error('bridge_unavailable','Conexión no disponible.',array('status'=>503));
    return \\UMA\\NativeGoogle\\native_request($request);
}
function uma146_google_session($request) {
    // The c139 validator checks Google signature, audience, presenter, nonce,
    // expiry, replay, and the existing account-linking restrictions.
    $params=$request->get_json_params();
    if (!is_array($params)) return uma146_private_error('invalid_request',400);
    $response=\\UMA\\NativeGoogle\\session($request);
    if (is_wp_error($response) || !($response instanceof WP_REST_Response)) return uma146_private_error('google_unavailable');
    if ($response->get_status() !== 200 || empty($response->get_data()['success'])) return $response;
    try {
        $claims=\\UMA\\NativeGoogle\\Vendor\\JWT\\JWT::decode($params['id_token'], \\UMA\\NativeGoogle\\google_keys());
        if (!\\UMA\\NativeGoogle\\claims_valid($claims,$params['nonce'])) return uma146_private_error('invalid_claims',401);
        // The social mapping is created/checked by the already installed validator.
        // Never link a new bearer session using only an email or arbitrary ID.
        $members=get_users(array('meta_key'=>'uma1500_social_google_sub','meta_value'=>$claims->sub,'number'=>2,'count_total'=>false));
        if (count($members)!==1) return uma146_private_error('link_required',409);
        $user=$members[0];
        if (!hash_equals((string)get_user_meta($user->ID,'uma1500_social_google_sub',true),$claims->sub)
            || (int)$user->user_status!==0 || (is_multisite()&&!is_user_member_of_blog($user->ID))) return uma146_private_error('account_inactive',403);
        $current=get_current_user_id();
        if ($current && $current!==(int)$user->ID) return uma146_private_error('account_mismatch',409);
        $token='uw1_'.rtrim(strtr(base64_encode(random_bytes(32)),'+/','-_'),'=');
        $expires=time()+min(30*DAY_IN_SECONDS,UMA_WINDOWS_TOKEN_TTL);
        $record=array('user_id'=>(int)$user->ID,'created'=>time(),'expires'=>$expires,'device_name'=>'UMA Android 2027',
            'fingerprint'=>uma_windows_user_fingerprint($user),'revoked'=>false);
        if (!add_option('uma_win_token_'.hash('sha256',$token),$record,'',false)) return uma146_private_error('storage',503);
        return uma_windows_response(array('token'=>$token,'expires_at'=>$expires,'profile'=>array('id'=>(int)$user->ID,'name'=>$user->display_name)));
    } catch (Throwable $e) { return uma146_private_error('google_unavailable',503); }
}
function uma146_transport_permission($request) {
    if (!function_exists('uma_windows_bearer_permission') || !function_exists('uma_windows_as_user')) return new WP_Error('bridge_unavailable','Conexión no disponible.',array('status'=>503));
    return uma_windows_bearer_permission($request);
}
function uma146_transport_dispatch($request,$route,$method='GET',$body=array()) {
    return uma_windows_as_user($request, static function() use($route,$method,$body) {
        $inner=new WP_REST_Request($method,$route);
        $inner->set_header('X-WP-Nonce',wp_create_nonce('wp_rest'));
        if ($method==='POST') $inner->set_body_params($body);
        $r=rest_do_request($inner);
        if (is_wp_error($r)) return $r;
        $r=rest_ensure_response($r);
        $r->header('Cache-Control','private, no-store, max-age=0');
        do_action('litespeed_control_set_nocache','Private UMA native transport');
        return $r;
    });
}
function uma146_gps($request) {
    $body=$request->get_json_params();
    if (!is_array($body) || !isset($body['transport_id']) || !is_int($body['transport_id']) || $body['transport_id']<=0
        || !isset($body['active'],$body['consent']) || !is_bool($body['active']) || !is_bool($body['consent'])) return uma146_private_error('invalid_gps',400);
    return uma_windows_as_user($request, static function($auth) use($body) {
        // Fail closed unless the vehicle is a post demonstrably owned by the bearer.
        // The original transport route also enforces its own permissions and rules.
        $post=get_post($body['transport_id']);
        if (!$post || (int)$post->post_author!==(int)$auth['user_id']) return uma146_private_error('not_owner',403);
        $id=(int)$body['transport_id'];
        if (!$body['active']) {
            $inner=new WP_REST_Request('POST','/uma/v1/transport/live/stop');
            $inner->set_header('X-WP-Nonce',wp_create_nonce('wp_rest'));
            $inner->set_body_params(array('transport_id'=>$id,'active'=>false,'consent'=>false));
        } else {
            if (!$body['consent']) return uma146_private_error('consent_required',400);
            foreach(array('latitude'=>90,'longitude'=>180) as $field=>$max) if (!isset($body[$field]) || !is_numeric($body[$field]) || !is_finite((float)$body[$field]) || abs((float)$body[$field])>$max) return uma146_private_error('invalid_location',400);
            $accuracy=isset($body['accuracy'])&&is_numeric($body['accuracy'])?max(0.0,min(10000.0,(float)$body['accuracy'])):0;
            $inner=new WP_REST_Request('POST','/uma/v1/transport/gps/ping');
            $inner->set_header('X-WP-Nonce',wp_create_nonce('wp_rest'));
            $inner->set_body_params(array('transport_id'=>$id,'latitude'=>(float)$body['latitude'],'longitude'=>(float)$body['longitude'],'accuracy'=>$accuracy,'active'=>true,'consent'=>true));
        }
        $r=rest_do_request($inner);
        if (is_wp_error($r)) return $r;
        $r=rest_ensure_response($r);$r->header('Cache-Control','private, no-store, max-age=0');
        do_action('litespeed_control_set_nocache','Private UMA GPS');
        return $r;
    });
}
add_action('rest_api_init',static function(){
    register_rest_route('uma-native/v2','/google/session',array('methods'=>'POST','permission_callback'=>'uma146_google_permission','callback'=>'uma146_google_session'));
    register_rest_route('uma-native/v2','/transport/fleet',array('methods'=>'GET','permission_callback'=>'uma146_transport_permission','callback'=>static function($r){return uma146_transport_dispatch($r,'/uma/v2/transport/my-fleet');}));
    register_rest_route('uma-native/v2','/transport/proposals',array('methods'=>'GET','permission_callback'=>'uma146_transport_permission','callback'=>static function($r){return uma146_transport_dispatch($r,'/uma/v2/transport/my-proposals');}));
    register_rest_route('uma-native/v2','/transport/gps',array('methods'=>'POST','permission_callback'=>'uma146_transport_permission','callback'=>'uma146_gps'));
});
