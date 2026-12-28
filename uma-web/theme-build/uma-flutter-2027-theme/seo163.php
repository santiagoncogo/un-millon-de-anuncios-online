<?php
defined('ABSPATH') || exit;

// Only when Flutter provides the authorized, inline Studio control. Keep
// the classic site, Studio auth, account REST filters and downloads intact.
function uma163_inline_studio() {
 if(!function_exists('uma162_information')||!class_exists('UMA_Studio_Account_Entry131',false)
  ||is_admin()||wp_doing_ajax()||is_feed()||is_embed()||is_preview()||is_customize_preview()
  ||(defined('REST_REQUEST')&&REST_REQUEST)||($_SERVER['REQUEST_METHOD']??'')!=='GET'||!uma158_theme_ready())return;
 $mode=isset($_GET['uma2027'])&&is_string($_GET['uma2027'])?sanitize_key(wp_unslash($_GET['uma2027'])):'';
 if(in_array($mode,['classic','flutter'],true)||($mode!=='theme'&&get_option('uma158_theme_visual_enabled','0')!=='1'))return;
 if(uma156_route()!=='')remove_action('template_redirect',['UMA_Studio_Account_Entry131','prepare'],-50);
}
add_action('template_redirect','uma163_inline_studio',-51);

// Only stable public paths. Never derive previews from forms, queries or profiles.
function uma163_sections() {
 return [
 '/'=>['Anuncios, negocios y empleos en Guinea Ecuatorial','Encuentra productos, servicios, empresas y ofertas de empleo en Guinea Ecuatorial. Publica tu anuncio en UMA.','home'],
 '/anuncios/'=>['Anuncios en Guinea Ecuatorial','Explora productos y servicios en UMA y contacta con sus vendedores.','home'],
 '/categorias/'=>['Categorías de anuncios','Busca anuncios de vehículos, inmuebles, servicios y más por categoría en Guinea Ecuatorial.','categories'],
 '/planes-publicidad/'=>['Planes de publicidad','Compara tarifas, duración y espacios publicitarios para promocionar tu negocio en UMA. Elige una campaña y solicita tu plan.','marketing'],
 '/planes-publicacion/'=>['Planes de publicación','Consulta precios y límites de publicación de artículos, vehículos, inmuebles y negocios. Elige tu plan y envía una solicitud.','publish'],
 '/publicidad/'=>['Política de publicidad','Consulta las condiciones de publicidad y los criterios para anunciar tu negocio en UMA.','marketing'],
 '/publicacion/'=>['Normas de publicación','Conoce los requisitos y las normas para publicar anuncios en UMA.','publish'],
 '/directorios/'=>['Directorio de empresas y servicios','Localiza negocios en Guinea Ecuatorial por nombre, actividad o ciudad. Consulta la ficha de cada empresa y sus datos de contacto.','header-directories'],
 '/empleos/'=>['Empleos en Guinea Ecuatorial','Busca ofertas por puesto y ubicación, publica una vacante y encuentra profesionales en Guinea Ecuatorial.','header-jobs'],
 '/buscar-empleo/'=>['Buscar empleo','Filtra vacantes por puesto, localidad, fecha y categoría para encontrar una oferta de trabajo.','header-jobs'],
 '/buscar-talento/'=>['Buscar talento','Encuentra profesionales por especialidad y ubicación para cubrir las vacantes de tu empresa.','jobs'],
 '/comunidad-whatsapp/'=>['Canales y grupos de WhatsApp','Busca comunidades por categoría y comparte un canal o grupo en el directorio de UMA.','header-community'],
 '/transporte/'=>['Transporte y movilidad','Encuentra transporte en Guinea Ecuatorial y consulta rutas, vehículos y empresas.','header-transport'],
 '/buscar-transporte/'=>['Buscar transporte','Consulta servicios de transporte y filtra por tipo de vehículo o ubicación.','transport'],
 '/rutas-de-transporte/'=>['Rutas y horarios','Consulta las rutas y los horarios disponibles para organizar tu viaje.','transport'],
 '/video-stock/'=>['Vídeos de anuncios','Descubre productos y servicios de Guinea Ecuatorial en vídeo.','electronics'],
 '/aplicacion/'=>['Aplicaciones de UMA','Consulta cómo participar en las pruebas de UMA y cómo instalar la aplicación desde Google Play.','phones'],
 '/contacto/'=>['Contacto','Habla con UMA para resolver dudas sobre anuncios, publicaciones y campañas de publicidad.','services'],
 '/seguridad/'=>['Seguridad','Consulta las recomendaciones de seguridad para utilizar tu cuenta y publicar anuncios en UMA.','services'],
 '/terminos/'=>['Términos y condiciones','Consulta las condiciones de uso de la web y las aplicaciones de Un Millón de Anuncios.','services'],
 '/privacidad/'=>['Política de privacidad','Consulta qué información recoge UMA, para qué se utiliza y cómo ejercer tus derechos.','services'],
 '/cookies/'=>['Política de cookies','Conoce cómo utiliza las cookies Un Millón de Anuncios.','services'],
 '/aviso-legal/'=>['Aviso legal','Consulta la información legal de Un Millón de Anuncios.','services'],
 '/contacto-legal/'=>['Contacto legal','Consulta las vías de contacto para cuestiones legales relacionadas con UMA.','services'],
 '/roles-permisos/'=>['Roles y permisos','Conoce las funciones de los distintos tipos de cuenta en UMA.','services'],
 '/transporte-legal/'=>['Condiciones de transporte','Consulta las condiciones de los servicios de movilidad de UMA.','transport'],
 '/ayuda-transporte/'=>['Ayuda de transporte','Encuentra orientación para buscar y solicitar transporte en UMA.','transport'],
 '/servicios-digitales/'=>['Servicios digitales','Descubre los servicios digitales de UMA para dar a conocer tu empresa.','marketing'],
 '/nuestros-servicios/'=>['Servicios de UMA','Consulta los servicios de anuncios, transporte, empleo y promoción para negocios en Guinea Ecuatorial.','services'],
 '/sobre-nosotros/'=>['Sobre UMA','Conoce Un Millón de Anuncios y sus servicios para particulares y empresas.','home'],
 '/metodos-de-pago/'=>['Métodos de pago','Infórmate sobre las opciones de pago de los servicios de UMA.','bank'],
 '/educacion/'=>['Educación','Consulta los anuncios de educación y formación en Guinea Ecuatorial.','education'],
 '/inmobiliarias/'=>['Inmobiliarias','Busca anuncios de inmuebles en venta o alquiler en Guinea Ecuatorial.','realestate'],
 '/tiendas-productos/'=>['Tiendas y productos','Explora productos y tiendas en Guinea Ecuatorial.','supermarket'],
 ];
}

