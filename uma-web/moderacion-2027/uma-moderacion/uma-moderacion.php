<?php
/**
 * Plugin Name: UMA · Moderación de anuncios
 * Description: Corrige la cola de Flutter y verifica la aprobación. Permite remitir un borrador individual a revisión.
 * Version: 1.0.3
 * Requires PHP: 7.4
 */
namespace UMA\Revision2027;
defined('ABSPATH') || exit;

// El padre consultaba las categorías públicas desde su propio get_terms_args.
// La sincronización empieza en init, antes de la carga del puente de moderación.
function proteger_categorias() {
    global $wp_filter;
    if (!is_admin() || ($_GET['page']??null)!=='gestion-anuncios'
        || !defined('MV_THEME_PATH') || !function_exists('mv_v1061_public_category_ids')
        || !function_exists('mv_v1060_category_tree')) return;
    $archivo=realpath(MV_THEME_PATH.'/inc/mv-v1061-final-integrity.php');
    if (!$archivo || !isset($wp_filter['get_terms_args']->callbacks[999])) return;
    $original=null;
    foreach ($wp_filter['get_terms_args']->callbacks[999] as $entry) {
        $cb=$entry['function']??null;
        if (!($cb instanceof \Closure) || ($entry['accepted_args']??0)!==2) continue;
        $info=new \ReflectionFunction($cb);
        if ($info->getFileName()!==$archivo) continue;
        if ($original!==null) return;
        $original=$cb;
    }
    if (!$original || !remove_filter('get_terms_args',$original,999)) return;
    $dentro=false;
    add_filter('get_terms_args',static function($args,$taxonomias)use($original,&$dentro) {
        if ($dentro || !in_array('category',(array)$taxonomias,true)) return $args;
        $dentro=true;
        try {
            return $original($args,$taxonomias);
        } finally {
            $dentro=false;
        }
    },999,2);
}
add_action('after_setup_theme',__NAMESPACE__.'\\proteger_categorias',100);

// Solo se admite la interfaz revisada. El respaldo permanece en WordPress,
// en una opción privada sin autocarga. El complemento de origen se conserva.
function fuente() {
    if (!defined('WP_PLUGIN_DIR') || !function_exists('uma156_listing')) return false;
    $dir = WP_PLUGIN_DIR . '/uma-flutter-2027/';
    $path = $dir . 'extensions.php';
    if (!is_readable($path) || !is_readable($dir . 'uma-flutter-2027.php')) return false;
    $ver = get_file_data($dir . 'uma-flutter-2027.php', ['version'=>'Version']);
    if (!in_array($ver['version'], ['2.0.14.1','2.0.14.2'], true)) return false;
    $s = file_get_contents($path);
    if (!is_string($s) || $s === '') return false;
    $lf = str_replace("\r\n", "\n", $s);
    if (sha1("blob " . strlen($lf) . "\0" . $lf) !== '37cf224b46986486677e36341b100f8f898ab6a6') return false;
    return ['version'=>$ver['version'], 'sha256'=>hash('sha256', $s), 'archivo'=>$s];
}

function respaldo() {
    $data = fuente();
    if (!$data) return false;
    $key = 'uma27_copia_moderacion_' . $data['sha256'];
    if (get_option($key, false) === false) add_option($key, $data, '', false);
    $saved = get_option($key, false);
    return is_array($saved) && ($saved['archivo'] ?? null) === $data['archivo']
        && ($saved['sha256'] ?? null) === $data['sha256'];
}

function activar() {
    if (!respaldo()) wp_die('No se pudo verificar UMA Flutter o respaldar el módulo de anuncios. No se activó la corrección.');
}
register_activation_hook(__FILE__, __NAMESPACE__ . '\\activar');

function anuncio($p) {
    if (!$p || $p->post_password !== '' || !in_array($p->post_type, ['post','mv_listing'], true)) return false;
    return function_exists('uma156_listing') && uma156_listing($p->ID);
}

function editable($p) {
    return anuncio($p) && current_user_can('edit_others_posts') && current_user_can('edit_post', $p->ID);
}

function bloqueado($p) {
    foreach (['mv_suspended','mv_archived','mv_expired'] as $key) {
        if (get_post_meta($p->ID, $key, true)) return true;
    }
    if ($p->post_status === 'draft' && get_post_meta($p->ID, 'mv_rejected_at', true)) return true;
    $trial = get_option('uma_android_private_trial', []);
    if (!empty($trial['owner']) && (int)$trial['owner'] === (int)$p->post_author && (int)($trial['until'] ?? 0) >= time()) return true;
    return !function_exists('uma156_expired') || uma156_expired($p->ID);
}

