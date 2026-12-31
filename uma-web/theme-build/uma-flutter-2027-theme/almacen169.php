<?php
/** Diagnóstico local acotado y optimización de copias nuevas de anuncios públicos. */
namespace UMA\Almacen169;
defined('ABSPATH') || exit;

const SAMPLE = 60;
const FILE_LIMIT = 20;
const HASH_BUDGET = 8388608;

function local_root(){
    $upload=wp_get_upload_dir();
    $root=$upload['basedir']??null;
    if (!empty($upload['error']) || !is_string($root) || $root==='' ||
        strpos($root,"://")!==false || strpos($root,"\0")!==false || substr($root,0,2)==='//') return '';
    $path=realpath($root);
    return $path && is_dir($path) ? rtrim(wp_normalize_path($path),'/') : '';
}

function local_file($file,$root){
    if (!$root || !is_string($file) || $file==='' || strpos($file,"://")!==false ||
        strpos($file,"\0")!==false || strpos(wp_normalize_path($file),$root.'/')!==0 || is_link($file)) return '';
    $path=realpath($file);
    if (!$path || wp_normalize_path($path)!==wp_normalize_path($file) ||
        !is_file($path) || !is_readable($path)) return '';
    return wp_normalize_path($path);
}

// No deducir la visibilidad por el nombre, la extensión ni el estado heredado.
function public_parent($id){
    $p=get_post($id);
    if (!$id || !$p || $p->post_status!=='publish' || $p->post_password!=='' ||
        !in_array($p->post_type,['post','mv_listing'],true) ||
        ($p->post_type==='post' && get_post_meta($id,'mv_is_marketplace',true)!=='1') ||
        !is_post_publicly_viewable($p) || !function_exists('uma156_listing') || !uma156_listing($id) ||
        !function_exists('uma156_expired') || uma156_expired($id)) return false;
    foreach (['mv_suspended','mv_archived','mv_expired','mv_requires_payment','mv_paid_request_pending'] as $key)
        if (get_post_meta($id,$key,true)) return false;
    return true;
}

function eligible($attachment){
    if (!$attachment || $attachment->post_type!=='attachment' || $attachment->post_status!=='inherit' ||
        $attachment->post_password!=='' || !(int)$attachment->post_parent ||
        !in_array($attachment->post_mime_type,['image/jpeg','image/webp','image/png','image/avif'],true)) return false;
    return public_parent((int)$attachment->post_parent);
}

function gallery($id,$parent){
    if ((int)get_post_thumbnail_id($parent)===$id) return true;
    foreach (['mv_gallery_ids','_uma_gallery_ids'] as $key) {
        $ids=get_post_meta($parent,$key,true);
        if (is_array($ids) && (in_array($id,$ids,true) || in_array((string)$id,$ids,true))) return true;
    }
    return false;
}

function can_webp(){
    return function_exists('wp_image_editor_supports') &&
        wp_image_editor_supports(['mime_type'=>'image/jpeg','methods'=>['resize','save']]) &&
        wp_image_editor_supports(['mime_type'=>'image/webp','methods'=>['resize','save']]);
}

/**
 * Solo archivos que WordPress acaba de aceptar y asociar a un anuncio visible,
 * dentro de esta misma petición. El núcleo conserva el original, la rotación,
 * la compresión, las miniaturas y los metadatos. No se regeneran adjuntos.
 */
final class Uploads {
    private static $uploads=[];
    private static $attachments=[];
    private static $copies=[];

    public static function accepted($upload,$context){
        if ($context==='upload' && is_array($upload) && empty($upload['error']) &&
            ($upload['type']??'')==='image/jpeg' && count(self::$uploads)<FILE_LIMIT*2 &&
            current_user_can('upload_files')) {
            $file=local_file($upload['file']??null,local_root());
            if ($file && preg_match('/\.jpe?g$/iD',$file)) self::$uploads[$file]=get_current_blog_id();
        }
        return $upload;
    }

    public static function attached($id){
        if (!self::$uploads) return;
        $file=local_file(get_attached_file($id,true),local_root());
        if (!$file || (self::$uploads[$file]??null)!==get_current_blog_id()) return;
        unset(self::$uploads[$file]);
        $p=get_post($id);
        if (!eligible($p) || $p->post_mime_type!=='image/jpeg' ||
            !current_user_can('edit_post',$p->post_parent) || !current_user_can('edit_post',$id) ||
            (int)$p->post_author!==get_current_user_id() || get_post_meta($id,'_wp_attachment_metadata',true)) return;
        self::$attachments[$id]=[$file,get_current_blog_id()];
    }

