<?php
/** Formulario nativo. Comparte mv_directory y la cola de moderación. */
defined('ABSPATH') || exit;
function uma156_dir_error($status=400) {
    return new WP_Error('uma_directory', 'No se pudo registrar el directorio.', ['status'=>$status]);
}
// Esquemas del tema mv_v1174_custom_directory_form sin HTML ni datos personales.
function uma156_dir_schemas() {
    $hours=array('24 horas'=>'24 horas','06:00–14:00'=>'06:00–14:00','07:00–15:00'=>'07:00–15:00','08:00–16:00'=>'08:00–16:00','08:00–18:00'=>'08:00–18:00','09:00–18:00'=>'09:00–18:00','09:00–20:00'=>'09:00–20:00','10:00–22:00'=>'10:00–22:00','Personalizado'=>'Personalizado / indicar en descripción');
    $common_services=array('Wi‑Fi','Parking','Piscina','Restaurante','Bar','Aire acondicionado','Recepción 24 h','Servicio de habitaciones','Lavandería','Transporte / aeropuerto','Accesibilidad','Seguridad','Entrega a domicilio','Reserva / cita previa');
    $schemas=array(
      'hotel'=>array(
        array('Categoría / estrellas','specific_1',array('1 estrella'=>'1 estrella','2 estrellas'=>'2 estrellas','3 estrellas'=>'3 estrellas','4 estrellas'=>'4 estrellas','5 estrellas'=>'5 estrellas','Sin clasificación'=>'Sin clasificación'),'select'),
        array('Número de habitaciones','specific_2',array(),'number'),
        array('Tipo de alojamiento','specific_3',array('Hotel'=>'Hotel','Hostal / hostel'=>'Hostal / hostel','Casa de huéspedes / guesthouse'=>'Casa de huéspedes / guesthouse','Bed & Breakfast'=>'Bed & Breakfast','Apartahotel / serviced apartment'=>'Apartahotel / serviced apartment','Resort'=>'Resort','Villa'=>'Villa','Apartamento turístico'=>'Apartamento turístico','Casa vacacional'=>'Casa vacacional','Camping'=>'Camping','Pensión'=>'Pensión','Otro'=>'Otro'),'select'),
        array('Recepción / horario','specific_4',$hours,'select'),
        array('Servicios del alojamiento','specific_5',array_combine($common_services,$common_services),'multi'),
        array('Precio desde / noche (XAF)','specific_6',array(),'number'),
        array('Precio hasta / noche (XAF)','specific_7',array(),'number'),
        array('Modalidad de reserva','specific_8',array('Reserva directa'=>'Reserva directa','WhatsApp'=>'WhatsApp','Teléfono'=>'Teléfono','Web'=>'Web','Agencia / intermediario'=>'Agencia / intermediario'),'select'),
      ),
      'inmobiliaria'=>array(
        array('Especialidad','specific_1',array('Venta de viviendas'=>'Venta de viviendas','Alquiler de viviendas'=>'Alquiler de viviendas','Venta y alquiler'=>'Venta y alquiler','Locales comerciales'=>'Locales comerciales','Terrenos'=>'Terrenos','Oficinas'=>'Oficinas','Inversión inmobiliaria'=>'Inversión inmobiliaria','Gestión de propiedades'=>'Gestión de propiedades','Promoción / construcción'=>'Promoción / construcción'),'select'),
        array('Tipo de inmuebles','specific_2',array('Apartamentos'=>'Apartamentos','Casas'=>'Casas','Villas'=>'Villas','Terrenos'=>'Terrenos','Locales comerciales'=>'Locales comerciales','Oficinas'=>'Oficinas','Hoteles'=>'Hoteles','Almacenes'=>'Almacenes','Propiedades industriales'=>'Propiedades industriales'),'multi'),
        array('Operación principal','specific_3',array('Venta'=>'Venta','Alquiler'=>'Alquiler','Venta y alquiler'=>'Venta y alquiler','Traspaso / cesión'=>'Traspaso / cesión'),'select'),
        array('Zonas de trabajo','specific_4',array('Malabo'=>'Malabo','Bata'=>'Bata','Sipopo'=>'Sipopo','Luba'=>'Luba','Mongomo'=>'Mongomo','Ebebiyín'=>'Ebebiyín','Ciudad de la Paz'=>'Ciudad de la Paz','Nacional'=>'Toda Guinea Ecuatorial'),'multi'),
        array('Número de agentes','specific_5',array(),'number'),
        array('Horario de atención','specific_6',$hours,'select'),
        array('Servicios inmobiliarios','specific_7',array_combine(array('Valoración de inmuebles','Gestión de alquileres','Administración de propiedades','Asesoría de compra','Asesoría de venta','Visitas','Tramitación documental','Promoción digital','Tasación'),array('Valoración de inmuebles','Gestión de alquileres','Administración de propiedades','Asesoría de compra','Asesoría de venta','Visitas','Tramitación documental','Promoción digital','Tasación')),'multi'),
        array('Precio / presupuesto desde (XAF)','specific_8',array(),'number'),
      ),
      'local'=>array(
        array('Categoría del negocio','specific_1',array('Restaurante'=>'Restaurante','Bar / cafetería'=>'Bar / cafetería','Supermercado / alimentación'=>'Supermercado / alimentación','Tienda'=>'Tienda','Moda'=>'Moda','Electrónica'=>'Electrónica','Taller / reparación'=>'Taller / reparación','Salón de belleza / barbería'=>'Salón de belleza / barbería','Hotel / alojamiento'=>'Hotel / alojamiento','Banco / servicios financieros'=>'Banco / servicios financieros','Construcción / ferretería'=>'Construcción / ferretería','Servicios profesionales'=>'Servicios profesionales','Educación / formación'=>'Educación / formación','Otro negocio local'=>'Otro negocio local'),'select'),
        array('Horario de atención','specific_2',$hours,'select'),
        array('Servicios principales','specific_3',array_combine($common_services,$common_services),'multi'),
        array('Métodos de pago','specific_4',array('Efectivo'=>'Efectivo','Transferencia bancaria'=>'Transferencia bancaria','Tarjeta bancaria'=>'Tarjeta bancaria','Mobile Money'=>'Mobile Money','Pago por QR'=>'Pago por QR','Otro'=>'Otro'),'multi'),
        array('Productos / actividad principal','specific_5',array('Productos'=>'Productos','Servicios'=>'Servicios','Productos y servicios'=>'Productos y servicios','Menú / carta'=>'Menú / carta','Catálogo'=>'Catálogo'),'select'),
        array('Promociones / ofertas','specific_6',array('Sí, actualmente'=>'Sí, actualmente','No'=>'No','Consultar por WhatsApp'=>'Consultar por WhatsApp'),'select'),
        array('Rango de precio (XAF)','specific_7',array('Económico'=>'Económico','Medio'=>'Medio','Premium'=>'Premium','Precio variable'=>'Precio variable'),'select'),
        array('Reserva / cita','specific_8',array('No necesaria'=>'No necesaria','Por teléfono'=>'Por teléfono','Por WhatsApp'=>'Por WhatsApp','Por web'=>'Por web'),'select'),
      ),
      'clinica'=>array(
        array('Tipo de centro','specific_1',array('Clínica privada'=>'Clínica privada','Centro médico'=>'Centro médico','Consulta especializada'=>'Consulta especializada','Centro de diagnóstico'=>'Centro de diagnóstico','Policlínica'=>'Policlínica','Otro'=>'Otro'),'select'),
        array('Especialidades','specific_2',array_combine(array('Medicina general','Pediatría','Ginecología','Odontología','Cardiología','Traumatología','Laboratorio','Radiología / imagen','Urgencias','Cirugía','Dermatología','Otras'),array('Medicina general','Pediatría','Ginecología','Odontología','Cardiología','Traumatología','Laboratorio','Radiología / imagen','Urgencias','Cirugía','Dermatología','Otras')),'multi'),
        array('Horario','specific_3',$hours,'select'),
        array('Citas / atención','specific_4',array('Sin cita'=>'Sin cita','Por teléfono'=>'Por teléfono','Por WhatsApp'=>'Por WhatsApp','Por web'=>'Por web'),'select'),
        array('Servicios','specific_5',array_combine(array('Consulta médica','Urgencias','Laboratorio','Farmacia','Pruebas diagnósticas','Ecografía','Radiología','Hospitalización','Ambulancia','Atención domiciliaria'),array('Consulta médica','Urgencias','Laboratorio','Farmacia','Pruebas diagnósticas','Ecografía','Radiología','Hospitalización','Ambulancia','Atención domiciliaria')),'multi'),
        array('Seguro / cobertura','specific_6',array('Particular'=>'Particular','Seguro privado'=>'Seguro privado','Ambos'=>'Ambos','Consultar'=>'Consultar'),'select'),
        array('Teléfono de urgencias','specific_7',array()),
        array('Precio / consulta desde (XAF)','specific_8',array(),'number'),
      ),
      'farmacia'=>array(
        array('Tipo de establecimiento','specific_1',array('Farmacia comunitaria'=>'Farmacia comunitaria','Farmacia hospitalaria'=>'Farmacia hospitalaria','Farmacia sucursal'=>'Farmacia sucursal','Parafarmacia'=>'Parafarmacia','Otro establecimiento farmacéutico'=>'Otro establecimiento farmacéutico'),'select'),
        array('Farmacéutico responsable','specific_2',array()),
        array('Licencia sanitaria / registro','specific_3',array()),
        array('Horario de apertura','specific_4',$hours,'select'),
        array('Servicio de guardia','specific_5',array('Sí, 24 h'=>'Sí, 24 h','Sí, según calendario'=>'Sí, según calendario','No'=>'No'),'select'),
        array('Teléfono de urgencias','specific_6',array(),'tel'),
        array('Servicios farmacéuticos','specific_7',array('Dispensación de medicamentos'=>'Dispensación de medicamentos','Medicamentos sin receta'=>'Medicamentos sin receta','Preparaciones magistrales'=>'Preparaciones magistrales','Consejo farmacéutico'=>'Consejo farmacéutico','Medición de presión arterial'=>'Medición de presión arterial','Glucemia / colesterol'=>'Glucemia / colesterol','Vacunación (si autorizada)'=>'Vacunación (si autorizada)','Entrega a domicilio'=>'Entrega a domicilio','Atención de urgencias'=>'Atención de urgencias'),'multi'),
        array('Productos / categorías','specific_8',array('Medicamentos con receta'=>'Medicamentos con receta','Medicamentos sin receta'=>'Medicamentos sin receta','Dermocosmética'=>'Dermocosmética','Higiene y cuidado personal'=>'Higiene y cuidado personal','Material sanitario'=>'Material sanitario','Suplementos'=>'Suplementos','Productos infantiles'=>'Productos infantiles'),'multi'),
        array('Métodos de pago','specific_9',array('Efectivo'=>'Efectivo','Transferencia bancaria'=>'Transferencia bancaria','Tarjeta bancaria'=>'Tarjeta bancaria','Mobile Money'=>'Mobile Money'),'multi'),
        array('Entrega a domicilio','specific_10',array('Sí'=>'Sí','No'=>'No','Consultar'=>'Consultar'),'select'),
        array('Zona de cobertura','specific_11',array('Solo ciudad'=>'Solo ciudad','Ciudad y alrededores'=>'Ciudad y alrededores','Toda la provincia'=>'Toda la provincia','Toda Guinea Ecuatorial'=>'Toda Guinea Ecuatorial'),'select'),
        array('Precio / consulta desde (XAF)','specific_12',array(),'number'),
      ),
    );
    $result=[];
    foreach ($schemas as $type=>$rows) foreach ($rows as $row) {
        $result[$type][]=['label'=>$row[0],'name'=>$row[1],'options'=>(object)$row[2],'kind'=>$row[3]??'text'];
    }
    return $result;
}
function uma156_dir_options($r) {
    if (!function_exists('mv_v1178_countries') || !function_exists('mv_v1174_directory_types')) return uma156_dir_error(503);
    $countries=mv_v1178_countries();
    $code=uma153_short($r['country']??'GQ',3);
    if (!isset($countries[$code])) return uma156_dir_error();
    $regions=$code==='GQ'?['AN'=>'Annobón','BN'=>'Bioko Norte','BS'=>'Bioko Sur','CS'=>'Centro Sur','DJ'=>'Djibloho',
            'KN'=>'Kié-Ntem','LI'=>'Litoral','WN'=>'Wele-Nzas','C'=>'Región Continental','I'=>'Región Insular']:
        (function_exists('mv_v1178_subdivisions')?(mv_v1178_subdivisions()[$code]??[]):[]);
    $out=['country'=>$code,'regions'=>(object)$regions];
    if ($code==='GQ' && function_exists('mv_v1178_eg_localities')) $out['cities']=mv_v1178_eg_localities();
    if (!isset($r['country'])) {
        $countries['GQ']='Guinea Ecuatorial';
        $out['countries']=$countries;
        $out['schemas']=uma156_dir_schemas();
        $out['types']=array_intersect_key(mv_v1174_directory_types(),$out['schemas']);
    }
    return uma153_response($out);
}
// Archivo transferido por PHP, tamaño real, MIME, extensión y dimensiones.
// Rechaza toda la solicitud si falta una foto por límites de subida del servidor.
function uma156_dir_files($r) {
    $raw=$r->get_file_params();
    $out=[];
    $bytes=0;
    if (array_diff_key($raw,array_flip(['featured_image','gallery','videos']))) return false;
    foreach (['featured_image'=>1,'gallery'=>10,'videos'=>1] as $key=>$max) {
        $f=$raw[$key]??[];
        $one=$key==='featured_image';
        if ($f && !$one && !is_array($f['name']??null)) return false;
        $count=$f?($one?1:count($f['name'])):0;
        if ($count>$max || (string)$count!==uma153_short($r[$key.'_count']??'',3)) return false;
        for ($i=0;$i<$count;$i++) {
            $file=[];
            foreach (['tmp_name','error','name','size'] as $k) {
                $v=$one?($f[$k]??null):($f[$k][$i]??null);
                if (!is_scalar($v)) return false;
                $file[$k]=$v;
            }
            $tmp=(string)$file['tmp_name'];
            if ((int)$file['error']!==UPLOAD_ERR_OK || !is_uploaded_file($tmp)) return false;
            $size=filesize($tmp);
            $video=$key==='videos';
            if (!$size || $size!==(int)$file['size'] || $size>($video?24:8)*MB_IN_BYTES || ($bytes+=$size)>32*MB_IN_BYTES) return false;
            $mimes=$video?['mp4'=>'video/mp4','mov'=>'video/quicktime','webm'=>'video/webm']:
                ['jpg|jpeg'=>'image/jpeg','png'=>'image/png','webp'=>'image/webp'];
            $check=wp_check_filetype_and_ext($tmp,sanitize_file_name($file['name']),$mimes);
            if (!$check['ext'] || !$check['type'] || !in_array($check['type'],$mimes,true)) return false;
            if ($video) {
                if (!class_exists('finfo') || (new finfo(FILEINFO_MIME_TYPE))->file($tmp)!==$check['type']) return false;
            } else {
                $wh=wp_getimagesize($tmp);
                if (!$wh || $wh[0]*$wh[1]>30000000 || wp_get_image_mime($tmp)!==$check['type']) return false;
            }
            $file['name']='uma-directorio-'.wp_generate_uuid4().'.'.$check['ext'];
            $file['type']=$check['type'];
            $out[$key][]=$file;
        }
    }
    return $out;
}
function uma156_dir_create($r) {
    $uid=get_current_user_id();
    if (!$uid) return uma156_dir_error(401);
    if (!post_type_exists('mv_directory') || !function_exists('mv_v1174_directory_types') || !function_exists('mv_v1178_countries')) return uma156_dir_error(503);
    $uuid=uma153_short($r['uuid']??'',40);
    $type=uma153_short($r['directory_type']??'',30);
    $country=uma153_short($r['country']??'',3);
    $schema=uma156_dir_schemas()[$type]??[];
    if (!preg_match('/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/D',$uuid)
        || !$schema || !isset(mv_v1174_directory_types()[$type],mv_v1178_countries()[$country])
        || !in_array($r['consent'],[true,'true','1'],true)) return uma156_dir_error();
    $meta=['_uma156_directory_uuid'=>$uuid,'mv_directory_type'=>$type,'mv_directory_status'=>'pending',
        'mv_country'=>mv_v1178_countries()[$country]];
    foreach (['title'=>160,'description'=>5000,'region'=>140,'city'=>140,'zone'=>140,'address'=>350,
        'google_maps_url'=>700,'services'=>1500,'contact_name'=>140,'email'=>254,'phone'=>40,'whatsapp'=>40,'website'=>700] as $k=>$max) {
        $v=$r[$k]??'';
        if (!is_string($v) || (function_exists('mb_strlen')?mb_strlen($v):strlen($v))>$max) return uma156_dir_error();
        $v=in_array($k,['description','services'],true)?sanitize_textarea_field($v):sanitize_text_field($v);
        if ($v==='' && in_array($k,['title','description','region','city'],true)) return uma156_dir_error();
        if ($v!=='' && $k==='email' && !is_email($v)) return uma156_dir_error();
        if ($v!=='' && in_array($k,['phone','whatsapp'],true) && !uma157_valid_contact_number($v)) return uma156_dir_error();
        if ($v!=='' && in_array($k,['website','google_maps_url'],true)) {
            if (!wp_parse_url($v,PHP_URL_HOST) || !in_array(strtolower((string)wp_parse_url($v,PHP_URL_SCHEME)),['https','http'],true)
                || wp_parse_url($v,PHP_URL_USER)!==null || wp_parse_url($v,PHP_URL_PASS)!==null) return uma156_dir_error();
            $v=esc_url_raw($v,['http','https']);
            if (!$v) return uma156_dir_error();
        }
        $meta['mv_'.$k]=$v;
    }
    foreach ($schema as $field) {
        $k=$field['name'];$v=$r[$k]??'';
        if (!is_string($v) || strlen($v)>2000) return uma156_dir_error();
        $v=sanitize_text_field($v);
        if ($v==='') continue;
        if ($field['kind']==='tel' && !uma157_valid_contact_number($v)) return uma156_dir_error();
        if ($field['kind']==='number' && !preg_match('/^[0-9]{1,15}$/D',$v)) return uma156_dir_error();
        $options=(array)$field['options'];
        if ($options) {
            $values=$field['kind']==='multi'?array_unique(explode(', ',$v)):[$v];
            if (array_diff($values,array_keys($options))) return uma156_dir_error();
            $v=implode(', ',$values);
        }
        $meta['mv_'.$k]=$v;
    }
    $meta['mv_category']=$meta['mv_specific_1']??'';
    global $wpdb;
    $lock='uma156_dir_'.get_current_blog_id().'_'.$uid;
    if ((int)$wpdb->get_var($wpdb->prepare('SELECT GET_LOCK(%s,0)',$lock))!==1) return uma156_dir_error(409);
    try {
        $filter=['post_type'=>'mv_directory','post_status'=>['pending','draft','publish','private','trash'],'author'=>$uid,'fields'=>'ids'];
        $old=get_posts($filter+['meta_key'=>'_uma156_directory_uuid','meta_value'=>$uuid,'numberposts'=>1]);
        if ($old) {
            $status=get_post_status($old[0]);
            if (!in_array($status,['pending','publish'],true)) return uma156_dir_error(409);
            return uma153_response(['id'=>(int)$old[0],'uuid'=>$uuid,'status'=>$status]);
        }
        if (count(get_posts($filter+['date_query'=>[['after'=>'1 hour ago']],'numberposts'=>5]))>=5) return uma156_dir_error(429);
        require_once ABSPATH.'wp-admin/includes/file.php';
        require_once ABSPATH.'wp-admin/includes/media.php';
        require_once ABSPATH.'wp-admin/includes/image.php';
        $files=uma156_dir_files($r);
        if ($files===false) return uma156_dir_error(422);
        $id=wp_insert_post(wp_slash(['post_type'=>'mv_directory','post_author'=>$uid,'post_status'=>'draft',
            'post_title'=>$meta['mv_title'],'post_content'=>$meta['mv_description'],
            'post_excerpt'=>wp_trim_words($meta['mv_description'],30),'meta_input'=>$meta]),true);
        if (!$id || is_wp_error($id)) return uma156_dir_error(500);
        $uploads=[];$saved=false;
        try {
            foreach ($files as $group=>$items) foreach ($items as $item) {
                $aid=media_handle_sideload($item,$id);
                if (!$aid || is_wp_error($aid)) return uma156_dir_error(422);
                $uploads[$group][]=(int)$aid;
            }
            if (isset($uploads['featured_image']) && !set_post_thumbnail($id,$uploads['featured_image'][0])) return uma156_dir_error(422);
            if (isset($uploads['gallery'])) update_post_meta($id,'mv_gallery_ids',$uploads['gallery']);
            if (isset($uploads['videos'])) {
                update_post_meta($id,'mv_video_ids',$uploads['videos']);
                update_post_meta($id,'mv_video_attachment',$uploads['videos'][0]);
            }
            $res=wp_update_post(['ID'=>$id,'post_status'=>'pending'],true);
            if (!$res || is_wp_error($res)) return uma156_dir_error(500);
            $saved=true;
        } finally {
            if (!$saved) {
                foreach ($uploads as $ids) foreach ($ids as $aid) wp_delete_attachment($aid,true);
                wp_delete_post($id,true); // Sólo el borrador recién creado por esta solicitud.
            }
        }
        $args=['title'=>'Nueva solicitud de directorio pendiente: '.$meta['mv_title'],
            'intro'=>'Se ha enviado una nueva ficha de directorio para revisión. Ciudad: '.$meta['mv_city'].'.',
            'cta_label'=>'Gestionar directorios','cta_url'=>home_url('/gestion-directorios/'),'context'=>'directorios',
            'post_id'=>$id,'dedupe_key'=>'directory-'.$id];
        if (function_exists('mv_uman_notify_staff')) mv_uman_notify_staff('directory_pending',$args);
        elseif (function_exists('mv_uman_event')) mv_uman_event('directory_pending',$args+['staff_broadcast'=>true,
            'recipients'=>function_exists('mv_uman_staff_ids')?mv_uman_staff_ids():[]]);
        return uma153_response(['id'=>(int)$id,'uuid'=>$uuid,'status'=>'pending']);
    } finally {
        $wpdb->get_var($wpdb->prepare('SELECT RELEASE_LOCK(%s)',$lock));
    }
}
add_action('rest_api_init',function(){
    $guard=static function($r){
        if (!uma_flutter_origin_ok() || !$r->get_header('Authorization')) return uma156_dir_error(403);
        if (!function_exists('uma_windows_bearer_permission') || !function_exists('uma_windows_as_user')) return uma156_dir_error(503);
        return uma_windows_bearer_permission($r);
    };
    register_rest_route('uma-flutter/v1','/directories/options',['methods'=>'GET','permission_callback'=>$guard,'callback'=>'uma156_dir_options']);
    register_rest_route('uma-flutter/v1','/directories/create',['methods'=>'POST','permission_callback'=>$guard,
        'callback'=>function($r){ return uma_windows_as_user($r,function()use($r){return uma156_dir_create($r);}); }]);
});
