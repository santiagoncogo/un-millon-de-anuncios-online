<?php
namespace UMA\Centro168;
if (PHP_SAPI!=='cli') exit;
define('ABSPATH',__DIR__.'/');
function add_filter(...$a){}
function add_action(...$a){}
function get_option($n,$def){return $GLOBALS['track']??$def;}
function wp_strip_all_tags($s){return strip_tags($s);}
require __DIR__.'/uma-flutter-2027-theme/centro168.php';
$count=0;
function ok($r){global $count;if(!$r)throw new \Exception('Caso '.($count+1));++$count;}
$r=['id'=>'welcome','enabled'=>true,'lang'=>'es','title'=>'<b>UMA</b>','description'=>'Anuncios','order'=>2,
    'image'=>'https://unmillondeanuncios.online/wp-content/uploads/2026/12/uma.webp','editor'=>'privado'];
foreach (['es','fr','en','pt','zh','ar'] as $lang){
    $x=slides169([array_replace($r,['lang'=>$lang])],$lang);
    ok(count($x)===1 && $x[0]['title']==='UMA' && $x[0]['image']===$r['image'] && !isset($x[0]['editor']));
}
foreach (['lang'=>'pt','enabled'=>false,'id'=>'testers','description'=>[],'title'=>str_repeat('a',141)] as $k=>$v)ok(slides169([array_replace($r,[$k=>$v])],'es')===[]);
foreach (['http://unmillondeanuncios.online/wp-content/uploads/a.png','https://externo.invalid/a.jpg','https://unmillondeanuncios.online/wp-content/uploads/../test.jpg','file:///a.png','data:xyz'] as $u)
    ok(slides169([array_replace($r,['image'=>$u])],'es')[0]['image']==='');
$track='active';
ok(slides169([$r,$r,array_replace($r,['id'=>'testers','order'=>1])],'es')[0]['id']==='testers');
ok(count(slides169(array_fill(0,36,$r),'es'))===1);
ok(slides169([$r],[])===[]);
ok(count(slides169(array_map(static fn($i)=>array_replace($r,['id'=>'u'.$i]),range(1,50)),'es'))===24);
echo "$count pruebas de bienvenida correctas\n";
