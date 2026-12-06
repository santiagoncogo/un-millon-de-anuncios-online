'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const os=require('node:os');
const http=require('node:http');
const {randomBytes,randomUUID}=require('node:crypto');
const {Store}=require('../dist/main/store.js');
const {Vault}=require('../dist/main/vault.js');
const {SyncEngine}=require('../dist/main/sync.js');
const {Client,HTTPError}=require('../dist/main/network.js');

function fixture(t){
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'uma-sync-'));
  const vault=new Vault(randomBytes(32));let store=new Store(root,vault.codec());
  let current={token:'test-token-owner-101',profile:{id:101,name:'Usuario de prueba'},expiresAt:Date.now()+3600_000};
  store.setProfile(current.profile);store.updateSettings({downloadImages:false});
  const calls=[],notifications=[];
  const client={
    json:async()=>{throw new Error('Unexpected public request in isolated test');},
    request:async()=>{throw new Error('Unexpected page/image request in isolated test');},
    api:async()=>{throw new Error('Unexpected private request in isolated test');}
  };
  t.after(()=>{store.close();fs.rmSync(root,{recursive:true,force:true});});
  const f={root,vault,client,calls,notifications,get store(){return store;},get auth(){return current;},set auth(value){current=value;},
    reopen(){store.close();store=new Store(root,vault.codec());},
    engine(options={}){return new SyncEngine({root,store,vault,client,auth:()=>current,changed:()=>{},notify:(notice,owner)=>notifications.push({notice,owner}),paths:{home:'/'},...options});},
    draft(){
      const owner=String(current.profile.id);
      const draft=store.saveDraft(owner,{fields:{title:'Prueba offline',content:'Texto persistente de la prueba',category_id:'19',mv_city:'Malabo',mv_phone:'555000000',mv_currency:'XAF',mv_accept_responsibility:'1'}});
      const id=randomUUID(),file=path.join(root,'attachments',id+'.uma'),bytes=Buffer.from([0x89,0x50,0x4e,0x47,13,10,26,10]);
      vault.write(file,bytes);
      store.addAttachment(owner,draft.id,{id,path:file,name:'imagen.png',mime:'image/png',size:bytes.length,storedSize:fs.statSync(file).size});
      return store.queueDraft(owner,draft.id);
    }
  };return f;
}
const signal=()=>new AbortController().signal;
const complete=items=>({success:true,data:{items,pagination:{has_next:false}}});
const publicItem=(id=12)=>({id,title:'Anuncio público',url:`https://unmillondeanuncios.online/anuncio-${id}/`,status:'publish',description:'Descripción',excerpt:'Resumen',price:1200,currency:'XAF',categories:[{name:'Electrónica'}],location:{city:'Malabo'},images:[]});

test('the durable receipt is checked before POST, and encrypted photos become real multipart files',async t=>{
  const f=fixture(t),draft=f.draft();
  f.client.api=async(route,token,options={})=>{
    f.calls.push({route,token,method:options.method||'GET'});
    assert.equal(route,`submissions/${draft.id}`);assert.equal(token,f.auth.token);
    if(!options.method)return {state:'unseen'};
    assert.equal(options.method,'POST');assert.ok(options.body instanceof FormData);
    assert.equal(options.body.get('title'),'Prueba offline');
    const file=options.body.get('featured_image');assert.equal(file.name,'imagen.png');assert.equal(file.type,'image/png');
    assert.deepEqual(Buffer.from(await file.arrayBuffer()),Buffer.from([0x89,0x50,0x4e,0x47,13,10,26,10]));
    return {state:'received',post_id:340,post_status:'pending'};
  };
  await f.engine().sendPending(f.auth,signal());
  assert.deepEqual(f.calls.map(x=>x.method),['GET','POST']);
  assert.equal(f.store.getDraft('101',draft.id).state,'received');
  assert.equal(f.store.getDraft('101',draft.id).receipt.post_status,'pending');
  assert.equal(f.notifications.length,1);assert.equal(f.notifications[0].owner,'101');
});

