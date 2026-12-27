<?php
/** Empleos y talento. Reutiliza los términos, permisos y metadatos del tema UMA. */
defined('ABSPATH') || exit;

function uma156_jobs_error($status = 400) {
    return new WP_Error('uma_jobs', 'No se ha podido completar la operación de empleo.', ['status' => $status]);
}
function uma156_job_fields() {
    return ['company','requirements','experience','education','location','salary','currency','contract_type','mode','schedule','deadline','extra'];
}
function uma156_job_fallback( $limit = 12, $window = '', $filters = array() ) {
    $args = array(
        'post_type'      => 'mv_listing',
        'post_status'    => 'publish',
        'posts_per_page' => absint( $limit ),
        'orderby'        => 'date',
        'order'          => 'DESC',
        'tax_query'      => array( array( 'taxonomy' => 'mv_category', 'field' => 'slug', 'terms' => 'empleo' ) ),
    );
    $meta = array();
    $q = isset( $filters['q'] ) ? sanitize_text_field( $filters['q'] ) : '';
    if ( $q !== '' ) { $args['s'] = $q; }
    $loc = isset( $filters['ubicacion'] ) ? sanitize_text_field( $filters['ubicacion'] ) : '';
    if ( $loc !== '' ) {
        $meta[] = array( 'relation' => 'OR',
            array( 'key' => 'mv_city', 'value' => $loc, 'compare' => 'LIKE' ),
            array( 'key' => 'mv_region', 'value' => $loc, 'compare' => 'LIKE' ),
            array( 'key' => 'mv_province', 'value' => $loc, 'compare' => 'LIKE' ),
            array( 'key' => 'mv_neighborhood', 'value' => $loc, 'compare' => 'LIKE' ),
        );
    }
    $salary = isset( $filters['salario'] ) ? sanitize_text_field( $filters['salario'] ) : '';
    if ( $salary !== '' ) { $meta[] = array( 'key' => 'mv_price', 'value' => $salary, 'compare' => 'LIKE' ); }
    foreach ( array(
        'experiencia' => '_uma1860_job_experience',
        'contrato' => '_uma1860_job_contract_type',
        'modalidad' => '_uma1860_job_mode',
    ) as $filter_key => $meta_key ) {
        $value = isset( $filters[ $filter_key ] ) ? sanitize_text_field( $filters[ $filter_key ] ) : '';
        if ( $value !== '' ) $meta[] = array( 'key' => $meta_key, 'value' => $value, 'compare' => 'LIKE' );
    }
    $type = isset( $filters['tipo'] ) ? sanitize_key( $filters['tipo'] ) : '';
    if ( in_array( $type, ['oferta-empleos','demandas-empleo'], true ) ) {
        $args['tax_query'][] = array( 'taxonomy' => 'mv_category', 'field' => 'slug', 'terms' => $type );
    }
    $cat = isset( $filters['categoria'] ) ? sanitize_key( $filters['categoria'] ) : '';
    if ( $cat !== '' && $cat !== 'empleo' ) {
        $args['tax_query'][] = array( 'taxonomy' => 'mv_category', 'field' => 'slug', 'terms' => $cat );
    }
    if ( count( $args['tax_query'] ) > 1 ) { $args['tax_query']['relation'] = 'AND'; }
    if ( $meta ) { $args['meta_query'] = array_merge( array( 'relation' => 'AND' ), $meta ); }
    $date_filter = isset( $filters['fecha'] ) ? sanitize_key( $filters['fecha'] ) : '';
    if ( $date_filter === '7d' ) {
        $args['date_query'] = array( array( 'after' => wp_date( 'Y-m-d H:i:s', current_time( 'timestamp' ) - 7 * DAY_IN_SECONDS ), 'inclusive' => true ) );
    } elseif ( $date_filter === '30d' ) {
        $args['date_query'] = array( array( 'after' => wp_date( 'Y-m-d H:i:s', current_time( 'timestamp' ) - 30 * DAY_IN_SECONDS ), 'inclusive' => true ) );
    }
    if ( '24h' === $window ) {
        $args['date_query'] = array( array( 'after' => wp_date( 'Y-m-d H:i:s', current_time( 'timestamp' ) - DAY_IN_SECONDS ), 'inclusive' => true ) );
    } elseif ( 'today' === $window ) {
        $args['date_query'] = array( array( 'after' => wp_date( 'Y-m-d 00:00:00' ), 'inclusive' => true ) );
    }
    return $args;
}

