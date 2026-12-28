<?php
defined('ABSPATH') || exit;

// Use the same VIEW events and local rolling window as uma-public-metrics.php.
// One database round trip for both periods. Global sessions are counted
// independently because a single session can appear in several countries.
function uma160_visit_snapshot() {
    global $wpdb;
    if (!function_exists('uma_pm_window') || !function_exists('uma_pm_source_ready')) return null;
    $key = 'uma160_visits_v1_'.get_current_blog_id().'_'.substr(md5(wp_timezone()->getName()),0,8);
    $cached = get_transient($key);
    if (is_array($cached) && isset($cached['total'],$cached['last24'],$cached['countries'],$cached['generated_at'])) return $cached;
    $table = uma_pm_source_ready();
    if (!is_string($table) || !preg_match('/^[A-Za-z0-9_]+$/D',$table)) return null;
    $window = uma_pm_window();
    $start = $window['start_local'];
    $end = $window['end_local'];
    $measures = "COUNT(*) AS n_all, COUNT(CASE WHEN created_at >= %s THEN 1 END) AS n_day,
        COUNT(DISTINCT NULLIF(session_hash,'')) AS s_all,
        COUNT(DISTINCT CASE WHEN created_at >= %s THEN NULLIF(session_hash,'') END) AS s_day";
    $where = "FROM `{$table}` WHERE event_type='view' AND created_at <= %s";
    $sql = "SELECT NULL AS iso, {$measures},
        COUNT(CASE WHEN device_type='móvil' THEN 1 END) AS mobile,
        COUNT(CASE WHEN device_type='escritorio' THEN 1 END) AS desktop,
        COUNT(CASE WHEN device_type='tablet' THEN 1 END) AS tablet,
        COUNT(CASE WHEN device_type='móvil' AND created_at >= %s THEN 1 END) AS mobile24,
        COUNT(CASE WHEN device_type='escritorio' AND created_at >= %s THEN 1 END) AS desktop24,
        COUNT(CASE WHEN device_type='tablet' AND created_at >= %s THEN 1 END) AS tablet24
        {$where}
        UNION ALL
        SELECT UPPER(TRIM(country_code)) AS iso, {$measures}, 0,0,0,0,0,0 {$where}
        AND TRIM(country_code) REGEXP '^[A-Za-z]{2}$' AND UPPER(TRIM(country_code)) NOT IN ('XX','ZZ')
        GROUP BY UPPER(TRIM(country_code))";
    $rows = $wpdb->get_results($wpdb->prepare($sql,[$start,$start,$start,$start,$start,$end,$start,$start,$end]),ARRAY_A);
    if (!is_array($rows) || !$rows || $wpdb->last_error) return null;
    $result = null;
    $countries = [];
    foreach ($rows as $row) {
        if (!array_key_exists('iso',$row)) return null;
        $item = [];
        foreach (['total'=>'n_all','last24'=>'n_day','sessions'=>'s_all','sessions24'=>'s_day'] as $field=>$index) {
            $item[$field] = uma_pm_count($row[$index] ?? null);
            if ($item[$field] === null) return null;
        }
        if ($item['last24'] > $item['total'] || $item['sessions24'] > $item['last24'] || $item['sessions'] > $item['total']) return null;
        if ($row['iso'] === null) {
            $result = $item;
            foreach (['mobile','desktop','tablet'] as $type) {
                foreach (['','24'] as $suffix) {
                    $n = uma_pm_count($row[$type.$suffix] ?? null);
                    if ($n === null) return null;
                    $result['devices'.$suffix][$type] = $n;
                }
            }
        } elseif ($item['total'] && ($code = uma_pm_country_code($row['iso']))) {
            $countries[] = ['code'=>$code] + $item;
        }
    }
    if ($result === null) return null;
    usort($countries, static fn($a,$b)=>($b['total'] <=> $a['total']) ?: strcmp($a['code'],$b['code']));
    $result['unknown'] = $result['total'] - array_sum(array_column($countries,'total'));
    $result['unknown24'] = $result['last24'] - array_sum(array_column($countries,'last24'));
    if ($result['unknown'] < 0 || $result['unknown24'] < 0) return null;
    $result['countries'] = $countries;
    $result['generated_at'] = $window['generated_at'];
    set_transient($key,$result,60);
    return $result;
}