function uma163_metadata($route,$preview) {
 if($preview||(string)get_option('blog_public','1')!=='1')return null;
 $path=explode('?',$route,2)[0];
 // Only an actual public permalink can contribute a listing title.
 if($path==='/anuncios/'&&is_singular(['mv_listing','post','uma_transport'])){
  $id=(int)get_queried_object_id();
  if(!$id||get_post_status($id)!=='publish'||get_post_field('post_password',$id)!==''
   ||!is_post_publicly_viewable($id)||(function_exists('uma156_expired')&&uma156_expired($id)))return null;
  $link=get_permalink($id);
  $title=wp_strip_all_tags((string)get_post_field('post_title',$id,'raw'));
  if(!$link||trim($title)==='')return null;
  return [$title,'Consulta este anuncio y sus datos de contacto en UMA.','home',$link];
 }
 if($path==='/categorias/'&&is_category()){
  $id=(int)get_queried_object_id();
  $link=get_category_link($id);
  if(!$id||is_wp_error($link)||!$link)return null;
  return [wp_strip_all_tags((string)single_cat_title('',false)),'Descubre los anuncios de esta categoría en Guinea Ecuatorial.','categories',$link];
 }
 if($path!==$route)return null;
 $aliases=[
  '/planes/'=>'/planes-publicidad/','/planes-de-pago/'=>'/planes-publicacion/',
  '/espacios-publicitarios/'=>'/planes-publicidad/','/tarifas-comerciales/'=>'/planes-publicidad/',
  '/buscar-directorios/'=>'/directorios/','/directorio-empresarial/'=>'/directorios/',
  '/empresas/'=>'/directorios/','/catalogos/'=>'/directorios/',
  '/canales-y-redes/'=>'/comunidad-whatsapp/','/canales-de-whatsapp/'=>'/comunidad-whatsapp/',
  '/grupos-de-whatsapp/'=>'/comunidad-whatsapp/'
 ];
 $target=$aliases[$path]??$path;
 $pages=uma163_sections();
 if(!isset($pages[$target]))return null;
 return array_merge($pages[$target],[home_url($target)]);
}

