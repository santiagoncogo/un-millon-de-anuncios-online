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
/** Only the platform and locale are navigation choices. Entries come from the distribution module. */
function direct_row($r,$app,$platform,$pins){
    if(!is_array($r)||($r['app']??null)!==$app||($r['platform']??null)!==$platform||
       ($r['channel']??null)!=='direct'||($r['status']??null)!=='published')return false;
    $public=$app==='uma';
    if(($r['package']??null)!==($public?'com.unmillondeanuncios.app':'online.uma.studio')||
       ($r['availability']??null)!==($public?'public':'private'))return false;
    foreach(['code','size'] as $field){
        if(!is_int($r[$field]??null)||$r[$field]<1||$r[$field]>2147483647)return false;
    }
    foreach(['version','sha256','url','date','notes'] as $field)if(!is_string($r[$field]??null))return false;
    if(isset($r['compatibility'])&&!is_string($r['compatibility']))return false;
    if($r['size']>536870912||!preg_match('/^[^<>\p{C}]{1,400}$/uD',$r['notes'])||
       trim($r['notes'])!==$r['notes'])return false;
    if($public&&(!\UMA\Centro168\trusted($pins)||!is_string($r['signer']??null)||
       !in_array($r['signer'],$pins[$platform],true)))return false;
    if(isset($r['format'])&&$r['format']!==($platform==='android'?'apk':'exe'))return false;
    if(!preg_match('/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/D',$r['date'])||
        !checkdate((int)substr($r['date'],5,2),(int)substr($r['date'],8,2),(int)substr($r['date'],0,4)))return false;
    if(!preg_match('/^[a-f0-9]{64}$/D',$r['sha256'])||
       !preg_match('/^(?:0|[1-9][0-9]{0,5})(?:[.](?:0|[1-9][0-9]{0,5})){2}$/D',$r['version']))return false;
    $url=$public ? 'https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download/v'.$r['version'].'/UMA-'.$r['version'].'-'.($platform==='android'?'Android.apk':'Setup-x64.exe')
        : admin_url('admin-post.php','https').'?action=uma171_file&platform='.$platform.'&code='.$r['code'];
    return $r['url']===$url;
}

/** Choose once per platform. An ambiguous newest build must never fall back to an older file. */
function select_files($rows,$app,&$issues){
    $files=[];$pins=$app==='uma'?\UMA\Centro168\pins():null;
    foreach(['android','windows'] as $p){
        $best=null;$ambiguous=false;$invalid=0;
        foreach($rows as $r){
            if(!is_array($r)||($r['app']??null)!==$app||($r['platform']??null)!==$p||
               ($r['channel']??null)!=='direct'||($r['status']??null)!=='published')continue;
            if(!direct_row($r,$app,$p,$pins)){
                $invalid=max($invalid,is_int($r['code']??null)&&$r['code']>0?$r['code']:PHP_INT_MAX);
                continue;
            }
            if(!$best||$r['code']>$best['code']){
                $best=$r;$ambiguous=false;
            }elseif($r['code']===$best['code']){
                foreach(['url','size','sha256','version','signer','date'] as $k)
                    if(($best[$k]??null)!==($r[$k]??null))$ambiguous=true;
            }
        }
        if($ambiguous||($invalid&&(!$best||$invalid>=$best['code'])))$issues[$p]=true;
        elseif($best)$files[$p]=$best;
    }
    return $files;
}

