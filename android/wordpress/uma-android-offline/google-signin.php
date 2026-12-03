<?php
defined('ABSPATH') || exit;

// Preserve the full WordPress callback as one Google OAuth parameter.
function uma_android_google_authorization_url($url) {
    if (($_GET['action'] ?? '') !== 'uma1500_social_start' || ($_GET['provider'] ?? '') !== 'google') return $url;
    $parts = wp_parse_url($url);
    if (($parts['scheme'] ?? '') !== 'https' || ($parts['host'] ?? '') !== 'accounts.google.com' ||
        !in_array($parts['path'] ?? '', array('/o/oauth2/v2/auth', '/o/oauth2/auth'), true)) return $url;
    parse_str($parts['query'] ?? '', $params);
    $callback = admin_url('admin-post.php') . '?action=uma1500_social_callback';
    if (($params['redirect_uri'] ?? '') !== $callback || ($params['provider'] ?? '') !== 'google') return $url;
    $params['redirect_uri'] = $callback . '&provider=google';
    unset($params['provider']);
    return 'https://accounts.google.com' . $parts['path'] . '?' . http_build_query($params, '', '&', PHP_QUERY_RFC3986);
}
add_filter('wp_redirect', 'uma_android_google_authorization_url', 99);

add_action('wp_footer', function () {
    if (!is_page('registro') || is_user_logged_in() || !function_exists('uma1500_social_start_url')) return;
    ?>
    <template id="uma-register-google">
        <p><a class="uma1500-social-btn uma1500-social-google" href="<?php echo esc_url(uma1500_social_start_url('google')); ?>"><?php echo esc_html__('Continuar con Google', 'uma2268'); ?></a></p>
    </template>
    <script>
    (() => {
        const form = document.getElementById('mv-rest-register-form');
        const link = document.getElementById('uma-register-google');
        if (form && link && !document.querySelector('a.uma1500-social-google')) {
            form.after(link.content.cloneNode(true));
        }
    })();
    </script>
    <?php
}, 50);