function uma156_jobs_result($request) {
    if (!taxonomy_exists('mv_category') && !taxonomy_exists('category')) return uma156_jobs_error(503);
    $filter = [];
    foreach (['q','ubicacion','salario','experiencia','contrato','modalidad','fecha','tipo','categoria'] as $key) {
        $filter[$key] = uma153_short($request[$key] ?? '', 100);
    }
    $window = in_array($filter['fecha'], ['24h','today'], true) ? $filter['fecha'] : '';
    $page = min(500, max(1, (int)uma153_short($request['page'] ?? 1, 4)));
    $args = function_exists('uma1830_job_base_args')?uma1830_job_base_args(12,$window,$filter):uma156_job_fallback(12,$window,$filter);
    $tax=taxonomy_exists('mv_category')&&get_term_by('slug','empleo','mv_category')?'mv_category':'category';
    if($tax==='category'||!post_type_exists('mv_listing')){
        $args['post_type']='post';
        $args['meta_query'][]=['key'=>'mv_is_marketplace','value'=>'1'];
        foreach($args['tax_query'] as $k=>$clause)if(is_array($clause))$args['tax_query'][$k]['taxonomy']=$tax;
    }
    $args['paged'] = $page;
    $args['has_password'] = false;
    $args['orderby'] = ['date'=>'DESC', 'ID'=>'DESC'];
    // Los anuncios de empleo antiguos usaban mv_city. El formulario específico
    // guarda la ubicación también en _uma1860_job_location.
    if ($filter['ubicacion'] !== '' && isset($args['meta_query'][0]['relation']) && 'OR' === $args['meta_query'][0]['relation']) {
        $args['meta_query'][0][] = ['key'=>'_uma1860_job_location', 'value'=>$filter['ubicacion'], 'compare'=>'LIKE'];
    }
    $query = new WP_Query($args);
    $items = [];
    foreach ($query->posts as $p) {
        $id = (int)$p->ID;
        if (!uma156_listing($id) || 'publish' !== $p->post_status || '' !== $p->post_password || uma156_expired($id)) continue;
        // WordPress rewrites marketplace queries to include migrated native posts.
        // Resolve the taxonomy on the returned object, not the original query.
        $itemTax = $p->post_type==='post' ? 'category' : $tax;
        $cat = get_the_terms($id,$itemTax);
        if((!$cat || is_wp_error($cat)) && $itemTax!=='category') $cat = get_the_terms($id,'category');
        if (!$cat || is_wp_error($cat)) continue;
        $terms = [];
        foreach ($cat as $term) $terms[] = ['id'=>(int)$term->term_id,'slug'=>$term->slug,'name'=>$term->name,'parent'=>(int)$term->parent];
        $job = [];
        foreach (uma156_job_fields() as $field) {
            $v = get_post_meta($id,'_uma1860_job_'.$field,true);
            if (is_scalar($v) && '' !== (string)$v) $job[$field] = sanitize_textarea_field((string)$v);
        }
        $job['location'] = $job['location'] ?? uma153_short(get_post_meta($id,'mv_city',true));
        $job['salary'] = $job['salary'] ?? uma153_short(get_post_meta($id,'mv_price',true));
        $job['company'] = $job['company'] ?? uma153_short(get_the_author_meta('display_name',$p->post_author));
        $logo = (int)get_post_meta($id,'_uma1860_job_logo_id',true);
        if ($logo && wp_attachment_is_image($logo)) $job['logo'] = wp_get_attachment_image_url($logo,'medium');
        $image = get_the_post_thumbnail_url($id,'large') ?: ($job['logo'] ?? '');
        // Sólo datos públicos para la tarjeta. El detalle y los contactos pasan
        // por el mismo recurso de anuncios que el resto de UMA.
        $items[] = [
            'id'=>$id,'status'=>'publish','url'=>get_permalink($id),'title'=>get_the_title($p),
            'excerpt'=>wp_trim_words(wp_strip_all_tags(strip_shortcodes($p->post_content)),30),
            'published_at'=>get_post_time('c',true,$p),'price'=>$job['salary'],'currency'=>$job['currency'] ?? 'XAF',
            'location'=>['city'=>$job['location']], 'images'=>$image ? [['url'=>$image]] : [],
            'categories'=>$terms,'job'=>$job,
        ];
    }
    $out = ['items'=>$items,'page'=>$page,'more'=>$page < (int)$query->max_num_pages];
    if (1 === $page) {
        $out['categories'] = [];
        $terms = get_terms(['taxonomy'=>'category','parent'=>0,'hide_empty'=>true]);
        if((!$terms||is_wp_error($terms))&&$tax!=='category') $terms=get_terms(['taxonomy'=>$tax,'parent'=>0,'hide_empty'=>true]);
        if (!is_wp_error($terms)) foreach ($terms as $t) {
            if ('empleo' !== $t->slug) $out['categories'][] = ['slug'=>$t->slug,'name'=>$t->name];
        }
        if ($tax==='mv_category' && function_exists('uma1830_job_count') && function_exists('uma1830_job_base_args')) {
            $out['metrics'] = [
                'today'=>(int)uma1830_job_count('today'),'24h'=>(int)uma1830_job_count('24h'),
                'oferta-empleos'=>(int)uma1830_job_count('',['tipo'=>'oferta-empleos']),
                'demandas-empleo'=>(int)uma1830_job_count('',['tipo'=>'demandas-empleo']),
            ];
        }
    }
    return uma153_response($out);
}

