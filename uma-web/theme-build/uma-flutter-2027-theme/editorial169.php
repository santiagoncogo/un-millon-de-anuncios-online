<?php
/**
 * Estado editorial de UMA. Lecturas de la cuenta actual y anuncios autorizados.
 * Las acciones de aprobación y configuración siguen en sus pantallas originales.
 */
namespace UMA\Editorial169;

defined('ABSPATH') || exit;

const SLUG = 'uma-editorial';
const ACCESS = 'edit_others_posts';
const STATES = ['pending'=>'Pendientes', 'draft'=>'Borradores', 'publish'=>'Publicados'];
const LABELS = ['pending'=>'Pendiente', 'draft'=>'Borrador', 'publish'=>'Publicado'];

function available() {
    foreach (['editable','bloqueado','a_revision','requiere_validacion'] as $name) {
        if (!function_exists('UMA\\Revision2027\\'.$name)) return false;
    }
    return function_exists('uma156_listing') && function_exists('uma156_expired');
}

function number($raw, $max = 15) {
    return is_string($raw) && preg_match('/^[1-9][0-9]{0,'.($max-1).'}$/D',$raw)
        && (string)(int)$raw === $raw ? (int)$raw : 0;
}

function screen_link($state='pending',$page=1) {
    return add_query_arg(['page'=>SLUG,'estado'=>$state,'bloque'=>$page],admin_url('tools.php'));
}

// Resolver permisos por objeto. Nunca indicar si un ID no autorizado existe.
function inspect_post($post) {
    if (!current_user_can(ACCESS) || !available() || !is_object($post) ||
        !isset(STATES[$post->post_status]) || !in_array($post->post_type,['post','mv_listing'],true)
        || $post->post_password!=='' || !current_user_can('edit_post',$post->ID)
        || !\UMA\Revision2027\editable($post)) return null;
    $id=(int)$post->ID;
    $state=$post->post_status;
    $result=['id'=>$id,'state'=>$state,'note'=>'','action'=>''];
    $type=get_post_type_object($post->post_type);
    $publish=$type->cap->publish_posts??'';
    if (\UMA\Revision2027\bloqueado($post)) {
        $result['note']='Revisar la vigencia o las restricciones. No repetir la aprobación.';
    } elseif ($state==='publish') {
        $result['note']='Figura publicado en WordPress. Comprueba la vista pública antes de modificarlo.';
    } elseif ($state==='draft') {
        if (\UMA\Revision2027\a_revision($post) && function_exists('uma156_revision')) {
            $result['note']='Revisar el borrador antes de enviarlo a pendientes.';
            $result['action']='review';
        } else $result['note']='Revisar el título, la descripción y los requisitos del borrador.';
    } elseif (!$publish || !current_user_can($publish) || !current_user_can('publish_posts')) {
        $result['note']='Esta cuenta puede revisar, pero carece de permiso de publicación.';
    } elseif (\UMA\Revision2027\requiere_validacion($post)) {
        $result['note']='Requiere validación adicional antes de aprobar.';
    } elseif ($post->post_type==='post' &&
        !in_array((string)get_post_meta($id,'mv_duration_days',true),['','0','30'],true)) {
        $result['note']='Revisar el plan. Este anuncio tiene una duración distinta de 30 días.';
    } elseif (trim($post->post_title)==='' || trim(wp_strip_all_tags($post->post_content))==='') {
        $result['note']='Completar el título y la descripción.';
    } else {
        $result['note']='Abrir la cola y comprobar los requisitos antes de aprobar.';
        $result['action']='queue';
    }
    return $result;
}

// Las consultas se limitan a un bloque. Ningún total incluye entradas ajenas.
function selection($query) {
    $q=['rows'=>[], 'state'=>'pending', 'page'=>1, 'more'=>false, 'single'=>false];
    if (!current_user_can(ACCESS) || !available()) return $q;
    if (isset($query['anuncio']) && $query['anuncio']!=='') {
        $q['single']=true;
        $id=number($query['anuncio']);
        if ($id && ($row=inspect_post(get_post($id)))) $q['rows'][]=$row;
        return $q;
    }
    $state=$query['estado']??'pending';
    if (is_string($state) && isset(STATES[$state])) $q['state']=$state;
    $q['page']=max(1,number($query['bloque']??'',3));
    $batch=new \WP_Query([
        'post_type'=>['post','mv_listing'],'post_status'=>$q['state'],'has_password'=>false,
        'posts_per_page'=>26,'offset'=>($q['page']-1)*25,'orderby'=>'ID',
        'order'=>$q['state']==='pending'?'ASC':'DESC','no_found_rows'=>true,
        'ignore_sticky_posts'=>true,'mv_skip_rewrite'=>true,
    ]);
    $q['more']=count($batch->posts)>25 && $q['page']<999;
    foreach (array_slice($batch->posts,0,25) as $post) {
        if ($post->post_status!==$q['state']) continue;
        $row=inspect_post($post);
        if ($row) $q['rows'][$row['id']]=$row;
    }
    return $q;
}

