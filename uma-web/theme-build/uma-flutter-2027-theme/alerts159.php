<?php
defined('ABSPATH') || exit;
// The Flutter shell exits before wp_footer(). Mount only the existing
// device controls, with their own worker scope and their own consent flow.
function uma159_browser_controls($html) {
    if (!is_string($html) || stripos($html, '</body>') === false ||
        strpos($html, 'umawn-settings-dialog') !== false ||
        !function_exists('umawn_device_dialog') || !function_exists('umawn_assets') ||
        !function_exists('wp_styles') || !function_exists('wp_scripts') || !is_ssl()) return $html;
    $level = ob_get_level();
    try {
        ob_start();
        umawn_assets();
        wp_styles()->do_items(['umawn-device']);
        umawn_device_dialog();
        echo '<button type="button" id="uma159-open-device" data-umawn-open hidden></button>';
        wp_scripts()->do_items(['umawn-device'], 1);
        $fragment = ob_get_clean();
        if (!is_string($fragment) || strpos($fragment, 'umawn-settings-dialog') === false ||
            strpos($fragment, 'UMAWN_CONFIG') === false) return $html;
        $fragment .= <<<'HTML'
<script>
(function(){
 const button=document.getElementById('uma159-open-device');
 const dialog=document.getElementById('umawn-settings-dialog');
 if(!button || !dialog || typeof dialog.showModal!=='function')return;
 const login=dialog.querySelector('[data-umawn-login] a');
 if(login)login.setAttribute('href','/perfil/');
 const ready=()=>{if(window.UMAWN && !window.UMAWNPlatform?.native)button.setAttribute('data-ready','1');};
 ready();
 window.addEventListener('load',ready,{once:true});
})();
</script>
HTML;
        return str_replace('</body>', $fragment.'</body>', $html);
    } catch (Throwable $failure) {
        while (ob_get_level() > $level) ob_end_clean();
        return $html;
    }
}