function uma160_visits_rest($request) {
    try {
        $data = uma160_visit_snapshot();
        if (!$data) throw new RuntimeException();
        $lang = $request->get_param('lang');
        if (!in_array($lang,['es','fr','en','pt','zh','ar'],true)) $lang = 'es';
        // Geographic centroids from the parent's static map, never device GPS.
        $map = function_exists('uma1560_country_coordinates') ? uma1560_country_coordinates() : [];
        foreach ($data['countries'] as $i=>$row) {
            $code = $row['code'];
            $data['countries'][$i]['name'] = function_exists('uma1800_country_name') ? uma1800_country_name($code,$lang) : $code;
            $point = $map[$code] ?? [];
            foreach (['lat'=>90,'lon'=>180] as $k=>$bound) {
                $data['countries'][$i][$k] = is_numeric($point[$k] ?? null) && abs($point[$k]) <= $bound ? (float)$point[$k] : null;
            }
        }
        $response = new WP_REST_Response(['success'=>true,'data'=>$data],200);
        $response->header('Cache-Control','private, no-cache, must-revalidate');
        return $response;
    } catch (Throwable $e) {
        $response = new WP_REST_Response(['success'=>false],503);
        $response->header('Cache-Control','no-store');
        return $response;
    }
}
add_action('rest_api_init', static function() {
    register_rest_route('uma/v1','/visits',['methods'=>'GET','permission_callback'=>'__return_true','callback'=>'uma160_visits_rest']);
});

// The Flutter home shell exits before wp_footer. Record a visible landing
// once, never the counters' polling requests. No outgoing geo lookup.
function uma160_view_allowed() {
    if (($_SERVER['HTTP_DNT'] ?? '') === '1' || ($_SERVER['HTTP_SEC_GPC'] ?? '') === '1') return false;
    if (preg_match('/bot|crawler|spider|headless|preview|slurp/i',$_SERVER['HTTP_USER_AGENT']??'')) return false;
    if (function_exists('wp_has_consent') && !wp_has_consent('statistics-anonymous')) return false;
    return (bool)apply_filters('uma160_anonymous_home_views',true);
}

function uma160_home_beacon($html) {
    if (!function_exists('mv_site_analytics_table') || !uma160_view_allowed()
        || str_contains($html,'mv-native-site-analytics') || str_contains($html,'uma160-home-view')) return $html;
    $ticket = time().'-'.wp_generate_uuid4();
    $config = wp_json_encode([
        'path'=>wp_make_link_relative(rest_url('uma/v1/home-view')),
        'ticket'=>$ticket.'.'.wp_hash('uma160-home:'.$ticket)
    ],JSON_HEX_TAG|JSON_HEX_AMP|JSON_HEX_APOS|JSON_HEX_QUOT);
    if (!$config) return $html;
    $js = <<<'JS'
<script id="uma160-home-view">
(function(cfg){
  'use strict';
  var done=false;
  function record(){
    if(done||document.visibilityState!=='visible'||navigator.doNotTrack==='1'||navigator.globalPrivacyControl||
       document.getElementById('mv-native-site-analytics')||navigator.webdriver)return;
    if(typeof window.wp_has_consent==='function'&&!window.wp_has_consent('statistics-anonymous'))return;
    try {
      var dest=new URL(cfg.path,location.origin);
      if(dest.origin!==location.origin)return;
      var now=Date.now(),key='uma160_visible_home',seen=Number(sessionStorage.getItem(key));
      if(seen>0&&now>=seen&&now-seen<300000)return;
      var sid=sessionStorage.getItem('mv_site_session_v1');
      if(!sid){
        var random=crypto.getRandomValues(new Uint8Array(16));
        sid=Array.from(random,function(x){return x.toString(16).padStart(2,'0');}).join('');
        sessionStorage.setItem('mv_site_session_v1',sid);
      }
      done=true;
      fetch(dest.href,{method:'POST',mode:'same-origin',credentials:'same-origin',redirect:'error',
        referrerPolicy:'no-referrer',cache:'no-store',headers:{'Content-Type':'application/json'},
        body:JSON.stringify({session_id:sid,ticket:cfg.ticket})}).then(function(r){
          if(r.ok)sessionStorage.setItem(key,String(now));
        }).catch(function(){});
    } catch(e){}
  }
  document.addEventListener('visibilitychange',record);
  document.addEventListener('wp_listen_for_consent_change',record);
  setTimeout(record,450);
})(__UMA_CFG__);
</script>
JS;
    return str_replace('</body>',str_replace('__UMA_CFG__',$config,$js).'</body>',$html);
}

