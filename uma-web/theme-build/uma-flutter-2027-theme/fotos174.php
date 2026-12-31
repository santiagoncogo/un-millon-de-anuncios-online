<?php
/** Revisión por anuncio y adjunto. No escribe sobre los archivos ni publica anuncios. */
namespace UMA\Fotos174;
defined('ABSPATH') || exit;

const POLICY='uma174_require_approval';
const RECORD='_uma174_photo_review';
const STATES=['legacy'=>'Heredada','approved'=>'Aprobada','pending'=>'En revisión','rejected'=>'Rechazada'];

function positive($value){
    return (is_int($value)||is_string($value))&&preg_match('/^[1-9]\d{0,14}$/D',(string)$value)?(int)$value:0;
}
function strict_mode(){return get_option(POLICY,'0')!=='0';}
function public_listing($id){
    if(!$id)return false;
    $post=get_post($id);
    if(!$post||$post->post_status!=='publish'||$post->post_password!==''||
        !in_array($post->post_type,['post','mv_listing'],true)||!is_post_publicly_viewable($post))return false;
    if(function_exists('uma156_listing')){
        if(!uma156_listing($id))return false;
    }elseif($post->post_type==='post'&&get_post_meta($id,'mv_is_marketplace',true)!=='1')return false;
    foreach(['mv_suspended','mv_archived','mv_expired','mv_requires_payment','mv_paid_request_pending'] as $flag)
        if(get_post_meta($id,$flag,true))return false;
    $trial=get_option('uma_android_private_trial',[]);
    if(!empty($trial['owner'])&&(int)$trial['owner']===(int)$post->post_author&&(int)($trial['until']??0)>=time())return false;
    if(function_exists('uma156_expired'))return !uma156_expired($id);
    $expires=get_post_meta($id,'mv_expires_at',true);
    if($expires==='')return true;
    $ts=is_numeric($expires)?(int)$expires:(is_string($expires)?strtotime($expires.' UTC'):false);
    return $ts!==false&&($ts===0||$ts>time());
}
function gallery($id){
    $ids=[positive(get_post_thumbnail_id($id))];
    foreach(['mv_gallery_ids','_uma_gallery_ids','mv_gallery'] as $key){
        $values=get_post_meta($id,$key,true);
        if(!is_array($values))continue;
        foreach($values as $v)$ids[]=positive(is_array($v)?($v['id']??null):$v);
    }
    return array_values(array_unique(array_filter($ids)));
}
// The feed usually uses a resized variant, not the original URL. Bind the decision to
// the original attachment AND the set of WordPress-generated URLs seen by the reviewer.
function attachment($listing,$image){
    if(!$image||!in_array($image,gallery($listing),true))return null;
    $post=get_post($image);
    if(!$post||$post->post_type!=='attachment'||$post->post_status!=='inherit'||
        $post->post_password!==''||!in_array((int)$post->post_parent,[0,$listing],true)||
        !in_array($post->post_mime_type,['image/jpeg','image/webp','image/png','image/avif','image/gif'],true))return null;
    $url=wp_get_attachment_url($image);
    if(!$url||!str_starts_with($url,home_url('/')))return null;
    $urls=[$url];
    $meta=wp_get_attachment_metadata($image,true);
    if(is_array($meta)){
        $files=[$meta['original_image']??null];
        foreach((array)($meta['sizes']??[]) as $size)$files[]=$size['file']??null;
        foreach($files as $name){
            if(is_string($name)&&$name!==''&&basename($name)===$name&&!str_contains($name,'\\'))
                $urls[]=dirname($url).'/'.$name;
        }
    }
    $urls=array_values(array_unique($urls));
    sort($urls,SORT_STRING);
    $stamp=hash('sha256',wp_json_encode([$listing,$image,$url,$urls,$post->post_modified_gmt,$meta['filesize']??null]));
    return ['stamp'=>$stamp,'urls'=>$urls,'original'=>$url];
}
function decisions($listing){
    if(!metadata_exists('post',$listing,RECORD))return [];
    $stored=get_post_meta($listing,RECORD,true);
    return is_array($stored)?$stored:null;
}
function state($row,$asset){
    if(!$asset)return 'pending';
    if($row===null)return 'legacy';
    if(!is_array($row)||($row['stamp']??null)!==$asset['stamp']||
       !in_array($row['state']??null,['pending','approved','rejected'],true))return 'pending';
    return $row['state'];
}
function image_urls($item){
    $values=[];
    foreach(['url','original_url','full_url','full'] as $field){
        if(!empty($item[$field]))$values[]=$item[$field];
    }
    foreach((array)($item['sizes']??[]) as $size)if(!empty($size['url']))$values[]=$size['url'];
    foreach($values as $v)if(!is_string($v))return [];
    return $values;
}
function marked($value){
    return is_scalar($value)&&in_array(strtolower(trim((string)$value)),['1','yes','true','on'],true);
}
function permitted($image){
    foreach(['moderation_status','review_status','post_status','status','state'] as $key){
        $status=$image[$key]??'';
        if(!is_string($status)||!in_array(strtolower(trim($status)),['','publish','published','approved','accepted','public','active','visible','allowed','ok','inherit'],true))return false;
    }
    foreach(['approved','visible','public'] as $key){
        if(array_key_exists($key,$image)&&!marked($image[$key]))return false;
    }
    foreach(['suspended','archived','expired','blocked','rejected','pending','hidden','removed','disabled','password_protected','private_test','mv_suspended','mv_archived','mv_expired'] as $key)
        if(marked($image[$key]??false))return false;
    return true;
}