test('a lost POST response and restart recover by receipt under the same UUID without a second POST',async t=>{
  let now=Date.now();t.mock.method(Date,'now',()=>now);
  const f=fixture(t),draft=f.draft();let serverCommitted=false;
  f.client.api=async(route,token,options={})=>{
    f.calls.push({route,method:options.method||'GET'});
    assert.equal(route,`submissions/${draft.id}`);
    if(options.method==='POST'){serverCommitted=true;throw new Error('Response timed out after commit');}
    return serverCommitted?{state:'received',post_id:341,post_status:'pending'}:{state:'unseen'};
  };
  await f.engine().sendPending(f.auth,signal());
  const waiting=f.store.getDraft('101',draft.id);assert.equal(waiting.state,'queued');assert.equal(waiting.attempts,1);assert.ok(waiting.nextRetryAt>now);
  now=waiting.nextRetryAt+1;f.reopen();
  await f.engine().sendPending(f.auth,signal());
  assert.deepEqual(f.calls.map(x=>x.method),['GET','POST','GET']);
  assert.equal(f.store.getDraft('101',draft.id).state,'received');
  assert.equal(f.store.getDraft('101',draft.id).id,draft.id);
  assert.equal(f.store.getDraft('101',draft.id).attachments.length,1);
});

test('a processing receipt defers retry and never resubmits',async t=>{
  const f=fixture(t),draft=f.draft();
  f.client.api=async(route,_token,options={})=>{f.calls.push({route,method:options.method||'GET'});return {state:'processing'};};
  await f.engine().sendPending(f.auth,signal());
  const saved=f.store.getDraft('101',draft.id);assert.equal(saved.state,'queued');assert.ok(saved.nextRetryAt>Date.now());assert.equal(saved.attempts,0);
  await f.engine().sendPending(f.auth,signal());assert.equal(f.calls.length,1);assert.equal(f.calls[0].method,'GET');
});

test('a server rejection remains terminal and keeps the fields and photos for review',async t=>{
  const f=fixture(t),draft=f.draft();
  f.client.api=async(route,_token,options={})=>{f.calls.push({route,method:options.method||'GET'});return {state:'rejected',message:'Se ha alcanzado el límite de la subcategoría.'};};
  const engine=f.engine();await engine.sendPending(f.auth,signal());await engine.sendPending(f.auth,signal());
  const saved=f.store.getDraft('101',draft.id);assert.equal(saved.state,'rejected');assert.equal(saved.fields.title,draft.fields.title);assert.equal(saved.attachments.length,1);assert.match(saved.lastError,/subcategoría/);assert.equal(f.calls.length,1);
});

test('account validation failure marks pending work for login and a renewed session resumes it',async t=>{
  const f=fixture(t),draft=f.draft();let authorized=false;
  f.store.setMeta('publicAt:es',Date.now());f.store.setMeta('pagesAt:es',Date.now());
  f.client.json=async()=>({revision:'test-revision',theme:'test'});
  f.client.api=async(route,token,options={})=>{
    f.calls.push({route,token,method:options.method||'GET'});
    if(route==='account'){if(!authorized)throw new HTTPError(401,'Sesión vencida');return f.auth.profile;}
    if(route.startsWith('notices?'))return {items:[],next_cursor:'0',has_more:false};
    if(route===`submissions/${draft.id}`)return options.method==='POST'?{state:'received',post_id:342,post_status:'pending'}:{state:'unseen'};
    throw new Error('Unexpected route');
  };
  const engine=f.engine();await engine.run();assert.equal(f.store.getDraft('101',draft.id).state,'auth_required');assert.equal(f.calls.filter(x=>x.method==='POST').length,0);
  authorized=true;f.auth={...f.auth,token:'renewed-test-token'};await engine.run();
  assert.equal(f.store.getDraft('101',draft.id).state,'received');
  assert.equal(f.calls.filter(x=>x.method==='POST').length,1);assert.equal(f.calls.find(x=>x.method==='POST').token,'renewed-test-token');
});

test('switching accounts while a receipt is in flight stops submission with the old session',async t=>{
  const f=fixture(t),draft=f.draft(),original=f.auth;
  f.store.setProfile({id:202,name:'Otra cuenta'});
  f.client.api=async(route,token,options={})=>{
    f.calls.push({route,token,method:options.method||'GET'});
    f.auth={token:'other-test-token',profile:{id:202,name:'Otra cuenta'},expiresAt:Date.now()+3600_000};
    return {state:'unseen'};
  };
  await f.engine().sendPending(original,signal());
  assert.equal(f.calls.length,1);assert.equal(f.calls[0].method,'GET');assert.equal(f.store.getDraft('101',draft.id).state,'queued');assert.equal(f.store.getDraft('202',draft.id),null);assert.deepEqual(f.notifications,[]);
});

