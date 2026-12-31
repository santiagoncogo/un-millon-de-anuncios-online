<?php
// Las vistas previas reutilizan el registro y la firma de UMA Web Notifications.
defined('ABSPATH') || exit;

function uma168_text($value,$limit) {
    if (!is_string($value)) return '';
    $plain = html_entity_decode($value,ENT_QUOTES | ENT_HTML5,'UTF-8');
    $plain = preg_replace('~<(?:br\s*/?|/p|/div|/li)>~i',' ',$plain);
    $plain = wp_strip_all_tags(strip_shortcodes($plain));
    $plain = trim(preg_replace('/[\p{C}\s]+/u',' ',$plain) ?? '');
    return preg_match('/^.{0,'.(int)$limit.'}/us',$plain,$m) ? trim($m[0]) : '';
}

function uma168_public($post) {
    if (!is_object($post) || !uma167_public_post($post) || $post->post_status!=='publish' || $post->post_password!=='') return [];
    if (in_array($post->post_type,['post','mv_listing'],true)) {
        foreach (['mv_suspended','mv_archived','mv_expired'] as $key) if (get_post_meta($post->ID,$key,true)) return [];
        if (function_exists('uma156_expired') && uma156_expired($post->ID)) return [];
    }
    $title=uma168_text($post->post_title,105);
    if ($title==='') return [];
    $body='';
    foreach ([$post->post_excerpt,$post->post_content] as $source) {
        $text=uma168_text($source,200);
        if ($text!=='' && $text!==$title) { $body=$text; break; }
    }
    return ['title'=>$title,'body'=>$body];
}

function uma168_private_event($event) {
    return is_string($event) && $event!=='' && !in_array($event,['uma_service_notice','uma_studio_activity'],true);
}

// SOL y Transporte usan el buzón privado. El proveedor solo recibe esta etiqueta fija.
function uma168_service_label($locale) {
    $labels=[
        'es'=>['Aviso de servicio','Abre tu buzón de UMA para consultarlo.'],
        'en'=>['Service update','Open your UMA inbox to view it.'],
        'fr'=>['Avis de service','Consultez votre boîte de réception UMA.'],
        'pt'=>['Aviso de serviço','Abra a sua caixa de entrada da UMA para o consultar.'],
        'zh'=>['服务通知','请打开 UMA 收件箱查看。'],
        'ar'=>['إشعار خدمة','افتح بريدك الوارد في UMA للاطلاع عليه.'],
    ];
    $lang=is_string($locale) ? strtolower(substr($locale,0,2)) : 'es';
    [$title,$body]=$labels[$lang]??$labels['es'];
    return ['title'=>$title,'body'=>$body,'url'=>home_url('/notificaciones/')];
}

// Nunca deducir el ID del buzón a partir del identificador del envío.
function uma168_inbox_id($uid,$job,$preview) {
    if (!function_exists('uma157_inbox_rows') || !function_exists('umawn_preview') || !is_array($preview) ||
        empty($preview['title']) || empty($preview['body']) || empty($preview['url'])) return '';
    $items=get_user_meta($uid,'mv_user_notifications',true);
    if (!is_array($items)) return '';
    $found='';
    foreach (uma157_inbox_rows($uid,$items) as $i=>$hash) {
        $n=$items[$i]??null;
        if (!is_array($n) || (int)($n['post_id']??0)!==(int)($job['post_id']??0) ||
            !is_string($n['title']??null) || !is_string($n['body']??'') || !is_string($n['href']??'') ||
            !is_string($n['date']??null) || $n['date']==='') continue;
        $stamp=strtotime(get_gmt_from_date($n['date']).' UTC');
        if (!$stamp || abs($stamp-(int)$job['created_at'])>60) continue;
        // El plugin normaliza HTML y enlaces relativos al encolar. El hash usa la fila original.
        $candidate=umawn_preview($n['title'],$n['body']??'',$n['href']??'');
        if (($candidate['title']??null)!==$preview['title'] || ($candidate['body']??null)!==$preview['body'] ||
            ($candidate['url']??null)!==$preview['url']) continue;
        if ($found!=='' || !is_string($hash) || !preg_match('/^[a-f0-9]{64}$/D',$hash)) return '';
        $found=$hash;
    }
    return $found;
}

