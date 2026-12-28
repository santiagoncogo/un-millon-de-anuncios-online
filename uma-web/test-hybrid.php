<?php
require __DIR__.'/../uma-native/test/forms157/fake-wp.php';
require __DIR__.'/uma-hybrid/uma-hybrid.php';
function ck161($ok,$msg){if(!$ok)throw new RuntimeException($msg);echo "OK $msg\n";}
do_action('rest_api_init');
$feed=$routes['uma-hybrid/v1/home']['callback'];
ck161($feed()->data['data']['services']===array_keys(UMA161_SERVICES),'defaults');
$posts[5]=new WP_Post(5,'page',2,'Catálogo','private body','publish');
$posts[6]=new WP_Post(6,'page',2,'Secret page','hidden','publish','password');
$posts[7]=new WP_Post(7,'page',2,'Draft','hidden','draft');
$posts[8]=new WP_Post(8,'post',2,'Other','hidden','publish');
$raw=['pages'=>[5,5,6,7,8,'https://other.test'],'order'=>['jobs'=>2,'transport'=>4,'fleet'=>1,'bad'=>1],'notice'=>'<b>Oferta</b>','recent'=>5,'viewed'=>230];
$options['uma161_home']=uma161_settings($raw);
ck161(uma161_read()===$options['uma161_home'],'double sanitization');
$d=$feed()->data['data'];
ck161($d['services']===['fleet','jobs','transport']&&$d['recent']===5&&$d['viewed']===8,'priority and limits');
ck161($d['pages']===[['id'=>5,'title'=>'Catálogo']]&&$d['notice']==='Oferta','only public page metadata');
class Resp161 extends WP_REST_Response{function set_data($d){$this->data=$d;}}
class Route161{function get_route(){return '/uma-flutter/v1/revisions';}}
$r=new Resp161(['success'=>true,'data'=>['listings'=>'original']]);
uma161_marker($r,null,new Route161());
$old=$r->data['data']['home'];
$posts[5]->post_status='private';do_action('save_post_page',5);
uma161_marker($r,null,new Route161());
ck161($old!==$r->data['data']['home']&&$r->data['data']['listings']==='original'&&$feed()->data['data']['pages']===[],'unpublish + legacy compatibility');

$skin=uma161_settings(['accent'=>'blue','radius'=>'22','securityBuild'=>'172','invitations'=>'0']);
ck161($skin===uma161_settings($skin)&&$skin['accent']==='blue'&&$skin['radius']===22&&$skin['securityBuild']===172&&!$skin['invitations'],'appearance and Play invitation opt-out');
$unsafe=uma161_settings(['accent'=>['link'],'radius'=>123456,'securityBuild'=>'0.5','url'=>'https://elsewhere.invalid/']);
ck161($unsafe['accent']==='green'&&$unsafe['radius']===14&&$unsafe['securityBuild']===0&&!isset($unsafe['url']),'no dynamic download urls or unbounded UI');
$options['uma161_home']=$skin;
ck161($feed()->data['data']['invitations']===false&&$feed()->data['data']['accent']==='blue','live response for the new app');