    public static function threshold($threshold,$size,$file,$id){
        if (!isset(self::$attachments[$id])) return $threshold;
        $source=self::$attachments[$id];
        unset(self::$attachments[$id]);
        if (!is_numeric($threshold) || (int)$threshold<1 || !is_array($size) ||
            ($size['mime']??'')!=='image/jpeg' || max((int)($size[0]??0),(int)($size[1]??0))<=(int)$threshold ||
            $source!==[local_file($file,local_root()),get_current_blog_id()] ||
            !eligible(get_post($id)) || !can_webp() || !apply_filters('uma169_public_webp',true,$id)) return $threshold;
        // Coincidencia exacta con generate_filename('scaled') del editor de WordPress.
        $ext=pathinfo($source[0],PATHINFO_EXTENSION);
        $path=substr($source[0],0,-strlen($ext)-1).'-scaled.'.strtolower($ext);
        self::$copies[$path]=[(int)$id,get_current_blog_id()];
        return $threshold;
    }

    public static function format($formats,$filename,$mime){
        if (!self::$copies || $mime!=='image/jpeg' || !is_array($formats) ||
            array_key_exists('image/jpeg',$formats) || !is_string($filename)) return $formats;
        $path=wp_normalize_path($filename);
        $match=self::$copies[$path]??null;
        if (!$match || $match[1]!==get_current_blog_id()) return $formats;
        $target=preg_replace('/\.jpe?g$/iD','.webp',$path);
        if (!$target || $target===$path || file_exists($target) || is_link($target) ||
            !eligible(get_post($match[0]))) return $formats;
        $formats['image/jpeg']='image/webp';
        return $formats;
    }

    public static function finish($metadata,$id){
        unset(self::$attachments[$id]);
        foreach(self::$copies as $path=>$record)
            if ($record===[(int)$id,get_current_blog_id()]) unset(self::$copies[$path]);
        return $metadata;
    }
}

add_filter('wp_handle_upload',[Uploads::class,'accepted'],99,2);
add_action('add_attachment',[Uploads::class,'attached'],20,1);
add_filter('big_image_size_threshold',[Uploads::class,'threshold'],99,4);
add_filter('image_editor_output_format',[Uploads::class,'format'],99,3);
add_filter('wp_generate_attachment_metadata',[Uploads::class,'finish'],99,2);