function a_revision($p) {
    return $p && $p->post_status === 'draft' && editable($p) && !bloqueado($p)
        && trim($p->post_title) !== '' && trim(wp_strip_all_tags($p->post_content)) !== '';
}

function fallo($msg, $code = 409) {
    return new \WP_Error('uma_revision', $msg, ['status' => $code]);
}

// Mantener los permisos, la sesión y la comprobación de revisión del puente.
// Solo cambia la consulta que el propio puente ejecuta dentro de su GET autenticado.
function envolver($routes) {
    $route = '/uma-flutter/v1/moderation';
    // El puente original mantiene autenticación, permisos, revisión y bloqueo GET_LOCK.
    // Este filtro solo puede vetar la escritura concreta, dentro del bloqueo.
    $edit = '/uma-flutter/v1/listings/(?P<id>[1-9][0-9]{0,14})/edit';
    foreach (($routes[$edit] ?? []) as $i => $entry) {
        if (!is_array($entry) || !is_callable($entry['callback'] ?? null)
            || !is_callable($entry['permission_callback'] ?? null)) continue;
        $call = $entry['callback'];
        $routes[$edit][$i]['callback'] = static function($r) use ($call) {
            if ($r->get_method() !== 'POST' || $r->get_param('intent') !== 'approve') return call_user_func($call, $r);
            $id = (int)($r->get_url_params()['id'] ?? 0);
            $denied = false;
            $check = static function($empty, $post) use ($id, &$denied) {
                if (!$id || (int)($post['ID'] ?? 0) !== $id || ($post['post_status'] ?? '') !== 'publish') return $empty;
                $before = get_post($id);
                if (!editable($before) || $before->post_status !== 'pending' || bloqueado($before) || requiere_validacion($before)) {
                    $denied = true;
                    return true;
                }
                return $empty;
            };
            add_filter('wp_insert_post_empty_content', $check, PHP_INT_MAX, 2);
            try {
                $out = call_user_func($call, $r);
                return $denied ? fallo('El anuncio requiere revisión antes de aprobarse.', 412) : $out;
            } finally {
                remove_filter('wp_insert_post_empty_content', $check, PHP_INT_MAX);
            }
        };
    }
    if (empty($routes[$route])) return $routes;
    foreach ($routes[$route] as $index => $handler) {
        if (!is_array($handler) || empty($handler['methods']) ||
            !is_callable($handler['callback'] ?? null) || !is_callable($handler['permission_callback'] ?? null)) continue;
        $original = $handler['callback'];
        $routes[$route][$index]['callback'] = static function($request) use ($original) {
            if ($request->get_method() !== 'GET') return call_user_func($original, $request);
            $target = null;
            $ajustar = static function($q) use (&$target) {
                if ($target || !current_user_can('edit_others_posts')) return;
                $args = $q->query;
                if (($args['post_type'] ?? '') !== 'mv_listing' || ($args['post_status'] ?? '') !== 'pending'
                    || ($args['has_password'] ?? null) !== false || ($args['orderby'] ?? '') !== 'ID'
                    || (int)($args['posts_per_page'] ?? 0) !== 20) return;
                $target = $q;
                // Aplicar el mismo clasificador y las capacidades individuales antes de paginar.
                $ids = [];
                $limit = 20 * max(1, min(1000, (int)($args['paged'] ?? 1))) + 1;
                $prev = [];
                for ($page = 1; ; ++$page) {
                    $batch = new \WP_Query([
                        'post_type'=>['mv_listing','post'], 'post_status'=>'pending', 'has_password'=>false,
                        'posts_per_page'=>100, 'paged'=>$page, 'orderby'=>'ID','order'=>'ASC',
                        'mv_skip_rewrite'=>true, 'ignore_sticky_posts'=>true, 'no_found_rows'=>true,
                        'update_post_term_cache'=>false,
                    ]);
                    $chunk = [];
                    foreach ($batch->posts as $p) {
                        $chunk[] = (int)$p->ID;
                        if ($p->post_status !== 'pending' || !editable($p)) continue;
                        $ids[(int)$p->ID] = (int)$p->ID;
                        if (count($ids) >= $limit) break 2;
                    }
                    if (count($chunk) < 100 || $prev === $chunk) break;
                    $prev = $chunk;
                }
                $q->set('post_type', ['mv_listing','post']);
                $q->set('post__in', $ids ? array_values($ids) : [0]);
                $q->set('mv_skip_rewrite', true);
                $q->set('ignore_sticky_posts', true);
            };
            add_action('pre_get_posts', $ajustar, -10000);
            try {
                return call_user_func($original, $request);
            } finally {
                remove_action('pre_get_posts', $ajustar, -10000);
            }
        };
    }
    return $routes;
}

