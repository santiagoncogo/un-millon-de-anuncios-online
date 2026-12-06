const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {randomBytes,createHash} = require('node:crypto');
const {Vault} = require('../dist/main/vault');
const {CrmService} = require('../dist/main/crm-service');
const {CrmTransport,crmRemotePath} = require('../dist/main/crm-transport');
const {CrmEncryptedStore,CrmCore,CrmRunner,CrmError,createPersonalCrm} = require('../dist/main/crm-store');

function boot(owner=42) { const m=createPersonalCrm();m.boot.user={id:owner,name:'Synthetic fixture',level:'manager'};Object.assign(m.boot.permissions,{post:true,settings:true,audit:true,admin_proposals:true,admin_proposals_write:true,access_requests:true});return m.boot; }
function fixture(t,initial='guest') {
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'uma-crm-')),vault=new Vault(randomBytes(32));let owner=initial,autoSync=false,calls=[],counter=100,loss=false,pause=null;
  let bootstrap=boot(Number(owner)||42);const records={},receipts=new Map();for(const entity of CrmCore.readableEntities)records[entity]={};
  async function transport(expected,route,method='GET',data) {
    calls.push({owner:expected,route,method,data:structuredClone(data)});
    if(pause)await pause(route,method,data);
    if(route==='context')return {schema:1,user:{id:Number(expected)},auth:{unlocked:true}};
    if(route==='bootstrap')return structuredClone({...bootstrap,user:{...bootstrap.user,id:Number(expected)}});
    if(route==='settings')return {item:{company_name:'Test'},revision:'a'.repeat(64),version:1};
    if(method==='POST'&&route==='offline/command') {
      const key=data.operation_id;
      if(receipts.has(key))return {...structuredClone(receipts.get(key)),replayed:true};
      const id=data.id||++counter;const item={...structuredClone(data.data),id,version:(records[data.entity][id]?.version||0)+1,owner_id:Number(expected),created_at:'2026-12-06 00:00:00',status:'active'};
      records[data.entity][id]=item;const response={schema:1,user_id:Number(expected),operation_id:key,replayed:false,result:{item}};receipts.set(key,response);
      if(loss){loss=false;throw new CrmError('network','Simulated lost receipt');}return structuredClone(response);
    }
    const [entityName,id]=route.split('?')[0].split('/'),entity=entityName==='admin-proposals'?'admin_proposals':entityName;
    if(records[entity]){if(id)return {item:structuredClone(records[entity][id])};const items=Object.values(records[entity]);return {items:structuredClone(items),total:items.length,page:1,pages:1};}
    if(route==='auth/unlock')return {unlocked:true,expires_at:2000000000};
    if(route==='auth/lock')return {unlocked:false};
    throw new Error('Unexpected route '+route);
  }
  let crm=new CrmService({root,vault,owner:()=>owner,transport,autoSync:()=>autoSync});
  t.after(async()=>{crm.cancel();await crm.idle();fs.rmSync(root,{recursive:true,force:true});});
  return {root,vault,records,receipts,get calls(){return calls;},clear(){calls=[];},get crm(){return crm;},setOwner(value){owner=value;crm.accountChanged();},setAuto(value){autoSync=value;},loseReceipt(){loss=true;},setPause(fn){pause=fn;},setBoot(value){bootstrap=value;},
    store(scope='account',who=owner){return new CrmEncryptedStore(root,vault,who,scope);},
    reopen(){crm.cancel();crm=new CrmService({root,vault,owner:()=>owner,transport,autoSync:()=>autoSync});},
    async invoke(operation,params={}){const response=await crm.handle({operation,scope:owner==='guest'?'local':'account',...params});if(!response.ok)throw Object.assign(new Error(response.error.message),response.error);return response.value;},
    engine(scope='account',who=owner){return new CrmCore.Engine(this.store(scope,who));}
  };
}
function deferred(){let resolve,reject;const promise=new Promise((a,b)=>{resolve=a;reject=b;});return {promise,resolve,reject};}