function database_size(){
    global $wpdb;
    if ((defined('DB_ENGINE') && DB_ENGINE==='sqlite') || empty($wpdb->is_mysql)) return null;
    $tables=[$wpdb->posts,$wpdb->postmeta,$wpdb->options,$wpdb->comments,$wpdb->commentmeta];
    $old=$wpdb->suppress_errors(true);
    try {
        $value=$wpdb->get_var($wpdb->prepare(
            'SELECT SUM(data_length + index_length) FROM information_schema.tables
             WHERE table_schema=DATABASE() AND table_name IN (%s,%s,%s,%s,%s) HAVING COUNT(*)=5',$tables));
        return is_numeric($value) && $value>=0 ? (float)$value : null;
    } finally { $wpdb->suppress_errors($old); }
}

// Solo recuentos de la biblioteca. Leer ficheros exclusivamente si ya constan
// como portada o galería de un anuncio público. Nunca almacenar rutas o huellas.
function sample($root){
    global $wpdb;
    $rows=$wpdb->get_results($wpdb->prepare(
        "SELECT ID,post_mime_type FROM {$wpdb->posts} WHERE post_type='attachment'
         AND post_status IN ('inherit','private','publish') ORDER BY post_date DESC, ID DESC LIMIT %d",SAMPLE),ARRAY_A);
    if (!is_array($rows) || !empty($wpdb->last_error)) return null;
    $out=['photos'=>0,'videos'=>0,'documents'=>0,'others'=>0,'measured'=>0,'bytes'=>0,'hashed'=>0,'duplicates'=>0,'shared'=>0];
    $seen=[];$hashes=[];$budget=HASH_BUDGET;$examined=0;
    foreach (array_slice($rows,0,SAMPLE) as $row) {
        $major=explode('/',(string)$row['post_mime_type'],2)[0];
        $out[['image'=>'photos','video'=>'videos','application'=>'documents','text'=>'documents'][$major]??'others']++;
        if (!$root || $major!=='image' || ++$examined>FILE_LIMIT) continue;
        $id=(int)$row['ID']; $attachment=get_post($id);
        if (!eligible($attachment) || !gallery($id,(int)$attachment->post_parent)) continue;
        $file=local_file(get_attached_file($id,true),$root);
        if (!$file) continue;
        if (isset($seen[$file])) { ++$out['shared']; continue; }
        $bytes=@filesize($file);
        if (!$bytes) continue;
        $seen[$file]=true;
        $out['bytes']+=$bytes;
        ++$out['measured'];
        if ($bytes>$budget || !function_exists('hash_file')) continue;
        $budget-=$bytes;
        $hash=@hash_file('sha256',$file);
        if (!$hash) continue;
        ++$out['hashed'];
        if (isset($hashes[$hash])) ++$out['duplicates'];
        $hashes[$hash]=true;
    }
    return $out;
}

function volume($root){
    if (!$root || !function_exists('disk_free_space') || !function_exists('disk_total_space')) return null;
    $free=@disk_free_space($root); $total=@disk_total_space($root);
    if (!is_numeric($free) || !is_numeric($total) || $free<0 || $total<=0 || $free>$total) return null;
    return [$free,$total];
}

function bytes($n){
    return is_numeric($n) && $n>=0 ? size_format($n,1) : 'Sin medición';
}

function panel(){
    if (!is_admin() || !current_user_can('manage_options')) return;
    $screen=get_current_screen();
    if (!$screen || $screen->id!=='appearance_page_uma-centro') return;
    try {
        $root=local_root();
        $items=sample($root);
        $disk=volume($root);
        $db=database_size();
        $network=is_multisite();
        $quota=($network && !get_site_option('upload_space_check_disabled')) ? get_space_allowed() : null;
        // En multisitio, wp_max_upload_size puede recorrer toda la biblioteca.
        $cap=$network ? min(wp_convert_hr_to_bytes(ini_get('upload_max_filesize')),wp_convert_hr_to_bytes(ini_get('post_max_size'))) : wp_max_upload_size();
        $usesCache=wp_using_ext_object_cache();
        $webp=can_webp();
    } catch (\Throwable $error) {
        echo '<div class="wrap"><p>No se pudo medir el almacenamiento local. Revisa la salud del sitio.</p></div>';
        return;
    }
    echo '<div class="wrap" id="uma-almacen"><h2>Almacenamiento y archivos</h2>';
    if ($disk && $disk[0] < $disk[1]*0.1)
        echo '<p class="notice notice-warning inline">Queda menos del 10 % del volumen. Comprueba la cuota del alojamiento antes de subir archivos grandes.</p>';
    $metrics=[
        'Volumen del servidor'=>$disk?bytes($disk[0]).' libres de '.bytes($disk[1]):'Sin medición',
        'Cuota de WordPress en red'=>is_numeric($quota) && $quota>=0 ? bytes($quota*MB_IN_BYTES):'Sin cuota verificable',
        $network?'Máximo PHP por petición':'Límite de subida de WordPress'=>bytes($cap),
        'Datos e índices de cinco tablas básicas'=>bytes($db),
        'Caché de objetos externa'=>$usesCache?'Detectada':'No detectada',
        'Editor WebP local'=>$webp?'Compatible con copias escaladas':'Se conserva el formato de WordPress',
    ];
    echo '<table class="widefat striped"><tbody>';
    foreach ($metrics as $label=>$value)
        echo '<tr><th scope="row">'.esc_html($label).'</th><td>'.esc_html($value).'</td></tr>';
    echo '</tbody></table><p>El volumen puede ser compartido. Confirma la cuota de Hostinger, los temporales y la caché de disco en el alojamiento. El cálculo de base de datos incluye entradas, opciones, comentarios y metadatos de entradas y comentarios.</p>';
    if (is_array($items)) {
        echo '<h3>Muestra de la biblioteca</h3><p>Hasta '.SAMPLE.' adjuntos recientes · '.$items['photos'].' imágenes · '.$items['videos'].' vídeos · '.$items['documents'].' documentos y otros archivos de aplicación · '.$items['others'].' de otros tipos.</p>';
        echo '<p>De las primeras '.FILE_LIMIT.' imágenes se midieron '.$items['measured'].' archivos de galerías y portadas de anuncios públicos, con '.esc_html(bytes($items['bytes'])).' en total, sin contar miniaturas.</p>';
        echo '<p>Se compararon '.$items['hashed'].' imágenes con un máximo de 8 MiB leídos. Coincidencias de contenido en archivos distintos · '.$items['duplicates'].'. Referencias compartidas · '.$items['shared'].'.</p>';
    } else echo '<p>Muestra de adjuntos no disponible.</p>';
    echo '<details><summary>Optimización y privacidad</summary><p>WordPress conserva los originales y genera las miniaturas. Cuando el editor admite WebP, la copia reducida de un JPEG nuevo y grande de un anuncio publicado puede utilizar este formato.</p>';
    echo '<p>Guarda documentos de identidad, verificación, informes privados y archivos de soporte en un servicio con acceso restringido. La biblioteca pública y GitHub no son adecuados para esos documentos. No se trasladan archivos ni se contratan servicios. Las cuotas de Firebase y GitHub se consultan en sus consolas.</p></details></div>';
}
add_action('appearance_page_uma-centro',__NAMESPACE__.'\\panel',30);