// El texto heredado de transporte no sirve de título o descripción.
function uma168_field($value,$limit) {
    $plain=uma168_text($value,$limit);
    $generic='~^(?:(?:tienes un )?nuevo aviso en tu cuenta|new account notification|nouvelle notification de compte|nova notificação da conta|你的账户有新通知|إشعار جديد لحسابك|entra en un millón de anuncios para consultar tus notificaciones|sign in to un millón de anuncios to read your notifications|connectez-vous à un millón de anuncios pour consulter vos notifications|entre em un millón de anuncios para consultar as suas notificações|请登录 un millón de anuncios 查看通知详情|سجّل الدخول إلى un millón de anuncios للاطلاع على إشعاراتك)[!。 .]*$~iuD';
    return preg_match($generic,$plain)?'':$plain;
}

// Solo tras autenticar instalación, trabajo de la cola, usuario y sesión.
// El ID del evento de servicio pertenece al buzón canónico, nunca a wp_posts.
function uma168_service_content($job,$uid) {
    global $wpdb;
    if (($job['event']??null)!=='uma_service_notice' || $uid<1 || (int)$job['user_id']!==$uid ||
        !function_exists('uma235541_notice_table') || !function_exists('umawn_service_source_valid') ||
        !function_exists('umawn_android_notice_id') || (int)$job['post_id']<1) return [];
    $table=uma235541_notice_table();
    if (!is_string($table) || !preg_match('/^[a-zA-Z0-9_]+$/D',$table)) return [];
    $notice=$wpdb->get_row($wpdb->prepare("SELECT id,user_id,event_key,payload,read_at,created_at FROM $table WHERE id=%d AND user_id=%d",
        (int)$job['post_id'],$uid),ARRAY_A);
    if (!empty($wpdb->last_error) || !is_array($notice) || (int)$notice['id']!==(int)$job['post_id'] ||
        (int)$notice['user_id']!==$uid || !array_key_exists('read_at',$notice) || $notice['read_at']!==null ||
        !umawn_service_source_valid($notice)) return [];
    $stamp=strtotime($notice['created_at'].' UTC');
    if (!$stamp || $stamp>time()+60 || $stamp<time()-86400) return [];
    $base='uma-service|'.hash('sha256',wp_json_encode([$uid,$notice['event_key']]));
    $expected=hash('sha256','private|'.$base.'|'.$job['device_id'].'|');
    if (!is_string($job['dedupe_key']??null) || !hash_equals($expected,$job['dedupe_key'])) return [];
    $item=json_decode($notice['payload'],true);
    if (!is_array($item) || ($item['uma_event']??null)!==$notice['event_key']) return [];
    $title=uma168_field($item['title']??null,105);
    if ($title==='') return [];
    $body='';
    foreach (['body','description','message','descripcion','mensaje'] as $key) {
        $text=uma168_field($item[$key]??null,200);
        if ($text!=='' && $text!==$title) { $body=$text; break; }
    }
    $id=umawn_android_notice_id($uid,$item);
    if (!is_string($id) || !preg_match('/^[a-f0-9]{64}$/D',$id)) return [];
    return ['title'=>$title,'body'=>$body,'url'=>home_url('/notificaciones/'),'inbox_id'=>$id];
}

function uma168_content($job,$uid) {
    if (!uma168_private_event($job['event']??null)) return [];
    $preview=umawn_job_preview($job);
    if (!is_array($preview)) return [];
    $title=uma168_field($preview['title']??'',105);
    $body=uma168_field($preview['body']??'',200);
    $id=(int)($job['post_id']??0);
    if ($id && strpos($job['event'],'listing_')===0) {
        $post=get_post($id);
        if (!$post || !in_array($post->post_type,['post','mv_listing'],true) ||
            $post->post_password!=='' || in_array($post->post_status,['trash','auto-draft'],true) ||
            ((int)$post->post_author!==$uid && !user_can($uid,'edit_post',$id))) return [];
        $label=uma168_text($post->post_title,105);
        if ($title==='') $title=$label;
        if (($body==='' || $body===$title) && $label!==$title) $body=$label;
        if ($body==='' || $body===$title) $body=uma168_text($post->post_excerpt ?: $post->post_content,200);
    }
    if ($title==='') return [];
    $url=$preview['url']??null;
    if (!is_string($url) || !preg_match('~^https://~i',$url) || strlen($url)>512 ||
        preg_match('~[\\\\\x00-\x20?#]~',$url)) $url=home_url('/notificaciones/');
    $out=['title'=>$title,'body'=>$body===$title?'':$body,'url'=>umawn_same_origin_url($url)];
    $inbox=uma168_inbox_id($uid,$job,json_decode((string)($job['preview']??''),true));
    if ($inbox!=='') $out['inbox_id']=$inbox;
    return $out;
}

