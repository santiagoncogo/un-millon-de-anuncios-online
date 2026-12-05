const {app,BrowserWindow,protocol}=require('electron');
const fs=require('node:fs');
const path=require('node:path');
const {createHash}=require('node:crypto');
const root=path.resolve(__dirname,'../..'),output=process.argv[2];
const profile=path.join(path.dirname(output),'electron-profile');fs.mkdirSync(profile,{recursive:true});app.setPath('userData',profile);
const mainSource=fs.readFileSync(path.join(root,'src/main.ts'),'utf8');
const scheme=mainSource.match(/registerSchemesAsPrivileged\(\[\{scheme:'uma',privileges:\{([^}]+)\}/);
if(!scheme)throw Error('Production uma scheme registration not found');
const privileges=Object.fromEntries([...scheme[1].matchAll(/(\w+)\s*:\s*(true|false)/g)].map(match=>[match[1],match[2]==='true']));
protocol.registerSchemesAsPrivileged([{scheme:'uma',privileges}]);
const timer=setTimeout(()=>{console.error('Offline visual test timeout');app.exit(1);},22000);
function gate(){let release;return{promise:new Promise(resolve=>release=resolve),release:()=>release()};}
const resources=new Map(),requests=[],external=[],originObservations=[];let stage='startup';
const hash=bytes=>createHash('sha256').update(bytes).digest('hex');
function resource(generation,body,mime,wait){const bytes=Buffer.isBuffer(body)?body:Buffer.from(body),href=`uma://app/public/${generation}/${hash(bytes)}`;resources.set(href,{body:bytes,mime,wait});return href;}
const genA='a'.repeat(32),genB='b'.repeat(32),genC='c'.repeat(32),genD='d'.repeat(32),firstGate=gate(),cancelGate=gate(),lateGate=gate();
const font=resource(genA,fs.readFileSync(path.join(root,'resources/snapshot/fonts/644756b5924f556022ab2d0d.woff2')),'font/woff2');
const a1=resource(genA,`@font-face{font-family:"UMATestOffline";src:url("${font}") format("woff2")}#probe{color:rgb(1,2,3);font-family:"UMATestOffline"}`,'text/css');
const a2=resource(genA,'#probe{border:7px solid rgb(7,8,9)}','text/css',firstGate.promise);
const b1=resource(genB,'#probe{color:rgb(201,202,203)}','text/css');
const b2=`uma://app/public/${genB}/${'0'.repeat(64)}`;
const c1=resource(genC,'#probe{color:rgb(11,12,13)}','text/css',cancelGate.promise);
const d1=resource(genD,'#probe{color:rgb(21,22,23)}','text/css',lateGate.promise);
const page=(generation,styles,bodyClasses)=>({generation,styles:styles.map(href=>({href,media:'all'})),bodyClasses});
const pageA=page(genA,[a1,a2],'downloaded-page-a'),pageB=page(genB,[b1,b2],'downloaded-page-b'),pageC=page(genC,[c1],'downloaded-page-c'),pageD=page(genD,[d1],'downloaded-page-d');
const source=fs.readFileSync(path.join(root,'renderer/public-view.js'),'utf8');
const csp=fs.readFileSync(path.join(root,'renderer/index.html'),'utf8').match(/http-equiv="Content-Security-Policy" content="([^"]+)"/)[1];
const html=`<!doctype html><html><head><meta http-equiv="Content-Security-Policy" content="${csp}"><link rel="stylesheet" href="assets/wordpress.css"><link rel="stylesheet" href="assets/styles/second.css"><link rel="stylesheet" href="desktop.css"><script defer src="public-view.js"></script></head><body class="original-page uma-windows desktop-dark"><div id="probe">bundled-content</div></body></html>`;
async function requested(href){const until=Date.now()+5000;while(!requests.includes(href)){if(Date.now()>until)throw Error('Expected local resource not requested: '+href);await new Promise(resolve=>setTimeout(resolve,10));}}
function assert(ok,message){if(!ok)throw new Error(message);}
app.whenReady().then(async()=>{
  const win=new BrowserWindow({show:false,webPreferences:{sandbox:true,contextIsolation:true,nodeIntegration:false}});
  win.webContents.on('console-message',event=>console.error('Renderer:',event.message));
  win.webContents.session.webRequest.onBeforeRequest({urls:['http://*/*','https://*/*']},(details,done)=>{external.push(details.url);done({cancel:true});});
  await protocol.handle('uma',async request=>{
    requests.push(request.url);const url=new URL(request.url);
    originObservations.push({url:request.url,headers:Object.fromEntries(request.headers),referrer:request.referrer});
    if(url.hostname==='foreign')return new Response('<!doctype html><meta http-equiv="Content-Security-Policy" content="default-src \'none\'; connect-src uma:"><title>Foreign origin fixture</title>',{headers:{'Content-Type':'text/html'}});
    if(url.hostname==='attachments')return new Response('synthetic-private-bytes',{headers:{'Content-Type':'text/plain','Cache-Control':'no-store'}});
    if(url.hostname==='app'&&url.pathname.startsWith('/public/')){
      const item=resources.get(request.url);if(!item)return new Response('',{status:404});
      if(item.wait)await item.wait;
      return new Response(new Uint8Array(item.body),{headers:{'Content-Type':item.mime,'X-Content-Type-Options':'nosniff'}});
    }
    if(url.hostname==='app'){
      const content=url.pathname==='/index.html'?html:url.pathname==='/public-view.js'?source:url.pathname==='/assets/wordpress.css'?'#probe{color:rgb(90,40,10)}':url.pathname==='/assets/styles/second.css'?'#probe{border:1px solid rgb(90,40,10)}':url.pathname==='/desktop.css'?'body{margin:0}':null;
      if(content===null)return new Response('',{status:404});
      const type=url.pathname.endsWith('.js')?'text/javascript':url.pathname.endsWith('.css')?'text/css':'text/html';
      return new Response(content,{headers:{'Content-Type':type,'Content-Security-Policy':csp,'X-Content-Type-Options':'nosniff'}});
    }
    return new Response('',{status:404});
  });
  await win.loadURL('uma://app/index.html');stage='initial';
  const evaluate=script=>win.webContents.executeJavaScript(script);
  await evaluate(`window.violations=[];document.addEventListener('securitypolicyviolation',e=>window.violations.push({directive:e.effectiveDirective,blocked:e.blockedURI}));window.visualState=()=>({text:document.querySelector('#probe').textContent,color:getComputedStyle(document.querySelector('#probe')).color,border:getComputedStyle(document.querySelector('#probe')).borderTopWidth,classes:document.body.className,bundled:[...document.querySelectorAll('link[rel="stylesheet"]')].filter(link=>new URL(link.href).pathname.startsWith('/assets/')).map(l=>l.disabled),downloaded:document.querySelectorAll('link[data-public-generation]').length,sandboxed:typeof window.require==='undefined'&&typeof window.process==='undefined'});true`);
  const initial=await evaluate('visualState()');assert(initial.color==='rgb(90, 40, 10)'&&initial.downloaded===0&&initial.bundled.length===2,'Bundled styles must load');
  await evaluate(`window.pendingA=UMA_PUBLIC_VIEW.apply(${JSON.stringify(pageA)},()=>document.querySelector('#probe').textContent='generation-a',()=>true);true`);
  await requested(a2);
  const during=await evaluate('visualState()');assert(during.text==='bundled-content'&&during.color===initial.color&&during.bundled.every(v=>v===false),'Partially loaded CSS changed the visible page');
  firstGate.release();await evaluate('pendingA');stage='font';
  const after=await evaluate('visualState()');assert(after.text==='generation-a'&&after.color==='rgb(1, 2, 3)'&&after.border==='7px'&&after.bundled.every(Boolean),'Styles and markup did not commit together');
  assert(after.classes.includes('downloaded-page-a')&&after.classes.includes('desktop-dark'),'Downloaded body classes or dark theme lost');
  const loadedFonts=await evaluate(`document.fonts.load('16px "UMATestOffline"','UMA').then(rows=>rows.map(row=>row.status),error=>({error:error.message,name:error.name}))`);
  assert(Array.isArray(loadedFonts)&&loadedFonts.length>0&&loadedFonts.every(value=>value==='loaded'),'Saved font failed under production CSP/CORS: '+JSON.stringify(loadedFonts));stage='load-failure';
  const failed=await evaluate(`UMA_PUBLIC_VIEW.apply(${JSON.stringify(pageB)},()=>document.querySelector('#probe').textContent='must-not-paint',()=>true).then(()=>({rejected:false}),e=>({rejected:true,message:e.message}))`);
  const afterFailure=await evaluate('visualState()');assert(failed.rejected&&afterFailure.text==='generation-a'&&afterFailure.color===after.color&&afterFailure.downloaded===2,'A failed stylesheet destroyed the prior complete view');
  await evaluate(`window.pendingC=UMA_PUBLIC_VIEW.apply(${JSON.stringify(pageC)},()=>document.querySelector('#probe').textContent='late-cancelled',()=>true);true`);
  await requested(c1);
  await evaluate(`UMA_PUBLIC_VIEW.bundled();document.querySelector('#probe').textContent='bundled-restored';true`);
  cancelGate.release();await evaluate('pendingC');
  const restored=await evaluate('visualState()');assert(restored.text==='bundled-restored'&&restored.color===initial.color&&restored.border===initial.border&&restored.bundled.every(v=>!v)&&restored.downloaded===0,'Returning to local view did not restore bundled resources');
  assert(restored.classes.includes('original-page')&&restored.classes.includes('desktop-dark'),'Returning to bundled lost original body classes');
  await evaluate(`window.routeRevision=1;window.pendingD=UMA_PUBLIC_VIEW.apply(${JSON.stringify(pageD)},()=>document.querySelector('#probe').textContent='stale-d',()=>window.routeRevision===1);true`);
  await requested(d1);
  await evaluate(`window.routeRevision=2;UMA_PUBLIC_VIEW.apply(${JSON.stringify(pageA)},()=>document.querySelector('#probe').textContent='newer-a',()=>true)`);
  lateGate.release();await evaluate('pendingD');
  const latest=await evaluate('visualState()');assert(latest.text==='newer-a'&&latest.color===after.color&&latest.downloaded===2,'Stale page replaced the newer view');
  const invalid=await evaluate(`UMA_PUBLIC_VIEW.apply({generation:'invalid',styles:[{href:'https://example.invalid/style.css',media:'all'}]},()=>{throw Error('Invalid page painted')},()=>true).then(()=>false,()=>true)`);
  assert(invalid,'Foreign stylesheet URL accepted');
  const violations=await evaluate('window.violations');assert(violations.length===0,'Production CSP blocked legitimate saved resources: '+JSON.stringify(violations));
  // Fonts load from the app origin while another origin cannot read saved or private resources.
  const other=new BrowserWindow({show:false,webPreferences:{sandbox:true,contextIsolation:true,nodeIntegration:false}});
  await other.loadURL('uma://foreign/index.html');
  const crossOrigin=await other.webContents.executeJavaScript(`Promise.all([${JSON.stringify(a1)},'uma://attachments/synthetic/private'].map(url=>fetch(url).then(response=>response.text()).then(()=>true,()=>false)))`);
  other.destroy();assert(crossOrigin.every(value=>value===false),'CORS permitted another origin to read saved or private resources: '+JSON.stringify({crossOrigin,observations:originObservations.slice(-2)}));
  assert(external.length===0,'Test attempted an HTTP request');
  const result={passed:true,sandboxed:initial.sandboxed,partialDownloadPreservesVisiblePage:true,atomicStylesAndMarkup:true,failedStylesPreservePreviousView:true,cancelledLoadCannotOverwriteBundled:true,staleLoadCannotOverwriteNewerPage:true,bundledCssAndBodyClassesRestored:true,downloadedBodyClassesAndDarkTheme:true,savedUmaFontLoaded:true,productionCspRespected:true,corsRejectsOtherOrigin:true,privateResourcesRequireCors:true,foreignStylesRejected:true,httpRequests:external.length};
  fs.writeFileSync(output,JSON.stringify(result,null,2));win.destroy();clearTimeout(timer);app.exit(0);
}).catch(error=>{console.error('Stage:',stage,error.stack||error);clearTimeout(timer);app.exit(1);});