function filter_item($item,$required,$route_id=0){
    if(!is_array($item))return $item;
    $id=positive($item['id']??null);
    $required=$required||(array_key_exists('image_approval_required',$item)&&$item['image_approval_required']!==false);
    if($required)$item['image_approval_required']=true;
    $review=$id?decisions($id):null;
    if($required||$review!==[]){
        // Legacy scalar covers cannot prove attachment identity or a valid decision.
        foreach(['thumbnail','thumbnail_url','image','image_url','featured_image','featured_image_url',
                 'cover','cover_url','gallery','gallery_urls','photos','photo_url'] as $cover)unset($item[$cover]);
    }
    if(!array_key_exists('images',$item))return $item;
    $images=$item['images'];$item['images']=[];
    if(!$id||($route_id&&$route_id!==$id)||!is_array($images)||($item['status']??'')!=='publish')return $item;
    if($review===null||($required&&!$review)||!public_listing($id))return $item;
    $visibility=$item;
    unset($visibility['state']); // Address data may use this key for the geographical region.
    if(!permitted($visibility))return $item;
    // Resized versions of a rejected image cannot be reintroduced by omitting its ID.
    $blocked=[];$denied=[];
    foreach($images as $image){
        if(!is_array($image)||permitted($image))continue;
        if($key=positive($image['id']??null))$denied[$key]=true;
        foreach(image_urls($image) as $url)$blocked[hash('sha256',explode('#',$url,2)[0])]=true;
    }
    foreach($review as $entry){
        if(!is_array($entry))return $item;
        if(($entry['state']??null)!=='approved')foreach((array)($entry['urls']??[]) as $digest){
            if(is_string($digest))$blocked[$digest]=true;
        }
    }
    foreach($images as $image){
        if(!is_array($image)||!permitted($image))continue;
        $key=positive($image['id']??null);
        $urls=image_urls($image);
        if(!$urls||isset($denied[$key]))continue;
        foreach($urls as $url)if(isset($blocked[hash('sha256',explode('#',$url,2)[0])]))continue 2;
        if($key&&isset($review[$key])){
            $asset=attachment($id,$key);
            if(state($review[$key],$asset)!=='approved'||array_diff($urls,$asset['urls']))continue;
            $image['moderation_status']='approved';
        }elseif($required)continue;
        $item['images'][]=$image;
    }
    return $item;
}

function filter_response($response,$server,$request){
    if(!($response instanceof \WP_REST_Response)||$response->get_status()!==200||
       !in_array($request->get_method(),['GET','HEAD'],true)||
       !preg_match('~^/uma/v1/listings(?:/([1-9][0-9]{0,14}))?/?$~D',$request->get_route(),$route))return $response;
    $body=$response->get_data();
    if(!is_array($body)||($body['success']??true)!==true||!is_array($body['data']??null))return $response;
    $required=strict_mode();
    if(isset($route[1])){
        $body['data']=filter_item($body['data'],$required,(int)$route[1]);
    }elseif(is_array($body['data']['items']??null)){
        $rows=$body['data']['items'];
        $ids=[];
        foreach($rows as $row){
            if(!is_array($row))continue;
            $id=positive($row['id']??null);
            if($id)$ids[]=$id;
        }
        if($ids)update_meta_cache('post',$ids);
        // Check the current post even in legacy mode. Prime individual media only for reviewed galleries.
        if(function_exists('_prime_post_caches')){
            $prime=$ids;
            foreach(array_unique($ids) as $id){
                $review=decisions($id);
                if(!$review)continue;
                foreach($review as $key=>$entry){
                    if(($entry['state']??null)==='approved'&&positive($key))$prime[]=(int)$key;
                }
            }
            if($prime)_prime_post_caches(array_values(array_unique($prime)),false,true);
        }
        foreach($rows as $i=>$row)$rows[$i]=filter_item($row,$required);
        $body['data']['items']=$rows;
    }
    $response->set_data($body);
    $response->header('Cache-Control','private, no-store, max-age=0');
    do_action('litespeed_control_set_nocache','UMA photo moderation');
    return $response;
}
// Run before WordPress projects _fields, which can remove the attachment and listing IDs.
add_filter('rest_post_dispatch',__NAMESPACE__.'\\filter_response',1,3);

