<?php
/** Centro de los módulos UMA y catálogo de instaladores verificados. */
namespace UMA\Centro168;
defined('ABSPATH') || exit;

const REPO = 'santiagoncogo/un-millon-de-anuncios-online';
const BRANCH = 'uma2027/centro-unificado-20261231';
const PLATFORMS = ['android'=>'Android.apk', 'windows'=>'Setup-x64.exe'];
function modules($plugins, $active) {
    $rows=[];
    foreach ($plugins as $file=>$details) {
        if (!preg_match('~^(?:uma[-_][a-z0-9._-]+|un-millon-de-anuncios-transporte)(?:/|\.php$)~iD',$file)) continue;
        $rows[]=[
            'file'=>$file, 'name'=>wp_strip_all_tags($details['Name']??$file),
            'version'=>(string)($details['Version']??''), 'active'=>in_array($file,$active,true),
        ];
    }
    usort($rows, static fn($a,$b)=>strnatcasecmp($a['name'],$b['name']));
    return $rows;
}
function shape($a,$keys) {
    return is_array($a) && count($keys)===count($a) && !array_diff($keys,array_keys($a));
}
function valid_hash($h) {
    return is_string($h) && preg_match('/^[a-f0-9]{64}$/D',$h);
}
function trusted($list) {
    if (!shape($list,['schema','android','windows']) || $list['schema']!==1) return false;
    foreach (PLATFORMS as $p=>$ignored) {
        if (!is_array($list[$p]) || array_values($list[$p])!==$list[$p]) return false;
        foreach ($list[$p] as $hash) if (!valid_hash($hash)) return false;
        if (count(array_unique($list[$p]))!==count($list[$p])) return false;
    }
    return true;
}
function valid($m,$pins) {
    if (!trusted($pins) || !shape($m,['schema','releases']) || $m['schema']!==1 ||
        !is_array($m['releases']) || array_values($m['releases'])!==$m['releases'] || count($m['releases'])>2) return false;
    $seen=[];
    foreach ($m['releases'] as $r) {
        if (!shape($r,['platform','version','status','url','sha256','signer','code','date','notes','size'])) return false;
        foreach (['platform','version','status','url','sha256','signer','date','notes'] as $key) if (!is_string($r[$key])) return false;
        $p=$r['platform'];$v=$r['version'];
        if (!isset(PLATFORMS[$p]) || isset($seen[$p]) || $r['status']!=='published' ||
            !preg_match('/^(?:0|[1-9][0-9]{0,5})(?:\.(?:0|[1-9][0-9]{0,5})){2}$/D',$v) ||
            !is_int($r['code']) || $r['code']<1 || $r['code']>2147483647 ||
            !is_int($r['size']) || $r['size']<1 || $r['size']>536870912 ||
            !preg_match('/^\d{4}-\d\d-\d\d$/D',$r['date']) ||
            !checkdate((int)substr($r['date'],5,2),(int)substr($r['date'],8,2),(int)substr($r['date'],0,4)) ||
            !$r['notes'] || trim($r['notes'])!==$r['notes'] || !preg_match('/^[^<>\p{C}]{1,400}$/uD',$r['notes']) ||
            !valid_hash($r['sha256']) || !valid_hash($r['signer']) || !in_array($r['signer'],$pins[$p],true) ||
            $r['url']!=='https://github.com/'.REPO.'/releases/download/v'.$v.'/UMA-'.$v.'-'.PLATFORMS[$p]) return false;
        $seen[$p]=true;
    }
    return true;
}
function crosscheck($r,$release) {
    if (!is_array($release) || ($release['tag_name']??null)!=='v'.$r['version'] ||
        ($release['draft']??null)!==false || ($release['prerelease']??null)!==false ||
        !is_array($release['assets']??null) || !is_string($release['published_at']??null) ||
        !preg_match('/^'.preg_quote($r['date'],'/').'T(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\dZ$/D',$release['published_at'])) return false;
    $hits=0;$aliases=0;
    $alias='Un-Millon-de-Anuncios-'.($r['platform']==='android'?'Android.apk':'Windows.exe');
    foreach ($release['assets'] as $a) {
        if (!is_array($a))continue;
        $name=$a['name']??null;
        if($name===$alias){
            ++$aliases;
            if($aliases>1||($a['state']??null)!=='uploaded'||($a['size']??null)!==$r['size']||
               ($a['browser_download_url']??null)!==dirname($r['url']).'/'.$alias||
               ($a['digest']??null)!=='sha256:'.$r['sha256'])return false;
            continue;
        }
        if ($name!==basename($r['url'])) continue;
        if (($a['state']??null)!=='uploaded' || ($a['size']??null)!==$r['size'] ||
            ($a['browser_download_url']??null)!==$r['url'] || ($a['digest']??null)!=='sha256:'.$r['sha256']) return false;
        $hits++;
    }
    return $hits===1;
}
function read_json($url,$limit) {
    $response=wp_safe_remote_get($url,['timeout'=>4,'redirection'=>0,'sslverify'=>true,
        'headers'=>['Accept'=>'application/json','User-Agent'=>'UMA-Centro/176'],
        'limit_response_size'=>$limit+1,'cookies'=>[]]);
    if (is_wp_error($response) || wp_remote_retrieve_response_code($response)!==200) return null;
    $body=wp_remote_retrieve_body($response);
    return strlen($body)<=$limit?json_decode($body,true,18):null;
}
function cache_key($pins) {
    return 'uma176_dl_'.substr(hash('sha256',BRANCH.json_encode($pins)),0,22);
}
function catalog($pins) {
    if (!trusted($pins)) return null;
    if (!$pins['android'] && !$pins['windows']) return ['schema'=>1,'releases'=>[]];
    $key=cache_key($pins);
    $cached=get_transient($key);
    if ($cached==='offline') return null;
    if (valid($cached,$pins)) return $cached;
    if (get_transient($key.'_loading')) return null;
    set_transient($key.'_loading',1,20);
    try {
        $m=read_json('https://raw.githubusercontent.com/'.REPO.'/'.BRANCH.'/distribucion/descargas.json',16384);
        if (valid($m,$pins)) {
            $ok=true;$byTag=[];
            foreach ($m['releases'] as $r) {
                $version=$r['version'];
                $release=$byTag[$version]??=read_json('https://api.github.com/repos/'.REPO.'/releases/tags/v'.$version,1048576);
                if (!crosscheck($r,$release)) { $ok=false; break; }
            }
            if ($ok) { set_transient($key,$m,300); return $m; }
        }
        set_transient($key,'offline',90);
        return null;
    } finally { delete_transient($key.'_loading'); }
}
function pins(){
    $file=__DIR__.'/firmantes.json';
    if (!is_readable($file) || filesize($file)>8192) return null;
    return json_decode((string)file_get_contents($file),true,5);
}
// The switch can only remove public offers. It cannot add links, signers or permissions.
const HOLD_OPTION='uma172_direct_holds';
function holds(){
    $state=get_option(HOLD_OPTION,[]);
    if(!is_array($state))return array_keys(PLATFORMS);
    return array_keys(array_filter(array_intersect_key($state,PLATFORMS),static fn($v)=>$v!==false));
}
function visible_releases($rows){
    $hold=holds();
    if(!$hold)return $rows;
    return array_values(array_filter($rows,static fn($r)=>!in_array($r['platform'],$hold,true)));
}
function visible_versions($rows){
    // A mixed manifest may include news, Play or a private product in its own session.
    // Reconcile only public direct installers, using the same pins and tie rules as Descargas.
    $issues=[];$hold=holds();$result=[];
    $selected=\UMA\Descargas171\select_files($rows,'uma',$issues);
    $team=null;
    foreach($rows as $r){
        if(is_array($r)&&(($r['app']??null)==='studio'||($r['package']??null)==='online.uma.studio'||($r['availability']??null)==='private')){
            $team??=(bool)\UMA\Descargas171\authorized();
            if(!$team)continue;
        }
        if(!is_array($r)||($r['app']??null)!=='uma'||($r['channel']??null)!=='direct'){
            $result[]=$r;
            continue;
        }
        $platform=$r['platform']??null;
        if(!is_string($platform)||in_array($platform,$hold,true)||($selected[$platform]??null)!==$r)continue;
        $result[]=$r;
        unset($selected[$platform]);
    }
    return $result;
}
// Filter before REST projections can remove the channel or access fields.
function filter_versions($response,$server,$request){
    if(!($response instanceof \WP_REST_Response)||$response->get_status()!==200||
       rtrim((string)$request->get_route(),'/')!=='/uma-centro/v1/versiones')return $response;
    $data=$response->get_data();
    if(is_array($data)&&($data['schema']??null)===1&&is_array($data['releases']??null)){
        $data['releases']=visible_versions($data['releases']);
        $response->set_data($data);
        $response->header('Cache-Control','private, no-store');
    }
    return $response;
}
add_filter('rest_post_dispatch',__NAMESPACE__.'\\filter_versions',1,3);