test('an abort after the receipt check keeps all work and prevents POST',async t=>{
  const f=fixture(t),draft=f.draft(),controller=new AbortController();
  f.client.api=async(route,_token,options={})=>{f.calls.push({route,method:options.method||'GET'});controller.abort();return {state:'unseen'};};
  await f.engine().sendPending(f.auth,controller.signal);
  assert.equal(f.calls.length,1);assert.equal(f.store.getDraft('101',draft.id).state,'queued');assert.equal(f.store.getDraft('101',draft.id).attachments.length,1);
});

test('a receipt arriving after account switch is saved only for its owner and shows no other-account toast',async t=>{
  const f=fixture(t),draft=f.draft(),original=f.auth;
  f.store.setProfile({id:202,name:'Otra cuenta'});
  f.client.api=async(_route,_token,options={})=>{
    if(!options.method)return {state:'unseen'};
    f.auth={token:'other-token',profile:{id:202,name:'Otra cuenta'},expiresAt:Date.now()+3600_000};
    return {state:'received',post_id:343,post_status:'pending'};
  };
  await f.engine().sendPending(original,signal());
  assert.equal(f.store.getDraft('101',draft.id).state,'received');assert.equal(f.store.getDraft('202',draft.id),null);assert.equal(f.store.getNotices('202').length,0);assert.equal(f.notifications.length,0);
});

test('a failed later catalog page preserves the previous complete catalog',async t=>{
  const f=fixture(t);f.store.replaceCatalog([{id:'1',title:'Copia anterior',url:'https://unmillondeanuncios.online/anterior/'}],'es');let page=0;
  f.client.json=async()=>{if(++page===1)return {success:true,data:{items:[publicItem(12)],pagination:{has_next:true}}};throw new Error('Interrupción de red');};
  await assert.rejects(()=>f.engine().publicCatalog('es',signal()),/Interrupción/);
  assert.equal(f.store.getCatalog('es')[0].title,'Copia anterior');assert.equal(f.store.getCatalog('es').length,1);
});

test('a catalog with missing pagination cannot replace the trusted local copy',async t=>{
  const f=fixture(t);f.store.replaceCatalog([{id:'1',title:'Anterior',url:'https://unmillondeanuncios.online/anterior/'}],'es');
  f.client.json=async()=>({success:true,data:{items:[publicItem(12)],pagination:{}}});
  await assert.rejects(()=>f.engine().publicCatalog('es',signal()),/validar/);assert.equal(f.store.getCatalog('es')[0].id,'1');
});

test('a complete catalog excludes private and foreign records and a complete empty response removes deleted listings',async t=>{
  const f=fixture(t);f.client.json=async()=>complete([publicItem(12),publicItem(12),{...publicItem(13),status:'draft'},{...publicItem(14),url:'https://example.test/foreign/'}]);
  const engine=f.engine();await engine.publicCatalog('es',signal());assert.deepEqual(f.store.getCatalog('es').map(x=>x.id),['12']);
  f.client.json=async()=>complete([]);await engine.publicCatalog('es',signal());assert.deepEqual(f.store.getCatalog('es'),[]);
});

