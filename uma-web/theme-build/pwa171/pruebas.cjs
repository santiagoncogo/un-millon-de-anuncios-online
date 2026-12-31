const { test } = require('node:test');
const assert = require('node:assert/strict');
const { webcrypto, createHash } = require('node:crypto');
const { readFileSync } = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const script = readFileSync(path.join(__dirname,'actualizar.js'),'utf8')
  .replace('__UMA_BUILD__','173').replace('__UMA_CACHE__','173rc1');
const sw = readFileSync(path.join(__dirname,'worker.js'),'utf8').replace('__UMA_CACHE__','174rc1');
const base='https://uma.invalid';
const scope=base+'/wp-content/themes/uma-flutter-2027-theme/app/';
const files=['flutter_bootstrap.js','main.dart.js','manifest.json','actualizar.js','flutter_service_worker.js',
    'assets/FontManifest.json','assets/AssetManifest.bin','canvaskit/canvaskit.js','canvaskit/canvaskit.wasm'];
function runtime(options={}){
 const events={}, attrs={}, state={reload:0,alerts:0,asks:0,checks:0,files:[],activations:0};
 const expected={schema:1,build:'174',cache:'174rc1',files:{}};
 for (const f of files) expected.files[f]={bytes:f.length,sha256:createHash('sha256').update(f).digest('hex')};
 const root={lang:'es',dataset:{},setAttribute:(k,v)=>attrs[k]=v, getAttribute:k=>attrs[k],removeAttribute:k=>delete attrs[k]};
 const window={addEventListener:(e,fn)=>events[e]=fn,removeEventListener:e=>delete events[e],
    confirm:()=>{state.asks++;return !options.cancel;},alert:()=>state.alerts++,matchMedia:()=>({matches:false})};
 const location={origin:base,protocol:'https:',reload:()=>state.reload++};
 state.progress=[];state.showing=false;
 const document={documentElement:root,visibilityState:options.hidden?'hidden':'visible',
   body:{append:()=>state.showing=true},
   createElement:tag=>({style:{},append(){},remove(){state.showing=false},setAttribute(){},
       set value(n){if(tag==='progress')state.progress.push(n)},
       set onclick(cb){if(tag==='button')state.cancel=cb;}
   })};
 const navigator={onLine:!options.offline,serviceWorker:options.unsupported?undefined:{register:async (url,opt)=>{
   assert.equal(url,scope+'flutter_service_worker.js?v=174rc1');assert.equal(opt.scope,scope);
   return {scope:options.badScope?base+'/':scope,waiting:{scriptURL:url,state:'installed',
    postMessage:m=>{assert.equal(m.type,'uma-activate');assert.equal(m.cache,'174rc1');state.activations++;}}};
 }}};
 const fetch=async(url,opt)=>{
   if (!url.href.startsWith(scope)|| opt.redirect!=='error' || opt.credentials!=='omit'||opt.mode!=='same-origin')throw Error('unsafe');
   const file=url.href.slice(scope.length).split('?')[0];
   if (file==='uma-recursos.json'){
     state.checks++;
     if(options.largeManifest)return new Response(' '.repeat(8193),{headers:{'Content-Type':'application/json'}});
     const manifest=JSON.parse(JSON.stringify(expected));
     if(options.stale)manifest.build='173';
     if(options.wrongCache)manifest.cache='1745rc1';
     if(options.switchVersion&&state.checks>1)manifest.cache='174rc2';
     if(options.invalid)manifest.files['../wp-config.php']=manifest.files['actualizar.js'];
     return new Response(JSON.stringify(manifest),{headers:{'Content-Type':'application/json'}});
   }
   if(options.stopButton && !state.files.length)state.cancel();
   if(options.interrupt && state.files.length===0)events[options.interrupt]();
   state.files.push(file);
   if (options.error) return new Response('',{status:503});
   if (options.largeFile) return new Response(file+'x');
   if (options.badLength) return new Response(file,{headers:{'Content-Length':String(file.length+1)}});
   if (options.corrupt===file) return new Response('z'+file.slice(1));
   return new Response(file);
 };
 vm.runInNewContext(script,{location,window,navigator,document,fetch,URL,AbortController,
   clearTimeout,setTimeout,TextDecoder,crypto:webcrypto});
 assert.equal(root.dataset.umaUpdater,'ready');
 return {state,run:async(code='174')=>{
   attrs['data-uma-target']=code;await events['uma:prepare-web-update']();
   assert.equal(state.showing,false);assert.equal(attrs['aria-busy'],undefined);assert.equal(attrs['data-uma-target'],undefined);
 }};
}
test('No hay recarga automática y una versión actual o inferior se ignora',async()=>{
 const r=runtime();await r.run('170');await r.run('173');await r.run('https://example.org');
 assert.equal(r.state.reload,0);assert.equal(r.state.checks,0);
});
test('Una petición explícita valida dos manifiestos idénticos y nueve archivos antes de confirmar',async()=>{
 const r=runtime();await r.run();assert.deepEqual(r.state.files,files);assert.equal(r.state.checks,2);
 assert.equal(r.state.asks,1);assert.equal(r.state.activations,1);assert.equal(r.state.reload,1);
});
for (const file of files) test('Rechaza alteraciones de '+file,async()=>{
 const r=runtime({corrupt:file});await r.run();assert.equal(r.state.reload,0);assert.equal(r.state.alerts,1);
 assert.equal(r.state.asks,0);assert.equal(r.state.activations,0);
});
for(const action of ['pagehide','visibilitychange','offline','input','keydown','beforeinput','change','popstate','pointerdown','submit'])test('Conserva cambios al recibir '+action,async()=>{
 const r=runtime({interrupt:action});await r.run();assert.equal(r.state.files.length,1);assert.equal(r.state.reload,0);assert.equal(r.state.asks,0);assert.equal(r.state.alerts,0);
});
for(const k of ['hidden','offline'])test('No transfiere archivos si la pestaña está en estado '+k,async()=>{
 const r=runtime({[k]:true});await r.run();assert.equal(r.state.checks,0);assert.equal(r.state.reload,0);
});
for(const k of ['wrongCache','cancel','stale','switchVersion','invalid','error','badScope','largeManifest','largeFile','badLength'])test('Conserva la ventana ante '+k,async()=>{
 const r=runtime({[k]:true});await r.run();assert.equal(r.state.reload,0);
});
test('Sin worker, se mantiene la comprobación de archivos y el consentimiento',async()=>{
 const r=runtime({unsupported:true});await r.run();assert.equal(r.state.asks,1);assert.equal(r.state.reload,1);
 assert.equal(r.state.activations,0);assert.deepEqual(r.state.files,files);
});
test('El worker no intercepta visitantes, peticiones ni el sistema de notificaciones',()=>{
 const handlers={};let count=0;
 const self={location:{origin:base},addEventListener:(k,f)=>handlers[k]=f,skipWaiting:()=>count++};
 vm.runInNewContext(sw,{URL,self});
 assert.deepEqual(Object.keys(handlers),['message']);
 const msg=(url,cache)=>handlers.message({source:{url},data:{type:'uma-activate',cache},waitUntil:()=>{}});
 msg('https://example.org/','174rc1');msg(base+'/','173rc1');assert.equal(count,0);
 msg(base+'/','174rc1');assert.equal(count,1);
});
test('El progreso solo avanza al verificar cada recurso',async()=>{
 const r=runtime();await r.run();assert.deepEqual(r.state.progress,[0,1,2,3,4,5,6,7,8,9]);
});
test('La cancelación explícita no recarga ni activa el worker',async()=>{
 const r=runtime({stopButton:true});await r.run();
 assert.equal(r.state.reload,0);assert.equal(r.state.alerts,0);assert.equal(r.state.activations,0);
 assert.deepEqual(r.state.progress,[0]);
});