function uma168_resolve($p,$platform) {
    global $wpdb;
    if (!is_array($p) || !in_array($platform,['android','web'],true)) return [];
    foreach (['umawn_preview_signature','umawn_table','umawn_device','umawn_job_preview','umawn_session_valid',
        'umawn_has_delivery_consent','umawn_same_origin_url','uma167_allowed','uma167_ready'] as $f) if (!function_exists($f)) return [];
    if (!uma167_ready()) return [];
    $id=$p['job']??null; $proof=$p['proof']??null;
    if (!is_string($id) || !preg_match('/^[1-9][0-9]{0,18}$/D',$id) || (string)(int)$id!==$id ||
        !is_string($proof) || !preg_match('/^[a-f0-9]{64}$/D',$proof)) return [];
    $web=$platform==='web';
    if ($web) {
        if (!function_exists('umawn_current_binding') || !is_user_logged_in() || !umawn_request_origin()) return [];
        $binding=umawn_current_binding();
        $uid=(int)($binding['user_id']??0);
        if (!$uid || $uid!==get_current_user_id() || empty($binding['session_hash'])) return [];
    } else {
        $installation=$p['installation_id']??null; $secret=$p['installation_secret']??null;
        if (count($p)!==4 || !is_string($installation) || !preg_match('/^[a-f0-9]{32,64}$/D',$installation) ||
            !is_string($secret) || !preg_match('/^[a-f0-9]{64}$/D',$secret) || !function_exists('umawn_owned_device')) return [];
        $key=substr(hash('sha256','uma-android/'.$installation),0,32);
        $row=umawn_owned_device(['device_id'=>$key,'secret'=>$secret]);
        if (!is_array($row) || ($row['device_id']??null)!==$key || ($row['platform']??null)!=='android') return [];
        $uid=(int)($row['user_id']??0);
        if ($uid<1 || (get_current_user_id() && get_current_user_id()!==$uid)) return [];
    }
    $job=$wpdb->get_row($wpdb->prepare('SELECT * FROM '.umawn_table('jobs')." WHERE id=%d AND user_id=%d AND kind='private'",(int)$id,$uid),ARRAY_A);
    if (!$job || (string)$job['id']!==$id || (int)$job['user_id']!==$uid || $job['kind']!=='private' ||
        (!uma168_private_event($job['event']??null) && ($web || ($job['event']??null)!=='uma_service_notice')) ||
        !in_array($job['status'],['sending','accepted'],true) ||
        (int)$job['created_at']<time()-86400 || (int)$job['created_at']>time() ||
        (int)$job['updated_at']<time()-900 || (int)$job['updated_at']>time() ||
        empty($job['device_id']) || !hash_equals(umawn_preview_signature($job),$proof)) return [];
    if ($web) {
        if ($binding['session_hash']!==$job['session_hash']) return [];
        $row=umawn_device($job['device_id']);
    }
    if (!is_array($row) || $row['platform']!==$platform || $row['device_id']!==$job['device_id'] ||
        (int)$row['user_id']!==$uid || empty($row['session_hash']) || $row['session_hash']!==$job['session_hash'] ||
        empty($row['token_hash']) || $row['token_hash']!==$job['token_hash'] ||
        empty($row['enabled']) || empty($row['private_enabled']) || (int)$row['expires_at']<=time() ||
        !umawn_has_delivery_consent($row) || !umawn_session_valid($uid,$row['session_hash']) || !uma167_allowed($job,$row)) return [];
    $data=$job['event']==='uma_service_notice' ? uma168_service_content($job,$uid) : uma168_content($job,$uid);
    return $data ? ['success'=>true,'user_id'=>(string)$uid,'job'=>$id]+$data : [];
}

function uma168_android_preview($request) {
    do_action('litespeed_control_set_nocache','UMA private preview');
    $headers=['Cache-Control'=>'private, no-store, max-age=0','X-Content-Type-Options'=>'nosniff','Vary'=>'Cookie, Origin'];
    $out=[];
    try {
        if (is_ssl() && $request->get_method()==='POST' && $request->is_json_content_type() &&
            strlen($request->get_body())<=2048 && !$request->get_query_params()) {
            $out=uma168_resolve($request->get_json_params(),'android');
        }
    } catch (Throwable $failure) { $out=[]; }
    return new WP_REST_Response($out ?: ['success'=>false],$out ? 200 : 403,$headers);
}
add_action('rest_api_init',static function(){
    // La autenticación de dispositivo y envío depende exclusivamente del cuerpo JSON.
    register_rest_route('uma-live/v1','/android-preview',['methods'=>'POST','permission_callback'=>'__return_true','callback'=>'uma168_android_preview']);
});

function uma168_web_preview() {
    try { $out=uma168_resolve($_POST,'web'); } catch (Throwable $failure) { $out=[]; }
    if (!$out) wp_send_json_error(null,403);
    wp_send_json_success($out);
}