function uma156_jobs_talent($request) {
    $page = min(500, max(1, (int)uma153_short($request['page'] ?? 1,4)));
    $meta = ['relation'=>'AND',['key'=>'uma_talent_profile_public','value'=>'1']];
    foreach (['ubicacion'=>'mv_city','profesion'=>'uma_talent_profession','disponibilidad'=>'uma_talent_availability','modalidad'=>'uma_talent_mode'] as $param=>$key) {
        $value = uma153_short($request[$param] ?? '',100);
        if ('' !== $value) $meta[] = ['key'=>$key,'value'=>$value,'compare'=>'LIKE'];
    }
    $q = uma153_short($request['q'] ?? '',100);
    if ('' !== $q) {
        $keywords = ['relation'=>'OR'];
        foreach (['profession','specialty','experience','bio'] as $field) $keywords[] = ['key'=>'uma_talent_'.$field,'value'=>$q,'compare'=>'LIKE'];
        $meta[] = $keywords;
    }
    $args = ['number'=>12,'paged'=>$page,'fields'=>'ID','orderby'=>'ID','order'=>'DESC','meta_query'=>$meta];
    if (isset($request['usuario'])) {
        $uid = uma153_short($request['usuario'],18);
        if (!preg_match('/^[1-9][0-9]*$/D',$uid)) return uma156_jobs_error();
        $args['include'] = [(int)$uid];
    }
    $query = new WP_User_Query($args);
    $items = [];
    foreach ($query->get_results() as $id) {
        $id = (int)$id;
        if ('1' !== get_user_meta($id,'uma_talent_profile_public',true)) continue;
        $u = get_userdata($id);
        if (!$u || (int)$u->user_status !== 0 || (is_multisite() && !is_user_member_of_blog($id))) continue;
        // Misma lista de campos públicos que la ficha del tema, sin correo, teléfono ni login.
        $items[] = [
            'id'=>$id,'name'=>uma153_short($u->display_name),'city'=>uma153_short(get_user_meta($id,'mv_city',true)),
            'profession'=>uma153_short(get_user_meta($id,'uma_talent_profession',true)),
            'bio'=>sanitize_textarea_field(get_user_meta($id,'uma_talent_bio',true)),
            'experience'=>sanitize_textarea_field(get_user_meta($id,'uma_talent_experience',true)),
        ];
    }
    return uma153_response(['items'=>$items,'page'=>$page,'more'=>12*$page < $query->get_total()]);
}

function uma156_jobs_profile($request) {
    $uid = get_current_user_id();
    if (!$uid) return uma156_jobs_error(401);
    $keys = ['city'=>'mv_city','public'=>'uma_talent_profile_public'];
    foreach (['profession','specialty','experience','availability','mode','bio'] as $k) $keys[$k] = 'uma_talent_'.$k;
    $read = static function() use ($uid,$keys) {
        $result = [];
        foreach ($keys as $k=>$name) $result[$k] = (string)get_user_meta($uid,$name,true);
        $result['public'] = '1' === $result['public'] ? '1' : '0';
        $result['revision'] = hash('sha256',wp_json_encode($result));
        return $result;
    };
    $profile = $read();
    if ('POST' === $request->get_method()) {
        $data = $request->get_json_params();
        if (!is_array($data) || ($data['revision'] ?? '') !== $profile['revision']) return uma156_jobs_error(409);
        if (!in_array($data['public'] ?? null, ['0','1'],true)) return uma156_jobs_error();
        $next = [];
        foreach ($keys as $k=>$name) {
            if (!isset($data[$k]) || !is_string($data[$k]) || strlen($data[$k]) > ('bio' === $k ? 24000 : 1500)) return uma156_jobs_error();
            $next[$k] = 'bio' === $k ? sanitize_textarea_field($data[$k]) : sanitize_text_field($data[$k]);
        }
        // Quitar visibilidad antes de modificar datos. Activarla sólo tras verificar el guardado.
        if ('0' === $next['public'] && '1' === $profile['public']) {
            update_user_meta($uid,$keys['public'],'0');
            if ('0' !== get_user_meta($uid,$keys['public'],true)) return uma156_jobs_error(500);
        }
        foreach ($keys as $k=>$name) {
            if ('public' === $k || $next[$k] === $profile[$k]) continue;
            update_user_meta($uid,$name,wp_slash($next[$k]));
            if ($next[$k] !== (string)get_user_meta($uid,$name,true)) return uma156_jobs_error(500);
        }
        if ('1' === $next['public']) update_user_meta($uid,$keys['public'],'1');
        $profile = $read();
        foreach ($next as $k=>$v) if ($v !== $profile[$k]) return uma156_jobs_error(500);
    }
    return uma153_response(['profile'=>$profile]);
}