// Only explicit manager commands write this bounded journal. It is never a source of offers.
const AUDIT_OPTION='uma173_distribution_checks';
const AUDIT_STATUS=[
    'paused'=>'Descarga en pausa',
    'missing_pin'=>'Falta autorizar un firmante',
    'unreachable'=>'No se pudo verificar el catálogo',
    'rejected'=>'El portal ha rechazado el instalador',
    'missing'=>'Sin publicación directa',
    'different'=>'Hay diferencias entre el portal y el catálogo',
    'verified'=>'Coinciden los metadatos del portal y del catálogo',
];
const AUDIT_EVENTS=['refresh'=>'Consulta','pause'=>'Pausa','resume'=>'Reanudación'];
function compare_offer($channel,$pins,$held,$catalog,$data,$errors){
    if(in_array($channel,$held,true))return ['state'=>'paused'];
    if(!trusted($pins)||empty($pins[$channel]))return ['state'=>'missing_pin'];
    if(!valid($catalog,$pins))return ['state'=>'unreachable'];
    if(!empty($errors['uma'][$channel]))return ['state'=>'rejected'];
    $row=array_column($catalog['releases'],null,'platform')[$channel]??null;
    $file=$data['uma'][$channel]??null;
    if(!$row&&!$file)return ['state'=>'missing'];
    foreach(['version','code','size','url','sha256','signer','date'] as $field){
        if(!$row||!$file||($file[$field]??null)!==$row[$field])return ['state'=>'different'];
    }
    return ['state'=>'verified','version'=>$row['version'],'code'=>$row['code'],
        'sha256'=>$row['sha256'],'bytes'=>$row['size']];
}