// Nunca convertir un error, una edición ordinaria o una sesión denegada en éxito.
function comprobar($respuesta, $handler, $r) {
    // Una ficha autenticada no puede ofrecer acciones que la propia escritura denegaría.
    // El puente ha comprobado al actor dentro de su sesión. Nunca se concede un permiso.
    $lectura=$r->get_method()==='GET';
    $guardado=$r->get_method()==='POST' && $r->get_param('intent')==='save';
    if (($lectura || $guardado) &&
        preg_match('~^/uma-flutter/v1/listings/([1-9][0-9]{0,14})/edit/?$~D',$r->get_route(),$m)
        && $respuesta instanceof \WP_REST_Response && $respuesta->get_status()===200) {
        $d=$respuesta->get_data();
        if (!is_array($d) || (int)($d['id']??0)!==(int)$m[1]) return fallo('La ficha no coincide con el anuncio.',409);
        $respuesta->header('Cache-Control','private, no-store');
        if (($d['can_publish']??false)!==true) return $respuesta;
        $p=get_post((int)$m[1]);
        if (!$p || $p->post_status!=='pending' || ($d['state']??'')!=='pending' || !anuncio($p)
            || !is_string($d['revision']??null) || !hash_equals(uma156_revision($p),$d['revision'])) {
            return fallo('La ficha ha cambiado. Vuelve a abrirla.',409);
        }
        if (bloqueado($p) || requiere_validacion($p)) {
            $d['can_publish']=false;
            $d['publication_hold']='review';
            $respuesta->set_data($d);
        }
        return $respuesta;
    }
    if ($r->get_method() !== 'POST' || $r->get_param('intent') !== 'approve'
        || !preg_match('~^/uma-flutter/v1/listings/([1-9][0-9]{0,14})/edit/?$~D', $r->get_route(), $m)
        || is_wp_error($respuesta) || !($respuesta instanceof \WP_REST_Response)
        || $respuesta->get_status() !== 200) return $respuesta;
    $datos = $respuesta->get_data();
    if (!is_array($datos) || ($datos['saved'] ?? false) !== true) {
        return fallo('No se confirmó el guardado. Comprueba el estado antes de repetir.',412);
    }
    $id = (int)$m[1];
    if ((int)($datos['id'] ?? 0) !== $id || ($datos['state'] ?? '') !== 'publish') {
        return fallo('WordPress no confirmó la publicación. Actualiza la cola antes de reintentar.', 412);
    }
    clean_post_cache($id);
    $p = get_post($id);
    if (!$p || $p->post_status !== 'publish' || !anuncio($p) || bloqueado($p)) {
        return fallo('El anuncio no figura como publicación activa. Revisa su estado antes de repetir.', 412);
    }
    $respuesta->header('Cache-Control', 'private, no-store');
    return $respuesta;
}

// Acción individual para el escritorio de WordPress. No se recorren los borradores.
// Se muestra un formulario independiente del editor para no guardar ediciones parciales.
function menu() {
    add_management_page('Revisión de anuncios UMA', 'Revisión UMA', 'edit_others_posts',
        'uma-revision-2027', __NAMESPACE__ . '\\pantalla');
}

function acciones($acciones, $p) {
    if (a_revision($p)) {
        $url = add_query_arg(['page'=>'uma-revision-2027','anuncio'=>(int)$p->ID], admin_url('tools.php'));
        $acciones['uma_revision'] = '<a href="' . esc_url($url) . '">Revisar para enviar a pendientes</a>';
    }
    return $acciones;
}

