<?php
defined('ABSPATH') || exit;

// Presentation hints only. Neither header establishes identity or permissions.
function uma_installed_play_client($request): bool {
    $agent = trim((string) $request->get_header('user-agent'));
    $package = trim((string) $request->get_header('x-requested-with'));
    // The Flutter Android and desktop clients use the default dart:io agent.
    if (preg_match('~^Dart/[0-9]~i', $agent)) return true;
    // Do not hide the banner in other apps' in-app browsers (e.g. WhatsApp).
    if (preg_match('~^com\.unmillondeanuncios\.app(?:\.local)?$~iD', $package)) return true;
    return (bool) preg_match('~(?:^|[\s;(])(?:com\.unmillondeanuncios\.app(?:\.local)?|UMA[-_ ]?(?:Android|WebView|Native)|UMA/[0-9.]+)(?=$|[\s;)/])~i', $agent);
}

function uma_installed_play_notice(string $text): bool {
    $text = trim((string) preg_replace('/\s+/u', ' ', $text));
    // Match the release heading and legacy invitations handled by home161.dart.
    // Ordinary announcements that happen to mention Google Play remain visible.
    return (bool) preg_match('~^(?:'
        .'UMA \d+(?:\.\d+){1,3}(?: \(\d+\))? (?:ya está en la prueba cerrada de|para Android ya está en|ya está en) Google Play(?:[. ]|$)'
        .'|¿Ya participas en la prueba de UMA\? Abre Google Play'
        .'|(?:Actualización disponible|Nueva versión)(?: de UMA)? en Google Play\b'
        .')~iu', $text);
}

function uma_installed_play_response($response, $server, $request) {
    $route = rtrim($request->get_route(), '/');
    if (!in_array($route, ['/uma-hybrid/v1/home', '/uma-flutter/v1/revisions'], true)
        || !in_array($request->get_method(), ['GET','HEAD'], true)
        || !($response instanceof WP_REST_Response) || $response->get_status() !== 200) return $response;
    $payload = $response->get_data();
    if (($payload['success'] ?? false) !== true || !is_array($payload['data'] ?? null)) return $response;

    $installed = uma_installed_play_client($request);
    // Preserve any existing Vary tokens. The anonymous revision probe can keep
    // its original short shared cache on the web. App responses are never shared.
    $response->header('Vary', 'User-Agent, X-Requested-With', false);
    if ($installed || $route === '/uma-hybrid/v1/home') {
        $response->header('Cache-Control', 'private, no-store, max-age=0, must-revalidate');
        do_action('litespeed_control_set_nocache', 'UMA installed app presentation');
    }
    if (!$installed) return $response;

    if ($route === '/uma-flutter/v1/revisions') {
        // Invalidate the old home response on the next probe. Keep the marker
        // stable between edits and do not advertise a missing hybrid plugin.
        $marker = $payload['data']['home'] ?? null;
        if (!is_string($marker) || !preg_match('/^[0-9a-f]{32}$/D', $marker)) return $response;
        $payload['data']['home'] = substr(hash('sha256', 'uma-installed-play-v1:'.$marker), 0, 32);
    } else {
        if (($payload['schema'] ?? null) !== 1 || !is_string($payload['data']['notice'] ?? null)) return $response;
        if (uma_installed_play_notice($payload['data']['notice'])) $payload['data']['notice'] = '';
        // Suppress the delayed tester dialog even on sideloaded APKs. Neither
        // the signed-in inbox, securityBuild nor Play Core uses this switch.
        $payload['data']['invitations'] = false;
    }
    $response->set_data($payload);
    return $response;
}
// Run after uma161_marker (priority 20) has attached the real home revision.
add_filter('rest_post_dispatch', 'uma_installed_play_response', 99, 3);