test('complete public generations replace HTML with its styles and a private response retires the copy',async t=>{
  const f=fixture(t),engine=f.engine();
  f.client.json=async()=>({revision:'test-public-generation'});
  const html='<html lang="es"><head><style>h1{color:green}</style></head><body><header id="uma-header-b">UMA</header><main id="main"><h1 onclick="steal()">Página</h1><script>steal()</script><iframe src="https://example.test/"></iframe><form action="/pay"><input value="private"></form><a href="javascript:steal()">bad</a></main><nav class="mv-app-bottombar">Inicio</nav></body></html>';
  f.client.request=async()=>({body:Buffer.from(html),response:new Response('',{headers:{'content-type':'text/html','X-UMA-Public-Cache':'1'}})});
  await engine.refreshPage('home','es',signal());const saved=engine.getPage('home','es');
  assert.ok(saved);assert.ok(saved.styles.length);assert.match(saved.styles[0].href,/^uma:\/\/app\/public\//);
  assert.doesNotMatch(saved.html,/<script|<iframe|<form|onclick=|href="javascript:|value="private"/i);
  f.client.request=async()=>({body:Buffer.from('<html><body class="logged-in"><main>Datos privados</main></body></html>'),response:new Response('',{headers:{'content-type':'text/html','X-UMA-Public-Cache':'1'}})});
  await assert.rejects(()=>engine.refreshPage('home','es',signal()));assert.equal(engine.getPage('home','es'),null);assert.equal(engine.pages.isBlocked('home','es'),true);
});

test('the real HTTP client resolves the outbox and commits catalog text before a slow optional image', {timeout:5000}, async t=>{
  const f=fixture(t),draft=f.draft();f.store.updateSettings({downloadImages:true});f.store.setMeta('pagesAt:es',Date.now());
  const requests=[];let releaseImage,announceImage;
  const imageStarted=new Promise(resolve=>{announceImage=resolve;});
  const server=http.createServer((req,res)=>{
    const pathname=new URL(req.url,'http://localhost').pathname;requests.push({pathname,method:req.method});
    const json=data=>{res.writeHead(200,{'content-type':'application/json'});res.end(JSON.stringify(data));};
    if(pathname==='/wp-json/uma-offline/v1/version')return json({revision:'controlled-http'});
    if(pathname==='/wp-json/uma-windows/v1/account')return json(f.auth.profile);
    if(pathname===`/wp-json/uma-windows/v1/submissions/${draft.id}`){
      if(req.method==='GET')return json({state:'unseen'});
      req.resume();req.on('end',()=>json({state:'received',post_id:444,post_status:'pending'}));return;
    }
    if(pathname==='/wp-json/uma-windows/v1/notices')return json({items:[],next_cursor:'0',has_more:false});
    if(pathname==='/wp-json/uma-windows/v1/status')return json({authentication:'device-authorization',submission_protocol:2,max_file_bytes:64000000,max_total_bytes:100000000});
    if(pathname==='/wp-json/uma/v1/listings')return json(complete([{...publicItem(),images:[{url:'https://unmillondeanuncios.online/wp-content/uploads/slow.png'}]}]));
    if(pathname==='/wp-content/uploads/slow.png'){
      releaseImage=()=>{res.writeHead(200,{'content-type':'image/png'});res.end(Buffer.from([137,80,78,71,13,10,26,10]));};announceImage();return;
    }
    res.writeHead(404);res.end();
  });
  await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(0,'127.0.0.1',resolve);});
  t.after(()=>new Promise(resolve=>{server.closeAllConnections();server.close(resolve);}));
  const local=`http://127.0.0.1:${server.address().port}`;
  // Only the test transport targets loopback. Production Client still validates
  // the original official HTTPS URL, redirect policy and response sizes.
  const client=new Client((url,init)=>{const target=new URL(url);assert.equal(target.origin,'https://unmillondeanuncios.online');return fetch(local+target.pathname+target.search,init);});
  const engine=f.engine({client});const run=engine.run();
  await imageStarted;
  try{
    assert.equal(f.store.getDraft('101',draft.id).state,'received');
    assert.equal(f.store.getCatalog('es')[0].id,'12');
    assert.equal(f.store.getCatalog('es')[0].localImage,undefined);
    const submission=requests.findIndex(row=>row.method==='POST'&&row.pathname.includes('/submissions/'));
    const catalog=requests.findIndex(row=>row.pathname==='/wp-json/uma/v1/listings');
    assert.ok(submission>=0&&submission<catalog);
  }finally{releaseImage();await run;}
  assert.match(f.store.getCatalog('es')[0].localImage,/^uma:\/\/cache\/[a-f0-9]{64}\.img$/);
  assert.equal(engine.state.authRequired,false);assert.equal(engine.state.bridgeAvailable,true);
});