test('Windows ships the identical Android 1.5.3 CRM core, runner, styles and six-language dictionary',()=>{
  const directory=path.resolve(__dirname,'../renderer/crm'),provenance=JSON.parse(fs.readFileSync(path.join(directory,'PROVENANCE.json')));
  for(const [file,expected]of Object.entries(provenance.files))assert.equal(createHash('sha256').update(fs.readFileSync(path.join(directory,file))).digest('hex'),expected,file);
});
test('first launch offline creates six kinds of personal records with zero network and retains them after reopening',async t=>{
  const f=fixture(t);await f.invoke('status');
  const contact=await f.invoke('request',{path:'contacts',method:'POST',data:{name:'Private client',type:'person'}});
  const product=await f.invoke('request',{path:'products',method:'POST',data:{name:'Laptop',type:'product',unit_price:20000}});
  const doc=await f.invoke('request',{path:'documents',method:'POST',data:{type:'quote',title:'Quote',contact_id:contact.item.id,lines:[{product_id:product.item.id,description:'Laptop',quantity_milli:1000,unit_price:20000}]}});
  await f.invoke('request',{path:'ledger',method:'POST',data:{kind:'income',amount:20000,contact_id:contact.item.id,document_id:doc.item.id}});
  await f.invoke('request',{path:'tasks',method:'POST',data:{title:'Follow up',priority:'normal',contact_id:contact.item.id}});
  await f.invoke('request',{path:'stock',method:'POST',data:{product_id:product.item.id,type:'in',quantity_milli:1000,reason:'Delivery'}});
  assert.equal(f.calls.length,0);f.reopen();assert.equal((await f.invoke('status')).pending,6);assert.equal((await f.invoke('request',{path:'contacts'})).items[0].name,'Private client');
  const bytes=fs.readFileSync(f.store('local').file);assert.equal(bytes.subarray(0,5).toString(),'UMAW1');assert.equal(bytes.includes(Buffer.from('Private client')),false);
});
test('personal workspaces and authorized records are isolated by owner and scope',async t=>{
  const f=fixture(t);await f.invoke('request',{path:'contacts',method:'POST',data:{name:'Guest private'}});f.setOwner('42');
  assert.equal((await f.invoke('status',{scope:'account'})).available,false);assert.equal((await f.invoke('request',{scope:'local',path:'contacts'})).total,0);
  f.setOwner('43');assert.equal((await f.invoke('request',{scope:'local',path:'contacts'})).total,0);f.setOwner('guest');assert.equal((await f.invoke('request',{path:'contacts'})).total,1);
});
test('stale renderer owner is rejected before creating or modifying a different personal workspace',async t=>{
  const f=fixture(t,'42');await f.invoke('request',{scope:'local',expectedOwner:'42',path:'contacts',method:'POST',data:{name:'Owner 42'}});const original=fs.readFileSync(f.store('local','42').file);
  f.setOwner('43');await assert.rejects(f.invoke('draft',{scope:'local',expectedOwner:'42',key:'contacts/new/',value:{fields:{name:'Must stay in 42'}}}),e=>e.code==='identity');
  assert.equal(f.store('local','43').exists(),false);assert.deepEqual(fs.readFileSync(f.store('local','42').file),original);assert.equal(f.calls.length,0);
});
test('corrupt encrypted data is preserved and cannot be reset by local initialization',async t=>{
  const f=fixture(t);await f.invoke('status');const file=f.store('local').file,bytes=fs.readFileSync(file);bytes[bytes.length-1]^=1;fs.writeFileSync(file,bytes);
  await assert.rejects(f.invoke('request',{path:'contacts',method:'POST',data:{name:'New'}}),e=>e.code==='locked');assert.deepEqual(fs.readFileSync(file),bytes);
});
test('concurrent changes through independent engines serialize into one durable owner file',async t=>{
  const f=fixture(t);await f.invoke('status');const a=f.engine('local'),b=f.engine('local');
  await Promise.all(Array.from({length:25},(_,i)=>(i%2?a:b).draft('contacts/new/'+i,{fields:{name:'Person '+i}})));
  assert.equal(Object.keys((await a.read()).drafts).length,25);
});
test('a failed durable write reports failure and never acknowledges a lost edit',async t=>{
  const f=fixture(t);await f.invoke('status');const original=fs.readFileSync(f.store('local').file);
  const broken=new CrmEncryptedStore(f.root,{read:file=>f.vault.read(file),write(){throw new Error('Disk full');}},'guest','local');
  await assert.rejects(new CrmCore.Engine(broken).enqueue('contacts',{name:'Must not be acknowledged'}),/Disk full/);assert.deepEqual(fs.readFileSync(broken.file),original);
});
test('credentials and prototype keys are never persisted in form drafts',async t=>{
  const f=fixture(t);await f.invoke('status');const original=fs.readFileSync(f.store('local').file);
  for(const value of [{fields:{password:'secret'}},{fields:{nonce:'abc'}},JSON.parse('{"fields":{"__proto__":{"admin":true}}}')])await assert.rejects(f.invoke('draft',{key:'contacts/new/',value}),e=>e.code==='secret');
  assert.deepEqual(fs.readFileSync(f.store('local').file),original);
});
test('lost acknowledgement replays the identical durable operation after process-service restart without duplicate records',async t=>{
  const f=fixture(t,'42');await f.crm.prepareAccount();f.clear();await f.invoke('request',{path:'contacts',method:'POST',data:{name:'One client'}});f.loseReceipt();
  await assert.rejects(f.crm.sync(true),/Simulated/);const before=f.calls.find(c=>c.method==='POST').data;assert.equal((await f.invoke('status')).pending,1);assert.equal(Object.keys(f.records.contacts).length,1);
  f.reopen();await f.crm.sync(true);const commands=f.calls.filter(c=>c.method==='POST');assert.equal(commands.length,2);assert.deepEqual(commands[1].data,before);assert.equal(Object.keys(f.records.contacts).length,1);assert.equal((await f.invoke('status')).pending,0);
});
test('editing a record while its first command is in flight preserves the original wire and chains a second revision',async t=>{
  const f=fixture(t,'42');await f.crm.prepareAccount();const original=await f.invoke('request',{path:'contacts',method:'POST',data:{name:'Before'}}),started=deferred(),resume=deferred();let delayed=false;
  f.setPause(async(route,method)=>{if(route==='offline/command'&&!delayed){delayed=true;started.resolve();await resume.promise;}});
  const run=f.crm.sync(true);await started.promise;await f.invoke('request',{path:'contacts/'+original.item.id,method:'POST',data:{name:'During',version:0}});resume.resolve();await run;
  const commands=f.calls.filter(c=>c.method==='POST'&&c.route==='offline/command');assert.equal(commands.length,2);assert.equal(commands[0].data.data.name,'Before');assert.equal(commands[1].data.data.name,'During');assert.equal(commands[1].data.data.version,1);assert.notEqual(commands[0].data.operation_id,commands[1].data.operation_id);assert.equal(Object.values(f.records.contacts)[0].name,'During');
});
test('a delayed response after account switch cannot acknowledge or expose the old owner in the new account',async t=>{
  const f=fixture(t,'42');await f.crm.prepareAccount();await f.invoke('request',{path:'contacts',method:'POST',data:{name:'Account 42'}});const started=deferred(),resume=deferred();
  f.setPause(async route=>{if(route==='offline/command'){started.resolve();await resume.promise;}});const run=f.crm.sync(true);await started.promise;f.setOwner('43');resume.resolve();await assert.rejects(run);assert.equal(f.crm.statusSummary().available,false);assert.equal(f.store('account','42').readSync().queue.length,1);
});
test('late entity download cannot remove a newer confirmed contact',async t=>{
  const f=fixture(t,'42');await f.crm.prepareAccount();const engine=f.engine(),snapshot=await engine.entitySnapshot('contacts');await engine.remember('contacts/501',{item:{id:501,owner_id:42,version:1,name:'Newer'}});
  await assert.rejects(engine.replaceEntity('contacts',[],0,snapshot),e=>e.code==='snapshot_changed');assert.equal((await engine.get('contacts')).items[0].name,'Newer');
});
test('a verified permission downgrade removes wider snapshots and protects pending work for review',async t=>{
  const f=fixture(t,'42');await f.crm.prepareAccount();await f.invoke('request',{path:'products',method:'POST',data:{name:'Restricted'}});const next=boot(42);next.user.level='viewer';next.permissions.products_write=false;f.setBoot(next);await f.crm.sync(true);
  const model=f.store().readSync();assert.equal(model.queue[0].scopeReview,true);assert.equal(model.queue[0].phase,'review');assert.equal((await f.invoke('request',{path:'products'})).items.length,0);
});
test('confirmed account revocation stays locked across restart until a fresh authorized bootstrap',async t=>{
  const f=fixture(t,'42');await f.crm.prepareAccount();await f.invoke('request',{path:'contacts',method:'POST',data:{name:'Private pending'}});
  f.setPause(async route=>{if(route==='bootstrap')throw new CrmError('uma_crm_forbidden','Access revoked',403);});
  await assert.rejects(f.crm.sync(true),e=>e.code==='uma_crm_forbidden');
  assert.equal(f.crm.statusSummary().revoked,true);assert.equal(f.store().readSync().queue.length,1);
  f.reopen();assert.equal(f.crm.statusSummary().locked,true);await f.invoke('local-unlock');
  await assert.rejects(f.invoke('request',{path:'contacts'}),e=>e.code==='uma_crm_forbidden');
  await assert.rejects(f.crm.prepareAccount(),e=>e.code==='uma_crm_forbidden');assert.equal(f.crm.statusSummary().revoked,true);
  f.setPause(null);await f.crm.prepareAccount();assert.equal(f.crm.statusSummary().locked,false);assert.equal(f.crm.statusSummary().revoked,false);
  assert.equal((await f.invoke('request',{path:'contacts'})).items[0].name,'Private pending');
});
test('a version conflict preserves proposal and explicit retry creates a new operation against the fetched server revision',async t=>{
  const f=fixture(t,'42');f.records.contacts[12]={id:12,owner_id:42,version:1,name:'Original'};await f.crm.prepareAccount();await f.invoke('request',{path:'contacts/12',method:'POST',data:{name:'My edit',version:1}});const engine=f.engine();
  await engine.sync(async()=>{throw new CrmError('uma_crm_conflict','Review required',409);},async()=>{});const old=(await engine.read()).queue[0];f.records.contacts[12]={id:12,owner_id:42,version:2,name:'Other edit'};
  await f.invoke('review',{operationId:old.operation_id,mode:'retry'});const next=f.store().readSync().queue[0];assert.notEqual(next.operation_id,old.operation_id);assert.equal(next.data.version,2);assert.equal(next.data.name,'My edit');assert.equal(next.phase,'pending');
});
test('explicit guest copy is atomic, preserves originals, remaps related records and is idempotent',async t=>{
  const f=fixture(t);const person=await f.invoke('request',{path:'contacts',method:'POST',data:{name:'Local guest'}});const product=await f.invoke('request',{path:'products',method:'POST',data:{name:'Item',unit_price:4000}});
  await f.invoke('request',{path:'documents',method:'POST',data:{title:'Quote',type:'quote',contact_id:person.item.id,lines:[{product_id:product.item.id,quantity_milli:1000,unit_price:4000}]}});const original=fs.readFileSync(f.store('local','guest').file);
  f.setOwner('42');await f.crm.prepareAccount();f.clear();assert.deepEqual(await f.crm.copyLocal('guest'),{copied:3,unchanged:0});assert.equal(f.calls.length,0);assert.deepEqual(fs.readFileSync(f.store('local','guest').file),original);
  assert.deepEqual(await f.crm.copyLocal('guest'),{copied:0,unchanged:3});await f.crm.sync(true);assert.equal(Object.keys(f.records.contacts).length,1);assert.equal(Object.keys(f.records.products).length,1);assert.equal(Object.keys(f.records.documents).length,1);const doc=Object.values(f.records.documents)[0];assert.ok(doc.contact_id>0);assert.ok(doc.lines[0].product_id>0);
});
test('copy without sufficient account permissions leaves the target and originals entirely unchanged',async t=>{
  const f=fixture(t);await f.invoke('request',{path:'contacts',method:'POST',data:{name:'Person'}});await f.invoke('request',{path:'products',method:'POST',data:{name:'Item'}});f.setOwner('42');const next=boot();next.permissions.products_write=false;f.setBoot(next);await f.crm.prepareAccount();const before=fs.readFileSync(f.store().file);
  await assert.rejects(f.crm.copyLocal('guest'),e=>e.code==='forbidden');assert.deepEqual(fs.readFileSync(f.store().file),before);assert.equal(f.store('local','guest').readSync().queue.length,2);
});
test('automatic sync respects pause; manual sync sends only authorized account operations',async t=>{
  const f=fixture(t,'42');await f.crm.prepareAccount();await f.invoke('request',{path:'contacts',method:'POST',data:{name:'Pending'}});f.clear();assert.deepEqual(await f.crm.sync(),{paused:true});assert.equal(f.calls.length,0);await f.crm.sync(true);assert.equal(f.crm.statusSummary().pending,0);
});
test('CSV export neutralizes formula-like user values and preserves original private data',async t=>{
  const f=fixture(t);for(const name of ['=1+1',' +CMD','-X','@SUM(A1)','\t=X'])await f.invoke('request',{path:'contacts',method:'POST',data:{name}});
  const csv=await f.invoke('request',{path:'export?entity=contacts'});assert.equal(csv.rows,5);for(const value of ["'=1+1","' +CMD","'-X","'@SUM(A1)","'\t=X"])assert.ok(csv.content.includes(value));assert.equal((await f.invoke('request',{path:'contacts'})).items.some(row=>row.name==='=1+1'),true);
});