function pantalla() {
    if (!current_user_can('edit_others_posts')) wp_die('Sin permiso.', '', ['response'=>403]);
    echo '<div class="wrap"><h1>Revisión de anuncios UMA</h1>';
    if (!empty($_GET['listo'])) echo '<p>Solicitud procesada. Comprueba el estado que figura abajo.</p>';
    echo '<form method="get" action="' . esc_url(admin_url('tools.php')) . '"><input type="hidden" name="page" value="uma-revision-2027">';
    echo '<label>Número del anuncio <input name="anuncio" type="number" min="1" required></label> <button class="button">Consultar</button></form>';
    $id = isset($_GET['anuncio']) && is_string($_GET['anuncio']) ? absint($_GET['anuncio']) : 0;
    if ($id) {
        $p = get_post($id);
        if (!editable($p) || !in_array($p->post_status, ['draft','pending','publish'], true)) {
            echo '<p>Anuncio no disponible para esta cuenta.</p>';
        } else {
            $estado = ['draft'=>'Borrador','pending'=>'Pendiente de revisión','publish'=>'Publicado'];
            echo '<h2>' . esc_html($p->post_title) . '</h2><p>' . esc_html($estado[$p->post_status]) . '</p>';
            if (a_revision($p) && function_exists('uma156_revision')) {
                echo '<p>La revisión es individual. No publica el anuncio.</p>';
                echo '<form method="post" action="' . esc_url(admin_url('admin-post.php')) . '">';
                wp_nonce_field('uma27_revisar_' . $id);
                echo '<input type="hidden" name="action" value="uma27_revisar"><input type="hidden" name="anuncio" value="' . $id . '">';
                echo '<input type="hidden" name="revision" value="' . esc_attr(uma156_revision($p)) . '">';
                submit_button('Enviar a pendientes');
                echo '</form>';
            } elseif ($p->post_status === 'draft') {
                echo '<p>Comprueba la vigencia, las restricciones de moderación y el contenido antes de tramitar este borrador.</p>';
            }
        }
    }
    echo '</div>';
}

function tramitar($id, $revision) {
    global $wpdb;
    if (!$id || !function_exists('uma156_revision') || !a_revision(get_post($id))) {
        return fallo('Borrador no disponible para revisión.', 403);
    }
    $lock = 'uma-edit-' . get_current_blog_id() . '-' . $id;
    if ((int)$wpdb->get_var($wpdb->prepare('SELECT GET_LOCK(%s, 2)', $lock)) !== 1) {
        return fallo('No se pudo reservar el anuncio. Inténtalo más tarde.');
    }
    try {
        clean_post_cache($id);
        $p = get_post($id);
        if (!a_revision($p) || !hash_equals(uma156_revision($p), $revision)) {
            return fallo('Cambió el anuncio. Vuelve a consultarlo.');
        }
        $ok = wp_update_post(['ID'=>$id, 'post_status'=>'pending'], true);
        if (is_wp_error($ok) || !$ok) return fallo('No se pudo guardar el anuncio.', 503);
        clean_post_cache($id);
        if (get_post_status($id) !== 'pending') return fallo('No se confirmó el paso a pendientes.');
        return true;
    } finally {
        $wpdb->get_var($wpdb->prepare('SELECT RELEASE_LOCK(%s)', $lock));
    }
}

function enviar() {
    if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST' || !current_user_can('edit_others_posts')) {
        wp_die('Operación no autorizada.', '', ['response'=>403]);
    }
    $id = isset($_POST['anuncio']) && is_string($_POST['anuncio']) ? absint($_POST['anuncio']) : 0;
    check_admin_referer('uma27_revisar_' . $id);
    $revision = isset($_POST['revision']) && is_string($_POST['revision']) ? wp_unslash($_POST['revision']) : '';
    $ok = tramitar($id, $revision);
    if (is_wp_error($ok)) wp_die(esc_html($ok->get_error_message()), '', ['response'=>$ok->get_error_data()['status']]);
    wp_safe_redirect(add_query_arg(['page'=>'uma-revision-2027', 'anuncio'=>$id, 'listo'=>1], admin_url('tools.php')));
    exit;
}

// Se mantienen separados los anuncios de pago y las aprobaciones ordinarias.
function requiere_validacion($p) {
    if ('1' === (string)get_user_meta((int)$p->post_author, 'mv_marketplace_manual_blocked', true)) return true;
    foreach (['mv_requires_payment','mv_paid_request_pending'] as $key) {
        if ('1' === (string)get_post_meta($p->ID,$key,true)) return true;
    }
    return post_type_exists('mv_paid_pub_request') && (bool)get_posts([
        'post_type'=>'mv_paid_pub_request', 'post_status'=>['pending','publish'],
        'numberposts'=>1, 'fields'=>'ids', 'meta_key'=>'mv_pp_listing_id', 'meta_value'=>$p->ID,
    ]);
}