test('local session expiry marks queued work for login even while entirely offline',async t=>{
  const f=fixture(t),draft=f.draft();f.auth={...f.auth,expiresAt:Date.now()-1};
  f.client.json=async()=>{throw new HTTPError(0,'Sin conexión');};
  f.client.api=async route=>{f.calls.push(route);throw new Error('No private operation is allowed');};
  const engine=f.engine();await engine.run();
  const saved=f.store.getDraft('101',draft.id);
  assert.equal(saved.state,'auth_required');assert.equal(saved.attempts,0);assert.equal(saved.attachments.length,1);
  assert.equal(engine.state.authRequired,true);assert.equal(engine.state.bridgeAvailable,null);assert.match(engine.state.lastError,/renovarse/);assert.deepEqual(f.calls,[]);
});

test('a missing version route still runs independent local work without downloading the public catalog',async t=>{
  const f=fixture(t);let localCalls=0;
  f.store.replaceCatalog([{id:'1',title:'Copia anterior',url:'https://unmillondeanuncios.online/anterior/'}],'es');
  f.client.json=async route=>{f.calls.push(route);throw new HTTPError(404,'Version route unavailable');};
  const engine=f.engine({localWork:async(receivedSignal,force)=>{localCalls++;assert.equal(receivedSignal.aborted,false);assert.equal(force,false);}});
  await engine.run();
  assert.equal(localCalls,1);assert.deepEqual(f.calls,['/wp-json/uma-offline/v1/version']);
  assert.equal(engine.state.online,true);assert.equal(engine.state.bridgeAvailable,null);assert.equal(engine.state.lastSync,0);
  assert.match(engine.state.lastError,/Version route unavailable/);assert.equal(f.store.getCatalog('es')[0].title,'Copia anterior');
  assert.equal(f.store.getMeta('serverVersion'),null);assert.equal(f.store.getMeta('publicAt:es'),null);
});

test('an invalid revision remains an HTTP response and does not block independent local work',async t=>{
  const f=fixture(t);let localCalls=0;
  f.client.json=async route=>{f.calls.push(route);return {revision:123};};
  const engine=f.engine({localWork:async()=>{localCalls++;return false;}});await engine.run();
  assert.equal(localCalls,1);assert.equal(engine.state.online,true);assert.match(engine.state.lastError,/revisión válida/);
  assert.deepEqual(f.calls,['/wp-json/uma-offline/v1/version']);assert.equal(f.store.getMeta('serverVersion'),null);
});

test('a failed network probe reports online only when local work confirms an actual HTTP response',async t=>{
  for(const result of [true,false,undefined])await t.test(String(result),async t=>{
    const f=fixture(t);let localCalls=0;
    f.client.json=async route=>{f.calls.push(route);throw new HTTPError(0,'Version network unavailable');};
    const engine=f.engine({localWork:async()=>{localCalls++;return result;}});await engine.run();
    assert.equal(localCalls,1);assert.equal(engine.state.online,result===true);assert.match(engine.state.lastError,/Version network unavailable/);
    assert.deepEqual(f.calls,['/wp-json/uma-offline/v1/version']);assert.equal(engine.state.lastSync,0);
  });
});

test('errors in independent local work preserve the version and expired-session errors',async t=>{
  for(const status of [0,503])await t.test(String(status),async t=>{
    const f=fixture(t);f.auth={...f.auth,expiresAt:Date.now()-1};let localCalls=0;
    f.client.json=async()=>{throw new HTTPError(0,'Version network unavailable');};
    const engine=f.engine({localWork:async()=>{localCalls++;throw new HTTPError(status,'Local work unavailable');}});await engine.run();
    assert.equal(localCalls,1);assert.equal(engine.state.online,status>0);assert.equal(engine.state.authRequired,true);
    assert.match(engine.state.lastError,/renovarse/);assert.match(engine.state.lastError,/Version network unavailable/);assert.match(engine.state.lastError,/Local work unavailable/);
  });
});

test('paused or cancelled synchronization cannot start independent local work after a failed version check',async t=>{
  for(const mode of ['paused','paused-during-version','aborted-during-version'])await t.test(mode,async t=>{
    const f=fixture(t);let localCalls=0,versionCalls=0;
    if(mode==='paused')f.store.updateSettings({autoSync:false});
    const engine=f.engine({localWork:async()=>{localCalls++;return true;}});
    f.client.json=async()=>{
      versionCalls++;
      if(mode==='paused-during-version')f.store.updateSettings({autoSync:false});
      if(mode==='aborted-during-version')engine.cancel();
      throw new HTTPError(0,'Version network unavailable');
    };
    await engine.run();assert.equal(localCalls,0);assert.equal(versionCalls,mode==='paused'?0:1);assert.equal(engine.state.online,false);
    if(mode==='aborted-during-version')assert.match(engine.state.lastError,/interrumpida/);
  });
});

