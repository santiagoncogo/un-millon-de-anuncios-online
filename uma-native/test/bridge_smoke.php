<?php
// Local PHP contract for the two possible UMA lifecycle implementations.
define('ABSPATH',__DIR__);
function add_action(...$args){if($args[0]==='rest_api_init')$GLOBALS['rest156'][]=$args[1];}
function get_post_meta($id,$k,$single){return [1=>time()-60,2=>time()+90,3=>0,4=>'2000-01-01 10:00:00',5=>'invalid'][ $id ]??'';}
function absint($v){return abs((int)$v);}
function sanitize_key($s){return $s;}
function sanitize_text_field($s){return $s;}
require __DIR__.'/../../uma-web/uma-flutter-2027/extensions.php';
require __DIR__.'/../../uma-web/uma-flutter-2027/jobs.php';
foreach([1=>true,2=>false,3=>false,4=>true,5=>true]as $k=>$expected){
 if(uma156_expired($k)!==$expected)throw new Exception("Expiry mismatch $k");
}
$q=uma156_job_fallback(12,'',['ubicacion'=>'Malabo','tipo'=>'oferta-empleos']);
if($q['post_status']!=='publish'||count($q['tax_query'])!==3||$q['meta_query'][0][0]['value']!=='Malabo')throw new Exception('Filters mismatch');
echo "UMA expiry fallback and job filters: OK\n";

function get_post($id){return (object)['ID'=>$id,'post_type'=>$id===9?'mv_listing':'post'];}
if(!uma156_listing(9)||uma156_listing(6))throw new Exception('Invalid access to ordinary posts');

require __DIR__.'/diagnostic_contract.php';
