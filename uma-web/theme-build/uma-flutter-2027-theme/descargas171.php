<?php
/** Centro de descargas de UMA. No se aceptan URL, roles ni versiones de la petición. */
namespace UMA\Descargas171;
defined('ABSPATH') || exit;
const PUBLIC_PATH='/descargas/';
const STAFF_PATH='/uma-estudio/descargas/';
const TEST_LINK='https://play.google.com/apps/testing/com.unmillondeanuncios.app';
const PLAY_LINK='https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app';
const NAMES=['es'=>'Español','en'=>'English','fr'=>'Français','pt'=>'Português','zh'=>'中文','ar'=>'العربية'];
function param($name) {
    return isset($_GET[$name]) && is_string($_GET[$name]) ? sanitize_key(wp_unslash($_GET[$name])) : '';
}
function authorized($legacy=false) {
    if(!is_ssl() || !class_exists('UMA_Studio_Downloads131'))return false;
    $user=$legacy ? \UMA_Studio_Downloads131::reader() : wp_get_current_user();
    if(!$user || empty($user->ID) || !\UMA_Studio_Downloads131::staff($user))return false;
    if(is_callable(['UMA171_Distribution','canDownload'])){
        return \UMA171_Distribution::canDownload($user) ? $user : false;
    }
    return $user;
}
function catalog($user,$lang){
    $data=['uma'=>[],'studio'=>[]];
    $flags=['days'=>7,'play'=>'closed','join'=>true];
    if(is_callable(['UMA171_Distribution','manifest'])){
        $public=\UMA171_Distribution::manifest(null,['platform'=>'web','lang'=>$lang]);
        $flags=($public['prompts']??[])+$flags;
        $rows=$public['releases']??[];
        if($user)$rows=array_merge($rows,\UMA171_Distribution::manifest($user,['lang'=>$lang])['releases']??[]);
        foreach($rows as $r){
            $app=$r['app']??''; $p=$r['platform']??'';
            if(!isset($data[$app]) || ($app==='studio'&&!$user) || !in_array($p,['windows','android'],true) ||
                ($r['channel']??'')!=='direct'||($r['status']??'')!=='published' ||
                ($r['package']??'')!==($app==='uma'?'com.unmillondeanuncios.app':'online.uma.studio') ||
                ($r['availability']??'')!==($app==='uma'?'public':'private')||
                !preg_match('/^[a-f0-9]{64}$/D',$r['sha256']??'') || ($r['size']??0)<=0)continue;
            $url=$app==='uma' ? 'https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download/v'.$r['version'].'/UMA-'.$r['version'].'-'.($p==='android'?'Android.apk':'Setup-x64.exe')
                : admin_url('admin-post.php','https').'?action=uma171_file&platform='.$p.'&code='.$r['code'];
            if($r['url']===$url)$data[$app][$p]=$r;
        }
    }elseif(function_exists('UMA\Centro168\catalog')){
        $m=\UMA\Centro168\catalog(\UMA\Centro168\pins());
        foreach($m['releases']??[] as $r)$data['uma'][$r['platform']]=$r;
    }
    if($user && !isset($data['studio']['android']) && is_callable(['UMA_Studio_Downloads131','fileinfo'])){
        // Only allow the exact signed package checked independently. The Bridge also checks the user's nonce on each download.
        $catalog=WP_PLUGIN_DIR.'/uma-studio-bridge/releases131/catalog.php';
        $entries=is_readable($catalog)?require $catalog:[];
        $legacy=$entries['1.14.3']??[];
        if(($legacy['filename']??null)==='UMA-Studio-1.14.3-Android.apk' && ($legacy['number']??null)===24 &&
           ($legacy['size']??null)===1612089 && ($legacy['digest']??'')==='667db93be156e89a7064d2581d836b333abb674ca828bd4a70d0a9cd95d13a17' &&
           ($stream=\UMA_Studio_Downloads131::fileinfo('1.14.3',$legacy))){
            fclose($stream);
            $data['studio']['android']=['version'=>'1.14.3','code'=>24,'date'=>'Android 8+','compatibility'=>'','size'=>$legacy['size'],
              'notes'=>'UMA Studio · Android','sha256'=>$legacy['digest'],
              'url'=>add_query_arg(['apk'=>'1.14.3','verificar'=>wp_create_nonce('ust-release-'.$user->ID.'-1.14.3')],home_url(STAFF_PATH))];
        }
    }
    return [$data,$flags];
}
function labels($lang){
    $loc=array_search($lang,array_keys(NAMES),true);
    $labels=<<<'I18N'
downloads|Descargas|Downloads|Téléchargements|Downloads|下载|التنزيلات
about|Productos, servicios, empresas, empleo y transporte en Guinea Ecuatorial.|Products, services, businesses, jobs and transport in Equatorial Guinea.|Produits, services, entreprises, emplois et transport en Guinée équatoriale.|Produtos, serviços, empresas, emprego e transporte na Guiné Equatorial.|赤道几内亚的商品、服务、企业、工作和交通。|منتجات وخدمات وشركات ووظائف ونقل في غينيا الاستوائية.
access|Acceso web|Web access|Accès web|Versão web|网页版|نسخة الويب
home|Ir a la web|Open website|Ouvrir le site|Abrir site|打开网站|فتح الموقع
staff|Administración y moderación para el equipo autorizado.|Management and moderation for authorized staff.|Gestion et modération pour le personnel autorisé.|Gestão e moderação para a equipa autorizada.|仅供获授权团队管理和审核。|الإدارة والإشراف للفريق المخوّل.
choose|Elegir plataforma|Choose platform|Choisir une plateforme|Escolher plataforma|选择平台|اختيار المنصة
join|Participa como tester de Un Millón de Anuncios|Join the Un Millón de Anuncios test|Testez Un Millón de Anuncios|Participe no teste de Un Millón de Anuncios|参加 Un Millón de Anuncios 测试|شارك في اختبار Un Millón de Anuncios
help|Solicita acceso si lo necesitas. Usa la cuenta de Google autorizada, acepta participar e instala desde Google Play.|Request access if needed. Sign in to the approved Google account, join the test and install from Google Play.|Demandez l’accès si nécessaire. Utilisez le compte Google autorisé, acceptez le test et installez via Google Play.|Peça acesso se necessário. Use a conta Google autorizada, aceite o teste e instale pelo Google Play.|如有需要请先申请权限，使用获准的 Google 账号加入测试，再从 Google Play 安装。|اطلب الوصول عند الحاجة. استخدم حساب Google المصرح له، ثم انضم إلى الاختبار وثبّت التطبيق من Google Play.
joinbtn|Participar como tester|Join the test|Participer au test|Participar no teste|加入测试|المشاركة في الاختبار
already|Ya soy tester|I am a tester|Je participe déjà|Já sou testador|我已加入测试|أنا مشارك بالفعل
play|Abrir Google Play|Open Google Play|Ouvrir Google Play|Abrir Google Play|打开 Google Play|فتح Google Play
install|Instalar desde Google Play|Install from Google Play|Installer depuis Google Play|Instalar pelo Google Play|从 Google Play 安装|التثبيت من Google Play
later|Más tarde|Later|Plus tard|Mais tarde|稍后|لاحقًا
details|Ver opciones de prueba|View testing options|Voir les options de test|Ver opções de teste|查看测试选项|عرض خيارات الاختبار
mine|Ya tengo la aplicación|I already have the app|J’ai déjà l’application|Já tenho a aplicação|已安装应用|لدي التطبيق بالفعل
keep|Si instalaste la aplicación desde Google Play, actualízala allí con la misma cuenta. Conserva tu instalación.|If you installed from Google Play, update there with the same account. Keep your installation.|Si vous avez installé via Google Play, mettez à jour avec le même compte, sans désinstaller.|Se instalou pelo Google Play, atualize lá com a mesma conta. Mantenha a instalação.|如通过 Google Play 安装，请使用同一账号在该商店更新，无需卸载。|إذا ثبّت التطبيق من Google Play فحدّثه هناك بالحساب نفسه دون إلغاء التثبيت.
wait|El instalador verificado aún no está disponible. Puedes usar la web.|The verified installer is not available yet. Use the web version.|L’installeur vérifié est indisponible. Utilisez le site.|O instalador verificado ainda não está disponível. Use a web.|已验证的安装程序尚不可用，请使用网页版。|ملف التثبيت الموثوق غير متاح حاليًا. يمكنك استخدام الموقع.
apk|Descargar APK|Download APK|Télécharger l’APK|Descarregar APK|下载 APK|تنزيل APK
win|Descargar Un Millón de Anuncios para Windows|Download Un Millón de Anuncios for Windows|Télécharger Un Millón de Anuncios pour Windows|Descarregar Un Millón de Anuncios para Windows|下载 Windows 版 Un Millón de Anuncios|تنزيل Un Millón de Anuncios لنظام Windows
work|Instaladores del equipo|Staff installers|Installateurs de l’équipe|Instaladores da equipa|团队安装程序|ملفات تثبيت الفريق
refresh|Comprobar actualizaciones|Check for updates|Rechercher des mises à jour|Procurar atualizações|检查更新|التحقق من التحديثات
direct|Descarga directa|Direct download|Téléchargement direct|Transferência direta|直接下载|تنزيل مباشر
news|Novedades|What’s new|Nouveautés|Novidades|更新内容|المستجدات
request|Solicitar acceso|Request access|Demander l’accès|Pedir acesso|申请访问|طلب الوصول
account|Mi cuenta|My account|Mon compte|Minha conta|我的账户|حسابي
open|Abrir aplicación|Open app|Ouvrir l’application|Abrir aplicação|打开应用|فتح التطبيق
I18N;
    $out=[];foreach(explode("\n",$labels) as $line){$c=explode('|',$line);$out[$c[0]]=$c[$loc+1];}return $out;
}
function card($r,$key,$app,$l){
    if(!$r)return;
    $label=$app==='studio'?'UMA Studio · '.($key==='android'?'Android':'Windows'):$l[$key==='android'?'apk':'win'];
    ?><div class="file"><h3><?=esc_html($l['direct'])?></h3>
    <p><bdi><?=esc_html($r['version'])?> (<?=(int)$r['code']?>)</bdi> · <?=esc_html($r['date'])?> · <bdi><?=esc_html(number_format_i18n($r['size']/1048576,2))?> MiB</bdi></p>
    <p><?=esc_html($r['compatibility']??($key==='android'?'Android 7+':'Windows x64'))?></p>
    <a class="cta" rel="noreferrer" href="<?=esc_url($r['url'])?>"><?=esc_html($label)?></a>
    <details><summary><?=esc_html($l['news'])?> · SHA-256</summary><p><?=esc_html($r['notes'])?></p><code dir="ltr"><?=esc_html($r['sha256'])?></code></details></div><?php
}
function render($user,$target,$lang,$platform){
    [$data,$flags]=catalog($user,$lang);
    $l=labels($lang);$app=($user&&$target==='studio')?'studio':'uma';
    $aud=$flags['audience']??'all';
    $invited=($flags['testers']??true)===true && ($aud==='all'||$aud==='untested'||($aud==='members'&&is_user_logged_in())||($aud==='visitors'&&!is_user_logged_in()));
    $days=max(1,min(365,(int)$flags['days']));$prod=$flags['play']==='production';
    $join=in_array($flags['play'],['closed','open'],true)&&$flags['join']===true;
    $logo=get_stylesheet_directory_uri().'/app/assets/assets/logo.webp';
    $home=home_url('/');$account=home_url('/perfil/');
    ?><!doctype html><html lang="<?=$lang?>" dir="<?=$lang==='ar'?'rtl':'ltr'?>"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1"><meta name="robots" content="noindex"><title><?=$l['downloads']?> · Un Millón de Anuncios</title>
    <style>
    *{box-sizing:border-box}body{margin:0;font:16px/1.5 system-ui,sans-serif;background:#f4f8f5;color:#142f24}a,button,summary{color:#08633a;font:inherit;font-weight:650;cursor:pointer}button,select{border:0;background:transparent}a{text-decoration:none}a:hover,summary:hover{text-decoration:underline}button,a.cta,select{padding:10px 14px;border-radius:10px;min-height:44px}a.cta,form button{display:inline-flex;align-items:center;background:#08703e;color:white}header{background:white;border-bottom:1px solid #dce7df}nav,main{width:min(100% - 32px,980px);margin:auto}nav,.line,.row,.switch{display:flex;align-items:center;gap:12px;flex-wrap:wrap}nav{padding:12px 0}.brand{margin-inline-end:auto;display:flex;align-items:center;gap:10px}select{color:#17442f;max-width:115px;border:1px solid #e3eae4}img{width:56px;height:56px;object-fit:contain;border-radius:12px}.brand img{width:170px;height:48px;border-radius:0}.brand b{display:none}main{padding:32px 0 54px}h1{font-size:clamp(26px,4vw,35px);line-height:1.2;margin:0 0 24px}h2{font-size:clamp(21px,3vw,27px);line-height:1.2;margin:0 0 4px}h3{font-size:18px;line-height:1.35;margin:8px 0}p{margin:6px 0 15px;color:#405b50}.line{flex-wrap:nowrap;margin-bottom:20px}.line p{margin:0}.group{background:white;border:1px solid #d9e6dd;border-radius:20px;padding:clamp(16px,3vw,30px);margin-bottom:20px}.group.highlight{border-color:#70af8c}.switch{border-bottom:1px solid #dce7df;margin-bottom:20px;gap:6px}.switch button{border-radius:12px 12px 0 0;border-bottom:3px solid transparent}.switch button[aria-pressed=true]{background:#e8f6ed;border-color:#08703e}.pane{min-width:0}.invite{padding:18px;border-radius:14px;background:#f0f7f2}.row{gap:6px;margin:8px 0}.thin{font-size:14px;margin:15px 0 4px}summary{padding:9px 0}code{overflow-wrap:anywhere}details{margin-top:12px}.file{margin:16px 0}.close{font-size:22px;float:right}html[dir=rtl] .close{float:left}button:hover{background:#e3f2e8}form button:hover{background:#054d2c}button:focus-visible,a:focus-visible,select:focus-visible{outline:3px solid #df970d;outline-offset:2px}footer{display:flex;justify-content:space-between;flex-wrap:wrap;gap:12px}.group[id=studio] .cta{background:#174269}.group[id=studio] .switch button[aria-pressed=true]{color:#174269;background:#eff5fa;border-color:#174269}[hidden]{display:none!important}
    @media(max-width:620px){main{padding-top:22px}.switch{gap:0}.switch button{flex:1;font-size:14px;padding:8px 5px}.brand img{width:clamp(88px,31vw,135px);height:38px}nav{font-size:14px;gap:8px}select{padding:7px 6px;max-width:91px}.line{align-items:flex-start}.line img{height:46px;width:46px}.line p{font-size:14px;margin-top:6px}.row a.cta{justify-content:center;width:100%}.row button{padding:9px}.invite{padding:13px}.group{border-radius:14px}.close{padding:2px 8px}.brand b{display:none}}@media(prefers-reduced-motion:reduce){*{scroll-behavior:auto}}
    </style></head><body data-platform="<?=esc_attr($platform)?>" data-days="<?=$days?>" data-invite="<?=$invited?1:0?>" data-current="<?=$app?>">
    <header><nav><a class="brand" href="<?=esc_url($home)?>"><img alt="UMA" src="<?=esc_url($logo)?>"><b>Un Millón de Anuncios</b></a><a href="<?=esc_url($account)?>"><?=$l['account']?></a><select aria-label="Idioma" id="locale"><?php foreach(NAMES as $key=>$label):?><option value="<?=$key?>" <?=$key===$lang?'selected':''?>><?=$label?></option><?php endforeach;?></select></nav></header>
    <main><h1><?=$l['downloads']?></h1>
    <?php foreach($user?['uma','studio']:['uma'] as $key):$staff=$key==='studio';$direct=$data[$key];$web=$staff?home_url('/uma-estudio/'):$home;?>
    <section class="group <?=$key===$app?'highlight':''?>" id="<?=$key?>">
    <div class="line"><img alt="" src="<?=esc_url($staff?home_url('/uma-estudio/studio-icon.png'):get_stylesheet_directory_uri().'/app/icons/Icon-192.png')?>"><div><h2><?=$staff?'UMA Studio':'Un Millón de Anuncios'?></h2><p><?=$l[$staff?'staff':'about']?></p></div></div>
    <div class="switch" role="group" aria-label="<?=$l['choose']?>"><?php foreach(['android'=>'Android','windows'=>'Windows','web'=>$l['access']] as $p=>$label):?><button type="button" data-platform="<?=$p?>"><?=$label?></button><?php endforeach;?></div>
    <div class="pane" data-panel="android"><h3>Android</h3>
    <?php if(!$staff&&$join):?>
    <div class="invite" id="invite"><button class="close" aria-label="<?=$l['later']?>" data-click="later">×</button>
    <h3><?=$l['join']?></h3><p><?=$l['help']?></p><div class="row"><a class="cta" href="<?=TEST_LINK?>" rel="noreferrer"><?=$l['joinbtn']?></a><button data-click="later"><?=$l['later']?></button><button data-click="tester"><?=$l['already']?></button><button data-click="installed"><?=$l['mine']?></button></div>
    <details><summary><?=$l['request']?></summary><?php if(is_user_logged_in()&&is_callable(['UMA171_Distribution','testerForm']))echo \UMA171_Distribution::testerForm();else echo '<a href="'.esc_url($account).'">'.$l['account'].'</a>';?></details>
    </div><button data-click="reset" hidden><?=$l['details']?></button>
    <?php endif;if(!$staff&&($prod||$join)):?><p class="thin"><?=$l['keep']?></p><a class="<?=$prod?'cta':'play'?>" href="<?=PLAY_LINK?>" rel="noreferrer"><?=$prod?$l['install']:$l['play']?></a><?php endif;
    card($direct['android']??null,'android',$key,$l);
    if(!$staff&&!isset($direct['android'])&&!$prod&&!$join):?><p><?=$l['wait']?></p><?php endif;?></div>
    <div class="pane" data-panel="windows"><h3>Windows · x64</h3>
    <?php if(!$staff&&!isset($direct['windows'])):?><p><?=$l['wait']?></p><a class="cta" href="<?=esc_url($web)?>"><?=$l['home']?></a><?php endif;card($direct['windows']??null,'windows',$key,$l);?></div>
    <div class="pane" data-panel="web"><a class="cta" href="<?=esc_url($web)?>"><?=$l['home']?></a></div>
    <?php if($staff):?><div class="row"><a class="cta" href="<?=esc_url(home_url(STAFF_PATH.'?equipo=1'))?>"><?=$l['work']?></a><a href="<?=esc_url($web)?>"><?=$l['home']?></a></div><?php endif;?>
    </section><?php endforeach;?><footer><a href="<?=esc_url($home)?>"><?=$l['home']?></a><a href="<?=esc_url(add_query_arg(['app'=>$app,'mv_lang'=>$lang],home_url(PUBLIC_PATH)))?>"><?=$l['refresh']?></a></footer></main>
    <script>
    (function(){
      'use strict';
      const one=s=>document.querySelector(s), b=document.body.dataset;
      const detected=navigator.userAgentData?.platform||navigator.platform||'';
      const mobile=/Android/i.test(detected+' '+navigator.userAgent);
      const windows=/^Win/i.test(detected);
      const target=['android','windows','web'].includes(b.platform)?b.platform:mobile?'android':windows?'windows':matchMedia('(display-mode: standalone)').matches?'web':'android';
      for(const el of document.querySelectorAll('.group')){
        function activate(key){
          for(const t of el.querySelectorAll('[data-platform]'))t.setAttribute('aria-pressed',t.dataset.platform===key?'true':'false');
          for(const p of el.querySelectorAll('[data-panel]'))p.hidden=p.dataset.panel!==key;
        }
        for(const t of el.querySelectorAll('[data-platform]'))t.onclick=()=>activate(t.dataset.platform);
        activate(target);
      }
      one('#locale').onchange=e=>{const u=new URL(location.href);u.searchParams.set('mv_lang',e.target.value);location.assign(u.href)};
      const focus=document.getElementById(b.current);
      if(focus!==one('.group')&&focus)focus.scrollIntoView({block:'start'});
      const k='uma.install.171';let pref={};
      try{pref=JSON.parse(localStorage.getItem(k)||'{}')||{}}catch(_){}
      if(!pref||typeof pref!=='object'||Array.isArray(pref))pref={};
      if(!one('#invite'))return;
      function display(force){
        let hide=!force&&(b.invite!=='1'||pref.tester===true||pref.installed===true||Number(pref.until)>Date.now()||matchMedia('(display-mode: standalone)').matches);
        one('#invite').hidden=hide;one('[data-click=reset]').hidden=!hide;
      }
      display(false);
      for(const btn of document.querySelectorAll('[data-click]'))btn.onclick=()=>{
        const choice=btn.dataset.click;if(choice==='reset'){display(true);return}
        if(choice==='later')pref.until=Date.now()+Number(b.days)*86400000;
        if(choice==='tester')pref.tester=true;if(choice==='installed')pref.installed=true;
        try{localStorage.setItem(k,JSON.stringify(pref))}catch(_){}
        display(false);
      };
    })();
    </script></body></html><?php
}
function intercept(){
    $path=wp_parse_url($_SERVER['REQUEST_URI']??'',PHP_URL_PATH);
    if(!is_string($path))return;
    $path=rtrim($path,'/').'/';$legacy=$path===STAFF_PATH;
    if(!$legacy&&$path!==PUBLIC_PATH)return;
    $method=$_SERVER['REQUEST_METHOD']??'GET';
    if(!$legacy&&(!in_array($method,['GET','HEAD'],true)||is_preview()||is_customize_preview()))return;
    if(!defined('DONOTCACHEPAGE'))define('DONOTCACHEPAGE',true);
    do_action('litespeed_control_set_nocache','UMA downloads');
    nocache_headers();header('Vary: Cookie, Authorization');header('Cache-Control: private, no-store, max-age=0');
    header('X-Content-Type-Options: nosniff');header('X-Frame-Options: DENY');header('Referrer-Policy: no-referrer');
    $user=authorized($legacy);
    if($legacy){
        if(isset($_GET['apk'])||isset($_GET['verificar'])){
            if(!$user){status_header(403);exit;}
            return; // Existing handler checks the per-user nonce, byte range and SHA-256.
        }
        if($user&&(param('equipo')==='1'||isset($_GET['abrir'])||!is_user_logged_in()))return;
        if(!in_array($method,['GET','HEAD'],true)){status_header(405);exit;}
        wp_safe_redirect(add_query_arg('app',$user?'studio':'uma',home_url(PUBLIC_PATH)),302);exit;
    }
    $lang=param('mv_lang')?:substr((string) get_locale(),0,2);
    if(!isset(NAMES[$lang]))$lang='es';
    status_header(200);header('Content-Type: text/html; charset=UTF-8');
    if($method!=='HEAD')render($user,param('app'),$lang,param('platform'));
    exit;
}
add_action('template_redirect',__NAMESPACE__.'\\intercept',-105);