function changed(){
    if(function_exists('uma157_changed'))uma157_changed('listings');
    else update_option('uma157_rev_listings',str_replace('-','',wp_generate_uuid4()),false);
}
function fail($message,$status){
    wp_die(esc_html($message),'UMA',['response'=>$status,'back_link'=>true]);
}
// Existing revision hooks cover thumbnails but not gallery changes or file replacements.
foreach(['added_post_meta','updated_post_meta','deleted_post_meta'] as $event){
    add_action($event,static function($mid,$id,$field){
        if(in_array($field,['mv_gallery_ids','_uma_gallery_ids','mv_gallery'],true)){
            if(public_listing($id))changed();
            return;
        }
        if(!in_array($field,['_wp_attached_file','_wp_attachment_metadata'],true))return;
        $parent=(int)wp_get_post_parent_id($id);
        if($parent&&metadata_exists('post',$parent,RECORD)&&public_listing($parent))changed();
    },15,3);
}
function token($listing,$image,$asset,$decision){
    return 'uma174_photo_'.$listing.'_'.$image.'_'.$asset['stamp'].'_'.hash('sha256',wp_json_encode($decision));
}
function editable($listing,$image){
    return $listing&&$image&&current_user_can('manage_options')&&current_user_can('edit_post',$listing)&&
        current_user_can('edit_post',$image)&&public_listing($listing);
}
function save(){
    if(($_SERVER['REQUEST_METHOD']??'')!=='POST'||!current_user_can('manage_options')){
        fail('Se requiere una cuenta de administración.',403);return;
    }
    $target=$_POST['decision']??null;
    if(in_array($target,['strict','inherit'],true)){
        check_admin_referer('uma174_policy_'.(strict_mode()?'strict':'inherit'));
        if(($_POST['confirm']??null)!=='yes'){fail('Confirma el cambio de política.',400);return;}
        update_option(POLICY,$target==='strict'?'1':'0',false);
        if(strict_mode()!==($target==='strict')){fail('No se guardó la política.',500);return;}
    }else{
        if(!in_array($target,['pending','approved','rejected'],true)){fail('Estado desconocido.',400);return;}
        $listing=positive($_POST['listing']??null);
        $image=positive($_POST['photo']??null);
        if(!editable($listing,$image)){fail('No se puede revisar este anuncio.',403);return;}
        $asset=attachment($listing,$image);
        $before=decisions($listing);
        if(!$asset||$before===null){fail('La galería cambió. Vuelve a abrir la revisión.',409);return;}
        check_admin_referer(token($listing,$image,$asset,$before[$image]??null));
        $after=$before;
        $after[$image]=['state'=>$target,'stamp'=>$asset['stamp'],'urls'=>array_map(static fn($url)=>hash('sha256',$url),$asset['urls']),'time'=>time()];
        if(metadata_exists('post',$listing,RECORD))update_post_meta($listing,RECORD,$after,$before);
        else add_post_meta($listing,RECORD,$after,true);
        if((decisions($listing)[$image]??null)!==$after[$image]){
            fail('Hubo otra modificación. Revisa la galería de nuevo.',409);return;
        }
    }
    changed();
    $args=page_args()+['guardado'=>'1'];
    foreach(['anuncio','pagina'] as $key)if($n=positive($_POST[$key]??null))$args[$key]=$n;
    wp_safe_redirect(add_query_arg($args,panel_url()),303);
    exit;
}
add_action('admin_post_uma174_photo',__NAMESPACE__.'\\save');

