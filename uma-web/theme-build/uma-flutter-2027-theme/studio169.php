<?php
/** Read-only diagnostics. Only booleans and aggregate counts leave the local services. */
namespace UMA\Studio169;
defined('ABSPATH') || exit;

function classify($portal,$studio,$scheduled,$now) {
    $bridge=($studio['compatible']??false)===true && ($portal['studio_extension']??false)===true;
    if (!$bridge) return ['bridge'=>'Revisa la versión y la compatibilidad del puente de Estudio antes de configurar Android.'];
    $rows=[];
    $sender=($studio['configured']??false)===true && ($portal['studio_native']??false)===true;
    $android=max(0,(int)($studio['android_devices']??0));
    $bound=max(0,(int)($studio['bound_browsers']??0));
    $web=max(0,(int)($studio['web_devices']??0));
    $last=(int)($studio['last_check']??0);
    $accepted=(int)($studio['last_accepted']??0);
    if (!$sender) $rows['sender']='Falta el emisor propio de Estudio. Revisa el proyecto de Firebase asignado a esta aplicación.';
    elseif (!$android) $rows['register']='Sin teléfonos vinculados. Inicia sesión en la aplicación Estudio y autoriza los avisos de esa cuenta.';
    else $rows['mobile']='Teléfonos vinculados a Estudio en total · '.$android.'. Comprueba el permiso en cada teléfono.';
    if ($sender && !empty($studio['error'])) $rows['issue']='El emisor registró un error. Consulta la sección UMA Studio de Entrega UMA.';
    if ($sender && ($android || $web)) {
        if ($accepted>0 && $accepted<=$now) {
            $rows['history']='Hay una aceptación previa de Firebase para Estudio. No confirma qué equipo recibió el aviso.';
        } else $rows['history']='Todavía no consta una aceptación de Firebase para Estudio.';
    }
    if (($portal['initialized']??false)!==true || ($portal['queue']??false)!==true ||
        ($portal['web']??false)!==true || ($portal['private']??false)!==true) {
        $rows['portal']='Revisa la cola, la configuración web y los avisos privados del portal antes de vincular el navegador.';
    } elseif (($portal['fcm']??'')!=='validated') {
        $rows['validation']='Revisa la validación de Firebase del portal en Entrega UMA. Es independiente de la de Estudio.';
    } elseif (!$bound) {
        $rows['link']='Autoriza los avisos privados de UMA. Con la misma cuenta de editor o administrador, abre Estudio y elige Vincular este navegador.';
    } else $rows['browsers']='Navegadores vinculados al portal para Estudio en total · '.$bound.'. Revisa el permiso en el navegador que utilizas.';
    if ($web>0) $rows['legacy']='Navegadores en el canal anterior de Estudio · '.$web.'. Evita vincular el mismo navegador por los dos canales.';
    if (!$scheduled) $rows['cron']='No figura la tarea periódica de respaldo de Estudio. Revisa la programación del puente.';
    elseif (($android || $bound || $web) && ($last<1 || $last>$now || $now-$last>900)) {
        $rows['delay']='No se ha confirmado una ejecución de Estudio en los últimos 15 minutos. Revisa las tareas programadas de WordPress.';
    }
    return $rows;
}

function panel() {
    if (!is_admin() || !current_user_can('manage_options')) return;
    $screen=get_current_screen();
    if (!$screen || !in_array($screen->id,['appearance_page_uma-centro','tools_page_uma167-delivery','tools_page_uma-studio-push'],true)) return;
    try {
        if (!function_exists('uma167_studio_health') || !function_exists('uma167_health')) {
            $rows=['theme'=>'No se encontró la extensión de avisos del tema. Revisa los módulos activos.'];
        } else {
            $studio=uma167_studio_health();
            $portal=uma167_health()->get_data();
            $cron=defined('UMA_Studio_Push::CRON') && (bool)wp_next_scheduled(\UMA_Studio_Push::CRON);
            $rows=classify($portal,$studio,$cron,time());
        }
    } catch (\Throwable $problem) {
        $rows=['unavailable'=>'No se pudo comprobar el estado de Estudio. Revisa la compatibilidad de los módulos.'];
    }
    $warning=array_intersect(array_keys($rows),['theme','bridge','sender','issue','cron','delay','unavailable','validation','portal']);
    echo '<div class="notice '.($warning?'notice-warning':'notice-info').'"><details><summary style="padding:10px 0;cursor:pointer"><strong>Avisos de UMA Estudio</strong> · '.esc_html(reset($rows)).'</summary><ul>';
    foreach (array_slice($rows,1) as $message) echo '<li>'.esc_html($message).'</li>';
    echo '</ul><p>Este diagnóstico no envía mensajes. Los contadores son del sitio y no identifican tu equipo.</p><p>';
    foreach (['uma167-delivery'=>'Entrega UMA','uma-studio-push'=>'Firebase de Estudio'] as $slug=>$text) {
        $link=menu_page_url($slug,false);
        if ($link && $screen->id!=='tools_page_'.$slug) echo '<a class="button" href="'.esc_url($link).'">'.esc_html($text).'</a> ';
    }
    if (isset($rows['link'])||isset($rows['browsers'])) {
        echo '<a class="button" href="'.esc_url(home_url('/#avisos-uma')).'">Permisos del navegador</a> ';
        echo '<a class="button" href="'.esc_url(home_url('/uma-estudio/?avisos=1')).'">Avisos de Estudio</a>';
    }
    echo '</p></details></div>';
}
add_action('admin_notices',__NAMESPACE__.'\panel');