test('guest bridge discovery distinguishes compatible, missing and unverified servers',async t=>{
  for(const [name,response,expected] of [
    ['available',{authentication:'device-authorization',submission_protocol:2,max_file_bytes:123456,max_total_bytes:654321},true],
    ['missing',new HTTPError(404,'Ruta inexistente'),false],
    ['unverified',new Error('Conexión interrumpida'),null]
  ])await t.test(name,async t=>{
    const f=fixture(t);f.auth=null;f.store.setMeta('publicAt:es',Date.now());f.store.setMeta('pagesAt:es',Date.now());
    f.client.json=async()=>({revision:'controlled'});
    f.client.api=async(route,token)=>{assert.equal(route,'status');assert.equal(token,'');if(response instanceof Error)throw response;return response;};
    const engine=f.engine();await engine.run();assert.equal(engine.state.bridgeAvailable,expected);assert.equal(engine.state.authRequired,false);
    if(expected)assert.deepEqual(f.store.getMeta('uploadLimits'),{max_file_bytes:123456,max_total_bytes:654321});
  });
});

test('withdrawing an item during receipt lookup does not submit it or interrupt the next item',async t=>{
  for(const remove of [false,true])await t.test(remove?'removed after withdrawal':'withdrawn',async t=>{
    const f=fixture(t);f.draft();f.draft();const [withdrawn,next]=f.store.getDrafts('101');
    f.client.api=async(route,_token,options={})=>{
      f.calls.push({route,method:options.method||'GET'});
      if(route===`submissions/${withdrawn.id}`){
        assert.notEqual(options.method,'POST');f.store.unqueueDraft('101',withdrawn.id);
        if(remove){f.store.deleteDraft('101',withdrawn.id);throw new Error('GET interrupted after withdrawal');}
        return {state:'unseen'};
      }
      assert.equal(route,`submissions/${next.id}`);
      return options.method==='POST'?{state:'received',post_id:445,post_status:'pending'}:{state:'unseen'};
    };
    await f.engine().sendPending(f.auth,signal());
    assert.equal(f.store.getDraft('101',withdrawn.id)?.state,remove?undefined:'draft');
    assert.equal(f.store.getDraft('101',next.id).state,'received');
    assert.equal(f.calls.filter(row=>row.method==='POST').length,1);
  });
});

test('cancelling the final public response preserves the previously committed catalog',async t=>{
  const f=fixture(t),controller=new AbortController();
  f.store.replaceCatalog([{id:'1',title:'Anterior',url:'https://unmillondeanuncios.online/anterior/'}],'es');
  f.client.json=async()=>{controller.abort();return complete([publicItem()]);};
  await assert.rejects(()=>f.engine().publicCatalog('es',controller.signal),{name:'AbortError'});
  assert.equal(f.store.getCatalog('es')[0].id,'1');
});

const imageReply=body=>({body:Buffer.from(body),response:new Response('',{headers:{'content-type':'image/png'}})});
const cachedPath=(f,url)=>path.join(f.root,'cache',new URL(url).pathname.slice(1));

test('image batches are bounded, continue beyond failures and retain bundled source metadata',async t=>{
  const f=fixture(t);f.store.updateSettings({downloadImages:true});
  const captured=123456789;
  f.store.replaceCatalog(Array.from({length:30},(_,i)=>({id:String(i+1),title:`Anuncio ${i+1}`,url:`https://unmillondeanuncios.online/anuncio-${i+1}/`,image:`https://unmillondeanuncios.online/wp-content/uploads/image-${i+1}.png`,bundled:true,downloadedAt:captured})),'es');
  f.client.request=async url=>{f.calls.push(url);if(Number(/image-(\d+)/.exec(url)[1])<=24)throw new HTTPError(503,'Imagen temporalmente no disponible');return imageReply('image');};
  const engine=f.engine();await engine.refreshImages('es',signal());
  assert.equal(f.calls.length,24);assert.equal(f.store.getCatalog('es').filter(row=>row.localImage).length,0);
  await engine.refreshImages('es',signal());
  const catalog=f.store.getCatalog('es');
  assert.ok(f.calls.length<=48);assert.equal(catalog.filter(row=>row.localImage).length,6);
  assert.ok(catalog.every(row=>row.bundled===true&&row.downloadedAt===captured));
});

