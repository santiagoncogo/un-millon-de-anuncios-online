'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const os=require('node:os');
const {randomBytes}=require('node:crypto');
const {siteURL,externalURL,inside,cleanRecord,idFrom,SITE}=require('../dist/main/security.js');
const {Client,HTTPError}=require('../dist/main/network.js');
const {Vault,atomicWrite}=require('../dist/main/vault.js');

test('network URLs stay on the official HTTPS origin and external links cannot invoke executable schemes',()=>{
  assert.equal(siteURL('/wp-json/uma/v1/listings').origin,SITE);
  for(const url of ['https://example.test/','https://unmillondeanuncios.online.example.test/','http://unmillondeanuncios.online/','https://user:password@unmillondeanuncios.online/','file:///etc/passwd','//example.test/path'])assert.throws(()=>siteURL(url));
  for(const url of ['javascript:alert(1)','data:text/html,hello','file:///C:/Windows/System32/cmd.exe','ms-msdt:/id PCWDiagnostic','powershell.exe','https://name:password@example.test/','https://example.test/\r\nInjected','mailto:a@example.test?body=unexpected','tel:+123;launch'])assert.throws(()=>externalURL(url));
  assert.equal(externalURL('https://example.test/a'),'https://example.test/a');assert.equal(externalURL('tel:+240555000000'),'tel:+240555000000');assert.equal(externalURL('mailto:a@example.test'),'mailto:a@example.test');
});

test('local resource paths reject traversal, absolute escape and Windows backslash forms',()=>{
  const root=path.resolve(os.tmpdir(),'uma-resources');
  assert.equal(inside(root,'assets/logo.png'),path.join(root,'assets/logo.png'));
  for(const value of ['../outside','assets/../../outside',path.resolve(root,'../other'),'',String.raw`..\outside`,'assets/\0bad'])assert.throws(()=>inside(root,value));
  // The protocol decodes URL pathnames before calling inside.
  for(const encoded of ['%2e%2e%2foutside','assets%2f..%2f..%2foutside','%5c..%5coutside'])assert.throws(()=>inside(root,decodeURIComponent(encoded)));
});

test('IPC validation rejects oversized and malformed records and non-v4 draft identifiers',()=>{
  for(const value of [null,[],undefined,'hello',15])assert.throws(()=>cleanRecord(value));
  assert.throws(()=>cleanRecord({body:'x'.repeat(250_000)}));
  const csv={content:'Nombre,Total\n'.repeat(30_000)};
  assert.equal(cleanRecord(csv,32*1024*1024),csv);
  assert.throws(()=>cleanRecord(csv));
  for(const id of ['../file','123','00000000-0000-0000-0000-000000000000',{},null])assert.throws(()=>idFrom({id}));
  assert.equal(idFrom({id:'12345678-1234-4123-8123-123456789abc'}),'12345678-1234-4123-8123-123456789abc');
});

test('the client will not forward bearer credentials through a foreign redirect or redirect a mutation',async()=>{
  const calls=[];
  const client=new Client(async(url,options)=>{calls.push({url,headers:options.headers,method:options.method});return new Response(null,{status:302,headers:{location:'https://example.test/capture'}});});
  await assert.rejects(()=>client.api('account','test-private-token'));
  assert.equal(calls.length,1);assert.equal(calls[0].headers.get('authorization'),'Bearer test-private-token');assert.ok(calls[0].url.startsWith(SITE));
  const mutating=[];
  const mutationClient=new Client(async(url,options)=>{mutating.push({url,options});return new Response(null,{status:307,headers:{location:SITE+'/different'}});});
  await assert.rejects(()=>mutationClient.api('submissions/123','token',{method:'POST',body:{title:'test'}}),e=>e instanceof HTTPError&&e.status===307);
  assert.equal(mutating.length,1);
});

test('offline mode performs no request and bounded responses fail closed',async()=>{
  let calls=0;const offline=new Client(async()=>{calls++;throw new Error('must not run');},true);
  await assert.rejects(()=>offline.json('/wp-json/uma/v1/listings'),e=>e instanceof HTTPError&&e.status===0);assert.equal(calls,0);
  const oversized=new Client(async()=>new Response('x'.repeat(101),{headers:{'content-type':'application/json'}}));
  await assert.rejects(()=>oversized.request(SITE,{},100),/tamaño/);
  const html=new Client(async()=>new Response('<html>Sign in</html>',{headers:{'content-type':'text/html'}}));
  await assert.rejects(()=>html.json('/wp-json/uma/v1/listings'),/datos válidos/);
});

test('AES-GCM detects tampering and wrong keys, uses fresh nonces, and preserves Unicode in its codec',()=>{
  const vault=new Vault(randomBytes(32)),data=Buffer.from('Información privada: Malabo, 中文, العربية');
  const first=vault.encrypt(data),second=vault.encrypt(data);assert.notDeepEqual(first,second);assert.deepEqual(vault.decrypt(first),data);
  for(const index of [0,5,17,first.length-1]){const damaged=Buffer.from(first);damaged[index]^=1;assert.throws(()=>vault.decrypt(damaged));}
  assert.throws(()=>vault.decrypt(first.subarray(0,20)));assert.throws(()=>new Vault(randomBytes(32)).decrypt(first));assert.throws(()=>new Vault(Buffer.alloc(16)));
  const codec=vault.codec();assert.equal(codec.decrypt(codec.encrypt(data.toString())),data.toString());
});

test('protected attachment writes recover exact bytes and atomic replacement leaves no temporary files',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'uma-vault-'));t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const file=path.join(root,'private','image.uma'),vault=new Vault(randomBytes(32)),bytes=randomBytes(240);
  vault.write(file,bytes);assert.deepEqual(vault.read(file),bytes);assert.notDeepEqual(fs.readFileSync(file),bytes);
  const target=path.join(root,'config.json');atomicWrite(target,'first');atomicWrite(target,'second');assert.equal(fs.readFileSync(target,'utf8'),'second');
  assert.equal(fs.readdirSync(root).filter(name=>name.includes('.tmp-')).length,0);
});
