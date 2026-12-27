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