function uma160_home_write($request) {
    global $wpdb;
    $answer = static function($status) {
        $response = new WP_REST_Response(['success'=>$status < 300],$status);
        $response->header('Cache-Control','private, no-store');
        return $response;
    };
    if (!uma160_view_allowed() || !function_exists('mv_site_session_hash') || !function_exists('mv_site_device')
        || !function_exists('uma_pm_source_ready') || get_option('uma158_theme_visual_enabled','0') !== '1') return $answer(403);
    $origin = $_SERVER['HTTP_ORIGIN']??'';
    if ($origin !== rtrim(home_url('/'),'/') || ($_SERVER['HTTP_SEC_FETCH_SITE']??'same-origin') !== 'same-origin') return $answer(403);
    $body = $request->get_json_params();
    if (!is_array($body) || count($body)!==2 || !is_string($body['session_id']??null)
        || !preg_match('/^[a-zA-Z0-9_-]{12,64}$/D',$body['session_id']) || !is_string($body['ticket']??null)
        || !preg_match('/^(\d{10}-[a-f0-9-]{36})\.([a-f0-9]{32,64})$/D',$body['ticket'],$m)) return $answer(400);
    $age = time() - (int)substr($m[1],0,10);
    if ($age < 0 || $age > 300 || !hash_equals(wp_hash('uma160-home:'.$m[1]),$m[2])) return $answer(403);
    $table = uma_pm_source_ready();
    if (!$table) return $answer(503);
    // Share the classic five-minute window for this tab. No IP, user,
    // coordinates, referrer, titles, query strings or raw device identifiers.
    $sid = $body['session_id'];
    $dedupe = 'mv_site_view_'.md5($sid.'|/');
    $used = 'uma160_seen_'.$m[1];
    if (get_transient($dedupe) || get_transient($used)) return $answer(202);
    if (!set_transient($used,1,310)) return $answer(503);
    // Only local country hints. Do not call mv_site_geo's third-party fallback.
    $country = '';
    foreach (['GEOIP_COUNTRY_CODE','HTTP_CF_IPCOUNTRY','HTTP_X_GEOIP_COUNTRY_CODE','HTTP_X_COUNTRY_CODE'] as $header) {
        $candidate = uma_pm_country_code($_SERVER[$header]??'');
        if ($candidate && $candidate!=='NA') { $country = $candidate; break; }
    }
    $saved = $wpdb->insert($table,[
        'event_type'=>'view','session_hash'=>mv_site_session_hash($sid),'route'=>'/','content_type'=>'inicio',
        'country_code'=>$country ?: null,'device_type'=>mv_site_device($_SERVER['HTTP_USER_AGENT']??''),
        'created_at'=>current_time('mysql')
    ]);
    if (!$saved) { delete_transient($used); return $answer(503); }
    set_transient($dedupe,1,300);
    return $answer(201);
}
add_action('rest_api_init', static function() {
    register_rest_route('uma/v1','/home-view',['methods'=>'POST','permission_callback'=>'__return_true','callback'=>'uma160_home_write']);
});