test('expired images refresh at the same URL and retain the previous file if renewal fails',async t=>{
  const f=fixture(t),engine=f.engine(),url='https://unmillondeanuncios.online/wp-content/uploads/reused.png';
  let body='original',fail=false,requests=0;
  f.client.request=async()=>{requests++;if(fail)throw new Error('Connection lost');return imageReply(body);};
  const local=await engine.cacheImage(url,signal()),file=cachedPath(f,local);
  await engine.cacheImage(url,signal());assert.equal(requests,1);
  const expire=()=>fs.utimesSync(file,new Date(0),new Date(0));
  expire();body='replacement';assert.equal(await engine.cacheImage(url,signal()),local);
  assert.equal(requests,2);assert.equal(fs.readFileSync(file,'utf8'),'replacement');
  expire();fail=true;assert.equal(await engine.cacheImage(url,signal()),local);
  assert.equal(requests,3);assert.equal(fs.readFileSync(file,'utf8'),'replacement');
});

test('cache cleanup removes only orphan images and preserves all-language pages and private attachments',async t=>{
  const f=fixture(t),engine=f.engine(),draft=f.draft();
  f.client.request=async()=>imageReply('image');
  const urls=['catalog','page','orphan'].map(name=>`https://unmillondeanuncios.online/wp-content/uploads/${name}.png`);
  const images=[];for(const url of urls)images.push(await engine.cacheImage(url,signal()));
  f.store.replaceCatalog([{id:'5',title:'Autre langue',url:'https://unmillondeanuncios.online/fr/',image:urls[0],localImage:images[0]}],'fr');
  const firstPictures='<img data-original="https://unmillondeanuncios.online/wp-content/uploads/placeholder.png">'.repeat(60);
  // A picture beyond the per-page download budget still has to be protected.
  f.store.setMeta('page:es:home',{html:`<main>${firstPictures}<img data-original="${urls[1]}"></main>`,updatedAt:Date.now(),language:'es'});
  const unrelated=path.join(f.root,'cache','unrelated.txt'),directory=path.join(f.root,'cache','d'.repeat(64)+'.img');
  fs.writeFileSync(unrelated,'preserve');fs.mkdirSync(directory);
  engine.pruneCache();
  assert.ok(fs.existsSync(cachedPath(f,images[0])));assert.ok(fs.existsSync(cachedPath(f,images[1])));assert.equal(fs.existsSync(cachedPath(f,images[2])),false);
  assert.equal(fs.readFileSync(unrelated,'utf8'),'preserve');assert.ok(fs.statSync(directory).isDirectory());
  assert.ok(fs.existsSync(draft.attachments[0].path));assert.equal(f.store.getDraft('101',draft.id).attachments.length,1);
  f.store.replaceCatalog([],'fr');f.store.setMeta('page:es:home',null);engine.pruneCache();
  assert.equal(fs.existsSync(cachedPath(f,images[0])),false);assert.equal(fs.existsSync(cachedPath(f,images[1])),false);
});

test('legacy HTML without resource integrity cannot replace the included page',async t=>{
  const f=fixture(t),engine=f.engine();
  f.store.setMeta('page:es:home',{html:'<main><h1>Legacy</h1></main>',updatedAt:12345,language:'es'});
  assert.equal(engine.getPage('home','es'),null);
  assert.equal(engine.pages.isBlocked('home','es'),false);
  assert.equal(engine.getPage('__proto__','es'),null);
});

test('automatic pause survives reopen, prevents requests and still allows an explicit sync',async t=>{
  const f=fixture(t);let probes=0;f.auth=null;f.store.updateSettings({autoSync:false});f.reopen();
  f.client.json=async()=>{probes++;throw new Error('Controlled offline');};
  const engine=f.engine();await engine.run();assert.equal(probes,0);assert.equal(f.store.getSettings().autoSync,false);
  await engine.run(true);assert.equal(probes,1);assert.equal(engine.state.online,false);
  f.store.updateSettings({autoSync:true});await engine.run();assert.equal(probes,2);
});
