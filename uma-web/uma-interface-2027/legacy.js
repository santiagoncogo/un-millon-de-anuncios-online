'use strict';
document.addEventListener('DOMContentLoaded',()=>{
 for(const a of document.querySelectorAll('a[href]')){
  try{const raw=a.getAttribute('href');if(!raw||raw.startsWith('#')||a.hasAttribute('download'))continue;const u=new URL(raw,location.href);if(u.origin!==location.origin||u.protocol!=='https:'||u.pathname.startsWith('/wp-')||u.searchParams.has('_wpnonce')||u.searchParams.has('action')||/logout|cerrar-sesion|wp-login|\.zip$|\.apk$|\.exe$/i.test(u.pathname))continue;u.searchParams.set('uma2027','preview');a.href=u.href}catch{}
 }
});
