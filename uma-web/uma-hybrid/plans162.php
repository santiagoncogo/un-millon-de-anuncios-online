<?php
/** Commercial requests use the portal's catalogue, order records and Studio decisions. */
defined('ABSPATH') || exit;

final class UMA162_Plans {
    private const TYPE = 'mv_plan_request';
    private const GROUPS = [
        'articulos'=>'Artículos', 'inmo_vehiculos'=>'Inmuebles y vehículos',
        'local'=>'Negocios y locales', 'ilimitado_publicacion'=>'Publicación ilimitada',
        'publicidad'=>'Publicidad', 'ilimitado_publicidad'=>'Publicidad ilimitada',
    ];
    private const STATES = ['private','publish','pending','draft'];

    public static function routes() {
        $ns='uma-flutter/v1';
        register_rest_route($ns,'/plan-catalog',[
            'methods'=>'GET','callback'=>[self::class,'catalog'],'permission_callback'=>'__return_true',
        ]);
        foreach (['plan-requests'=>false,'plan-review'=>true] as $route=>$staff) {
            register_rest_route($ns,'/'.$route,[
                'methods'=>'GET,POST','permission_callback'=>[self::class,'permission'],
                'callback'=>static fn($r)=>self::dispatch($r,$staff),
            ]);
        }
    }
    public static function permission($r) {
        return function_exists('uma_windows_bearer_permission') && function_exists('uma_windows_as_user')
            ? uma_windows_bearer_permission($r) : self::error('Inicia sesión cuando esté disponible el servicio de cuentas.',503);
    }
    private static function error($message,$status=409) {
        return new WP_Error('uma_plan_'.$status,$message,['status'=>$status]);
    }
    private static function ok($data) {
        $res=new WP_REST_Response(['success'=>true]+$data);
        $res->header('Cache-Control','private, no-store, max-age=0');
        $res->header('Vary','Authorization');
        return $res;
    }
    private static function ad($family) {
        return in_array($family,['publicidad','ilimitado_publicidad'],true);
    }
    private static function offers() {
        if (!function_exists('mv_v1127_plan_catalog') || !function_exists('uma_commercial_store_plan_snapshot')
            || !post_type_exists(self::TYPE)) return [];
        $rows=[];
        foreach ((array)mv_v1127_plan_catalog() as $family=>$plans) {
            if (!isset(self::GROUPS[$family]) || !is_array($plans)) continue;
            foreach ($plans as $index=>$p) {
                if (!is_int($index) || $index<0 || !is_array($p) || empty($p['name'])
                    || !is_string($p['name']) || !is_numeric($p['price']??null)
                    || $p['price']<0 || (int)$p['price']!=(float)$p['price']) continue;
                $days=(int)($p['duration_days']??30);
                if ($days<1 || $days>3650) continue;
                $p['duration_days']=$days;
                $id=$family.':'.$index;
                $features=array_merge((array)($p['features']??[]),(array)($p['privileges']??[]));
                $features=array_map('sanitize_text_field',array_filter($features,'is_string'));
                $item=[
                    'id'=>$id,'family'=>$family,'group'=>self::GROUPS[$family],
                    'type'=>self::ad($family)?'advertising':'publication',
                    'name'=>sanitize_text_field($p['name']),'price'=>(int)$p['price'],'currency'=>'XAF',
                    'duration_days'=>$days,'web_days'=>(int)($p['web_duration_days']??0),
                    'campaign_days'=>(int)($p['campaign_duration_days']??0),
                    'features'=>array_values(array_unique(array_filter($features))),
                    'recommended'=>!empty($p['recommended']),'terms'=>hash('sha256',wp_json_encode([$id,$p])),
                ];
                $rows[$id]=['item'=>$item,'plan'=>$p,'index'=>$index];
            }
        }
        return $rows;
    }
    public static function catalog() {
        $items=array_column(self::offers(),'item');
        return $items ? self::ok(['items'=>$items]) : self::error('El catálogo de planes no está disponible.',503);
    }
    private static function can_review() {
        return class_exists('UMA_Studio_Commercial') && class_exists('UMA_Studio_Management')
            && class_exists('UMA_Studio_Identity') && current_user_can('manage_options')
            && is_callable(['UMA_Studio_Commercial','allowed']) && is_callable(['UMA_Studio_Commercial','read'])
            && is_callable(['UMA_Studio_Commercial','review']) && UMA_Studio_Commercial::allowed();
    }
    private static function dispatch($r,$staff) {
        return uma_windows_as_user($r,static function() use ($r,$staff) {
            $uid=(int)get_current_user_id();
            if (!$uid) return self::error('Inicia sesión para gestionar tus planes.',401);
            if ($staff && !self::can_review()) return self::error('Acceso reservado a la administración comercial.',403);
            if (!post_type_exists(self::TYPE)) return self::error('Servicio de solicitudes no disponible.',503);
            if ($r->get_method()==='GET') return self::listing($r,$uid,$staff);
            $b=$r->get_json_params();
            if (!is_array($b)) return self::error('La solicitud requiere datos JSON.',422);
            if ($staff) return self::decide($b,$uid);
            return self::locked($uid,static function() use ($b,$uid) {
                if (($b['action']??'')==='cancel') return self::cancel($b,$uid);
                if (isset($b['action'])) return self::error('Acción desconocida.',422);
                return self::create($b,$uid);
            });
        });
    }
    // Use the same per-account lock as Studio's review() for creation and withdrawal.
    private static function locked($uid,$operation) {
        global $wpdb;
        $key='uma-commercial-'.get_current_blog_id().'-'.$uid;
        if (!$wpdb->get_var($wpdb->prepare('SELECT GET_LOCK(%s, 2)',$key)))
            return self::error('Hay una gestión en curso. Actualiza la lista antes de repetirla.');
        try {
            clean_user_cache($uid);
            return $operation();
        } finally {
            $wpdb->get_var($wpdb->prepare('SELECT RELEASE_LOCK(%s)',$key));
        }
    }
    private static function query($args) {
        return new WP_Query($args+[
            'post_type'=>self::TYPE,'post_status'=>self::STATES,'has_password'=>false,
            'orderby'=>'ID','order'=>'DESC','mv_skip_rewrite'=>true,'ignore_sticky_posts'=>true,
        ]);
    }
    private static function belongs($p,$uid) {
        return $p && $p->post_type===self::TYPE && in_array($p->post_status,self::STATES,true)
            && $p->post_password==='' && (int)$p->post_author===$uid
            && (int)get_post_meta($p->ID,'mv_plan_user_id',true)===$uid;
    }
    private static function studio_request($id) {
        $r=new WP_REST_Request('POST');
        $r->set_param('module','plans');
        $r->set_param('id',$id);
        return $r;
    }
    private static function item($p,$staff=false) {
        $id=(int)$p->ID;
        $m=static fn($k)=>get_post_meta($id,'mv_plan_'.$k,true);
        $family=sanitize_key($m('family'));
        $end=(int)$m('active_until');
        $row=[
            'id'=>$id,'own'=>(int)$p->post_author===(int)get_current_user_id(),
            'plan_id'=>$family.':'.(int)$m('index'),'group'=>self::GROUPS[$family]??'',
            'name'=>sanitize_text_field($m('name')),'type'=>self::ad($family)?'advertising':'publication',
            'price'=>(int)$m('price'),'currency'=>sanitize_text_field($m('currency')),
            'status'=>sanitize_key($m('status')),'created_at'=>sanitize_text_field($m('requested_at')?:$p->post_date),
            'duration_days'=>(int)$m('duration_days'),'web_days'=>(int)get_post_meta($id,'mv_ad_web_duration_days',true),
            'campaign_days'=>(int)get_post_meta($id,'mv_ad_campaign_duration_days',true),
            'expires_at'=>$end>0?gmdate('Y-m-d H:i:s',$end):'',
            'campaign_title'=>sanitize_text_field(get_post_meta($id,'mv_ad_campaign_title',true)),
            'notes'=>sanitize_textarea_field($m('notes')),'proof'=>(int)$m('payment_proof_id')>0,
        ];
        foreach (['full_name','email','phone','business'] as $key) $row[$key]=sanitize_text_field($m($key));
        $row['can_cancel']=$row['own'] && $row['status']==='pending' && self::unpaid($id);
        if ($staff) {
            $row+=['actions'=>[],'reason'=>'','revision'=>''];
            if (!$row['own'] && $row['status']==='pending') {
                $d=UMA_Studio_Commercial::read(self::studio_request($id),'plans',$id);
                if (!is_wp_error($d)) {
                    $row['revision']=$d['item']['revision'];
                    $row['reason']=$d['item']['reason'];
                    foreach ($d['item']['actions'] as $op)
                        if (in_array($op,['approve','reject'],true)) $row['actions'][]=$op==='approve'?'activate':'reject';
                }
            }
        }
        return $row;
    }
    private static function listing($r,$uid,$staff) {
        $page=$r->get_param('page')??1;
        if (!is_scalar($page) || !preg_match('/^[1-9][0-9]{0,5}$/D',(string)$page)) return self::error('Página no válida.',422);
        $args=['paged'=>(int)$page,'posts_per_page'=>20];
        if (!$staff) $args+=['author'=>$uid,'meta_key'=>'mv_plan_user_id','meta_value'=>$uid];
        else {
            $status=$r->get_param('status')??'pending';
            if (!in_array($status,['all','pending','active','rejected','cancelled'],true)) return self::error('Estado no válido.',422);
            if ($status!=='all') $args+=['meta_key'=>'mv_plan_status','meta_value'=>$status];
        }
        $query=self::query($args);
        $items=[];
        foreach ($query->posts as $p) {
            if (!self::belongs($p,$staff?(int)$p->post_author:$uid)) continue;
            if ($staff && !UMA_Studio_Management::can_record($p)) continue;
            $items[]=self::item($p,$staff);
        }
        return self::ok(['items'=>$items,'can_review'=>self::can_review(),'page'=>(int)$page,
            'has_next'=>(int)$page*20<(int)$query->found_posts]);
    }
    private static function valid_text($s,$length) {
        return is_string($s) && strlen($s)<=$length*4 && preg_match('/^.{0,'.$length.'}$/usD',$s);
    }
    private static function notify($uid,$id,$title,$body) {
        if (function_exists('mv_uman_push_internal'))
            mv_uman_push_internal($uid,$title,$body,'/mis-solicitudes-planes/','plans',$id,'user');
    }
    private static function create($b,$uid) {
        $key=$b['request_id']??'';
        $pid=$b['plan_id']??'';
        if (!is_string($key) || !wp_is_uuid($key,4) || !is_string($pid) || !is_string($b['terms']??null))
            return self::error('Vuelve a seleccionar el plan.',422);
        $u=get_userdata($uid);
        if (!$u || !array_intersect(['customer','subscriber'],(array)$u->roles) || array_intersect(['administrator','editor'],(array)$u->roles))
            return self::error('Solicita el plan desde una cuenta de cliente o suscriptor.',403);
        foreach (['phone'=>32,'business'=>100,'notes'=>800,'campaign_title'=>120] as $field=>$limit) {
            if (!self::valid_text($b[$field]??'',$limit)) return self::error('Revisa la longitud y el formato de los campos.',422);
        }
        $phone=trim($b['phone']??'');
        if (!preg_match('/^\+?[0-9() .-]+$/D',$phone) || !preg_match('/^[0-9]{6,15}$/D',preg_replace('/\D/','',$phone)))
            return self::error('Indica un teléfono válido con el prefijo de país.',422);
        $notes=sanitize_textarea_field($b['notes']??'');
        $business=sanitize_text_field($b['business']??'');
        $campaign=sanitize_text_field($b['campaign_title']??'');
        $digest=hash('sha256',wp_json_encode([$pid,$b['terms'],$phone,$notes,$business,$campaign]));
        $prev=self::query(['author'=>$uid,'meta_key'=>'_uma162_request_id','meta_value'=>$key,'posts_per_page'=>1]);
        if ($prev->posts) {
            $p=$prev->posts[0];
            if (!self::belongs($p,$uid) || get_post_meta($p->ID,'_uma162_digest',true)!==$digest)
                return self::error('La referencia de solicitud ya se utilizó con otros datos.');
            return self::ok(['item'=>self::item($p),'duplicate'=>true]);
        }
        $catalog=self::offers();
        if (!$catalog) return self::error('Catálogo de planes no disponible.',503);
        if (!isset($catalog[$pid]) || !hash_equals($catalog[$pid]['item']['terms'],$b['terms']))
            return self::error('El plan o la tarifa ha cambiado. Actualiza el catálogo y confirma las condiciones.');
        ['item'=>$item,'plan'=>$plan,'index'=>$index]=$catalog[$pid];
        $family=$item['family'];
        if (self::ad($family) && $campaign==='') return self::error('Indica el título de la campaña publicitaria.',422);
        $before=get_user_meta($uid,'mv_selected_plan_status',true);
        if (!in_array($before,['','expired','rejected','cancelled','deactivated','none','inactive'],true))
            return self::error($before==='selected_pending_payment'?'Ya tienes una solicitud pendiente. Puedes retirarla desde Mis solicitudes.':'Ya hay un plan vinculado a tu cuenta. Contacta con el equipo para gestionar el cambio.');
        $pending=self::query(['author'=>$uid,'meta_key'=>'mv_plan_status','meta_value'=>'pending','posts_per_page'=>1]);
        if ($pending->posts) return self::error('Ya tienes una solicitud pendiente. Revísala desde Mis solicitudes.');
        $selection=[
            'key'=>sanitize_title($family.'-'.$item['name']),'type'=>$item['type'],'price'=>$item['price'],
            'currency'=>'XAF','period'=>sanitize_text_field($plan['period']??'month'),
        ];
        $meta=[
            'mv_plan_user_id'=>$uid,'mv_plan_family'=>$family,'mv_plan_index'=>$index,
            'mv_plan_name'=>$item['name'],'mv_plan_duration_days'=>$item['duration_days'],
            'mv_plan_status'=>'pending','mv_plan_payment_state'=>'request_payment',
            'mv_plan_requested_at'=>current_time('mysql'),'mv_plan_source'=>'web',
            'mv_plan_full_name'=>sanitize_text_field($u->display_name),'mv_plan_email'=>sanitize_email($u->user_email),
            'mv_plan_phone'=>$phone,'mv_plan_whatsapp'=>$phone,'mv_plan_business'=>$business,'mv_plan_notes'=>$notes,
            'mv_ad_campaign_title'=>self::ad($family)?$campaign:'','mv_ad_description'=>self::ad($family)?$notes:'',
            'mv_ad_plan_features'=>(array)($plan['features']??[]),'mv_ad_plan_positions'=>(array)($plan['positions']??[]),
            'mv_v1182_created_by_flow'=>'plan_request_only','_uma162_request_id'=>$key,'_uma162_digest'=>$digest,
            // The generic requests panel publishes records on approval. Only the commercial queue should decide.
            'uma_request_status'=>'commercial',
        ];
        foreach ($selection as $k=>$v) $meta['mv_plan_'.$k]=$v;
        $id=wp_insert_post(wp_slash([
            'post_type'=>self::TYPE,'post_status'=>'private','post_author'=>$uid,
            'post_title'=>'Solicitud de plan · '.$item['name'],'post_content'=>'','meta_input'=>$meta,
        ]),true);
        if (is_wp_error($id) || !$id) return self::error('No se pudo guardar la solicitud.',500);
        uma_commercial_store_plan_snapshot($id,$plan,$family,$index);
        $p=get_post($id);
        $snapshot=get_post_meta($id,'_uma_plan_snapshot',true);
        $saved=self::belongs($p,$uid) && $p->post_status==='private' && is_array($snapshot)
            && ($snapshot['_family']??null)===$family && ($snapshot['_index']??null)===$index;
        foreach ($meta as $k=>$v) if (get_post_meta($id,$k,true)!=$v) $saved=false;
        if (!$saved || get_user_meta($uid,'mv_selected_plan_status',true)!==$before) {
            wp_delete_post($id,true);
            return self::error('No se pudo confirmar la solicitud. Revisa el estado de tu cuenta.');
        }
        // This selection reserves the order only. Credits and active dates are set by Studio.
        $selection+=['request_id'=>$id,'status'=>'selected_pending_payment'];
        $rollback=[];
        foreach ($selection as $k=>$v) {
            $field='mv_selected_plan_'.$k;
            $old=get_user_meta($uid,$field,true);
            if ($k!=='status' || $old===$before) {
                update_user_meta($uid,$field,wp_slash($v),$old);
                if ((string)get_user_meta($uid,$field,true)===(string)$v) {
                    $rollback[$field]=[$old,$v];
                    continue;
                }
            }
            foreach ($rollback as $field=>[$old,$new]) update_user_meta($uid,$field,wp_slash($old),$new);
            wp_delete_post($id,true);
            return self::error('No se pudo vincular el plan a la cuenta. Actualiza tus solicitudes.',500);
        }
        self::notify($uid,$id,'Solicitud de plan recibida','#'.$id.' · '.$item['name'].' · Pendiente de revisión.');
        // The portal already notifies staff on save_post. Avoid sending a second alert.
        if (!get_post_meta($id,'uma2336_staff_notified',true) && function_exists('mv_v1182_queue_plan_notifications'))
            mv_v1182_queue_plan_notifications($id);
        return self::ok(['item'=>self::item($p),'duplicate'=>false]);
    }
    private static function unpaid($id) {
        return !(int)get_post_meta($id,'mv_plan_payment_proof_id',true)
            && !get_post_meta($id,'mv_plan_transaction_code',true)
            && in_array(get_post_meta($id,'mv_plan_payment_state',true),['request_payment',''],true);
    }
    private static function cancel($b,$uid) {
        $id=$b['id']??0;
        if (!is_int($id) || $id<1 || ($b['confirmed']??false)!==true) return self::error('Confirma que quieres retirar la solicitud.',422);
        clean_post_cache($id);
        $p=get_post($id);
        if (!self::belongs($p,$uid)) return self::error('Solicitud no disponible.',404);
        if (!self::unpaid($id))
            return self::error('Hay datos de pago asociados. Contacta con el equipo para revisar la solicitud.');
        if (get_post_meta($id,'mv_plan_status',true)!=='pending'
            || !update_post_meta($id,'mv_plan_status','cancelled','pending'))
            return self::error('Solo se pueden retirar solicitudes pendientes.');
        if ((int)get_user_meta($uid,'mv_selected_plan_request_id',true)===$id
            && get_user_meta($uid,'mv_selected_plan_status',true)==='selected_pending_payment'
            && !update_user_meta($uid,'mv_selected_plan_status','cancelled','selected_pending_payment')) {
            update_post_meta($id,'mv_plan_status','pending','cancelled');
            return self::error('El estado de la cuenta cambió. Actualiza la lista.');
        }
        update_post_meta($id,'uma_request_status','cancelled');
        update_post_meta($id,'mv_plan_cancelled_at',current_time('mysql'));
        self::notify($uid,$id,'Solicitud de plan retirada','Has retirado tu solicitud #'.$id.'.');
        return self::ok(['item'=>self::item($p)]);
    }
    private static function decide($b,$actor) {
        $id=$b['id']??0;
        $action=$b['action']??'';
        $note=$b['note']??'';
        if (!is_int($id) || $id<1 || !in_array($action,['activate','reject'],true) || ($b['confirmed']??false)!==true
            || !is_string($b['revision']??null) || !self::valid_text($note,500)
            || ($action==='activate'?($b['verified']??false)!==true:sanitize_text_field($note)===''))
            return self::error('Confirma la verificación del pago o indica el motivo del rechazo.',422);
        $p=get_post($id);
        if (!$p || (int)$p->post_author===$actor || !self::belongs($p,(int)$p->post_author)
            || !UMA_Studio_Management::can_record($p)) return self::error('No puedes gestionar esta solicitud.',403);
        $r=self::studio_request($id);
        foreach (['confirm'=>true,'verified'=>$action==='activate','intent'=>$action==='activate'?'approve':'reject',
            'note'=>$note,'revision'=>$b['revision']] as $key=>$v) $r->set_param($key,$v);
        // Studio checks the live role, account, original conditions, revision and evidence under lock.
        $result=UMA_Studio_Commercial::review($r,'plans',$id);
        if (is_wp_error($result)) return $result;
        if (empty($result['saved'])) return self::error('Revisa el estado del pedido en UMA Studio.');
        update_post_meta($id,'uma_request_status',$action==='activate'?'approved':'rejected');
        return self::ok(['item'=>self::item($p,true)]);
    }
    // Keep the portal's generic "approve and publish" operation away from these private orders.
    public static function protect_orders($types) {
        if (isset($_GET['uma2336_action'],$_GET['request']) && is_scalar($_GET['request'])
            && get_post_meta(absint($_GET['request']),'_uma162_request_id',true))
            return array_diff((array)$types,[self::TYPE]);
        return $types;
    }
}
add_action('rest_api_init',[UMA162_Plans::class,'routes']);
add_filter('uma2336_request_post_types',[UMA162_Plans::class,'protect_orders']);