function journal(){
    $history=get_option(AUDIT_OPTION,[]);
    return is_array($history)?array_slice($history,0,24):[];
}
function record_check($op,$platform){
    if(!current_user_can('manage_options')||!isset(AUDIT_EVENTS[$op]))return;
    $pins=pins();
    $catalog=catalog($pins);
    [$data,,$errors]=\UMA\Descargas171\catalog(false,'es');
    $entry=['event'=>$op,'time'=>time(),'channels'=>[]];
    foreach(PLATFORMS as $channel=>$suffix){
        if($op!=='refresh'&&$channel!==$platform)continue;
        $entry['channels'][$channel]=compare_offer($channel,$pins,holds(),$catalog,$data,$errors);
    }
    if(!$entry['channels'])return;
    $history=journal();
    array_unshift($history,$entry);
    update_option(AUDIT_OPTION,array_slice($history,0,24),false);
}
function audit_panel(){
    if(!current_user_can('manage_options'))return;
    $events=journal();
    echo '<details style="margin-block:12px"><summary><strong>Historial de comprobaciones por canal</strong></summary>';
    echo '<p>Se conservan las últimas 24 acciones de gestión. «Volver a consultar el catálogo» registra ambos canales. La coincidencia comprueba los metadatos publicados. Verifica por separado la firma y el archivo descargado.</p>';
    foreach(['android'=>'Android · APK','windows'=>'Windows x64 · EXE'] as $key=>$label){
        echo '<h3>'.esc_html($label).'</h3>';
        $rows='';$last=false;
        foreach($events as $event){
            $entry=$event['channels'][$key]??null;
            $state=$entry['state']??null;
            $action=$event['event']??null;
            $stamp=$event['time']??null;
            if(!is_string($state)||!isset(AUDIT_STATUS[$state])||!is_string($action)||
                !isset(AUDIT_EVENTS[$action])||!is_int($stamp)||$stamp<=0)continue;
            $details='';
            if($state==='verified'){
                if(!is_string($entry['version']??null)||!preg_match('/^\d{1,6}(?:\.\d{1,6}){2}$/D',$entry['version'])||
                    !is_int($entry['code']??null)||$entry['code']<1||!valid_hash($entry['sha256']??null)||
                    !is_int($entry['bytes']??null)||$entry['bytes']<1)continue;
                $title=$entry['version'].' ('.$entry['code'].')';
                if(!$last){
                    echo '<p>Última coincidencia registrada · <strong>'.esc_html($title).'</strong> · '.esc_html(gmdate('Y-m-d H:i:s',$stamp)).' UTC</p>';
                    $last=true;
                }
                $details='<details><summary>'.esc_html($title).' · '.esc_html(number_format_i18n($entry['bytes'],0)).' B</summary><code style="overflow-wrap:anywhere">'.esc_html($entry['sha256']).'</code></details>';
            }
            $rows.='<tr><td>'.esc_html(gmdate('Y-m-d H:i:s',$stamp)).'</td><td>'.esc_html(AUDIT_EVENTS[$action]).'</td><td>'.esc_html(AUDIT_STATUS[$state]).$details.'</td></tr>';
        }
        if($rows==='')echo '<p>Aún no hay comprobaciones registradas.</p>';
        else echo '<table class="widefat striped"><thead><tr><th>Fecha UTC</th><th>Acción</th><th>Resultado</th></tr></thead><tbody>'.$rows.'</tbody></table>';
    }
    echo '<p>Las versiones del historial son referencias. Reanudar vuelve a consultar el catálogo vigente y conserva los controles de confianza.</p></details>';
}

