<?php
defined('ABSPATH') || exit;

// Reuse the theme's existing moderated records and short-lived consent-based GPS table.
function uma156_mobility_states(){
    return ['Disponible','Ocupado','Fuera de servicio','Desconectado'];
}
function uma156_mobility_set($id,$value) {
    if(!in_array($value,uma156_mobility_states(),true))return false;
    update_post_meta($id,'uma_transport_availability',$value);
    if(get_post_meta($id,'uma_transport_availability',true)!==$value)return false;
    if($value!=='Disponible'){
        // A fresh, explicit position is needed to resume sharing.
        delete_post_meta($id,'uma_transport_live_seen');
        if(function_exists('uma2209_gps_table')){
            global $wpdb;
            $wpdb->delete(uma2209_gps_table(),['transport_id'=>$id],['%d']);
        }
    }
    return true;
}
add_action('rest_api_init',static function(){
    register_rest_route('uma-flutter/v1','/transport/availability',[
        'methods'=>'POST',
        'permission_callback'=>static function($r){
            if(!function_exists('uma_windows_bearer_permission')||!function_exists('uma_windows_as_user'))
                return new WP_Error('uma_bridge','Servicio no disponible',['status'=>503]);
            return uma_windows_bearer_permission($r);
        },
        'callback'=>static function($r){
            return uma_windows_as_user($r,static function()use($r){
                $uid=get_current_user_id();
                $raw=$r['transport_id'];
                if(!is_scalar($raw)||!preg_match('/^[1-9][0-9]{0,14}$/D',(string)$raw)||!in_array($r['availability'],uma156_mobility_states(),true))return new WP_Error('uma_invalid','Disponibilidad inválida',['status'=>400]);
                $id=(int)$raw;$p=get_post($id);
                if(!$uid||!$p||$p->post_type!=='uma_transport'||$p->post_status!=='publish'||$p->post_password!==''||(int)$p->post_author!==$uid)
                    return new WP_Error('uma_forbidden','Acceso no autorizado',['status'=>403]);
                if(!uma156_mobility_set($id,$r['availability']))return new WP_Error('uma_failed','Estado sin confirmar',['status'=>503]);
                return uma153_response(['id'=>$id,'availability'=>get_post_meta($id,'uma_transport_availability',true)]);
            });
        }
    ]);
});

// Keep exact UTC freshness on the theme's approved GPS responses. No position is copied to the catalogue.
add_filter('rest_post_dispatch',static function($response,$server,$req){
    $route=$req->get_route();
    if(!in_array($route,['/uma/v1/transport/gps/nearby','/uma/v1/transport/live'],true)||!($response instanceof WP_REST_Response)||$response->get_status()!==200)return $response;
    $response->header('Cache-Control','private, no-store');
    $data=$response->get_data();
    if(!isset($data['items'])||!is_array($data['items'])||!$data['items'])return $response;
    $near=$route==='/uma/v1/transport/gps/nearby';$seen=[];
    if($near&&function_exists('uma2209_gps_table')){
        global $wpdb;
        $table=uma2209_gps_table();
        $ids=implode(',',array_map('absint',wp_list_pluck($data['items'],'id')));
        if($ids!==''){
            $rows=$wpdb->get_results($wpdb->prepare("SELECT transport_id,user_id,updated_at FROM {$table} WHERE transport_id IN ($ids) AND updated_at >= %s",gmdate('Y-m-d H:i:s',time()-120)),ARRAY_A);
            foreach((array)$rows as $row)$seen[(int)$row['transport_id']]=$row;
        }
    }
    $out=[];
    foreach($data['items'] as $item){
        $id=absint($item['id']??0);if(!$id)continue;
        $p=get_post($id);
        if(!$p||$p->post_type!=='uma_transport'||$p->post_status!=='publish'||$p->post_password!==''||!(int)$p->post_author)continue;
        if(in_array(get_post_meta($id,'uma_transport_availability',true),['No disponible','Ocupado','Fuera de servicio','Desconectado'],true))continue;
        if($near&&function_exists('uma2209_gps_table')){
            if(!isset($seen[$id])||(int)$seen[$id]['user_id']!==(int)$p->post_author)continue;
            $item['seen']=strtotime($seen[$id]['updated_at'].' UTC');
        }
        if(isset($item['seen'])&&((int)$item['seen']<=time()-120||(int)$item['seen']>time()+5))continue;
        $out[]=$item;
    }
    $data['items']=$out;$data['count']=count($out);
    $response->set_data($data);
    return $response;
},20,3);

// Owner status can never confer approval or identity verification.
add_action('add_meta_boxes',static function(){
    foreach(['uma_transport','uma_transport_driver','uma_transport_company']as $type){
        add_meta_box('uma156_mobility','Control de transporte',static function($p){
            if(!current_user_can('manage_options')||!current_user_can('edit_post',$p->ID))return;
            wp_nonce_field('uma156_mobility_'.$p->ID,'uma156_mobility_nonce');
            echo '<p><label><input type="checkbox" name="uma156_verified" value="1" '.checked('1',get_post_meta($p->ID,'_uma156_verified',true),false).'> Documentación verificada</label></p>';
            if($p->post_type==='uma_transport'){
                $value=get_post_meta($p->ID,'uma_transport_availability',true);
                echo '<label>Disponibilidad <select name="uma156_availability"><option value="">Sin cambios</option>';
                foreach(uma156_mobility_states()as $state)echo '<option value="'.esc_attr($state).'" '.selected($value,$state,false).'>'.esc_html($state).'</option>';
                echo '</select></label>';
                foreach(['service_kind'=>'Servicio','service_zone'=>'Zona de servicio','schedule'=>'Horario','route_origin'=>'Origen','route_destination'=>'Destino'] as $key=>$label){
                    echo '<p><label>'.esc_html($label).'<input class="widefat" maxlength="150" name="uma156_'.esc_attr($key).'" value="'.esc_attr(get_post_meta($p->ID,'uma_transport_'.$key,true)).'"></label></p>';
                }
            }
            echo '<p>Publica para aprobar. Para retirar el registro de la vista pública sin eliminarlo, pásalo a borrador.</p>';
        },$type,'side','default');
    }
});
add_action('save_post',static function($id,$p){
    if(!in_array($p->post_type,['uma_transport','uma_transport_driver','uma_transport_company'],true)||!current_user_can('manage_options')||!current_user_can('edit_post',$id)||wp_is_post_revision($id)||wp_is_post_autosave($id))return;
    if(empty($_POST['uma156_mobility_nonce'])||!is_string($_POST['uma156_mobility_nonce'])||!wp_verify_nonce(wp_unslash($_POST['uma156_mobility_nonce']),'uma156_mobility_'.$id))return;
    update_post_meta($id,'_uma156_verified',isset($_POST['uma156_verified'])?'1':'0');
    if($p->post_type!=='uma_transport')return;
    foreach(['service_kind','service_zone','schedule','route_origin','route_destination'] as $key){
        $field='uma156_'.$key;
        if(isset($_POST[$field])&&is_string($_POST[$field]))update_post_meta($id,'uma_transport_'.$key,wp_slash(uma153_short(wp_unslash($_POST[$field]),150)));
    }
    if(!empty($_POST['uma156_availability'])&&is_string($_POST['uma156_availability']))uma156_mobility_set($id,wp_unslash($_POST['uma156_availability']));
},40,2);