// El editor antiguo de Marketplace guarda contenido. Su mensaje fijo decía
// «Borrador guardado» incluso si la entrada seguía pendiente de moderación.
function confirmar_guardado($respuesta,$handler,$r) {
    if (!in_array($r->get_method(),['POST','PATCH','PUT'],true)
        || !preg_match('~^/uma/v1/listings/([1-9][0-9]{0,14})/?$~D',$r->get_route(),$m)
        || !($respuesta instanceof \WP_REST_Response) || $respuesta->get_status()!==200) return $respuesta;
    $d=$respuesta->get_data();
    $id=(int)$m[1];
    if (!is_array($d) || ($d['success']??null)!==true || !is_array($d['data']??null)
        || (int)($d['data']['id']??0)!==$id) return $respuesta;
    clean_post_cache($id);
    $p=get_post($id);
    if (!anuncio($p) || !get_current_user_id() ||
        ((int)$p->post_author!==get_current_user_id() && !current_user_can('edit_post',$id))) return $respuesta;
    $labels=['draft'=>'Borrador guardado.', 'pending'=>'Cambios guardados. Pendiente de revisión.',
        'publish'=>'Cambios guardados. El anuncio figura publicado.'];
    $d['data']['status']=$p->post_status;
    $d['message']=$labels[$p->post_status]??'Cambios guardados. Consulta el estado en el panel.';
    $body=$r->get_json_params();
    if ($p->post_status!=='publish' && is_array($body) &&
        (($body['intent']??null)==='approve' || ($body['status']??null)==='publish' || ($body['post_status']??null)==='publish')) {
        $respuesta->set_status(409);
        $d['success']=false;
        $d['message'].=' Esta pantalla solo guarda cambios. Usa «Gestionar moderación» para aprobar.';
    }
    $respuesta->set_data($d);
    $respuesta->header('Cache-Control','private, no-store');
    return $respuesta;
}

// Verificación de la fila guardada tras los filtros y acciones de WordPress.
function estado_confirmado($id) {
    global $wpdb;
    clean_post_cache($id);
    $p=get_post($id);
    return $p && $p->post_status==='publish' && anuncio($p) && !bloqueado($p)
        && $wpdb->get_var($wpdb->prepare("SELECT post_status FROM {$wpdb->posts} WHERE ID=%d",$id))==='publish';
}

// Solo atiende el formulario editorial nativo de 30 días. No fabrica una
// segunda publicación ni modifica el calendario o la fecha de caducidad.
function aprobar_formulario($id,$campos) {
    global $wpdb;
    if (!$id || !current_user_can('edit_others_posts') || !current_user_can('edit_post',$id)
        || !current_user_can('publish_posts')) return fallo('Permiso insuficiente para aprobar este anuncio.',403);
    $lock='uma-edit-'.get_current_blog_id().'-'.$id;
    if ((int)$wpdb->get_var($wpdb->prepare('SELECT GET_LOCK(%s, 2)',$lock))!==1) return fallo('Otra operación sigue en curso.');
    try {
        clean_post_cache($id);
        $p=get_post($id);
        if (!editable($p) || $p->post_type!=='post' || $p->post_status!=='pending') return fallo('Se requiere un anuncio pendiente. Actualiza la cola.');
        if (bloqueado($p) || requiere_validacion($p)) return fallo('Comprueba la vigencia, la moderación y los requisitos de pago.',412);
        if (!in_array((string)get_post_meta($id,'mv_duration_days',true),['','0','30'],true)
            || ($campos['mv_duration_days']??'')!=='30') return fallo('La duración no coincide con la ficha. Revisa el plan.');
        $cats=wp_get_post_terms($id,'category',['fields'=>'ids']);
        if (is_wp_error($cats) || !$cats || trim($p->post_title)==='' || trim(wp_strip_all_tags($p->post_content))==='') {
            return fallo('Completa la categoría, el título y la descripción.',422);
        }
        $antes=(string)get_post_meta($id,'mv_expires_at',true);
        $result=wp_update_post(['ID'=>$id,'post_status'=>'publish'],true);
        if (is_wp_error($result) || !$result || !estado_confirmado($id)) {
            return fallo('WordPress no confirmó la publicación. Consulta el estado antes de repetir.',412);
        }
        $fin=(string)get_post_meta($id,'mv_expires_at',true);
        if (($antes!=='' && $antes!=='0' && $fin!==$antes) || !$fin || (int)get_post_meta($id,'mv_duration_days',true)!==30) {
            return fallo('Figura publicado. Comprueba la vigencia asignada por el motor. No repitas la aprobación.',412);
        }
        foreach (['mv_show_in_hero','mv_show_in_recent','mv_featured','mv_verified','mv_only_category','mv_recommended'] as $key) {
            update_post_meta($id,$key,($campos[$key]??null)==='1'?'1':'0');
        }
        if (function_exists('mv_listings_log')) mv_listings_log($id,'moderation.approve',['days'=>30]);
        delete_transient('mv_editorial_stats');
        if (!estado_confirmado($id)) return fallo('El estado cambió al guardar. Consulta la ficha antes de repetir.',412);
        return true;
    } finally {
        $wpdb->get_var($wpdb->prepare('SELECT RELEASE_LOCK(%s)',$lock));
    }
}