function manage_downloads(){
    if(!current_user_can('manage_options')||($_SERVER['REQUEST_METHOD']??'')!=='POST'){
        wp_die('Acceso restringido.','',['response'=>403]);return;
    }
    check_admin_referer('uma172_distribution');
    $op=$_POST['operation']??null;
    $platform=$_POST['platform']??null;
    if(in_array($op,['pause','resume'],true)&&is_string($platform)&&isset(PLATFORMS[$platform])){
        $state=array_fill_keys(holds(),true);
        if($op==='pause')$state[$platform]=true;
        else unset($state[$platform]);
        update_option(HOLD_OPTION,$state,false);
        if(in_array($platform,holds(),true)!==($op==='pause')){
            wp_die('No se pudo guardar el estado del canal.','',['response'=>500]);return;
        }
    }elseif($op!=='refresh'){
        wp_die('Operación desconocida.','',['response'=>400]);return;
    }
    // Discard positive and negative results. Never clear another request's in-flight lock.
    $p=pins();
    if(trusted($p))delete_transient(cache_key($p));
    record_check($op,$platform);
    wp_safe_redirect(admin_url('themes.php?page=uma-centro#uma-distribution'),303);
    exit;
}
add_action('admin_post_uma172_distribution',__NAMESPACE__.'\\manage_downloads');

function distribution_button($op,$label,$platform=''){
    echo '<form method="post" action="'.esc_url(admin_url('admin-post.php')).'" style="display:inline-block;margin:5px">';
    echo '<input type="hidden" name="_wpnonce" value="'.esc_attr(wp_create_nonce('uma172_distribution')).'">';
    echo '<input type="hidden" name="action" value="uma172_distribution">';
    echo '<input type="hidden" name="operation" value="'.esc_attr($op).'">';
    if($platform!=='')echo '<input type="hidden" name="platform" value="'.esc_attr($platform).'">';
    echo '<button class="button" type="submit">'.esc_html($label).'</button></form>';
}