function hidden($key,$value){
    echo '<input type="hidden" name="'.esc_attr($key).'" value="'.esc_attr($value).'">';
}
function form($action,$listing,$page){
    echo '<form method="post" action="'.esc_url(admin_url('admin-post.php')).'">';
    hidden('action','uma174_photo');hidden('_wpnonce',wp_create_nonce($action));
    if($listing)hidden('anuncio',$listing);
    hidden('pagina',$page);
}
function panel_url(){return admin_url(defined('UMA175_PHOTO_TOOLS')?'tools.php':'themes.php');}
function page_args(){return defined('UMA175_PHOTO_TOOLS')?['page'=>'uma175-fotos']:['page'=>'uma-centro','fotos'=>'1'];}
function link($page=1){
    return add_query_arg(page_args()+['pagina'=>$page],panel_url());
}
function page(){
    if(!current_user_can('manage_options'))return;
    $query=positive($_GET['anuncio']??null);
    $page=max(1,min(100000,positive($_GET['pagina']??null)));
    $required=strict_mode();
    echo '<div class="wrap"><a href="'.esc_url(defined('UMA175_PHOTO_TOOLS')?admin_url('tools.php'):admin_url('themes.php?page=uma-centro')).'">← Volver</a><h1>Fotos del carrusel</h1>';
    if(($_GET['guardado']??null)==='1')echo '<div class="notice notice-success"><p>Cambios guardados. Los clientes los recibirán al sincronizar los anuncios.</p></div>';
    echo '<p>Las decisiones afectan a las fotos de cada anuncio en el catálogo y la ficha de UMA. Se conservan los archivos originales. Los enlaces directos ya compartidos pueden seguir funcionando.</p>';
    echo '<div class="card" style="max-width:760px"><h2>'.($required?'Aprobación individual activa':'Visibilidad heredada del anuncio publicado').'</h2>';
    echo '<p>En revisión y Rechazada siempre ocultan la foto. Aprobar permite mostrarla si el anuncio y el servicio de origen siguen autorizados.</p>';
    form('uma174_policy_'.($required?'strict':'inherit'),$query,$page);
    echo '<p><label><input type="checkbox" name="confirm" value="yes" required> '.($required?
        'Entiendo que recuperar la visibilidad heredada puede mostrar fotos sin decisión individual.':
        'Ya he revisado la galería. Entiendo que exigir aprobación individual puede ocultar todas las fotos, incluidas las nuevas, hasta aprobarlas.').'</label></p>';
    echo '<button type="submit" name="decision" value="'.($required?'inherit':'strict').'" class="button">'.($required?'Recuperar visibilidad heredada':'Exigir aprobación individual').'</button></form></div>';
    echo '<form method="get" action="'.esc_url(panel_url()).'" style="margin:18px 0">';
    foreach(page_args() as $name=>$value)hidden($name,$value);
    echo '<label>Número de anuncio <input name="anuncio" type="number" min="1" value="'.($query?:'').'"></label> <button class="button">Buscar</button> <a href="'.esc_url(link()).'">Ver todos</a></form>';
    $args=['post_type'=>['post','mv_listing'],'post_status'=>'publish','has_password'=>false,
        'posts_per_page'=>10,'paged'=>$page,'orderby'=>['date'=>'DESC','ID'=>'DESC'],'ignore_sticky_posts'=>true];
    if($query){$args['p']=$query;$args['paged']=1;}
    $results=new \WP_Query($args);
    $shown=0;
    foreach($results->posts as $post){
        $id=(int)$post->ID;
        if(!public_listing($id)||!current_user_can('edit_post',$id))continue;
        $ids=gallery($id);
        if(!$ids)continue;
        $rows=decisions($id);
        if($rows===null)continue;
        echo '<h2>#'.$id.' · '.esc_html(wp_strip_all_tags($post->post_title)).'</h2>';
        echo '<div style="display:grid;gap:12px;grid-template-columns:repeat(auto-fit,minmax(min(230px,100%),1fr))">';
        foreach($ids as $photo){
            if(!current_user_can('edit_post',$photo)||!($asset=attachment($id,$photo)))continue;
            $shown++;
            $prior=$rows[$photo]??null;
            $state=state($prior,$asset);
            $src=wp_get_attachment_image_url($photo,'medium')?:$asset['original'];
            echo '<div class="card" style="padding:12px;margin:0"><img loading="lazy" src="'.esc_url($src).'" alt="Foto '.(int)$photo.'" style="width:100%;height:180px;object-fit:contain;background:#f5f6f7">';
            echo '<p><strong>Foto '.(int)$photo.' · '.esc_html(STATES[$state]).'</strong> · <a href="'.esc_url($asset['original']).'" target="_blank" rel="noreferrer">Ampliar</a></p>';
            form(token($id,$photo,$asset,$prior),$query,$page);
            hidden('listing',$id);hidden('photo',$photo);
            foreach(['approved'=>'Aprobar','pending'=>'En revisión','rejected'=>'Rechazar'] as $key=>$label){
                echo '<button class="button'.($key==='approved'?' button-primary':'').'" type="submit" name="decision" value="'.$key.'" style="margin:3px">'.esc_html($label).'</button>';
            }
            echo '</form></div>';
        }
        echo '</div>';
    }
    if(!$shown)echo '<p>No hay fotos aptas para revisar en esta página. Solo se muestran anuncios públicos, vigentes y editables con adjuntos de su propia galería.</p>';
    if(!$query){
        if($page>1)echo '<a class="button" href="'.esc_url(link($page-1)).'">Anterior</a> ';
        if($page<$results->max_num_pages)echo '<a class="button" href="'.esc_url(link($page+1)).'">Siguiente</a>';
    }
    echo '</div>';
}