// Solo agregados de los registros vigentes de esta cuenta. No leer mensajes ni tokens.
function delivery() {
    global $wpdb;
    if (!current_user_can(ACCESS) || !($uid=get_current_user_id()) ||
        !function_exists('uma167_ready') || !uma167_ready() || !function_exists('umawn_table')) return null;
    $devices=umawn_table('devices');
    $jobs=umawn_table('jobs');
    $receipts=$wpdb->prefix.'uma167_receipts';
    foreach ([$devices,$jobs,$receipts] as $table) {
        if (!is_string($table) || !preg_match('/^[A-Za-z0-9_]+$/D',$table)) return null;
    }
    $acks=get_option('uma167_ack_enabled')==='yes';
    $field=$acks?"COUNT(DISTINCT CASE WHEN r.state='posted' AND r.platform=d.platform THEN j.id END)":"NULL";
    $join=$acks?"LEFT JOIN $receipts r ON r.job_id=j.id":"";
    $now=time();
    $sql=$wpdb->prepare("SELECT d.platform,COUNT(DISTINCT d.device_id) AS devices,
         COUNT(DISTINCT j.id) AS jobs,$field AS posted
         FROM $devices d LEFT JOIN $jobs j ON j.device_id=d.device_id
           AND j.user_id=d.user_id AND j.session_hash=d.session_hash AND j.token_hash=d.token_hash
           AND j.kind='private' AND j.event='listing_pending' AND j.created_at>=%d
         $join WHERE d.user_id=%d AND d.enabled=1 AND d.private_enabled=1 AND d.expires_at>%d
           AND d.session_hash<>'' AND (d.platform='android' OR (d.platform='web' AND d.web_opt_in=1))
         GROUP BY d.platform",$now-86400,$uid,$now);
    $rows=$wpdb->get_results($sql,ARRAY_A);
    if (!is_array($rows) || !empty($wpdb->last_error)) return null;
    $out=['web'=>[0,0,$acks?0:null],'android'=>[0,0,$acks?0:null]];
    foreach ($rows as $row) {
        $channel=$row['platform']??'';
        if (!isset($out[$channel])) continue;
        $out[$channel]=[(int)$row['devices'],(int)$row['jobs'],$acks?(int)$row['posted']:null];
    }
    return $out;
}

function preferences() {
    if (!current_user_can(ACCESS) || !($uid=get_current_user_id()) || !function_exists('uma167_ready')
        || !uma167_ready() || !function_exists('umawn_push_preference') ||
        !function_exists('umawn_event_enabled')) return 'Sin comprobar';
    return umawn_event_enabled('listing_pending') && umawn_push_preference($uid,'listing_pending')
        ? 'Habilitados en la cuenta' : 'Revisar preferencias o permisos';
}

function button($url,$text) {
    if ($url) echo '<a class="button" style="margin:0 6px 6px 0" href="'.esc_url($url).'">'.esc_html($text).'</a>';
}

function page() {
    if (!current_user_can(ACCESS)) return;
    if (!headers_sent()) nocache_headers();
    $admin=current_user_can('manage_options');
    $review=menu_page_url('uma-revision-2027',false);
    $queue=menu_page_url('moderacion-anuncios',false);
    $base=admin_url('tools.php');
    echo '<div class="wrap" style="max-width:1050px"><h1>Estado editorial UMA</h1>';
    echo '<p>Permisos de esta cuenta · Revisión'.(current_user_can('publish_posts')?' y publicación según la ficha':' sin publicación').'</p>';
    button($queue,'Moderación');
    button($review,'Revisión UMA');
    button(home_url('/notificaciones/'),'Mis notificaciones');
    if ($admin) {
        button(menu_page_url('uma-centro',false),'Centro UMA');
        button(menu_page_url('uma167-delivery',false),'Entrega y Firebase');
        button(menu_page_url('uma-diagnostico-moderacion',false),'Diagnóstico');
        if (current_user_can('list_users')) button(admin_url('users.php'),'Cuentas y perfiles');
    }
    echo '<h2>Revisar anuncios</h2>';
    if (!available()) {
        echo '<p>La revisión de UMA no está disponible. Solicita al administrador que compruebe los complementos de moderación y Flutter.</p>';
    } else {
        echo '<form method="get" action="'.esc_url($base).'"><input type="hidden" name="page" value="uma-editorial">';
        echo '<label>Número del anuncio <input type="number" name="anuncio" required min="1" max="999999999999999"></label> <button class="button button-primary">Consultar estado</button></form>';
        echo '<p>Guardar una edición y aprobar son operaciones distintas. Consulta la ficha actualizada antes de repetir una acción. Esta pantalla conserva el estado y la vigencia.</p>';
        $q=selection($_GET);
        foreach (STATES as $state=>$label) {
            if (!$q['single'] && $q['state']===$state) echo '<strong aria-current="page" style="margin-right:12px">'.esc_html($label).'</strong>';
            else button(screen_link($state),$label);
        }
        if (!$q['rows']) echo '<p>'.($q['single']?'Anuncio no disponible para esta cuenta.':'Sin anuncios visibles en este bloque.').'</p>';
        else {
            echo '<div style="overflow-x:auto"><table class="widefat striped"><thead><tr><th>Anuncio</th><th>Estado</th><th>Siguiente paso</th></tr></thead><tbody>';
            foreach ($q['rows'] as $row) {
                echo '<tr><td>#'.(int)$row['id'].'</td><td>'.esc_html(LABELS[$row['state']]).'</td><td>'.esc_html($row['note']).' ';
                if ($row['action']==='review' && $review) button(add_query_arg('anuncio',$row['id'],$review),'Revisar borrador');
                elseif ($row['action']==='queue' && $queue) button($queue,'Abrir moderación');
                echo '</td></tr>';
            }
            echo '</tbody></table></div>';
        }
        if (!$q['single']) {
            echo '<p>Bloque '.(int)$q['page'].' · '.count($q['rows']).' anuncios visibles. Cada bloque revisa hasta 25 entradas.</p>';
            if ($q['page']>1) button(screen_link($q['state'],$q['page']-1),'Anterior');
            if ($q['more']) button(screen_link($q['state'],$q['page']+1),'Siguiente');
        }
    }
    echo '<h2>Mis avisos de anuncios pendientes</h2>';
    try {
        $prefs=preferences();
        $stats=delivery();
    } catch (\Throwable $e) { $stats=null; $prefs='Sin comprobar'; }
    echo '<p>'.esc_html($prefs).'</p>';
    if ($stats===null) echo '<p>Sin datos de entrega disponibles.</p>';
    else {
        echo '<div style="overflow-x:auto"><table class="widefat striped"><thead><tr><th>Canal</th><th>Registros habilitados</th><th>En cola o procesados en 24 h</th><th>Con acuse de presentación</th></tr></thead><tbody>';
        foreach (['web'=>'Navegador','android'=>'Android'] as $ch=>$label) {
            [$devices,$jobs,$posted]=$stats[$ch];
            echo '<tr><td>'.esc_html($label).'</td><td>'.$devices.'</td><td>'.$jobs.'</td><td>'.($posted===null?'Sin medición':$posted).'</td></tr>';
        }
        echo '</tbody></table></div>';
    }
    echo '<p>La cuenta, la sesión y el dispositivo deben permitir los avisos. El acuse indica que el cliente mostró el aviso. No garantiza su lectura. Los avisos locales de Windows se consultan en la aplicación.</p>';
    button(add_query_arg('page',SLUG,$base),'Actualizar estado');
    echo '</div>';
}

add_action('admin_menu',static function() {
    add_management_page('Estado editorial UMA','Estado editorial UMA',ACCESS,SLUG,__NAMESPACE__.'\\page');
},95);
add_action('admin_bar_menu',static function($bar) {
    if (current_user_can(ACCESS)) $bar->add_node(['id'=>SLUG,'title'=>'Estado editorial UMA','href'=>screen_link()]);
},95);

// El padre 23.51.55.40 pasa un WP_Post a absint() en vez de comprobar
// su ID. Conservar sus invalidaciones y dejar intacto cualquier padre corregido.
function refresh_listing($to,$from,$post) {
    if ($to!=='publish' || !($post instanceof \WP_Post) ||
        !mv_v1020_is_marketplace_post($post->ID)) return;
    clean_post_cache($post->ID);
    clean_object_term_cache($post->ID,'post');
    if (function_exists('mv_mkt_bust_caches')) mv_mkt_bust_caches();
    foreach (['mv_marketplace_recent_listings','mv_marketplace_stats','mv_news_hero_cache',
              'mv_news_recent_cache','mv_news_stats_cache'] as $key) delete_transient($key);
}

add_action('after_setup_theme',static function() {
    $original='mv_v1020_publish_visibility_refresh';
    if (get_template()!=='uma2268' || !function_exists('mv_v1020_is_marketplace_post') ||
        has_action('transition_post_status',$original)!==PHP_INT_MAX ||
        wp_get_theme('uma2268')->get('Version')!=='23.51.55.40') return;
    $file=get_template_directory().'/inc/mv-v1020-publish-root-fix.php';
    if (!is_readable($file) ||
        hash_file('sha256',$file)!=='fd23ff2c926f1a7d6cce1ddf647867ba2e3048f47e079cf6777beb0a1b07de4a') return;
    if (remove_action('transition_post_status',$original,PHP_INT_MAX)) {
        add_action('transition_post_status',__NAMESPACE__.'\\refresh_listing',PHP_INT_MAX,3);
    }
},PHP_INT_MIN);
