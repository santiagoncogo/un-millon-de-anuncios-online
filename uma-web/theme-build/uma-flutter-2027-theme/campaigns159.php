<?php
defined('ABSPATH') || exit;
// Add validated custom portrait banners to the existing c159 contain-fit strip.
// Preserve the plugin's reply, anonymous access checks and horizontal campaigns.
function uma159_promo_path($url, $image = false) {
    if (!is_string($url) || $url === '' || strlen($url) > 1024 || preg_match('/[\x00-\x20\x7f\\\\]/', $url)) return '';
    if (!$image && $url[0] === '/' && !str_starts_with($url, '//')) $url = home_url($url);
    $u = wp_parse_url($url);
    if (!is_array($u) || ($u['scheme'] ?? '') !== 'https' || ($u['host'] ?? '') !== wp_parse_url(home_url('/'), PHP_URL_HOST)
        || ($u['port'] ?? 443) !== 443 || isset($u['user']) || isset($u['pass']) || isset($u['fragment'])) return '';
    $path = $u['path'] ?? '';
    if ($image) {
        $upload = wp_get_upload_dir();
        $base = wp_parse_url($upload['baseurl'] ?? '', PHP_URL_PATH);
        if (isset($u['query']) || !is_string($base) || trim($base, '/') === '' || !str_starts_with($path,rtrim($base, '/').'/')) return '';
        if (!preg_match('~^/(?:[a-z0-9_-]+/)*[a-z0-9_-][a-z0-9_.-]*\.(?:jpe?g|png|webp|avif)$~iD', $path)) return '';
        return $path;
    }
    if (isset($u['query'])) {
        if ($path !== '/anuncios/' || !preg_match('/^id=([1-9][0-9]{0,14})$/D',$u['query'],$m)) return '';
        $target = get_post((int)$m[1]);
        if (!$target || $target->post_status !== 'publish' || $target->post_password !== '' || !is_post_publicly_viewable($target)
            || !function_exists('uma156_listing') || !uma156_listing($target->ID)
            || !function_exists('uma156_expired') || uma156_expired($target->ID)
            || get_post_meta($target->ID,'mv_archived',true) || get_post_meta($target->ID,'mv_suspended',true)
            || get_post_meta($target->ID,'mv_expired',true)) return '';
        return $path.'?'.$u['query'];
    }
    return preg_match('~^/(?:planes-publicacion|planes|publicar|publicar-anuncio|transporte|publicar-transporte|solicitar-transporte|empleos|buscar-empleo|publicar-empleo|categorias|directorios|crear-directorio|comunidad-whatsapp|grupos-de-whatsapp|canales-de-whatsapp|contactar-publicidad|publicidad|solicitar-publicidad|inmobiliarias|educacion|tiendas-productos|aplicacion)/?$~D',$path)
        ? rtrim($path,'/').'/' : '';
}
function uma159_promo_active($id) {
    // The module's primary selector is the list of mobile_images. Also honor
    // explicit per-attachment visibility and time restrictions when present.
    foreach (['active','enabled','status','start','end'] as $key) {
        foreach (['uma_campaign_', '_uma_campaign_'] as $prefix) {
            $value = get_post_meta($id,$prefix.$key,true);
            if ($value === '') continue;
            if (!is_scalar($value)) return false;
            if ($key === 'active' || $key === 'enabled') {
                if (!filter_var($value,FILTER_VALIDATE_BOOLEAN)) return false;
            } elseif ($key === 'status') {
                if (!in_array($value,['active','enabled','publish','published'],true)) return false;
            } else {
                $stamp = preg_match('/^[0-9]+$/D',(string)$value) ? (int)$value : strtotime((string)$value);
                if (!$stamp || ($key === 'start' ? $stamp > time() : $stamp <= time())) return false;
            }
        }
    }
    return true;
}
function uma159_extra_campaigns($reply,$handler,$request) {
    if ($request->get_route() !== '/uma-flutter/v1/campaigns' || $request->get_method() !== 'GET'
        || ($handler['callback'] ?? '') !== 'uma156_campaign_groups' || !($reply instanceof WP_REST_Response)
        || $reply->get_status() !== 200 || !function_exists('uma515_options')) return $reply;
    $data = $reply->get_data();
    if (!is_array($data['square'] ?? null) || !is_array($data['wide'] ?? null) || count($data['square']) >= 60) return $reply;
    $o = uma515_options();
    $ids = $o['mobile_images'] ?? '';
    if (($o['campaign_mode'] ?? '') !== 'custom' || !is_string($ids) || trim($ids) === '') return $reply;
    $seen = [];
    foreach (['square','wide'] as $group) foreach ($data[$group] as $entry) {
        if (is_string($entry['image'] ?? null)) $seen[wp_parse_url($entry['image'],PHP_URL_PATH)] = true;
    }
    $start = count($data['square']);
    $selected = array_slice(array_unique(array_map('trim',explode(',',$ids))),0,60);
    foreach ($selected as $raw) {
        if (count($data['square']) >= 60) break;
        if (!preg_match('/^[1-9][0-9]{0,14}$/D',$raw)) continue;
        $id = (int)$raw;
        $post = get_post($id);
        if (!$post || $post->post_type !== 'attachment' || !in_array($post->post_status,['inherit','publish'],true)
            || $post->post_password !== '' || get_post_status($id) !== 'publish' || !wp_attachment_is_image($id)) continue;
        if (!empty($post->post_parent)) {
            $parent = get_post($post->post_parent);
            if (!$parent || $parent->post_status !== 'publish' || $parent->post_password !== '' || !is_post_publicly_viewable($parent)) continue;
        }
        $meta = wp_get_attachment_metadata($id);
        $w = (int)($meta['width'] ?? 0); $h = (int)($meta['height'] ?? 0);
        if ($w <= 0 || $h <= 0 || $w >= 0.9*$h || !uma159_promo_active($id)) continue;
        $src = wp_get_attachment_image_url($id,'large');
        $sig = uma159_promo_path($src,true);
        if (!$sig || isset($seen[$sig])) continue;
        $link = get_post_meta($id,'uma_campaign_link',true);
        $path = uma159_promo_path($link === '' ? '/planes-publicacion/' : $link);
        if (!$path) continue;
        $url = esc_url_raw($src);
        if ($url === '' || $url !== $src) continue;
        $seen[$sig] = true;
        $data['square'][] = ['image'=>$url,'path'=>$path,'title'=>sanitize_text_field($post->post_title)];
    }
    if ($start !== count($data['square'])) $reply->set_data($data);
    return $reply;
}
add_filter('rest_request_after_callbacks','uma159_extra_campaigns',10,3);