function uma156_jobs_submit($request) {
    $uid = get_current_user_id();
    if (!$uid) return uma156_jobs_error(401);
    if (!post_type_exists('mv_listing') || !taxonomy_exists('mv_category')) return uma156_jobs_error(503);
    $data = $request->is_json_content_type() ? $request->get_json_params() : $request->get_body_params();
    if (!is_array($data)) return uma156_jobs_error();
    $fields = [];
    foreach (array_merge(uma156_job_fields(),['title','description','email','phone','contact_authorized','uuid']) as $k) {
        $v = $data[$k] ?? '';
        $long = in_array($k,['requirements','description','extra'],true);
        if (!is_string($v) || strlen($v) > ($long ? 24000 : 1500)) return uma156_jobs_error();
        $fields[$k] = $long ? sanitize_textarea_field($v) : sanitize_text_field($v);
    }
    $f = $fields;
    if (!wp_is_uuid($f['uuid'],4) || '' === $f['title'] || '' === $f['description'] || uma153_short($f['title'],160) !== $f['title']) return uma156_jobs_error();
    if (!in_array($f['currency'],['XAF','EUR','USD'],true) || !in_array($f['mode'],['Presencial','Híbrida','Remota'],true)) return uma156_jobs_error();
    if ('' !== $f['deadline']) {
        $d = DateTimeImmutable::createFromFormat('!Y-m-d',$f['deadline']);
        if (!$d || $d->format('Y-m-d') !== $f['deadline']) return uma156_jobs_error();
    }
    if (('' !== $f['email'] || '' !== $f['phone']) && '1' !== $f['contact_authorized']) return uma156_jobs_error();
    if ('' !== $f['email'] && !is_email($f['email'])) return uma156_jobs_error();
    if ('' !== $f['phone'] && (!preg_match('/^[+0-9 ()-]{6,40}$/D',$f['phone']) || strlen(preg_replace('/\D/','',$f['phone'])) < 6)) return uma156_jobs_error();
    $terms = [];
    foreach (['empleo','oferta-empleos'] as $slug) {
        $term = get_term_by('slug',$slug,'mv_category');
        if (!$term || is_wp_error($term)) return uma156_jobs_error(503);
        $terms[] = (int)$term->term_id;
    }
    $files = $request->get_file_params();
    $mimes = ['jpg|jpeg'=>'image/jpeg','png'=>'image/png','webp'=>'image/webp'];
    foreach ($files as $name=>$file) {
        if (!in_array($name,['featured_image','logo_image'],true) || !is_array($file) || !is_string($file['name'] ?? null) || !is_string($file['tmp_name'] ?? null) || UPLOAD_ERR_OK !== ($file['error'] ?? -1) || !is_uploaded_file($file['tmp_name'])) return uma156_jobs_error();
        $tmp = $file['tmp_name'];
        if (filesize($tmp) > 8*MB_IN_BYTES || !in_array(wp_get_image_mime($tmp),$mimes,true)) return uma156_jobs_error();
        $size = wp_getimagesize($tmp);
        if (!$size || $size[0]*$size[1] > 32000000) return uma156_jobs_error();
    }
    // La misma operación reintentada por un cliente sin cobertura mantiene el identificador.
    $lock = 'uma156_job_'.$uid;
    if (!add_option($lock,time(),'',false)) {
        if ((int)get_option($lock) < time()-600) delete_option($lock);
        return uma156_jobs_error(409);
    }
    try {
        $previous = get_posts(['post_type'=>'mv_listing','post_status'=>['publish','pending','draft','private','trash'],'author'=>$uid,'meta_key'=>'_uma156_job_uuid','meta_value'=>$f['uuid'],'numberposts'=>1,'fields'=>'ids']);
        if ($previous) {
            $id = (int)$previous[0];
            $status = get_post_status($id);
            if (!in_array($status,['pending','publish'],true)) return uma156_jobs_error(409);
            return uma153_response(['id'=>$id,'status'=>$status,'uuid'=>$f['uuid'],'existing'=>true]);
        }
        $meta = ['_uma156_job_uuid'=>$f['uuid'],'_uma1860_job_contact_authorized'=>'1' === $f['contact_authorized'] ? '1':'0','mv_is_marketplace'=>'1','mv_show_in_recent'=>'1','mv_published_at'=>(int)current_time('timestamp')];
        foreach (uma156_job_fields() as $k) if ('' !== $f[$k]) $meta['_uma1860_job_'.$k] = $f[$k];
        foreach (['mv_city'=>'location','mv_email'=>'email','mv_phone'=>'phone','mv_whatsapp'=>'phone','mv_price'=>'salary'] as $k=>$field) if ('' !== $f[$field]) $meta[$k] = $f[$field];
        if (function_exists('mv_native_duration_days')) $meta['mv_duration_days'] = mv_native_duration_days();
        $id = wp_insert_post(wp_slash(['post_type'=>'mv_listing','post_status'=>'draft','post_author'=>$uid,'post_title'=>$f['title'],'post_content'=>$f['description'],'meta_input'=>$meta]),true);
        if (!$id || is_wp_error($id)) return uma156_jobs_error(500);
        $created = [];
        $cleanup = static function() use ($id,&$created) {
            // Sólo archivos y borrador creados en esta solicitud, nunca registros anteriores.
            if ('draft' === get_post_status($id)) {
                foreach ($created as $attachment) wp_delete_attachment($attachment,true);
                wp_delete_post($id,true);
            }
            return uma156_jobs_error(500);
        };
        $cats = wp_set_object_terms($id,$terms,'mv_category');
        if (is_wp_error($cats) || count($cats) < 2 || $f['uuid'] !== get_post_meta($id,'_uma156_job_uuid',true)) return $cleanup();
        if ($files) {
            require_once ABSPATH.'wp-admin/includes/file.php';
            require_once ABSPATH.'wp-admin/includes/media.php';
            require_once ABSPATH.'wp-admin/includes/image.php';
            foreach ($files as $name=>$file) {
                $att = media_handle_upload($name,$id,[],['test_form'=>false,'mimes'=>$mimes]);
                if (is_wp_error($att) || !$att) return $cleanup();
                $created[] = (int)$att;
                if (!wp_attachment_is_image($att)) return $cleanup();
                if ('featured_image' === $name) set_post_thumbnail($id,$att);
                else update_post_meta($id,'_uma1860_job_logo_id',(int)$att);
                if ((int)$att !== (int)get_post_meta($id,'featured_image' === $name ? '_thumbnail_id' : '_uma1860_job_logo_id',true)) return $cleanup();
            }
        }
        $target = current_user_can('edit_others_posts') ? 'publish' : 'pending';
        $saved = wp_update_post(['ID'=>$id,'post_status'=>$target],true);
        if (!$saved || is_wp_error($saved)) return $cleanup();
        $status = get_post_status($id);
        if (!in_array($status,['publish','pending'],true)) return uma156_jobs_error(409);
        if ('publish' === $status && function_exists('mv_native_set_expiration') && function_exists('mv_native_lifetime_seconds')) mv_native_set_expiration($id,(int)current_time('timestamp')+mv_native_lifetime_seconds());
        return uma153_response(['id'=>(int)$id,'status'=>$status,'uuid'=>$f['uuid'],'existing'=>false]);
    } finally {
        delete_option($lock);
    }
}

add_action('rest_api_init',static function() {
    $guard = static function($r) {
        return function_exists('uma_windows_bearer_permission') && function_exists('uma_windows_as_user')
            ? uma_windows_bearer_permission($r) : uma156_jobs_error(503);
    };
    foreach (['/jobs'=>'uma156_jobs_result','/jobs/talent'=>'uma156_jobs_talent'] as $path=>$cb) {
        register_rest_route('uma-flutter/v1',$path,['methods'=>'GET','permission_callback'=>'__return_true','callback'=>$cb]);
    }
    foreach (['profile'=>'GET,POST','submit'=>'POST'] as $name=>$methods) {
        register_rest_route('uma-flutter/v1','/jobs/'.$name,[
            'methods'=>$methods,'permission_callback'=>$guard,
            'callback'=>static function($r) use ($name) {
                return uma_windows_as_user($r,static function() use ($r,$name) {
                    return 'profile' === $name ? uma156_jobs_profile($r) : uma156_jobs_submit($r);
                });
            },
        ]);
    }
});