function downloads(){
    $m=catalog(pins());
    if($m!==null)$m['releases']=visible_releases($m['releases']);
    return new \WP_REST_Response($m??['schema'=>1,'releases'=>[]],$m===null?503:200,
        ['Cache-Control'=>'no-store','X-Content-Type-Options'=>'nosniff']);
}
add_action('rest_api_init',static function(){
    register_rest_route('uma-centro/v1','/descargas',[
        'methods'=>'GET','permission_callback'=>'__return_true','callback'=>__NAMESPACE__.'\\downloads']);
});
/** This view shares the public selection logic with the download page. Never request a staff manifest. */
function distribution_panel(){
    if(!current_user_can('manage_options')||!function_exists('UMA\Descargas171\catalog'))return;
    [$data,$flags,$errors]=\UMA\Descargas171\catalog(false,'es');
    $web=function_exists('UMA\Conexion171\identity')?\UMA\Conexion171\identity():[];
    $play=match($flags['play']??''){
        'production'=>'Producción', 'closed'=>'Prueba cerrada', 'open'=>'Prueba abierta',
        default=>'Sin canal anunciado'
    };
    $days=$flags['days']??null;
    if(!is_int($days)||$days<1||$days>365)$days=7;
    $hold=holds();
    $signatures=pins();
    $update=catalog($signatures);
    echo '<h2 id="uma-distribution">Descargas y actualizaciones</h2>';
    echo '<p>El catálogo público indica qué se ofrece en Descargas. La aprobación de Google Play y la instalación en cada dispositivo se comprueban por separado.</p>';
    echo '<table class="widefat striped"><thead><tr><th>Canal</th><th>Estado público</th><th>Comprobar</th></tr></thead><tbody>';
    $rows=['android'=>'Android · APK','windows'=>'Windows x64 · EXE','play'=>'Google Play','web'=>'Web'];
    foreach($rows as $key=>$label){
        $platform=$key==='play'?'android':$key;
        $file=$data['uma'][$key]??null;
        $state='Sin instalador publicado';
        if($key==='play'){
            $state=$play;
            if(in_array($flags['play']??'',['closed','open'],true)){
                $state.=($flags['join']??false)===true?' · Participación habilitada':' · Participación desactivada';
            }
        }elseif($key==='web'){
            $state=$web?$web['version'].' ('.$web['build'].') · Tema '.$web['theme']:'Versión del sitio sin confirmar';
        }elseif(in_array($key,$hold,true)){
            $state='Descarga directa en pausa';
        }elseif(!empty($errors['uma'][$key])){
            $state='No se pudo verificar el instalador';
        }elseif($file){
            $state=$file['version'].' ('.$file['code'].') · '.$file['date'].' · '.number_format_i18n($file['size']/1048576,2).' MiB';
        }
        $href=add_query_arg(['app'=>'uma','platform'=>$platform,'mv_lang'=>'es'],home_url('/descargas/'));
        echo '<tr><th scope="row">'.esc_html($label).'</th><td>'.esc_html($state);
        if($file)echo '<details><summary>SHA-256</summary><code style="overflow-wrap:anywhere">'.esc_html($file['sha256']).'</code></details>';
        if(isset(PLATFORMS[$key])&&!in_array($key,$hold,true)){
            $check=compare_offer($key,$signatures,$hold,$update,$data,$errors);
            $description=match($check['state']){
                'different'=>'Revisar antes de anunciar. La página y el catálogo de actualizaciones difieren.',
                'verified'=>'La oferta coincide con el catálogo de actualizaciones.',
                default=>AUDIT_STATUS[$check['state']],
            };
            echo '<br><small>'.esc_html($description).'</small>';
        }
        echo '</td><td><a href="'.esc_url($href).'">Ver en Descargas</a>';
        if(isset(PLATFORMS[$key])){
            $held=in_array($key,$hold,true);
            distribution_button($held?'resume':'pause',($held?'Reanudar ':'Pausar ').$label,$key);
        }
        echo '</td></tr>';
    }
    echo '</tbody></table>';
    distribution_button('refresh','Volver a consultar el catálogo');
    audit_panel();
    echo '<p>La pausa oculta el instalador en Descargas y en las consultas de actualización de UMA. Los enlaces anteriores de GitHub siguen activos. Google Play y Studio conservan sus canales.</p>';
    if(in_array($flags['play']??'',['closed','open'],true)&&($flags['join']??false)===true)
        echo '<p>Si un visitante elige «Más tarde», la invitación se aplaza '.(int)$days.($days===1?' día.':' días.').'</p>';
}

