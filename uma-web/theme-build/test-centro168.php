<?php
namespace UMA\Centro168;
if (PHP_SAPI!=='cli') exit;
define('ABSPATH',__DIR__.'/');
function add_filter(...$a){}
function add_action(...$a){}
function wp_strip_all_tags($s){return strip_tags($s);}
require __DIR__.'/uma-flutter-2027-theme/centro168.php';
$count=0;
function check($r){global $count;if(!$r)throw new \Exception('Caso '.($count+1));++$count;}
$blank=['schema'=>1,'android'=>[],'windows'=>[]];
$none=['schema'=>1,'releases'=>[]];
check(catalog($blank)===$none);
check(catalog(null)===null);
check(valid($none,$blank));
check(!trusted($blank+['extra'=>true]));
check(!trusted(array_replace($blank,['windows'=>['untrusted']])));
$signer=str_repeat('b',64);
$pins=['schema'=>1,'android'=>[$signer],'windows'=>[]];
$r=['platform'=>'android','version'=>'2.0.25','code'=>168,'size'=>250,
    'date'=>'2026-12-31','notes'=>'Novedades de prueba','status'=>'published',
    'signer'=>$signer,'sha256'=>str_repeat('a',64),
    'url'=>'https://github.com/'.REPO.'/releases/download/v2.0.25/UMA-2.0.25-Android.apk'];
$wrap=static fn(...$items)=>['schema'=>1,'releases'=>$items];
check(valid($wrap($r),$pins));
check(!valid($wrap($r),$blank));
check(!valid($wrap($r,$r),$pins));
foreach(['platform'=>'tv','date'=>'2026-02-30','code'=>0,'size'=>-1,'status'=>'withdrawn','url'=>$r['url'].'?unexpected','signer'=>str_repeat('d',64),'sha256'=>'','version'=>'02.0.25','notes'=>'<b>HTML</b>','other'=>true] as $k=>$v)
    check(!valid($wrap(array_replace($r,[$k=>$v])),$pins));
$a=['name'=>basename($r['url']),'state'=>'uploaded','size'=>$r['size'],'digest'=>'sha256:'.$r['sha256'],'browser_download_url'=>$r['url']];
$tag=['tag_name'=>'v2.0.25','draft'=>false,'prerelease'=>false,'published_at'=>'2026-12-31T13:30:00Z','assets'=>[$a]];
check(crosscheck($r,$tag));
foreach(['draft'=>true,'prerelease'=>true,'tag_name'=>'v2.0.24','assets'=>[$a,$a],'published_at'=>'2025-12-31T13:30:00Z'] as $k=>$v)check(!crosscheck($r,array_replace($tag,[$k=>$v])));
foreach(['state'=>'new','size'=>1,'digest'=>null,'name'=>'bad','browser_download_url'=>'http://example.org'] as $k=>$v)check(!crosscheck($r,array_replace($tag,['assets'=>[array_replace($a,[$k=>$v])]])));
$rows=modules(['uma-demo/p.php'=>['Name'=>'<b>Beta</b>'],'uma_unit.php'=>['Name'=>'Alpha'],'third/p.php'=>['Name'=>'UMA'],'un-millon-de-anuncios-transporte/p.php'=>['Name'=>'Otros']],['uma-demo/p.php']);
check(count($rows)===3);
check(array_column($rows,'name')===['Alpha','Beta','Otros']);
check(array_column($rows,'active')===[false,true,false]);
$alias='Un-Millon-de-Anuncios-Android.apk';
$b=array_replace($a,['name'=>$alias,'browser_download_url'=>dirname($r['url']).'/'.$alias]);
check(crosscheck($r,array_replace($tag,['assets'=>[$a,$b]])));
check(!crosscheck($r,array_replace($tag,['assets'=>[$a,$b,$b]])));
foreach(['digest'=>'sha256:'.str_repeat('0',64),'size'=>1,'state'=>'new','browser_download_url'=>'https://other.invalid'] as $field=>$value)
    check(!crosscheck($r,array_replace($tag,['assets'=>[$a,array_replace($b,[$field=>$value])]])));
// A shared tag must be loaded exactly once and checked against both assets.
function get_transient($key){return $GLOBALS['cache'][$key]??false;}
function set_transient($key,$value,$ttl){$GLOBALS['cache'][$key]=$value;$GLOBALS['age'][$key]=$ttl;}
function delete_transient($key){unset($GLOBALS['cache'][$key]);}
function wp_safe_remote_get($url,$args){
    if(!$args['sslverify']||$args['redirection']!==0||$args['cookies']!==[])throw new \Exception('Petición inesperada');
    $GLOBALS['requests'][]=$url;
    return $GLOBALS['fixture'][$url]??null;
}
function is_wp_error($response){return $response===null;}
function wp_remote_retrieve_response_code($response){return 200;}
function wp_remote_retrieve_body($response){return json_encode($response);}
$pins['windows']=[$signer];
$w=array_replace($r,['platform'=>'windows','url'=>str_replace('Android.apk','Setup-x64.exe',$r['url'])]);
$asset=array_replace($a,['name'=>basename($w['url']),'browser_download_url'=>$w['url']]);
$key=cache_key($pins);
$index='https://raw.githubusercontent.com/'.REPO.'/'.BRANCH.'/distribucion/descargas.json';
$release='https://api.github.com/repos/'.REPO.'/releases/tags/v2.0.25';
$fixture=[$index=>$wrap($w,$r),$release=>array_replace($tag,['assets'=>[$a,$b,$asset]])];
check(catalog($pins)===$wrap($w,$r));
check($requests===[$index,$release]&&$age[$key]===300&&!isset($cache[$key.'_loading']));
check(catalog($pins)===$wrap($w,$r)&&count($requests)===2);
delete_transient($key);
$fixture[$release]['assets'][2]['size']++;
check(catalog($pins)===null&&$age[$key]===90&&!isset($cache[$key.'_loading']));
check(catalog($pins)===null&&count($requests)===4);
delete_transient($key);
set_transient($key.'_loading',1,20);
check(catalog($pins)===null&&count($requests)===4&&isset($cache[$key.'_loading']));
echo "Centro UMA · $count pruebas correctas\n";
