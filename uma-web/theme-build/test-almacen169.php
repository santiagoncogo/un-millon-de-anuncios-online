<?php
// Sin ficheros reales, credenciales, HTTP ni cambios de estado persistentes.
namespace UMA\Almacen169 {
    function realpath($file){return $GLOBALS['redirect'][$file]??$file;}
    function is_dir($file){return $file==='/medios';}
    function is_link($file){return !empty($GLOBALS['links'][$file]);}
    function is_file($file){return isset($GLOBALS['files'][$file]);}
    function file_exists($file){return is_file($file);}
    function is_readable($file){return is_file($file);}
    function filesize($file){return $GLOBALS['files'][$file];}
    function hash_file($algo,$file){
        $GLOBALS['read'][]=$file;
        return $algo==='sha256' ? hash($algo,(string)filesize($file)) : false;
    }
    function disk_free_space($path){return $GLOBALS['space'][0];}
    function disk_total_space($path){return $GLOBALS['space'][1];}
}
namespace {
    use UMA\Almacen169 as Storage;
    use UMA\Almacen169\Uploads;
    if (PHP_SAPI!=='cli' || defined('ABSPATH')) exit(2);
    define('ABSPATH',__DIR__.'/');
    define('ARRAY_A','ARRAY_A');
    define('MB_IN_BYTES',1048576);
    $n=0;$site=7;$screen='appearance_page_uma-centro';$admin=true;$dashboard=true;
    $postable=$canEdit=$canUpload=$canWebp=$canJpeg=$allowed=$visible=$listing=true;$expired=false;
    $files=[];$paths=[];$rows=[];$meta=[];$read=[];$links=[];$hooks=[];$redirect=[];
    $space=[900,1000];$isNetwork=false;$root='/medios';
    function verify($value,$note){if(!$value)throw new RuntimeException($note);++$GLOBALS['n'];}
    function add_action($hook,$callback,$priority=10,$args=1){$GLOBALS['hooks'][$hook]=[$callback,$priority,$args];}
    function add_filter(...$args){add_action(...$args);}
    function apply_filters($filter,$value,$id){return $filter==='uma169_public_webp'?$GLOBALS['allowed']:$value;}
    function wp_get_upload_dir(){return ['basedir'=>$GLOBALS['root'],'error'=>false];}
    function wp_normalize_path($path){return str_replace('\\','/',$path);}
    function wp_image_editor_supports($args){return $GLOBALS[$args['mime_type']==='image/webp'?'canWebp':'canJpeg'];}
    function uma156_listing($id){return $GLOBALS['listing'];}
    function uma156_expired($id){return $GLOBALS['expired'];}
    function wp_max_upload_size(){return 512*MB_IN_BYTES;}
    function is_multisite(){return $GLOBALS['isNetwork'];}
    function get_site_option($key){return false;}
    function get_space_allowed(){return 50;}
    function wp_convert_hr_to_bytes($value){return 8*MB_IN_BYTES;}
    function size_format($bytes,$precision){return (string)$bytes.' B';}
    function wp_using_ext_object_cache(){return false;}
    function esc_html($txt){return htmlspecialchars((string)$txt,ENT_QUOTES,'UTF-8');}
    function get_current_screen(){return (object)['id'=>$GLOBALS['screen']];}
    function get_current_blog_id(){return $GLOBALS['site'];}
    function get_current_user_id(){return 66;}
    function current_user_can($cap,$id=0){
        if($cap==='manage_options')return $GLOBALS['admin'];
        if($cap==='edit_post')return $GLOBALS[$id===1?'postable':'canEdit'];
        return $cap==='upload_files' && $GLOBALS['canUpload'];
    }
    function is_admin(){return $GLOBALS['dashboard'];}
    function get_post_thumbnail_id($id){return 2;}
    function get_post_meta($id,$key,$single){return $GLOBALS['meta'][$id][$key]??'';}
    function get_attached_file($id,$unfiltered){return $GLOBALS['paths'][$id]??null;}
    function get_post($id){return $GLOBALS['rows'][$id]??null;}
    function is_post_publicly_viewable($post){return $GLOBALS['visible'];}
    function attachment($id,$extra=[]){
        return (object)($extra+['ID'=>$id,'post_type'=>'attachment','post_parent'=>1,'post_password'=>'',
            'post_mime_type'=>'image/jpeg','post_status'=>'inherit','post_author'=>66]);
    }
    function display_panel(){ob_start();Storage\panel();return ob_get_clean();}
    $wpdb=new class{
        public $posts='qa_posts',$postmeta='qa_postmeta',$options='qa_options',$comments='qa_comments',
            $commentmeta='qa_commentmeta',$is_mysql=true,$last_error='',$queryCount=0,$rows=[],$suppress=false,$dbsize=222;
        function prepare($query,...$values){$this->queryCount++;return $query;}
        function get_results($query,$format){return $this->rows;}
        function get_var($query){return $this->dbsize;}
        function suppress_errors($v){$old=$this->suppress;$this->suppress=$v;return $old;}
    };
    require __DIR__.'/uma-flutter-2027-theme/almacen169.php';
    verify(count($hooks)===6 && $hooks['big_image_size_threshold'][2]===4 && $hooks['image_editor_output_format'][2]===3,'Hooks de WP limitados');
    foreach (['admin','dashboard'] as $name){
        $GLOBALS[$name]=false;
        verify(display_panel()==='' && !$wpdb->queryCount,'Visitante sin auditoría '.$name);
        $GLOBALS[$name]=true;
    }
    $screen='upload';
    verify(display_panel()==='' && !$wpdb->queryCount,'Sin consultas fuera del centro');
    $screen='appearance_page_uma-centro';
    $rows[1]=(object)['ID'=>1,'post_type'=>'post','post_status'=>'publish','post_password'=>''];
    $meta[1]=['mv_is_marketplace'=>'1','mv_gallery_ids'=>[3,4,5,6,'7',8,9]];
    foreach([2,3,4,5,6,7,8,9,10] as $id){
        $rows[$id]=attachment($id);
        $paths[$id]='/medios/foto-'.$id.'.jpg';
        $files[$paths[$id]]=240;
        $wpdb->rows[]=['ID'=>$id,'post_mime_type'=>'image/jpeg'];
    }
    $files[$paths[4]]=10*MB_IN_BYTES;
    $paths[5]=$paths[3];
    $paths[6]='/privado/otra.jpg';
    $rows[7]->post_password='no';
    $links[$paths[8]]=true;
    $redirect[$paths[9]]='/privado/otro.jpg';
    foreach(['video/mp4','application/pdf','audio/mpeg'] as $type)$wpdb->rows[]=['ID'=>44,'post_mime_type'=>$type];
    $result=Storage\sample('/medios');
    verify($result===['photos'=>9,'videos'=>1,'documents'=>1,'others'=>1,'measured'=>3,'bytes'=>10*MB_IN_BYTES+480,
        'hashed'=>2,'duplicates'=>1,'shared'=>1],'Conteos, duplicados y referencias');
    verify($read===[$paths[2],$paths[3]],'Fuera de galería, referencias compartidas, enlaces, volumen y datos restringidos');
    foreach (['https://example.invalid','php://temp','/medios/../fuera.jpg',"x\0a",null,[]] as $file)verify(Storage\local_file($file,'/medios')==='','Ruta ajena');
    $root='https://invalid.example';verify(Storage\local_root()==='','Sin análisis de almacenamiento remoto');$root='/medios';
    verify(Storage\database_size()===222.0 && !$wpdb->suppress,'Tamaño y estado del gestor SQL');
    $wpdb->dbsize=null; verify(Storage\database_size()===null && !$wpdb->suppress,'Sin privilegio SQL');
    $wpdb->is_mysql=false; verify(Storage\database_size()===null,'Sin tablas de MySQL en SQLite');
    $wpdb->last_error='incidencia';
    verify(Storage\sample('/medios')===null,'No simular una biblioteca vacía');
    $wpdb->last_error='';
    $space=[false,0];verify(Storage\volume('/medios')===null,'Sin lectura de disco');
    $space=[1001,1000];verify(Storage\volume('/medios')===null,'Contadores incoherentes');
    $space=[0,1000];$isNetwork=true;
    $html=display_panel();
    verify(strpos($html,'Almacenamiento y archivos')!==false && strpos($html,'menos del 10 %')!==false &&
           strpos($html,(50*MB_IN_BYTES).' B')!==false,'Aviso de espacio y cuota de red');
    verify(!preg_match('~(/medios|/privado|foto-|<form|https?:|[a-f0-9]{64})~',$html),'Sin rutas, proveedores externos, huellas ni formularios');
    $space=[100,1000];$isNetwork=false;
    verify(strpos(display_panel(),'menos del 10 %')===false,'Umbral de espacio');
    $upload=['file'=>$paths[2],'type'=>'image/jpeg'];
    $size=[4100,2800,'mime'=>'image/jpeg'];
    $copy='/medios/foto-2-scaled.jpg';
    $target='/medios/foto-2-scaled.webp';
    $mapping=['image/heif'=>'image/jpeg'];
    function format_qa(){return Uploads::format($GLOBALS['mapping'],$GLOBALS['copy'],'image/jpeg');}
    function accept_qa($context='upload'){
        global $upload;
        if(Uploads::accepted($upload,$context)!==$upload)throw new RuntimeException('Cambio de subida original');
        Uploads::attached(2);
    }
    function resize_qa($threshold=2560,$dims=null){
        global $size,$paths;
        if(Uploads::threshold($threshold,$dims??$size,$paths[2],2)!==$threshold)throw new RuntimeException('Umbral alterado');
    }
    function no_change_qa($case,$context='upload'){
        global $mapping;
        accept_qa($context);resize_qa();
        verify(format_qa()===$mapping,$case);
        Uploads::finish([],2);
    }
    resize_qa();verify(format_qa()===$mapping,'Adjunto preexistente');
    no_change_qa('Importación','sideload');
    foreach(['postable','canEdit','canUpload','canWebp','canJpeg','allowed','visible','listing','expired'] as $key){
        $GLOBALS[$key]=!$GLOBALS[$key];no_change_qa('Capacidad '.$key);$GLOBALS[$key]=!$GLOBALS[$key];
    }
    foreach(['mv_archived','mv_expired','mv_suspended','mv_requires_payment','mv_paid_request_pending'] as $key){
        $meta[1][$key]='1';no_change_qa('Marcas '.$key);unset($meta[1][$key]);
    }
    foreach(['post_status'=>'draft','post_type'=>'page','post_password'=>'protegido'] as $key=>$v){
        $old=$rows[1]->$key;$rows[1]->$key=$v;no_change_qa('Anuncio '.$key);$rows[1]->$key=$old;
    }
    foreach(['post_status'=>'private','post_mime_type'=>'image/png','post_author'=>73,'post_password'=>'protegido','post_parent'=>0] as $key=>$v){
        $old=$rows[2]->$key;$rows[2]->$key=$v;no_change_qa('Adjunto '.$key);$rows[2]->$key=$old;
    }
    $meta[2]['_wp_attachment_metadata']=['sizes'=>[]];no_change_qa('No regenerar');unset($meta[2]);
    $files[$target]=110;no_change_qa('Conservar variante existente');unset($files[$target]);
    $links[$target]=true;no_change_qa('No seguir enlace de destino');unset($links[$target]);
    accept_qa();resize_qa(false);verify(format_qa()===$mapping,'Respeta desactivación del escalado');
    accept_qa();resize_qa(2560,[2000,1900,'mime'=>'image/jpeg']);verify(format_qa()===$mapping,'Imagen pequeña');
    accept_qa();resize_qa(2560,[5000,4100,'mime'=>'image/png']);verify(format_qa()===$mapping,'Datos de otro tipo');
    accept_qa();resize_qa();
    verify(format_qa()===$mapping+['image/jpeg'=>'image/webp'],'WebP solo en copia escalada del adjunto nuevo');
    $site=8;verify(format_qa()===$mapping,'Sitios separados');$site=7;
    verify(Uploads::format(['image/jpeg'=>'image/avif'],$copy,'image/jpeg')===['image/jpeg'=>'image/avif'],'Conservar el formato de otro plugin');
    foreach([$paths[2],null,'/medios/foto-3-scaled.jpg','/medios/foto-2-640x480.jpg'] as $name)
        verify(Uploads::format($mapping,$name,'image/jpeg')===$mapping,'No tocar las otras rutas');
    $rows[1]->post_status='pending';verify(format_qa()===$mapping,'Retirada de publicación durante subida');$rows[1]->post_status='publish';
    verify(Uploads::finish(['sizes'=>[]],2)===['sizes'=>[]] && format_qa()===$mapping,'Sin efectos después de la creación');
    echo "Almacenamiento UMA · $n controles correctos\n";
}
