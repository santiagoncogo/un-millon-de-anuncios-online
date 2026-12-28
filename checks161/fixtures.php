<?php
require __DIR__.'/../uma-native/test/forms157/fake-wp.php';
require __DIR__.'/../uma-web/uma-hybrid/uma-hybrid.php';
$before=uma161_feed()->data;
$posts[7]=new WP_Post(7,'page',2,'Información al público','Texto','publish');
$options['uma161_home']=uma161_settings(['notice'=>'Aviso de prueba','order'=>['jobs'=>1,'fleet'=>2],'recent'=>7,'pages'=>[7]]);
echo json_encode([$before,uma161_feed()->data],JSON_THROW_ON_ERROR);
