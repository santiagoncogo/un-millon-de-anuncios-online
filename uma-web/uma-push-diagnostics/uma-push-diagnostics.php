<?php
/**
 * Plugin Name: UMA Diagnóstico dirigido de notificaciones
 * Description: Prueba FCM de un único dispositivo autorizado por código temporal. No modifica el emisor público.
 * Version: 1.0.0
 */
if (!defined('ABSPATH')) exit;
function uma155_diag_key($prefix,$value) { return 'uma155_'.$prefix.'_'.hash('sha256',$value); }
function uma155_diag_error($message,$status=400) { return new WP_Error('uma155_diag',$message,array('status'=>$status)); }
function uma155_diag_token($hash) {
    $items=get_option('uma2320_fcm_tokens',array());
    $token=is_array($items)?($items[$hash]['token']??''):'';
    return is_string($token)&&strlen($token)>=30&&hash_equals($hash,hash('sha256',$token))?$token:'';
}
function uma155_diag_response($data) { $r=rest_ensure_response($data);$r->header('Cache-Control','no-store, private');return $r; }
add_action('rest_api_init',function(){
    register_rest_route('uma-push-diag/v1','/pair',array('methods'=>'POST','permission_callback'=>'__return_true','callback'=>function($r){
        $d=$r->get_json_params();$token=$d['token']??'';
        if(!is_string($token)||strlen($token)<30||strlen($token)>4096)return uma155_diag_error('Registro no disponible.');
        $hash=hash('sha256',$token);
        if(!hash_equals(uma155_diag_token($hash),$token))return uma155_diag_error('Registro no disponible.',403);
        $rate=uma155_diag_key('rate',$hash);
        if(get_transient($rate))return uma155_diag_error('Espera antes de solicitar otro código.',429);
        set_transient($rate,1,60);
        $code=strtoupper(bin2hex(random_bytes(6)));
        set_transient(uma155_diag_key('pair',$code),array('hash'=>$hash,'expires'=>time()+900,'state'=>'ready'),900);
        return uma155_diag_response(array('code'=>$code,'expires_in'=>900));
    }));
    register_rest_route('uma-push-diag/v1','/receipt',array('methods'=>'POST','permission_callback'=>'__return_true','callback'=>function($r){
        $d=$r->get_json_params();$receipt=$d['receipt']??'';$status=$d['status']??'';
        if(!is_string($receipt)||!preg_match('/^[a-f0-9]{32}$/D',$receipt)||!in_array($status,array('posted','disabled','permission','channel','failed'),true))return uma155_diag_error('Recibo no válido.');
        $key=uma155_diag_key('receipt',$receipt);$item=get_transient($key);
        if(!is_array($item)||empty($item['pair']))return uma155_diag_error('Recibo caducado.',404);
        $pair=get_transient($item['pair']);if(!is_array($pair))return uma155_diag_error('Prueba caducada.',404);
        if(empty($pair['receipt_status'])){$pair['receipt_status']=$status;$pair['received_at']=time();set_transient($item['pair'],$pair,900);}
        return uma155_diag_response(array('success'=>true));
    }));
});
add_action('uma155_diag_unlock',function($key){if(is_string($key)&&preg_match('/^uma155_lock_[a-f0-9]{64}$/D',$key))delete_option($key);});
function uma155_diag_send($code,$key,$pair) {
    if(($pair['state']??'')!=='ready'||($pair['expires']??0)<time())return 'Código consumido o caducado.';
    $token=uma155_diag_token($pair['hash']??'');if(!$token)return 'Dispositivo no registrado.';
    if(!function_exists('uma2320_access_token')||!function_exists('uma2320_sa_data'))return 'Emisor FCM no disponible.';
    $sa=uma2320_sa_data();$project=$sa['project_id']??'';
    if(!is_string($project)||!preg_match('/^[a-z0-9-]{3,80}$/D',$project))return 'Proyecto FCM no disponible.';
    $access=uma2320_access_token();if(is_wp_error($access)||!is_string($access)||$access==='')return 'No se obtuvo autorización de Firebase.';
    $lock=uma155_diag_key('lock',$code);
    if(!add_option($lock,'1','','no'))return 'Código ya utilizado.';
    wp_schedule_single_event(time()+1800,'uma155_diag_unlock',array($lock));
    $receipt=bin2hex(random_bytes(16));$pair['state']='sending';set_transient($key,$pair,900);
    set_transient(uma155_diag_key('receipt',$receipt),array('pair'=>$key),900);
    $payload=array('message'=>array('token'=>$token,'android'=>array('priority'=>'HIGH','ttl'=>'120s'),'data'=>array('uma_kind'=>'device_test','receipt'=>$receipt)));
    $r=wp_remote_post('https://fcm.googleapis.com/v1/projects/'.rawurlencode($project).'/messages:send',array('timeout'=>15,'redirection'=>0,'headers'=>array('Authorization'=>'Bearer '.$access,'Content-Type'=>'application/json'),'body'=>wp_json_encode($payload)));
    $http=is_wp_error($r)?0:wp_remote_retrieve_response_code($r);
    $pair=get_transient($key)?:$pair;$pair['state']=$http>=200&&$http<300?'accepted':'failed';$pair['http']=$http;set_transient($key,$pair,900);
    return $pair['state']==='accepted'?'Firebase aceptó la solicitud dirigida. Esperando recibo Android.':'Firebase no aceptó la solicitud dirigida (HTTP '.intval($http).').';
}
add_action('admin_menu',function(){add_management_page('Diagnóstico dirigido UMA','Diagnóstico dirigido UMA','manage_options','uma155-push-diagnostics','uma155_diag_admin');});
function uma155_diag_admin(){
    if(!current_user_can('manage_options'))return;
    $code='';$message='';$pair=null;
    if(isset($_POST['uma155_action'])){
        check_admin_referer('uma155_diag');
        $code=strtoupper(trim(sanitize_text_field(wp_unslash($_POST['uma155_code']??''))));
        if(preg_match('/^[A-F0-9]{12}$/D',$code)){
            $key=uma155_diag_key('pair',$code);$pair=get_transient($key);
            if(is_array($pair)){
                if($_POST['uma155_action']==='send')$message=uma155_diag_send($code,$key,$pair);
                $pair=get_transient($key);
            }else $message='Código no encontrado o caducado.';
        }else $message='Introduce un código de 12 caracteres.';
    }
    ?>
    <div class="wrap"><h1>Diagnóstico dirigido UMA</h1>
    <p>El usuario genera voluntariamente un código temporal en Android. Una única prueba, sin difusión colectiva ni datos privados.</p>
    <?php if($message!==''):?><p><strong><?php echo esc_html($message);?></strong></p><?php endif;?>
    <form method="post"><?php wp_nonce_field('uma155_diag');?>
      <label for="uma155_code">Código del teléfono</label>
      <input id="uma155_code" name="uma155_code" maxlength="12" required value="<?php echo esc_attr($code);?>">
      <button class="button" name="uma155_action" value="status">Consultar estado</button>
      <button class="button button-primary" name="uma155_action" value="send">Enviar una prueba dirigida</button>
    </form>
    <?php if(is_array($pair)):?><p>Estado: <?php echo esc_html($pair['state']??'');?>; HTTP: <?php echo esc_html((string)($pair['http']??'pendiente'));?>; recibo Android: <?php echo esc_html($pair['receipt_status']??'pendiente');?></p>
    <p>“posted” indica que Android recibió la petición de mostrar el aviso; todavía debe confirmarse en la bandeja del teléfono.</p><?php endif;?>
    </div><?php
}
