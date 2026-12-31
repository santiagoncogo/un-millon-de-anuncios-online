import 'package:web/web.dart' as web;

// Shared with the WordPress downloads page. No email, account ID, bearer or token.
const _key='uma.install.171';
String? readInstall171(){
  try{return web.window.localStorage.getItem(_key);}catch(_){return null;}
}
void writeInstall171(String data){
  try{web.window.localStorage.setItem(_key,data);}catch(_){/* Session-only fallback. */}
}