const SITE='https://unmillondeanuncios.online';
const response=(data,status=200)=>new Response(JSON.stringify(data),{status,headers:{'Content-Type':'application/json'}});
function context(id=42){return {schema:1,user:{id},nonce:'abc123xyz456',auth:{unlocked:true,expires_at:2000000000},root:SITE+'/wp-json/uma-msv/v1/',site:SITE+'/',offline:{schema:1}};}
test('CRM transport uses genuine cookie session and nonce, strips nonce from returned context and never sends Windows bearer',async()=>{
  const calls=[],transport=new CrmTransport({owner:()=>'42',fetcher:async(url,init)=>{calls.push({url,init});return response(String(url).includes('admin-ajax')?context():{items:[],total:0,pages:1});}});
  const c=await transport.request('42','context');assert.equal(c.nonce,undefined);await transport.request('42','contacts');assert.equal(calls[0].init.credentials,'include');assert.equal(calls[1].init.headers.get('X-WP-Nonce'),'abc123xyz456');assert.equal(calls[1].init.headers.get('Authorization'),null);assert.equal(calls[1].init.redirect,'error');transport.clear();await transport.request('42','contacts');assert.equal(calls.filter(c=>c.url.includes('admin-ajax')).length,2);
});
test('remote transport rejects another WP identity before requesting records',async()=>{
  let calls=0;const transport=new CrmTransport({owner:()=>'42',fetcher:async()=>{calls++;return response(context(43));}});await assert.rejects(transport.request('42','contacts'),e=>e.code==='identity');assert.equal(calls,1);
});
test('remote transport rejects external paths, mutating shortcuts, repeated filters and control characters',()=>{
  for(const [route,method]of [['https://evil.invalid/bootstrap','GET'],['//evil.invalid/x','GET'],['../bootstrap','GET'],['contacts?q=a&q=b','GET'],['contacts?other=yes','GET'],['contacts','POST'],['users','POST'],['auth/unlock?q=a','POST'],['contacts?q=%0a','GET']])assert.throws(()=>crmRemotePath(route,method));
  assert.equal(crmRemotePath('contacts?page=2&per_page=100','GET'),'contacts?page=2&per_page=100');
});
test('identity changing during a transport response invalidates the old response and nonce',async()=>{
  let owner='42';const gate=deferred();const transport=new CrmTransport({owner:()=>owner,fetcher:async()=>{await gate.promise;return response(context());}});const request=transport.request('42','context');owner='43';transport.clear();gate.resolve();await assert.rejects(request,e=>e.code==='identity');
});
