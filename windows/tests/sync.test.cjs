'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const os=require('node:os');
const {randomBytes,randomUUID}=require('node:crypto');
const {Store}=require('../dist/main/store.js');
const {Vault}=require('../dist/main/vault.js');
const {SyncEngine}=require('../dist/main/sync.js');
const {HTTPError}=require('../dist/main/network.js');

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
    engine(){return new SyncEngine({root,store,vault,client,auth:()=>current,changed:()=>{},notify:(notice,owner)=>notifications.push({notice,owner}),paths:{home:'/'}});},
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

test('saved public HTML removes executable content and never retains private account pages',async t=>{
  const f=fixture(t),engine=f.engine();
  f.client.request=async()=>({body:Buffer.from('<html><body><main id="main"><h1 onclick="steal()">Página</h1><script>steal()</script><iframe src="https://example.test/"></iframe><form action="/pay"><input value="private"></form><img src="https://unmillondeanuncios.online/wp-content/uploads/public.png" onerror="steal()"><a href="javascript:steal()">bad</a></main></body></html>'),response:new Response('',{headers:{'content-type':'text/html'}})});
  await engine.refreshPage('home','es',signal());const saved=engine.getPage('home','es');
  assert.ok(saved);assert.doesNotMatch(saved.html,/<script|<iframe|<form|<input|onclick=|onerror=|href="javascript:/i);assert.match(saved.html,/data-original=/);assert.doesNotMatch(saved.html,/<img[^>]+\ssrc=/);
  f.client.request=async()=>({body:Buffer.from('<html><body class="logged-in"><main>Datos privados</main></body></html>'),response:new Response('',{headers:{'content-type':'text/html'}})});
  await assert.rejects(()=>engine.refreshPage('home','es',signal()),/privados/);assert.equal(engine.getPage('home','es').html,saved.html);
});