function formulario_editorial() {
    if (!function_exists('mv_moderation_handle_editorial_approve')
        || has_action('admin_post_mv_mod_approve_editorial','mv_moderation_handle_editorial_approve')===false
        || !function_exists('mv_mkt_log_approval') || has_action('transition_post_status','mv_mkt_log_approval')===false
        || ($_POST['mv_duration_days']??null)!=='30' || ($_POST['mv_editorial_submitted']??null)!=='1') return;
    if (($_SERVER['REQUEST_METHOD']??'')!=='POST' || !is_string($_POST['post']??null)
        || !preg_match('/^[1-9][0-9]{0,14}$/D',$_POST['post'])) wp_die('Solicitud no válida.','',['response'=>400]);
    $id=(int)$_POST['post'];
    check_admin_referer('mv_mod_editorial_'.$id);
    $p=get_post($id);
    if ($p && $p->post_type==='mv_listing') return;
    $result=aprobar_formulario($id,$_POST);
    if (is_wp_error($result)) wp_die(esc_html($result->get_error_message()),'Moderación UMA',['response'=>$result->get_error_data()['status']]);
    // Respetar el destino permitido por la protección de acceso del sitio.
    wp_safe_redirect(add_query_arg(['page'=>'moderacion-anuncios','mv_mod_result'=>'approved'],admin_url('admin.php')),303);
    exit;
}

// El controlador AJAX original hace la escritura, la auditoría y las opciones.
// Detener únicamente el acuse incorrecto antes de que pueda anunciar éxito.
function comprobar_ajax() {
    if (!function_exists('mv_strict_core_approve_listing_callback') ||
        has_action('wp_ajax_mv_approve_marketplace_listing','mv_strict_core_approve_listing_callback')===false) return;
    check_ajax_referer('mv_approve_listing','_nonce');
    $id=isset($_POST['post_id']) && is_string($_POST['post_id']) ? absint($_POST['post_id']) : 0;
    $p=$id?get_post($id):null;
    if (!editable($p) || $p->post_type!=='post' || !current_user_can('publish_posts'))
        wp_send_json_error(['message'=>'Acción no permitida para esta cuenta.'],403);
    if ($p->post_status!=='pending' || bloqueado($p) || requiere_validacion($p))
        wp_send_json_error(['message'=>'Revisa el estado, la vigencia y las restricciones del anuncio.'],412);
    add_action('wp_after_insert_post',static function($actual)use($id) {
        if ((int)$actual===$id && !estado_confirmado($id)) {
            wp_send_json_error(['message'=>'Publicación sin confirmar. Vuelve a consultar la ficha.'],412);
        }
    },PHP_INT_MAX,1);
}

function iniciar() {
    $src = fuente();
    if (!$src) return;
    $saved = get_option('uma27_copia_moderacion_' . $src['sha256'], false);
    if (!is_array($saved) || ($saved['archivo'] ?? null) !== $src['archivo']) return;
    add_filter('rest_request_after_callbacks', __NAMESPACE__ . '\\confirmar_guardado', 105, 3);
    add_action('admin_post_mv_mod_approve_editorial', __NAMESPACE__ . '\\formulario_editorial', 9);
    add_action('wp_ajax_mv_approve_marketplace_listing', __NAMESPACE__ . '\\comprobar_ajax', 9);
    add_filter('rest_endpoints', __NAMESPACE__ . '\\envolver', 100);
    add_filter('rest_request_after_callbacks', __NAMESPACE__ . '\\comprobar', 100, 3);
    add_action('admin_menu', __NAMESPACE__ . '\\menu');
    add_filter('post_row_actions', __NAMESPACE__ . '\\acciones', 20, 2);
    add_action('admin_post_uma27_revisar', __NAMESPACE__ . '\\enviar');
}
add_action('wp_loaded', __NAMESPACE__ . '\\iniciar', 1);
