<?php
// Isolated CLI checks. Fixtures never contact the live site or create events there.
if (PHP_SAPI !== 'cli') exit;
define('ABSPATH', __DIR__);
define('ARRAY_A', 'ARRAY_A');
function check160($value,$name){if(!$value)throw new RuntimeException($name);echo "OK $name\n";}
function add_action($hook,$callback){if($hook==='rest_api_init')$callback();}
function register_rest_route($ns,$name,$cfg){$GLOBALS['routes'][$ns.$name]=$cfg;}
function get_current_blog_id(){return 1;}
function wp_timezone(){return new DateTimeZone('Africa/Malabo');}
function get_transient($key){return $GLOBALS['cache'][$key]??false;}
function set_transient($key,$value,$ttl){$GLOBALS['cache'][$key]=$value;return true;}
function delete_transient($key){unset($GLOBALS['cache'][$key]);}
function uma_pm_source_ready(){return $GLOBALS['source']??'wp_mv_site_analytics';}
function uma_pm_window(){return ['start_local'=>'2026-12-27 07:10:00','end_local'=>'2026-12-28 07:10:00','generated_at'=>'2026-12-28T06:10:00+00:00'];}
function uma_pm_count($n){return is_numeric($n)&&$n>=0?(int)$n:null;}
function uma_pm_country_code($s){return preg_match('/^[A-Z]{2}$/D',$s)&&!in_array($s,['XX','ZZ'],true)?$s:'';}
function uma1560_country_coordinates(){return ['GQ'=>['lat'=>2,'lon'=>10],'FR'=>['lat'=>190,'lon'=>212]];}
function uma1800_country_name($code,$lang){return $code==='GQ'?($lang==='en'?'Equatorial Guinea':'Guinea Ecuatorial'):'Francia';}
function mv_site_session_hash($sid){return hash('sha256',$sid);}
function mv_site_analytics_table(){return uma_pm_source_ready();}
function mv_site_device($ua){return 'móvil';}
function wp_has_consent($kind){return $kind==='statistics-anonymous'&&($GLOBALS['consent']??true);}
function apply_filters($hook,$value){return $value;}
function wp_generate_uuid4(){return '77777777-3333-4444-bbbb-777777777777';}
function wp_hash($s){return hash('sha256','mock'.$s);}
function wp_json_encode($v,$flags){return json_encode($v,$flags);}
function wp_make_link_relative($v){return $v;}
function rest_url($path){return '/wp-json/'.$path;}
function home_url($v){return 'https://example.test'.$v;}
function current_time($type){return uma_pm_window()['end_local'];}
function get_option($key,$default){return '1';}
class WP_REST_Response{
    public $headers=[];
    function __construct(public $data, public $status){}
    function header($name,$value){$this->headers[$name]=$value;}
}
class Request160 {
    function __construct(public $data=[]){}
    function get_param($name){return $this->data[$name]??null;}
    function get_json_params(){return $this->data;}
}
class DB160 {
    public $last_error='', $reads=0, $writes=[], $results=[];
    function prepare($sql,$args){
        if (substr_count($sql,'%s')!==count($args)||count($args)!==9||substr_count($sql,"event_type='view'")!==2||!str_contains($sql,'UNION ALL'))throw new Exception('SQL windows');
        if($args[5]!==uma_pm_window()['end_local']||$args[8]!==uma_pm_window()['end_local'])throw new Exception('window');
        return $sql;
    }
    function get_results($sql,$type){$this->reads++;return $this->results;}
    function insert($table,$row){$this->writes[]=$row;return true;}
}
require __DIR__.'/uma-flutter-2027-theme/visits160.php';
$wpdb=new DB160;
$wpdb->results=[
    ['iso'=>null,'n_all'=>'24','n_day'=>'5','s_all'=>'9','s_day'=>'3','mobile'=>18,'desktop'=>4,'tablet'=>2,'mobile24'=>4,'desktop24'=>1,'tablet24'=>0,'private'=>'forbidden'],
    ['iso'=>'FR','n_all'=>'3','n_day'=>'0','s_all'=>'3','s_day'=>'0'],
    ['iso'=>'GQ','n_all'=>'20','n_day'=>'4','s_all'=>'7','s_day'=>'2','ip'=>'forbidden']
];
check160($routes['uma/v1/visits']['methods']==='GET'&&$routes['uma/v1/home-view']['methods']==='POST','Read separated from registration');
$resp=uma160_visits_rest(new Request160);$data=$resp->data['data'];
check160($resp->status===200&&$data['total']===24&&$data['last24']===5,'Both periods');
check160($data['sessions']===9&&$data['sessions24']===3,'Distinct sessions, independent of country totals');
check160($data['unknown']===1&&$data['unknown24']===1,'Unlocated retained without invented countries');
check160($data['countries'][0]['name']==='Guinea Ecuatorial'&&$data['countries'][0]['lat']===2.0&&$data['countries'][1]['lon']===null,'Sorted country names and map centroids');
check160($data['devices']['mobile']===18&&$data['devices24']['desktop']===1,'Device types in both periods');
check160(!str_contains(json_encode($data),'forbidden')&&!$wpdb->writes,'No personal fields or events from polling');
$eng=uma160_visits_rest(new Request160(['lang'=>'en']));
check160($wpdb->reads===1&&$eng->data['data']['countries'][0]['name']==='Equatorial Guinea','Shared snapshot localized after cache');
$cache=[];$source='';check160(uma160_visits_rest(new Request160)->status===503,'No fabricated zeros on missing source');
unset($source);$wpdb->last_error='not public';$bad=uma160_visits_rest(new Request160);
check160($bad->status===503&&!str_contains(json_encode($bad),'not public'),'No database details');
$wpdb->last_error='';$wpdb->results[0]['n_day']='25';check160(uma160_visits_rest(new Request160)->status===503,'Reject inconsistent periods');
$wpdb->results=[['iso'=>null,'n_all'=>0,'n_day'=>0,'s_all'=>0,'s_day'=>0,'mobile'=>0,'desktop'=>0,'tablet'=>0,'mobile24'=>0,'desktop24'=>0,'tablet24'=>0]];
check160(uma160_visits_rest(new Request160)->data['data']['countries']===[],'Empty real dataset');
$html='<html><body></body></html>';$script=uma160_home_beacon($html);
check160($html!==$script&&uma160_home_beacon($script)===$script,'Single beacon');
$classic=str_replace('</body>','<script id="mv-native-site-analytics"></script></body>',$html);
check160(uma160_home_beacon($classic)===$classic,'Classic tracker excluded');
$consent=false;check160(uma160_home_beacon($html)===$html,'Consent refusal');
$consent=true;$_SERVER['HTTP_DNT']='1';check160(uma160_home_beacon($html)===$html,'DNT');
unset($_SERVER['HTTP_DNT']);$_SERVER['HTTP_SEC_GPC']='1';check160(uma160_home_beacon($html)===$html,'GPC');
unset($_SERVER['HTTP_SEC_GPC']);preg_match('/"ticket":"([^"]+)"/',$script,$match);
$request=new Request160(['session_id'=>'0123456789ab-cdef0123','ticket'=>$match[1]]);
check160(uma160_home_write($request)->status===403,'Reject missing origin');
$_SERVER['HTTP_ORIGIN']='https://example.test';$_SERVER['HTTP_CF_IPCOUNTRY']='GQ';
check160(uma160_home_write(new Request160($request->data+['post_id'=>4]))->status===400,'No other fields');
check160(uma160_home_write(new Request160(['ticket'=>substr($match[1],0,-3).'xxx']+$request->data))->status!==201,'No invalid tickets');
check160(uma160_home_write($request)->status===201&&$wpdb->writes[0]['country_code']==='GQ','Record a visible landing');
check160(uma160_home_write($request)->status===202&&count($wpdb->writes)===1,'Refresh deduplicated');
check160(array_keys($wpdb->writes[0])===['event_type','session_hash','route','content_type','country_code','device_type','created_at']&&!str_contains(json_encode($wpdb->writes),$request->data['session_id']),'Minimal data, no raw ID');