function uma163_document($html,$route,$preview) {
 $entry=uma163_metadata($route,$preview);
 $brand='Un Millón de Anuncios';
 $title=$entry?$entry[0].' | '.$brand:$brand;
 $head='<title>'.esc_html($title).'</title>';
 if(!$entry){
  if(!headers_sent())header('X-Robots-Tag: noindex, nofollow, noarchive');
  $head.='<meta name="robots" content="noindex,nofollow,noarchive">';
 }else{
  [,$description,$scene,$url]=$entry;
  $image=get_stylesheet_directory_uri().'/app/assets/assets/promo158-'.$scene.'.webp';
  $head.='<link rel="canonical" href="'.esc_url($url).'">';
  foreach(['description'=>$description,'twitter:card'=>'summary_large_image','twitter:title'=>$title,
    'twitter:description'=>$description,'twitter:image'=>$image,'twitter:image:alt'=>$entry[0]] as $key=>$value){
   $head.='<meta name="'.$key.'" content="'.esc_attr($value).'">';
  }
  foreach(['og:type'=>'website','og:locale'=>'es_GQ','og:site_name'=>$brand,'og:title'=>$title,
   'og:description'=>$description,'og:url'=>$url,'og:image'=>$image,'og:image:alt'=>$entry[0]] as $key=>$value){
   $head.='<meta property="'.$key.'" content="'.esc_attr($value).'">';
  }
  $schema=['@context'=>'https://schema.org','@type'=>$route==='/'?'WebSite':'WebPage','name'=>$entry[0],
    'description'=>$description,'url'=>$url,'image'=>$image,'inLanguage'=>'es'];
  $head.='<script type="application/ld+json">'.wp_json_encode($schema,JSON_HEX_TAG|JSON_HEX_AMP|JSON_HEX_APOS|JSON_HEX_QUOT).'</script>';
 }
 $html=preg_replace('~<title>.*?</title>|<meta\s+name="description"[^>]*>|<link\s+rel="canonical"[^>]*>~is','',$html);
 $html=str_replace('<html>','<html lang="es">',$html);
 $html=str_replace('</head>',$head.'</head>',$html);
 if($entry){
  $links='';$pages=uma163_sections();
  foreach(['/planes-publicacion/','/planes-publicidad/','/directorios/','/empleos/','/comunidad-whatsapp/','/privacidad/'] as $path){
   $links.='<li><a href="'.esc_url(home_url($path)).'">'.esc_html($pages[$path][0]).'</a></li>';
  }
  $alt='<noscript><main><h1>'.esc_html($entry[0]).'</h1><p>'.esc_html($entry[1]).'</p><p>Activa JavaScript para usar la aplicación.</p><ul>'.$links.'</ul></main></noscript>';
  $html=str_replace('<body>','<body>'.$alt,$html);
 }
 return $html;
}
