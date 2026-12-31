import 'package:web/web.dart' as web;
String? wpRestNonce()=>web.document.querySelector('meta[name="uma-rest-nonce"]')?.getAttribute('content');
bool startWebGoogle(String lang,String id){
 final raw=web.document.querySelector('meta[name="uma-google-start"]')?.getAttribute('content')??'';
 final u=Uri.tryParse(raw);
 if(u==null||u.scheme!='https'||u.host!='unmillondeanuncios.online'||u.userInfo.isNotEmpty||(u.hasPort&&u.port!=443)||u.path!='/wp-admin/admin-post.php'||u.queryParameters['action']!='uma1500_social_start'||u.queryParameters['provider']!='google'||!RegExp(r'^[a-f0-9]{32}$').hasMatch(id))return false;
 final url=u.replace(queryParameters:{'action':'uma_flutter_google_start','uma_window':id,'mv_lang':lang});
 // The actual Google authorization runs only in a browser-owned popup.
 // Origin-bound WordPress cookies are used to recover the session, not JS tokens.
 web.window.open(url.toString(),'_blank','popup,width=490,height=680,noopener');
 return true;
}

String initialUmaRoute()=>web.document.querySelector('meta[name="uma-route"]')?.getAttribute('content')??'/';

bool browserAlertsAvailable159() =>
    web.document.getElementById('uma159-open-device')?.getAttribute('data-ready')=='1';
void openBrowserAlerts159(String lang) {
  if (!browserAlertsAvailable159()) return;
  final opener=web.document.getElementById('uma159-open-device');
  if(opener is! web.HTMLButtonElement)return;
  if(const ['es','en','fr','pt','zh','ar'].contains(lang)) {
    web.document.documentElement?.setAttribute('lang',lang);
    web.document.getElementById('umawn-settings-dialog')?.setAttribute('dir',lang=='ar'?'rtl':'ltr');
  }
  opener.click();
}

// Preserve WordPress's public title when Flutter attaches to the page.
// Forms and private routes do not expose an og:title.
String umaPageTitle163() {
  final title = web.document.querySelector('meta[property="og:title"]')?.getAttribute('content')?.trim();
  return title == null || title.isEmpty ? 'Un Millón de Anuncios' : title;
}

void sessionChanged165(){web.window.dispatchEvent(web.Event('uma:session-changed'));}

// The tester invitation belongs to the public browser, never to the installed app.
bool umaDirectBrowser() => !const bool.fromEnvironment('UMA_WINDOWS_DESKTOP') && !web.window.matchMedia('(display-mode: standalone), (display-mode: minimal-ui), (display-mode: window-controls-overlay)').matches
    && !web.document.referrer.startsWith('android-app://com.unmillondeanuncios.app/');

void reloadUmaWeb169([int? build]){
  if(build==null||build<1||build>2147483647)return;
  final doc=web.document.documentElement;
  if(doc==null)return;
  if(doc.getAttribute('data-uma-updater')!='ready'){
    web.window.alert('No se pudo preparar la actualización. Guarda los cambios y vuelve a intentarlo.');
    return;
  }
  doc.setAttribute('data-uma-target',build.toString());
  web.window.dispatchEvent(web.Event('uma:prepare-web-update'));
}
