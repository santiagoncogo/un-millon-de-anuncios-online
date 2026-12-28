<?php
if (PHP_SAPI !== 'cli') exit;
define('ABSPATH', __DIR__);
function add_filter(...$a){}
function add_action(...$a){}
function mv_get_user_favorites(){}
function uma156_listing($id){return true;}
function get_post($id){return (object)['post_status'=>'publish','post_password'=>$GLOBALS['protected']??''];}
function get_post_meta(...$a){return false;}
function wp_cache_get_last_changed($group){return ($GLOBALS['stamp']??0);}
function wp_cache_set_last_changed($group){$GLOBALS['stamp']=wp_cache_get_last_changed($group)+1;}
function wp_cache_get($k,$g){return $GLOBALS['cache'][$g][$k]??false;}
function wp_cache_set($k,$v,$g,$ttl){$GLOBALS['cache'][$g][$k]=$v;}
class WP_REST_Response {
    public $headers=[];
    function __construct(public $data,public $status=200){}
    function get_data(){return $this->data;}
    function set_data($data){$this->data=$data;}
    function get_status(){return $this->status;}
    function header($k,$v){$this->headers[$k]=$v;}
}
class Request159 {
    function __construct(public $route='/uma/v1/listings/2',public $method='GET',public $fresh=false){}
    function get_method(){return $this->method;}
    function get_route(){return $this->route;}
    function has_param($value){return $this->fresh && $value==='_uma_refresh';}
}
class DummyDB159 {
    public $usermeta='wp_usermeta', $users='wp_users', $last_error='', $rows=[], $calls=0, $pattern;
    function prepare($sql,$key,$pattern){
        if (!str_contains($sql,'COUNT(DISTINCT m.user_id)') || $key!=='mv_favorites')throw new Exception('Query');
        $this->pattern=$pattern;
        return $pattern;
    }
    function get_var($pattern){
        $this->calls++;
        $users=[];
        foreach ($this->rows as [$id,$entries]) if (preg_match('~'.$pattern.'~',serialize($entries))) $users[$id]=true;
        return (string)count($users);
    }
}
require __DIR__.'/uma-flutter-2027-theme/favorites159.php';
$wpdb=new DummyDB159();
$wpdb->rows=[[1,[20,12,22,3]],[2,[120,22,'2',2]],[2,[2]],[3,[3,2]],[4,[]],[5,[0,1,21,24]]];
$body=['success'=>true,'data'=>['id'=>2,'title'=>'A','favorites'=>8]];
function probe($req=null,$custom=null,$status=200){
    $result=uma159_public_favorites(new WP_REST_Response($custom??$GLOBALS['body'],$status),null,$req??new Request159());
    return $result->data;
}
function verify($value,$name){if(!$value)throw new Exception($name);echo "OK $name\n";}
$expected=$body;$expected['data']['favorites']=2;
verify(probe()===$expected,'Only distinct accounts, exact IDs, right position and field preserved');
verify(probe()===$expected && $wpdb->calls===1,'Cache reuse');
uma159_fav_invalidate(1,2,'misc');
verify(probe()===$expected && $wpdb->calls===1,'Unrelated keys ignored');
$wpdb->rows[]=[6,[2]];uma159_fav_invalidate(1,6,'mv_favorites');
verify(probe()['data']['favorites']===3,'Add clears previous aggregate');
array_pop($wpdb->rows);
verify(probe(new Request159(fresh:true))===$expected,'Fresh request after removal');
verify(probe(new Request159('/uma/v1/listings/12'))===$body,'ID mismatch');
verify(probe(new Request159('/uma/v1/listings/2','POST'))===$body,'No write response modified');
verify(probe(new Request159('/uma/v1/listings'))===$body,'No per-listing query on catalogue');
verify(probe(null,$body,403)===$body,'Authorization error unchanged');
$protected='yes'; verify(probe()===$body,'Protected listing ignored'); $protected='';
$wpdb->last_error='failure';verify(probe(new Request159(fresh:true))===$body,'DB failure preserves published value');
$wpdb->last_error='';$wpdb->rows=[[1,array_merge(range(1000,1298),[2])]];
verify(probe(new Request159(fresh:true))['data']['favorites']===1,'Full 300-item ledger');
$wpdb->rows=[];verify(probe(new Request159(fresh:true))['data']['favorites']===0,'Zero count');