function admin_page(){
    if (!current_user_can('manage_options')) return;
    if(($_GET['fotos']??null)==='1'&&function_exists('UMA\Fotos174\page')){
        \UMA\Fotos174\page();return;
    }
    require_once ABSPATH.'wp-admin/includes/plugin.php';
    $plugins=get_plugins();
    $rows=modules($plugins,array_filter(array_keys($plugins),'is_plugin_active'));
    $total=count($rows);$enabled=count(array_filter($rows,static fn($r)=>$r['active']));
    $status=isset($_GET['grupo'])&&is_string($_GET['grupo'])?sanitize_key(wp_unslash($_GET['grupo'])):'todos';
    $p=pins();
    $checks=[
      'Interfaz y archivos del tema'=>function_exists('uma158_theme_ready')&&uma158_theme_ready(),
      'Portada y sincronización'=>function_exists('uma161_feed')&&function_exists('uma161_marker'),
      'Vinculación de transporte'=>function_exists('uma_windows_as_user')&&function_exists('uma_windows_bearer_permission')&&function_exists('uma156_transport_type')&&function_exists('uma153_response'),
      'Moderación de anuncios'=>has_filter('rest_endpoints','UMA\\Revision2027\\envolver')!==false,
      'Registro de avisos'=>function_exists('uma167_ready')&&uma167_ready(),
      'Lectura privada en este tema'=>function_exists('uma168_android_preview')&&function_exists('uma168_web_preview')&&function_exists('umawn_owned_device')&&function_exists('umawn_preview_signature'),
      'Buzón de SOL y Transporte'=>function_exists('uma235541_notice_table')&&function_exists('umawn_service_source_valid')&&function_exists('umawn_android_notice_id'),
      'Firmantes autorizados de Android'=>trusted($p)&&!empty($p['android']),
      'Firmantes autorizados de Windows'=>trusted($p)&&!empty($p['windows']),
    ];
    try {
        $routes=rest_get_server()->get_routes();
        foreach (['/uma-web-notifications/v1/android'=>'Registro de Android','/uma-live/v1/android-preview'=>'Vista previa de Android'] as $route=>$label) {
            $checks[$label]=false;
            foreach (($routes[$route]??[]) as $endpoint) {
                $methods=$endpoint['methods']??[];
                if ((is_array($methods)&&(!empty($methods['POST'])||in_array('POST',$methods,true))) || $methods==='POST') {
                    $checks[$label]=true;
                    break;
                }
            }
        }
    } catch (\Throwable $e) { $checks['Rutas de Android']=false; }
    if (function_exists('uma167_health')&&class_exists('UMA167_Studio',false)) {
        try {
            $health=uma167_health()->get_data();
            foreach (['public'=>'Avisos públicos','private'=>'Avisos privados','web'=>'Navegadores','studio_native'=>'Emisor de UMA Estudio','receipts'=>'Confirmación de entrega'] as $k=>$v)
                $checks[$v]=($health[$k]??false)===true;
            $checks['Última validación FCM']=($health['fcm']??'')==='validated';
        } catch (\Throwable $e) {$checks['Estado de entrega']=false;}
    }
    echo '<div class="wrap"><h1>Centro UMA</h1><p>'.(int)$total.' módulos · '.(int)$enabled.' activos · '.(int)($total-$enabled).' inactivos</p>';
    echo '<h2>Herramientas</h2><p>';
    foreach ([
        'themes.php?page=uma158-theme'=>'Vista del tema',
        'themes.php?page=uma-comercio'=>'Comercio UMA',
        'options-general.php?page=uma-flutter-home'=>'Aplicación',
        'options-general.php?page=uma-hybrid'=>'Portada y planes',
        'admin.php?page=moderacion-anuncios'=>'Moderación',
        'tools.php?page=uma-editorial'=>'Estado editorial UMA',
        'tools.php?page=uma-studio-push'=>'Firebase de Estudio',
        'tools.php?page=uma155-push-diagnostics'=>'Prueba de un teléfono',
        'tools.php?page=uma-revision-2027'=>'Revisión UMA',
        'tools.php?page=uma-diagnostico-moderacion'=>'Diagnóstico de anuncios',
        'tools.php?page=umawn-devices'=>'Avisos por dispositivo',
        'tools.php?page=uma167-delivery'=>'Entrega y Firebase',
    ] as $url=>$label) {
        $slug=explode('page=',$url)[1];
        $link=menu_page_url($slug,false);
        if (!$link)continue;
        echo '<a class="button" style="margin:0 5px 6px 0" href="'.esc_url($link).'">'.esc_html($label).'</a>';
    }
    echo '</p><p>La ficha de cada módulo conserva sus permisos y ajustes. Los avisos privados requieren la cuenta vinculada y autorización de ese dispositivo.</p>';
    if(function_exists('UMA\Fotos174\link')){
        echo '<h2>Fotos del carrusel</h2><p>'.(\UMA\Fotos174\strict_mode()?'Aprobación individual activa':'Visibilidad heredada del anuncio publicado').'</p>';
        echo '<p><a class="button button-primary" href="'.esc_url(\UMA\Fotos174\link()).'">Revisar fotos</a></p>';
    }
    if(function_exists('UMA\Permisos176\link')){
        echo '<h2>Moderación de anuncios</h2><p><a class="button" href="'.esc_url(\UMA\Permisos176\link()).'">Revisar anuncios y permisos</a></p>';
    }
    distribution_panel();
    echo '<h2>Estado de los servicios</h2><ul style="display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:8px">';
    foreach($checks as $label=>$ok) echo '<li style="background:white;border-left:4px solid '.($ok?'#078447':'#b35e0b').';padding:11px"><b>'.esc_html($label).'</b><br>'.($ok?'Disponible':'Revisar configuración').'</li>';
    echo '</ul><p>Los indicadores comprueban componentes y ajustes. Una recepción real requiere confirmación del dispositivo. Los instaladores directos requieren huellas públicas de firma aprobadas para UMA.</p>';
    echo '<details><summary><strong>Cómo configurar los avisos</strong></summary><ol>';
    echo '<li>Consulta los permisos de cada equipo en Avisos por dispositivo y el estado de la cola en Entrega y Firebase.</li>';
    echo '<li>En la campana de UMA elige Avisos en el navegador o Avisos en este teléfono. Habilita los avisos de cuenta solo en un dispositivo de confianza.</li>';
    echo '<li>En Windows abre la campana y activa Mostrar avisos de esta cuenta en Windows. Para mantener los avisos al cerrar la ventana, activa también el permiso de segundo plano. Al elegir Salir se detiene la recepción.</li>';
    echo '<li>El registro de Android debe admitir la cuenta vinculada. Una ruta disponible solo indica que el servidor admite solicitudes.</li>';
    echo '<li>UMA Estudio utiliza su propia configuración. Comprueba el emisor de Estudio antes de dar por válida la entrega en el móvil.</li></ol></details>';
    echo '<h2>Complementos propios</h2><p>';
    foreach(['todos'=>'Todos','activos'=>'Activos','inactivos'=>'Inactivos'] as $id=>$label)
        echo '<a class="button '.($status===$id?'button-primary':'').'" href="'.esc_url(admin_url('themes.php?page=uma-centro&grupo='.$id)).'">'.esc_html($label).'</a> ';
    echo '</p><table class="widefat striped"><thead><tr><th>Módulo</th><th>Versión</th><th>Estado</th><th>Acceso</th></tr></thead><tbody>';
    foreach($rows as $row){
        if(($status==='activos'&&!$row['active'])||($status==='inactivos'&&$row['active']))continue;
        echo '<tr><td>'.esc_html($row['name']).'</td><td>'.esc_html($row['version']).'</td><td>'.($row['active']?'Activo':'Inactivo').'</td><td>';
        if(current_user_can('activate_plugins'))echo '<a href="'.esc_url(add_query_arg('s',$row['name'],admin_url('plugins.php'))).'">Revisar</a>';
        echo '</td></tr>';
    }
    echo '</tbody></table></div>';
}
add_action('admin_menu',static function(){
    add_theme_page('Centro UMA','Centro UMA','manage_options','uma-centro',__NAMESPACE__.'\\admin_page');
},90);
add_action('admin_bar_menu',static function($bar){
    if(current_user_can('manage_options'))$bar->add_node(['id'=>'uma-centro','title'=>'Centro UMA','href'=>admin_url('themes.php?page=uma-centro')]);
},90);