function manifest($user,$lang){
    try{
        $q=['lang'=>$lang];
        if(!$user)$q['platform']='web';
        $m=\UMA171_Distribution::manifest($user,$q);
    }catch(\Throwable $error){
        return null;
    }
    if(!is_array($m)||($m['schema']??1)!==1||!is_array($m['releases']??null)||
       array_values($m['releases'])!==$m['releases'])return null;
    return $m;
}
function catalog($user,$lang){
    $data=['uma'=>[],'studio'=>[]];
    $issues=['uma'=>[],'studio'=>[]];
    $unavailable=['android'=>true,'windows'=>true];
    $flags=['days'=>7,'play'=>'none','join'=>false];
    if(is_callable(['UMA171_Distribution','manifest'])){
        $public=manifest(null,$lang);
        if($public===null)$issues['uma']=$unavailable;
        else{
            if(is_array($public['prompts']??null))$flags=$public['prompts']+$flags;
            $data['uma']=select_files($public['releases'],'uma',$issues['uma']);
        }
        if($user){
            $private=manifest($user,$lang);
            if($private===null)$issues['studio']=$unavailable;
            else $data['studio']=select_files($private['releases'],'studio',$issues['studio']);
        }
    }elseif(function_exists('UMA\Centro168\catalog')){
        $m=\UMA\Centro168\catalog(\UMA\Centro168\pins());
        if($m===null)$issues['uma']=$unavailable;
        else foreach($m['releases'] as $r)$data['uma'][$r['platform']]=$r;
    }else $issues['uma']=$unavailable;
    if($user && empty($issues['studio']['android']) && !isset($data['studio']['android']) && is_callable(['UMA_Studio_Downloads131','fileinfo'])){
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
    foreach(\UMA\Centro168\holds() as $p)unset($data['uma'][$p],$issues['uma'][$p]);
    return [$data,$flags,$issues];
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
language|Idioma|Language|Langue|Idioma|语言|اللغة
retry|No se pudo confirmar el instalador. Vuelve a comprobar las actualizaciones en unos minutos.|Could not verify the installer. Check again in a few minutes.|Impossible de vérifier le programme d’installation. Réessayez dans quelques minutes.|Não foi possível verificar o instalador. Tente novamente em alguns minutos.|暂时无法验证安装程序。请稍后重新检查更新。|تعذّر التحقق من ملف التثبيت. تحقّق من التحديثات بعد بضع دقائق.
copy|Copiar SHA-256|Copy SHA-256|Copier le SHA-256|Copiar SHA-256|复制 SHA-256|نسخ SHA-256
copied|Huella copiada|Checksum copied|Empreinte copiée|Código copiado|校验值已复制|تم نسخ البصمة
select|Selecciona el texto y cópialo.|Select and copy the text.|Sélectionnez et copiez le texte.|Selecione e copie o texto.|请选择并复制文本。|حدّد النص وانسخه.
account|Mi cuenta|My account|Mon compte|Minha conta|我的账户|حسابي
open|Abrir aplicación|Open app|Ouvrir l’application|Abrir aplicação|打开应用|فتح التطبيق
hold|La descarga directa está en pausa. Puedes seguir usando la web.|Direct downloads are paused. You can still use the website.|Le téléchargement direct est suspendu. Le site reste disponible.|A transferência direta está suspensa. Pode continuar a usar o site.|直接下载已暂停，仍可使用网页版。|التنزيل المباشر متوقف مؤقتًا. يمكنك متابعة استخدام الموقع.
selectfile|Elegir archivo|Choose file|Choisir un fichier|Escolher ficheiro|选择文件|اختيار ملف
verify|Comprobar archivo descargado|Verify downloaded file|Vérifier le fichier téléchargé|Verificar ficheiro transferido|验证下载的文件|التحقق من الملف المنزّل
local|Compara el tamaño y la huella SHA-256 en este dispositivo. El archivo se queda aquí.|Compare the size and SHA-256 on this device. The file stays here.|Comparez la taille et le SHA-256 sur cet appareil. Le fichier reste ici.|Compare o tamanho e o SHA-256 neste dispositivo. O ficheiro fica aqui.|在此设备上比较大小和 SHA-256。文件不会上传。|قارن الحجم وبصمة SHA-256 على هذا الجهاز. لن يتم رفع الملف.
busy|Comprobando el archivo…|Checking file…|Vérification du fichier…|A verificar o ficheiro…|正在验证文件…|جارٍ التحقق من الملف…
match|El tamaño y la huella coinciden con esta versión.|Size and checksum match this version.|La taille et l’empreinte correspondent à cette version.|O tamanho e o código correspondem a esta versão.|文件大小和校验值与此版本一致。|الحجم والبصمة يطابقان هذا الإصدار.
mismatch|El archivo no coincide. Evita instalarlo y vuelve a descargarlo.|File mismatch. Do not install it. Download it again.|Fichier différent. Ne l’installez pas. Téléchargez-le à nouveau.|Ficheiro diferente. Não o instale. Volte a transferi-lo.|文件不匹配。请勿安装，请重新下载。|الملف غير مطابق. لا تثبّته وأعِد تنزيله.
manual|No se pudo comprobar aquí. Compara el SHA-256 con la huella de Novedades antes de instalar.|Unable to check here. Compare SHA-256 with the checksum under What’s new before installing.|Vérification indisponible ici. Comparez le SHA-256 dans Nouveautés avant d’installer.|Verificação indisponível aqui. Compare o SHA-256 em Novidades antes de instalar.|无法在此验证。安装前请与更新内容中的 SHA-256 比较。|تعذر التحقق هنا. قارن SHA-256 بالبصمة في المستجدات قبل التثبيت.
online|Versión web activa|Active web version|Version web active|Versão web ativa|当前网页版本|إصدار الويب النشط
link|Copiar enlace directo|Copy direct link|Copier le lien direct|Copiar ligação direta|复制直接链接|نسخ الرابط المباشر
linked|Enlace copiado|Link copied|Lien copié|Ligação copiada|链接已复制|تم نسخ الرابط
lost|Sin conexión. Puedes comprobar un archivo guardado en este dispositivo. Vuelve a consultar las actualizaciones cuando tengas red.|Offline. You can verify a file saved on this device. Check for updates when you reconnect.|Hors ligne. Vérifiez un fichier sur cet appareil. Recherchez les mises à jour une fois en ligne.|Sem ligação. Pode verificar um ficheiro local. Procure atualizações ao recuperar a ligação.|当前离线，可验证此设备上保存的文件。重新联网后请检查更新。|أنت غير متصل. يمكنك التحقق من ملف محفوظ على هذا الجهاز. تحقق من التحديثات عند عودة الاتصال.
restored|Se recuperó la conexión. Comprueba las actualizaciones para confirmar que el archivo sigue disponible.|Back online. Check for updates to confirm the file is still available.|Connexion rétablie. Vérifiez les mises à jour pour confirmer la disponibilité du fichier.|Ligação restabelecida. Procure atualizações para confirmar que o ficheiro continua disponível.|连接已恢复。请检查更新，确认文件仍可下载。|عاد الاتصال. تحقق من التحديثات للتأكد من أن الملف لا يزال متاحًا.
checksum|Guardar archivo SHA-256|Save SHA-256 file|Enregistrer le fichier SHA-256|Guardar ficheiro SHA-256|保存 SHA-256 文件|حفظ ملف SHA-256
stale|Comprueba las actualizaciones para volver a habilitar las descargas de esta página.|Check for updates to enable downloads on this page again.|Recherchez les mises à jour pour réactiver les téléchargements de cette page.|Procure atualizações para reativar as transferências desta página.|请检查更新，以重新启用此页下载。|تحقق من التحديثات لإعادة تمكين التنزيلات في هذه الصفحة.
I18N;
    $out=[];foreach(explode("\n",$labels) as $line){$c=explode('|',$line);$out[$c[0]]=$c[$loc+1];}return $out;
}
function card($r,$key,$app,$l,$failed,$web,$held){
    if(!$r){
        ?><div class="file empty"><h3><?=$l['direct']?> · <?=$key==='android'?'APK':'EXE'?></h3>
        <p><?=$l[$held?'hold':($failed?'retry':'wait')]?></p><a class="web-link" href="<?=esc_url($web)?>"><?=$l['home']?> <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 18 18 6M6 6h12v12"/></svg></a></div><?php
        return;
    }
    $label=$app==='studio'?'UMA Studio · '.($key==='android'?'Android':'Windows'):$l[$key==='android'?'apk':'win'];
    $name=$app==='uma'?basename($r['url']):'UMA-Studio-'.$r['version'].($key==='android'?'-Android.apk':'-Setup-x64.exe');
    ?><div class="file"><h3><?=esc_html($l['direct'])?></h3>
    <p><bdi><?=esc_html($r['version'])?> (<?=(int)$r['code']?>)</bdi> · <?=esc_html($r['date'])?> · <bdi><?=esc_html($r['size']<10240?number_format_i18n($r['size'],0).' B':number_format_i18n($r['size']/1048576,2).' MiB')?></bdi></p>
    <p><?=esc_html($r['compatibility']??($key==='android'?'Android 7+':'Windows x64'))?></p>
    <a class="cta" rel="noreferrer" download="<?=esc_attr($name)?>" href="<?=esc_url($r['url'])?>"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3v13m-5-5 5 5 5-5M4 17v4h16v-4"/></svg><?=esc_html($label)?></a>
    <details><summary><?=esc_html($l['news'])?> · SHA-256</summary><p><?=esc_html($r['notes'])?></p><code dir="ltr"><?=esc_html($r['sha256'])?></code>
    <button class="copy" hidden type="button" data-success="<?=esc_attr($l['copied'])?>" data-manual="<?=esc_attr($l['select'])?>"><?=$l['copy']?></button>
    <span class="result" role="status"></span>
    <?php if($app==='uma'):?>
    <button class="checksum" hidden type="button" data-filename="<?=esc_attr($name)?>"><?=$l['checksum']?></button>
    <div class="permalink" hidden>
      <code dir="ltr" hidden><?=esc_html($r['url'])?></code>
      <button type="button" data-success="<?=$l['linked']?>" data-manual="<?=$l['select']?>"><?=$l['link']?></button>
      <span class="result" role="status"></span>
    </div>
    <?php endif;?></details>
    <details class="verify" hidden data-bytes="<?=(int)$r['size']?>" data-busy="<?=$l['busy']?>"
       data-match="<?=$l['match']?>" data-mismatch="<?=$l['mismatch']?>" data-manual="<?=$l['manual']?>">
      <summary><?=$l['verify']?></summary>
      <p><?=$l['local']?></p>
      <label class="pick"><?=$l['selectfile']?>
        <input type="file" accept="<?=$key==='android'?'.apk':'.exe'?>">
      </label>
      <bdi class="filename"></bdi>
      <p role="status"></p>
    </details></div><?php
}
function render($user,$target,$lang,$platform){
    if(!isset(NAMES[$lang]))$lang='es';
    [$data,$flags,$issues]=catalog($user,$lang);
    if(!in_array($platform,['android','windows','web'],true))$platform='';
    $hold=\UMA\Centro168\holds();
    $active=function_exists('UMA\Conexion171\identity')&&function_exists('uma158_theme_ready')&&uma158_theme_ready()?\UMA\Conexion171\identity():[];
    $l=labels($lang);$app=($user&&$target==='studio')?'studio':'uma';
    $aud=$flags['audience']??'all';
    $invited=($flags['testers']??true)===true && ($aud==='all'||$aud==='untested'||($aud==='members'&&is_user_logged_in())||($aud==='visitors'&&!is_user_logged_in()));
    $days=is_int($flags['days'])&&$flags['days']>=1&&$flags['days']<=365?$flags['days']:7;$prod=$flags['play']==='production';
    $join=in_array($flags['play'],['closed','open'],true)&&$flags['join']===true;
    $standalone=defined('UMA173_CENTRO_ASSETS');
    $logo=$standalone?UMA173_CENTRO_ASSETS.'/logo.webp':get_stylesheet_directory_uri().'/app/assets/assets/logo.webp';
    $icon=$standalone?UMA173_CENTRO_ASSETS.'/icon.png':get_stylesheet_directory_uri().'/app/icons/Icon-192.png';
    $home=home_url('/');$account=home_url('/perfil/');
    ?><!doctype html><html lang="<?=$lang?>" dir="<?=$lang==='ar'?'rtl':'ltr'?>"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1"><meta name="robots" content="noindex"><title><?=$l['downloads']?> · Un Millón de Anuncios</title>
    <style>
    *{box-sizing:border-box}body{margin:0;font:16px/1.5 system-ui,sans-serif;background:#f4f8f5;color:#142f24}a,button,summary{color:#08633a;font:inherit;font-weight:650;cursor:pointer}button,select{border:0;background:transparent}a{text-decoration:none}a:hover,summary:hover{text-decoration:underline}button,a.cta,select{padding:10px 14px;border-radius:10px;min-height:44px}a.cta,form button{display:inline-flex;align-items:center;background:#08703e;color:white}header{background:white;border-bottom:1px solid #dce7df}nav,main{width:min(100% - 32px,980px);margin:auto}nav,.line,.row,.switch{display:flex;align-items:center;gap:12px;flex-wrap:wrap}nav{padding:12px 0}.brand{margin-inline-end:auto;display:flex;align-items:center;gap:10px}select{color:#17442f;max-width:115px;border:1px solid #e3eae4}img{width:56px;height:56px;object-fit:contain;border-radius:12px}.brand img{width:170px;height:48px;border-radius:0}.brand b{display:none}main{padding:32px 0 54px}h1{font-size:clamp(26px,4vw,35px);line-height:1.2;margin:0 0 24px}h2{font-size:clamp(21px,3vw,27px);line-height:1.2;margin:0 0 4px}h3{font-size:18px;line-height:1.35;margin:8px 0}p{margin:6px 0 15px;color:#405b50}.line{flex-wrap:nowrap;margin-bottom:20px}.line p{margin:0}.group{background:white;border:1px solid #d9e6dd;border-radius:20px;padding:clamp(16px,3vw,30px);margin-bottom:20px}.group.highlight{border-color:#70af8c}.switch{border-bottom:1px solid #dce7df;margin-bottom:20px;gap:6px}.switch button{border-radius:12px 12px 0 0;border-bottom:3px solid transparent}.switch button[aria-pressed=true]{background:#e8f6ed;border-color:#08703e}.pane{min-width:0}.invite{padding:18px;border-radius:14px;background:#f0f7f2}.row{gap:6px;margin:8px 0}.thin{font-size:14px;margin:15px 0 4px}summary{padding:9px 0}code{overflow-wrap:anywhere}details{margin-top:12px}.file{margin:16px 0}.close{font-size:22px;float:right}html[dir=rtl] .close{float:left}button:hover{background:#e3f2e8}form button:hover{background:#054d2c}button:focus-visible,a:focus-visible,select:focus-visible{outline:3px solid #df970d;outline-offset:2px}footer{display:flex;justify-content:space-between;flex-wrap:wrap;gap:12px}.group[id=studio] .cta{background:#174269}.group[id=studio] .switch button[aria-pressed=true]{color:#174269;background:#eff5fa;border-color:#174269}[hidden]{display:none!important}
    @media(max-width:620px){main{padding-top:22px}.switch{gap:0}.switch button{flex:1;font-size:14px;padding:8px 5px}.brand img{width:clamp(88px,31vw,135px);height:38px}nav{font-size:14px;gap:8px}select{padding:7px 6px;max-width:91px}.line{align-items:flex-start}.line img{height:46px;width:46px}.line p{font-size:14px;margin-top:6px}.row a.cta{justify-content:center;width:100%}.row button{padding:9px}.invite{padding:13px}.group{border-radius:14px}.close{padding:2px 8px}.brand b{display:none}}@media(prefers-reduced-motion:reduce){*{scroll-behavior:auto}}
    .tools{display:flex;align-items:center;justify-content:space-between;flex-wrap:wrap;gap:6px 20px;margin-bottom:20px}
    .tools h1{margin:0;letter-spacing:-.035em}
    #refresh,.web-link,.pane>a,.copy{display:inline-flex;align-items:center;justify-content:center;gap:8px;min-height:44px}
    #refresh{background:#fff;border:1px solid #c6dbd0;border-radius:24px;padding:9px 15px;font-size:14px}
    #refresh:hover,.copy:hover{background:#e6f4ec;text-decoration:none}
    .group{box-shadow:0 5px 20px rgba(7,47,22,.035);overflow-wrap:anywhere}
    .group.highlight{border-color:#b5d8c3}
    .platform-label{display:none}
    .pane{padding-block:0 4px}.pane+.row{border-top:1px solid #dce7df;padding-top:12px}
    .file{padding:18px;border-radius:14px;border:1px solid #cce2d6;background:#f8fcfa}
    .file.empty{background:transparent;padding:17px 0 0;border:0;border-block-start:1px solid #dce7df;border-radius:0;margin:16px 0 0}
    .platform-label:first-child+.file.empty{border:0;margin:0;padding:0}
    .file .web-link{margin-top:6px}.invite .close{float:inline-end}
    @media(min-width:750px){
      .pane[data-panel=android]:has(.invite:not([hidden])){display:grid;grid-template-columns:minmax(0,1.3fr) minmax(0,1fr);grid-template-rows:auto auto 1fr;gap:6px 28px;align-items:start}
      .pane .invite{grid-row:1 / 4;grid-column:1}.pane .invite~.file{margin:10px 0 0}
      .pane .invite~.thin{margin-top:0}.pane .invite~a{justify-self:start}
    }
    .file h3,.invite h3{margin:0 0 6px}.file.empty p{margin:0}
    #network{padding:12px 16px;border-inline-start:4px solid #b1690a;background:#fff6df;color:#5b3e16;border-radius:8px;margin-bottom:18px}
    a[aria-disabled=true]{filter:grayscale(1);cursor:not-allowed}
    .permalink{margin-top:8px}.permalink button{margin-inline-end:12px;background:#eaf4f0}.permalink button:hover{background:#dceedf}
    .verify .pick{display:inline-flex;align-items:center;position:relative;overflow:hidden;font-weight:650;background:#eaf4f0;border-radius:9px;min-height:44px;padding:8px 11px;color:#08633a;cursor:pointer;margin-inline-end:8px;vertical-align:middle}
    .verify .pick:focus-within{outline:3px solid #df970d;outline-offset:2px}
    .verify .pick:hover{background:#e0f1e8}
    .verify input{position:absolute;inset:0;opacity:0;width:100%;cursor:pointer}
    .filename{font-size:14px;vertical-align:middle}
    .verify p{font-size:14px}.verify [role=status]{font-weight:600;margin-bottom:0}
    .verify [data-state=match]{color:#076834}.verify [data-state=mismatch]{color:#a12e20}
    .file a svg{flex-shrink:0}
    .file code{display:block;user-select:all;font-size:14px;color:#305144}
    .copy{background:#eaf4f0;margin-block:12px 0;margin-inline-end:12px}.result{font-size:14px}
    .pane a.cta{gap:10px;max-width:100%;text-align:center}.invite p{margin-inline-end:12px}
    a.cta:hover{background:#085331;text-decoration:none}.close{padding:4px 12px;min-width:44px;line-height:1.2}
    .invite .row{clear:both}.switch button{display:inline-flex;align-items:center;justify-content:center}
    @media(max-width:620px){.tools{gap:10px}.tools h1{font-size:27px}
      #refresh{font-size:13px;padding:7px 12px}.file{padding:13px}
      .file a.cta,.pane>a.cta{width:100%;justify-content:center}
      .brand img{width:clamp(78px,29vw,135px)}.switch button{min-width:0}.row button{font-size:14px}
      .invite h3,.file h3{font-size:17px}.group{font-size:15px}h2{font-size:20px}
    }
    @media(scripting: none){.platform-label{display:block}.switch,#locale,button[data-click]{display:none}.pane{display:block!important;border-block-start:1px solid #dce7df;padding:10px 0}}
    </style></head><body data-platform="<?=esc_attr($platform)?>" data-days="<?=$days?>" data-invite="<?=$invited?1:0?>" data-current="<?=$app?>">
    <header><nav><a class="brand" href="<?=esc_url($home)?>"><img alt="UMA" src="<?=esc_url($logo)?>"><b>Un Millón de Anuncios</b></a><a href="<?=esc_url($account)?>"><?=$l['account']?></a><select aria-label="<?=$l['language']?>" id="locale"><?php foreach(NAMES as $key=>$label):?><option value="<?=$key?>" <?=$key===$lang?'selected':''?>><?=$label?></option><?php endforeach;?></select></nav></header>
    <main><div class="tools"><h1><?=$l['downloads']?></h1>
    <?php $query=['app'=>$app,'mv_lang'=>$lang];if($platform!=='')$query['platform']=$platform;?>
    <a id="refresh" href="<?=esc_url(add_query_arg($query,home_url(PUBLIC_PATH)))?>"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 11a8 8 0 1 0-2 6M20 5v6h-6"/></svg><?=$l['refresh']?></a></div>
    <p id="network" hidden role="status" data-lost="<?=$l['lost']?>" data-restored="<?=$l['restored']?>" data-stale="<?=$l['stale']?>"></p>
    <?php foreach($user?['uma','studio']:['uma'] as $key):$staff=$key==='studio';$direct=$data[$key];$web=$staff?home_url('/uma-estudio/'):$home;?>
    <section class="group <?=$key===$app?'highlight':''?>" id="<?=$key?>">
    <div class="line"><img alt="" src="<?=esc_url($staff?home_url('/uma-estudio/studio-icon.png'):$icon)?>"><div><h2><?=$staff?'UMA Studio':'Un Millón de Anuncios'?></h2><p><?=$l[$staff?'staff':'about']?></p></div></div>
    <div class="switch" role="group" aria-label="<?=$l['choose']?>"><?php foreach(['android'=>'Android','windows'=>'Windows','web'=>$l['access']] as $p=>$label):?><button type="button" data-platform="<?=$p?>"><?=$label?></button><?php endforeach;?></div>
    <div class="pane" data-panel="android"><h3 class="platform-label">Android</h3>
    <?php if(!$staff&&$join):?>
    <div class="invite" id="invite"><button class="close" aria-label="<?=$l['later']?>" data-click="later">×</button>
    <h3><?=$l['join']?></h3><p><?=$l['help']?></p><div class="row"><a class="cta" href="<?=TEST_LINK?>" rel="noreferrer"><?=$l['joinbtn']?></a><button data-click="later"><?=$l['later']?></button><button data-click="tester"><?=$l['already']?></button><button data-click="installed"><?=$l['mine']?></button></div>
    <details><summary><?=$l['request']?></summary><?php if(is_user_logged_in()&&is_callable(['UMA171_Distribution','testerForm']))echo \UMA171_Distribution::testerForm();else echo '<a href="'.esc_url($account).'">'.$l['account'].'</a>';?></details>
    </div><button data-click="reset" hidden><?=$l['details']?></button>
    <?php endif;if(!$staff&&($prod||$join)):?><p class="thin"><?=$l['keep']?></p><a class="<?=$prod?'cta':'play'?>" href="<?=PLAY_LINK?>" rel="noreferrer"><?=$prod?$l['install']:$l['play']?></a><?php endif;
    card($direct['android']??null,'android',$key,$l,!empty($issues[$key]['android']),$web,!$staff&&in_array('android',$hold,true));?></div>
    <div class="pane" data-panel="windows"><h3 class="platform-label">Windows · x64</h3>
    <?php card($direct['windows']??null,'windows',$key,$l,!empty($issues[$key]['windows']),$web,!$staff&&in_array('windows',$hold,true));?></div>
    <div class="pane" data-panel="web"><h3><?=$l['access']?></h3>
      <?php if(!$staff&&$active):?><p><?=$l['online']?> · <bdi><?=esc_html($active['version'])?> (<?=(int)$active['build']?>)</bdi></p><?php endif;?>
      <p><?=$l[$staff?'staff':'about']?></p><a class="cta" href="<?=esc_url($web)?>"><?=$l['home']?> <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 18 18 6M6 6h12v12"/></svg></a></div>
    <?php if($staff):?><div class="row"><a class="cta" href="<?=esc_url(home_url(STAFF_PATH.'?equipo=1'))?>"><?=$l['work']?></a></div><?php endif;?>
    </section><?php endforeach;?></main>
    <script>
    (function(){
      'use strict';
      const one=s=>document.querySelector(s), b=document.body.dataset;
      const detected=navigator.userAgentData?.platform||navigator.platform||'';
      const mobile=/Android/i.test(detected+' '+navigator.userAgent);
      const windows=/^Win/i.test(detected)||/Windows NT/i.test(navigator.userAgent);
      const target=['android','windows','web'].includes(b.platform)?b.platform:mobile?'android':windows?'windows':'web';
      const refresh=one('#refresh');
      // Remember the last active product and platform in the link, never account data or arbitrary query values.
      function remember(group,key){
        const u=new URL(refresh.href);
        u.searchParams.set('app',group.id);
        u.searchParams.set('platform',key);
        refresh.href=u.href;
        for(const el of document.querySelectorAll('.group'))el.classList.toggle('highlight',el===group);
        if(location.href!==u.href){
          try{history.replaceState(history.state,'',u.href)}catch(_){}
        }
      }
      for(const el of document.querySelectorAll('.group')){
        function activate(key,selected){
          for(const t of el.querySelectorAll('[data-platform]'))t.setAttribute('aria-pressed',t.dataset.platform===key?'true':'false');
          for(const p of el.querySelectorAll('[data-panel]'))p.hidden=p.dataset.panel!==key;
          if(selected)remember(el,key);
        }
        for(const t of el.querySelectorAll('[data-platform]'))t.onclick=()=>activate(t.dataset.platform,true);
        activate(target,b.current===el.id);
      }
      one('#locale').onchange=e=>{
        const u=new URL(refresh.href);u.searchParams.set('mv_lang',e.target.value);location.assign(u.href);
      };
      const notice=one('#network');
      function offline(event){
        const lost=navigator.onLine===false;
        if(!lost&&notice.hidden&&!event?.persisted)return;
        notice.hidden=false;
        notice.textContent=lost?notice.dataset.lost:event?.persisted?notice.dataset.stale:notice.dataset.restored;
        // A disconnected tab must revalidate the availability of a previously shown installer.
        for(const a of document.querySelectorAll('a[download]')){
          a.setAttribute('aria-disabled','true');
          a.removeAttribute('href');
        }
        for(const link of document.querySelectorAll('.permalink'))link.hidden=true;
      }
      for(const button of document.querySelectorAll('.copy,.permalink button')){
        button.hidden=false;
        if(button.closest('.permalink'))button.parentElement.hidden=false;
        button.onclick=async()=>{
          const code=button.previousElementSibling,result=button.nextElementSibling;
          try{
            await navigator.clipboard.writeText(code.textContent);
            result.textContent=button.dataset.success;
          }catch(_){
            code.hidden=false;
            const range=document.createRange();range.selectNodeContents(code);
            const selection=window.getSelection();
            if(selection){selection.removeAllRanges();selection.addRange(range)}
            result.textContent=button.dataset.manual;
          }
        };
      }
      // A text checksum can travel with an installer and be checked later with sha256sum -c.
      for(const button of document.querySelectorAll('.checksum')){
        if(!URL.createObjectURL)continue;
        const name=button.dataset.filename;
        const hash=button.parentElement.querySelector('code').textContent;
        if(!/^UMA-[0-9]+[.][0-9]+[.][0-9]+-(Android[.]apk|Setup-x64[.]exe)$/.test(name)||
           !/^[a-f0-9]{64}$/.test(hash))continue;
        button.hidden=false;
        button.onclick=()=>{
          const link=document.createElement('a');
          link.href=URL.createObjectURL(new Blob([hash+'  '+name+'\n'],{type:'text/plain;charset=utf-8'}));
          link.download=name+'.sha256';link.hidden=true;
          document.body.append(link);link.click();link.remove();
          setTimeout(()=>URL.revokeObjectURL(link.href),60000);
        };
      }
      window.addEventListener('pageshow',offline);
      window.addEventListener('offline',offline);
      window.addEventListener('online',offline);
      offline();
      // Local-only integrity check. Never post a selected file or persist its name.
      for(const box of document.querySelectorAll('.verify')){
        const input=box.querySelector('input'),status=box.querySelector('[role=status]');
        const expected=box.parentElement.querySelector('code').textContent;
        const report=state=>{status.textContent=box.dataset[state];status.dataset.state=state};
        box.hidden=false;
        if(!window.crypto?.subtle||Number(box.dataset.bytes)>128*1024*1024){
          input.closest('label').hidden=true;report('manual');continue;
        }
        input.onchange=async()=>{
          const file=input.files[0];
          box.querySelector('.filename').textContent=file?.name||'';
          if(!file){status.textContent='';return}
          if(file.size!==Number(box.dataset.bytes)){report('mismatch');return}
          input.disabled=true;
          report('busy');
          try{
            const hash=await crypto.subtle.digest('SHA-256',await file.arrayBuffer());
            const hex=Array.from(new Uint8Array(hash),v=>v.toString(16).padStart(2,'0')).join('');
            report(hex===expected?'match':'mismatch');
          }catch(_){report('manual')}
          finally{input.disabled=false}
        };
      }
      const focus=document.getElementById(b.current);
      if(focus!==one('.group')&&focus)focus.scrollIntoView({block:'start'});
      const k='uma.install.171';let pref={};
      try{pref=JSON.parse(localStorage.getItem(k)||'{}')||{}}catch(_){}
      if(!pref||typeof pref!=='object'||Array.isArray(pref))pref={};
      if(!one('#invite'))return;
      function display(force){
        const until=Number.isSafeInteger(pref.until)?pref.until:0;
        const hide=!force&&(b.invite!=='1'||pref.tester===true||pref.installed===true||until>Date.now()||matchMedia('(display-mode: standalone)').matches);
        one('#invite').hidden=hide;one('[data-click=reset]').hidden=!hide;
      }
      display(false);
      for(const btn of document.querySelectorAll('[data-click]'))btn.onclick=()=>{
        const choice=btn.dataset.click;if(choice==='reset'){display(true);one('#invite a').focus();return}
        if(choice==='later')pref.until=Date.now()+Number(b.days)*86400000;
        if(choice==='tester')pref.tester=true;if(choice==='installed')pref.installed=true;
        try{localStorage.setItem(k,JSON.stringify(pref))}catch(_){}
        display(false);
        one('[data-click=reset]').focus();
      };
    })();
    </script></body></html><?php
}
function intercept(){
    $path=wp_parse_url($_SERVER['REQUEST_URI']??'',PHP_URL_PATH);
    if(!is_string($path))return;
    $path=rtrim($path,'/').'/';$legacy=$path===STAFF_PATH;
    if(!$legacy&&$path!==PUBLIC_PATH)return;
    if($legacy&&defined('UMA173_CENTRO_ASSETS')&&!class_exists('UMA_Studio_Downloads131'))return;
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
