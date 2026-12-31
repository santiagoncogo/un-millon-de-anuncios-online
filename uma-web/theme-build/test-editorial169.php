<?php
// Prueba aislada sin red, usuarios de WordPress ni operaciones de escritura.
namespace UMA\Revision2027 {
    function editable($p){ return !empty($p->listing) && current_user_can('edit_post',$p->ID); }
    function bloqueado($p){ return !empty($p->locked); }
    function a_revision($p){return !empty($p->post_title) && trim(strip_tags($p->post_content))!=='';}
    function requiere_validacion($p){ return !empty($p->validation); }
}
namespace UMA\Editorial169 {
    function is_readable($file){return $file==='/padre/inc/mv-v1020-publish-root-fix.php';}
    function hash_file($algo,$file){return $algo==='sha256' && is_readable($file) ? $GLOBALS['parent_digest'] : '';}
}
namespace {
    use UMA\Editorial169 as Panel;
    if (PHP_SAPI!=='cli' || defined('ABSPATH')) exit(2);
    define('ABSPATH',__DIR__.'/');
    define('ARRAY_A','ARRAY_A');
    $hooks=[];$permissions=[];$posts=[];$queries=[];$meta=[];$acks=true;$active=true;$enabled=true;$uid=44;$events=[];$checks=0;
    function check($yes,$name) { if (!$yes) throw new RuntimeException($name); ++$GLOBALS['checks']; }
    function add_action($where,$callback,$priority,$args=1){
        $GLOBALS['hooks'][$where]=$callback;
        $GLOBALS['hook_options'][$where]=[$priority,$args];
    }
    function get_template(){return $GLOBALS['parent_slug'];}
    function get_template_directory(){return '/padre';}
    function wp_get_theme($slug){return new class {
        function get($name){return $name==='Version'?$GLOBALS['parent_version']:'';}
    };}
    function has_action($where,$cb){return ($GLOBALS['hooks'][$where]??null)===$cb?$GLOBALS['hook_options'][$where][0]:false;}
    function remove_action($where,$cb,$priority){
        if (has_action($where,$cb)!==$priority) return false;
        unset($GLOBALS['hooks'][$where]);return true;
    }
    class WP_Post{public $ID; function __construct($id){$this->ID=$id;}}
    function mv_v1020_is_marketplace_post($id){return $id===210;}
    function clean_post_cache($id){$GLOBALS['purges'][]=['post',$id];}
    function clean_object_term_cache($id,$type){$GLOBALS['purges'][]=['terms',$id,$type];}
    function mv_mkt_bust_caches(){$GLOBALS['purges'][]='market';}
    function delete_transient($key){$GLOBALS['purges'][]=$key;}
    function add_management_page(...$args){ $GLOBALS['menu']=$args; }
    function current_user_can($cap,$id=0){ return in_array($cap,$GLOBALS['permissions'],true) && $id!==91; }
    function get_current_user_id(){return $GLOBALS['uid'];}
    function get_post($id){return $GLOBALS['posts'][$id]??null;}
    function get_post_type_object($type){return (object)['cap'=>(object)['publish_posts'=>$type==='post'?'publish_posts':'publish_listings']];}
    function get_post_meta($id,$key,$single){ return $GLOBALS['meta'][$id]??''; }
    function get_option($key){return $GLOBALS['acks']?'yes':'no';}
    function wp_strip_all_tags($s){ return strip_tags($s); }
    function uma156_revision($p){return 'revision';}
    function uma156_listing($id){return true;}
    function uma156_expired($id){return false;}
    function uma167_ready(){return $GLOBALS['active'];}
    function umawn_table($table){return 'qa_'.$table;}
    function umawn_event_enabled($event){return $event==='listing_pending' && $GLOBALS['enabled'];}
    function umawn_push_preference($uid,$event){return $uid===44 && $event==='listing_pending';}
    function nocache_headers(){}
    function admin_url($path){return 'https://wp.invalid/wp-admin/'.$path;}
    function menu_page_url($s,$print){return admin_url('tools.php?page='.$s);}
    function home_url($path){return 'https://wp.invalid'.$path;}
    function esc_url($s){return htmlspecialchars($s);}
    function esc_html($s){return htmlspecialchars($s);}
    function add_query_arg($a,$b,$c=null){return is_array($a)?$b.'?'.http_build_query($a):$c.'&'.$a.'='.$b;}
    function render(){ob_start();Panel\page();return ob_get_clean();}
    function fixture($id,$state='pending',$override=[]){
        return (object)($override+['ID'=>$id,'post_type'=>'post','post_status'=>$state,'post_password'=>'',
            'post_title'=>'TÍTULO RESERVADO','post_content'=>'TEXTO PRIVADO','listing'=>true]);
    }
    class WP_Query {
        public $posts=[];
        function __construct($opts){
            $GLOBALS['queries'][]=$opts;
            $this->posts=array_slice($GLOBALS['posts'],$opts['offset'],$opts['posts_per_page']);
        }
    }
    $wpdb=new class {
        public $prefix='qa_',$last_error='',$queries=[],$rows=[];
        function prepare($sql,...$args){ $this->queries[]=[$sql,$args];return $sql;}
        function get_results($sql,$format){ return $this->rows; }
    };
    $bar=new class {
        public $items=[];
        function add_node($row){ $this->items[]=$row; }
    };
    require __DIR__.'/uma-flutter-2027-theme/editorial169.php';
    check(array_keys($hooks)===['admin_menu','admin_bar_menu','after_setup_theme'],'Menús y adaptación, sin rutas adicionales');
    $hooks['admin_menu']();
    check($menu[2]==='edit_others_posts' && $menu[3]==='uma-editorial' && is_callable($menu[4]),'Menú protegido');
    $hooks['admin_bar_menu']($bar);
    check(!$bar->items && render()==='' && !Panel\delivery() && !$wpdb->queries,'Sin acceso del visitante');
    $permissions=['edit_post','publish_posts'];
    check(render()==='' && Panel\inspect_post(fixture(7))===null,'Autor sin acceso editorial');
    $permissions=['edit_others_posts','edit_post'];
    $hooks['admin_bar_menu']($bar);
    check(count($bar->items)===1 && $bar->items[0]['id']===Panel\SLUG,'Barra para edición');
    foreach ([null,fixture(91),fixture(19,'private'),fixture(23,'trash'),fixture(34,'draft',['listing'=>false]),
        fixture(26,'draft',['post_password'=>'x']),fixture(15,'publish',['post_type'=>'page'])] as $p) {
        check(Panel\inspect_post($p)===null,'No mostrar entradas ajenas');
    }
    foreach (['-1',0,'0','1.1',[],'1e4','002','874\n','1 ','<script>','1000000000000000'] as $v)
        check(Panel\number($v)===0,'ID inválido');
    check(Panel\number('123')===123,'ID normal');
    check(Panel\inspect_post(fixture(6))['action']==='','Editor sin permiso para publicar');
    $permissions[]='publish_posts';
    check(Panel\inspect_post(fixture(6,'pending',['post_type'=>'mv_listing']))['action']==='','Permiso específico del tipo');
    $permissions[]='publish_listings';
    check(Panel\inspect_post(fixture(6,'pending',['post_type'=>'mv_listing']))['action']==='queue','Pendiente de tipo propio');
    check(Panel\inspect_post(fixture(6))['action']==='queue','Pendiente de tipo post');
    foreach ([['locked'=>true],['validation'=>true],['post_title'=>''],['post_content'=>'<p></p>']] as $override)
        check(Panel\inspect_post(fixture(6,'pending',$override))['action']==='','Requisito pendiente');
    $meta[6]='60';
    check(Panel\inspect_post(fixture(6))['action']==='','No sugerir flujo de 30 días a otro plan');
    $meta[6]='30';
    check(Panel\inspect_post(fixture(6))['action']==='queue','Plan de 30 días');
    check(Panel\inspect_post(fixture(7,'draft'))['action']==='review','Envío a revisión');
    check(Panel\inspect_post(fixture(7,'draft',['locked'=>true]))['action']==='','Borrador restringido');
    check(Panel\inspect_post(fixture(7,'publish'))['action']==='','Evitar aprobación duplicada');
    for ($i=1;$i<=26;++$i) $posts[$i]=fixture($i);
    $posts[2]->post_password='reserva';
    $posts[3]->listing=false;
    $posts[4]->post_status='draft';
    $q=Panel\selection(['estado'=>['draft'],'bloque'=>'-5']);
    check($q['state']==='pending' && $q['page']===1 && $q['more'] && count($q['rows'])===22,'Filtros y página limitada');
    check(array_keys(Panel\selection(['bloque'=>'2'])['rows'])===[26],'Segundo bloque');
    check(empty(Panel\selection(['anuncio'=>['4']])['rows']) && count($queries)===2,'Búsqueda rechazada sin consulta amplia');
    check(Panel\selection(['anuncio'=>'4'])['rows'][0]['action']==='review','Búsqueda de borrador');
    check(Panel\preferences()==='Habilitados en la cuenta','Preferencia de la cuenta');
    $enabled=false;
    check(Panel\preferences()!=='Habilitados en la cuenta','Evento global pausado');
    $enabled=true;
    $wpdb->rows=[['platform'=>'android','devices'=>2,'jobs'=>3,'posted'=>1],['platform'=>'otro','devices'=>45]];
    $stats=Panel\delivery();
    check($stats===['web'=>[0,0,0],'android'=>[2,3,1]],'Acuses propios por canal');
    [$sql,$args]=$wpdb->queries[0];
    check($args[1]===44 && $args[2]-$args[0]===86400 && strpos($sql,'d.user_id=%d')!==false &&
        strpos($sql,'j.user_id=d.user_id')!==false && strpos($sql,'j.session_hash=d.session_hash')!==false &&
        strpos($sql,"j.event='listing_pending'")!==false && strpos($sql,'j.token_hash=d.token_hash')!==false &&
        strpos($sql,'preview')===false && strpos($sql,'SELECT *')===false,'Aislamiento por cuenta y sesión');
    $acks=false;
    check(Panel\delivery()['android'][2]===null && strpos($wpdb->queries[1][0],'uma167_receipts')===false,'Sin tabla de acuses');
    $wpdb->last_error='no mostrar';
    check(Panel\delivery()===null,'Error de consulta sin cifras inventadas');
    $wpdb->last_error='';
    $active=false;
    check(Panel\delivery()===null && Panel\preferences()==='Sin comprobar','Registro sin configurar');
    $active=true;
    $_GET=['anuncio'=>'4','user_id'=>'800'];
    $html=render();
    check(strpos($html,'Revisar borrador')!==false && strpos($html,'Centro UMA')===false && strpos($html,'Diagnóstico')===false,'Pantalla del editor');
    check(strpos($html,'TÍTULO RESERVADO')===false && strpos($html,'TEXTO PRIVADO')===false && strpos($html,'method="post"')===false,'Sin contenido de la ficha ni acciones');
    $permissions[]='manage_options';
    check(strpos(render(),'Centro UMA')!==false && strpos(render(),'users.php')===false,'Sin permiso de cuentas');
    $permissions[]='list_users';
    check(strpos(render(),'users.php')!==false,'Herramientas de miembros');
    $_GET=['anuncio'=>'2']; $denied=render();
    $_GET=['anuncio'=>'97'];
    check($denied===render(),'Respuesta uniforme al consultar datos no accesibles');
    $transition='transition_post_status';
    $original='mv_v1020_publish_visibility_refresh';
    $setup=$hooks['after_setup_theme'];
    $parent_slug='uma2268';$parent_version='23.51.55.40';
    $parent_digest='fd23ff2c926f1a7d6cce1ddf647867ba2e3048f47e079cf6777beb0a1b07de4a';
    $setup();
    check(!isset($hooks[$transition]),'Sin añadir callbacks si el padre no los tiene');
    add_action($transition,$original,22,3);
    $setup();
    check(has_action($transition,$original)===22,'Conservar prioridad personalizada');
    add_action($transition,$original,PHP_INT_MAX,3);
    foreach (['parent_slug'=>'otro','parent_version'=>'23.51.55.41','parent_digest'=>'cambiado'] as $key=>$other) {
        $saved=$GLOBALS[$key];$GLOBALS[$key]=$other;
        $setup();
        check($hooks[$transition]===$original,'Conservar el padre ante cambio de '.$key);
        $GLOBALS[$key]=$saved;
    }
    $setup(); $setup();
    check($hooks[$transition]==='UMA\\Editorial169\\refresh_listing' && $hook_options[$transition]===[PHP_INT_MAX,3],
          'Conservar prioridad y tres argumentos');
    $purges=[];
    $hooks[$transition]('draft','publish',new WP_Post(210));
    $hooks[$transition]('publish','draft',new WP_Post(1));
    $hooks[$transition]('publish','pending',210);
    check(!$purges,'Sin invalidación para estados o publicaciones ajenas');
    $hooks[$transition]('publish','pending',new WP_Post(210));
    check($purges===[['post',210],['terms',210,'post'],'market','mv_marketplace_recent_listings',
        'mv_marketplace_stats','mv_news_hero_cache','mv_news_recent_cache','mv_news_stats_cache'],
        'ID real e invalidaciones originales del padre');
    echo "Estado editorial UMA · $checks pruebas correctas\n";
}