// Only published public slides. Studio, drafts, history and reviewer names never leave this boundary.
function slides169($source, $language) {
    if (!is_array($source) || !is_string($language) ||
        !in_array($language,['es','fr','en','pt','ar','zh'],true)) return [];
    $result=[];
    foreach (array_slice($source,0,144) as $row) {
        if (!is_array($row) || ($row['enabled']??false)!==true || ($row['lang']??'es')!==$language) continue;
        $id=$row['id']??null;
        if (!is_string($id) || !preg_match('/^[a-z0-9-]{1,48}$/D',$id) || isset($result[$id])) continue;
        // A tester invitation is published only after confirming participation in Play Console.
        if ($id==='testers' && get_option('uma169_testers_verified_track','')!=='active') continue;
        $slide=['id'=>$id,'enabled'=>true,'lang'=>$language];
        foreach (['title'=>140,'description'=>550] as $field=>$limit) {
            if (!is_string($row[$field]??null)) continue 2;
            $s=trim(wp_strip_all_tags($row[$field]));
            if ($s==='' || !preg_match('/^.{1,'.$limit.'}$/suD',$s) || preg_match('/[\x00-\x08\x0B\x0C\x0E-\x1F]/',$s)) continue 2;
            $slide[$field]=$s;
        }
        $src=$row['image']??'';
        $slide['image']=is_string($src) && strlen($src)<=460 &&
            preg_match('~^https://unmillondeanuncios\.online/wp-content/uploads/(?:[a-zA-Z0-9_-]+/)*[a-zA-Z0-9_.-]+\.(?:webp|png|jpe?g|avif)$~iD',$src)
            ? $src : '';
        $slide['order']=is_int($row['order']??null)?max(1,min(999,$row['order'])):count($result)+1;
        $result[$id]=$slide;
        if (count($result)>=24) break;
    }
    $result=array_values($result);
    usort($result,static fn($a,$b)=>$a['order']<=>$b['order']);
    return $result;
}
add_action('rest_api_init',static function(){
    if(defined('UMA173_CENTRO_ASSETS'))return;
    register_rest_route('uma-centro/v1','/bienvenida',[
        'methods'=>'GET','permission_callback'=>'__return_true',
        'callback'=>static function($request){
            $slides=slides169(get_option('uma169_welcome_public',[]),$request->get_param('lang')??'es');
            return new \WP_REST_Response(['schema'=>1,'slides'=>$slides],200,[
                'Cache-Control'=>'public, max-age=120','X-Content-Type-Options'=>'nosniff']);
        }]);
});
