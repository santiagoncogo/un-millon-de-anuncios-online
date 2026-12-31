'use strict';
const revision='__UMA_CACHE__';
// Scope is restricted to static files within the child theme. There is never
// a fetch listener for account data, WordPress pages, or web notifications.
self.addEventListener('message', event=>{
  const src=event.source;
  if(!src || !src.url || new URL(src.url).origin!==self.location.origin) return;
  if(event.data && event.data.type==='uma-activate' && event.data.cache===revision){
    event.waitUntil(self.skipWaiting());
  }
});
