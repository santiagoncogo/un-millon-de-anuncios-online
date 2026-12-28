<?php
defined('ABSPATH') || exit;

/** Only WordPress images explicitly selected for the two live campaign groups. */
function uma162_caption_selection() {
    if (!function_exists('uma515_options')) return [];
    $o = uma515_options();
    if (($o['campaign_mode'] ?? '') !== 'custom') return [];
    $groups = [];
    foreach (['square'=>'mobile_images', 'wide'=>'images'] as $group=>$key) {
        if (!is_string($o[$key] ?? null) || trim($o[$key]) === '') continue;
        $ids = array_slice(array_unique(array_map('trim', explode(',', $o[$key]))), 0, 60);
        foreach ($ids as $id) {
            if (preg_match('/^[1-9][0-9]{0,14}$/D', $id)) $groups[$group][] = (int)$id;
        }
    }
    return $groups;
}

function uma162_caption_active($id) {
    if (function_exists('uma159_promo_active')) return uma159_promo_active($id);
    // Earlier themes may lack the helper. Honor the same visibility restrictions.
    foreach (['uma_campaign_', '_uma_campaign_'] as $prefix) {
        foreach (['active','enabled','status','start','end'] as $key) {
            $value = get_post_meta($id, $prefix.$key, true);
            if ($value === '') continue;
            if (!is_scalar($value)) return false;
            if ($key === 'active' || $key === 'enabled') {
                if (!filter_var($value, FILTER_VALIDATE_BOOLEAN)) return false;
            } elseif ($key === 'status') {
                if (!in_array($value, ['active','enabled','publish','published'], true)) return false;
            } else {
                $stamp = preg_match('/^[0-9]+$/D', (string)$value) ? (int)$value : strtotime((string)$value);
                if (!$stamp || ($key === 'start' ? $stamp > time() : $stamp <= time())) return false;
            }
        }
    }
    return true;
}

function uma162_caption_path($url) {
    if (!is_string($url) || $url === '') return '';
    $site = rtrim(home_url('/'), '/');
    $path = str_starts_with($url, $site.'/') ? substr($url, strlen($site)) : $url;
    // These routes include the new public plan screens not known to earlier themes.
    if (preg_match('~^/(?:planes-publicidad|planes-de-pago|espacios-publicitarios|tarifas-comerciales|solicitud-publicidad|planes-publicacion|planes|publicar|publicar-anuncio|transporte|publicar-transporte|solicitar-transporte|empleos|buscar-empleo|publicar-empleo|categorias|directorios|crear-directorio|comunidad-whatsapp|grupos-de-whatsapp|canales-de-whatsapp|contactar-publicidad|publicidad|solicitar-publicidad|inmobiliarias|educacion|tiendas-productos|aplicacion)/?$~D', $path)) {
        return rtrim($path, '/').'/';
    }
    // Query links require the theme's live listing status and expiry checks.
    return function_exists('uma159_promo_path') ? uma159_promo_path($url) : '';
}

function uma162_caption_image($url) {
    if (!is_string($url) || strlen($url) > 1024) return false;
    $base = wp_get_upload_dir()['baseurl'] ?? '';
    $site = rtrim(home_url('/'), '/');
    if (!is_string($base) || !str_starts_with($site, 'https://') ||
        !str_starts_with($base, $site.'/') || !str_starts_with($url, rtrim($base, '/').'/')) return false;
    return (bool)preg_match('~^/(?:[a-z0-9_-]+/)*[a-z0-9_-][a-z0-9_.-]*\.(?:jpe?g|png|webp|avif)$~iD', substr($url, strlen($site)));
}

function uma162_campaign_captions($reply, $handler, $request) {
    if ($request->get_route() !== '/uma-flutter/v1/campaigns' || $request->get_method() !== 'GET'
        || ($handler['callback'] ?? '') !== 'uma156_campaign_groups' || !($reply instanceof WP_REST_Response)
        || $reply->get_status() !== 200) return $reply;
    $data = $reply->get_data();
    if (!is_array($data) || !is_array($data['square'] ?? null) || !is_array($data['wide'] ?? null)
        || count($data['square']) > 60 || count($data['wide']) > 60) return $reply;
    $changed = false;
    foreach (uma162_caption_selection() as $group=>$ids) {
        if (!$data[$group]) continue;
        // Match by exact group, URL and target. Never add media to the original reply.
        $owners = [];
        foreach ($ids as $id) {
            $src = wp_get_attachment_image_url($id, 'large');
            if (uma162_caption_image($src)) $owners[$src][] = $id;
        }
        foreach ($data[$group] as $i=>$item) {
            if (!is_array($item) || !is_string($item['image'] ?? null) || isset($item['caption'])) continue;
            $matches = $owners[$item['image']] ?? [];
            if (count($matches) !== 1) continue;
            $id = $matches[0];
            $post = get_post($id);
            if (!$post || $post->post_type !== 'attachment' || !in_array($post->post_status, ['inherit','publish'], true)
                || $post->post_password !== '' || !wp_attachment_is_image($id) || !uma162_caption_active($id)) continue;
            if (!empty($post->post_parent)) {
                $parent = get_post($post->post_parent);
                if (!$parent || $parent->post_status !== 'publish' || $parent->post_password !== '' || !is_post_publicly_viewable($parent)) continue;
            }
            if (get_post_status($id) !== 'publish') continue;
            $target = get_post_meta($id, 'uma_campaign_link', true);
            $expected = uma162_caption_path($target === '' ? '/planes-publicacion/' : $target);
            if (!$expected || $expected !== uma162_caption_path($item['path'] ?? null)) continue;
            // WordPress's public Caption field only. No content, alt text, EXIF, or attachment IDs.
            $caption = uma161_plain($post->post_excerpt ?? '', 120);
            if ($caption === '') continue;
            $data[$group][$i]['caption'] = $caption;
            $changed = true;
        }
    }
    if ($changed) $reply->set_data($data);
    return $reply;
}
// Run after the theme has authorized any additional portrait campaigns.
add_filter('rest_request_after_callbacks', 'uma162_campaign_captions', 30, 3);

function uma162_caption_changed($id) {
    if (!function_exists('uma157_changed')) return;
    foreach (uma162_caption_selection() as $ids) {
        if (in_array((int)$id, $ids, true)) {uma157_changed('campaigns'); return;}
    }
}
add_action('edit_attachment', 'uma162_caption_changed');
add_action('delete_attachment', 'uma162_caption_changed');
