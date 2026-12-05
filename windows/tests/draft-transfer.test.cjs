const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const crypto=require('node:crypto');
const {crc32,deflateRawSync,inflateRawSync}=require('node:zlib');
const {Store}=require('../dist/main/store.js');
const {Vault}=require('../dist/main/vault.js');
const {inspectDraftArchive,exportDraftArchive,importDraftArchive}=require('../dist/main/draft-transfer.js');
const android=Buffer.from(require('./fixtures/android-draft-v1.json').archiveBase64,'base64');
const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=','base64');
const id='11111111-1111-4111-8111-111111111111';
const mediaId='22222222-2222-4222-8222-222222222222';
const mediaName=`media/1-${mediaId}.png`;
const sha=bytes=>crypto.createHash('sha256').update(bytes).digest('hex');

// Independent test writer uses Node's CRC implementation, supports raw/deflated entries and descriptors.
function zip(entries,{stored=false,descriptor=false}={}){
  const locals=[],directories=[];let offset=0;
  for(const [name,data] of entries){const bytes=Buffer.isBuffer(data)?data:Buffer.from(data),nameBytes=Buffer.from(name),packed=stored?bytes:deflateRawSync(bytes),crc=crc32(bytes);
    const local=Buffer.alloc(30);local.writeUInt32LE(0x04034b50);local.writeUInt16LE(20,4);local.writeUInt16LE(0x800|(descriptor?8:0),6);local.writeUInt16LE(stored?0:8,8);local.writeUInt16LE(nameBytes.length,26);
    if(!descriptor){local.writeUInt32LE(crc,14);local.writeUInt32LE(packed.length,18);local.writeUInt32LE(bytes.length,22);}
    const d=Buffer.alloc(descriptor?16:0);if(descriptor){d.writeUInt32LE(0x08074b50);d.writeUInt32LE(crc,4);d.writeUInt32LE(packed.length,8);d.writeUInt32LE(bytes.length,12);}
    const central=Buffer.alloc(46);central.writeUInt32LE(0x02014b50);central.writeUInt16LE(20,4);central.writeUInt16LE(20,6);central.writeUInt16LE(0x800|(descriptor?8:0),8);central.writeUInt16LE(stored?0:8,10);central.writeUInt32LE(crc,16);central.writeUInt32LE(packed.length,20);central.writeUInt32LE(bytes.length,24);central.writeUInt16LE(nameBytes.length,28);central.writeUInt32LE(offset,42);
    locals.push(local,nameBytes,packed,d);directories.push(central,nameBytes);offset+=local.length+nameBytes.length+packed.length+d.length;
  }
  const cd=Buffer.concat(directories),end=Buffer.alloc(22);end.writeUInt32LE(0x06054b50);end.writeUInt16LE(entries.length,8);end.writeUInt16LE(entries.length,10);end.writeUInt32LE(cd.length,12);end.writeUInt32LE(offset,16);return Buffer.concat([...locals,cd,end]);
}
function document(){return{format:'UMA-Draft',formatVersion:1,draft:{id,title:'Borrador de Malabo',formFields:{title:'Borrador de Malabo',content:'Texto local',mv_accept_responsibility:'1'}},files:[{id:mediaId,file:mediaName,type:'image/png',bytes:png.length,sha256:sha(png)}]};}
function archive(doc=document(),entries=[[mediaName,png]],options){return zip([['draft.json',JSON.stringify(doc)],...entries],options);}
function manifest(bytes){const nameLength=bytes.readUInt16LE(26),extra=bytes.readUInt16LE(28),start=30+nameLength+extra,length=bytes.readUInt32LE(18);return JSON.parse(inflateRawSync(bytes.subarray(start,start+length)).toString());}
function fixture(t,codec){const root=fs.mkdtempSync(path.join(os.tmpdir(),'uma-transfer-')),vault=new Vault(crypto.randomBytes(32));let store=new Store(root,codec||vault.codec());t.after(()=>{store.close();fs.rmSync(root,{recursive:true,force:true});});return{root,vault,get store(){return store;},reopen(){store.close();store=new Store(root,codec||vault.codec());}};}
const rejection=fn=>assert.throws(fn,error=>error.name==='DraftArchiveError');

test('real Java ZIP is inspected without creating files or a draft',()=>{
  const view=inspectDraftArchive(android);assert.equal(view.title,'Anuncio de Malabo — 中文 العربية');assert.equal(view.attachmentCount,1);assert.equal(view.totalBytes,png.length);assert.equal(view.archiveHash,sha(android));
});
test('imports Android as a fresh encrypted draft and strips credentials, receipt and consent',t=>{
  const f=fixture(t),r=importDraftArchive(android,'guest',f.store,f.vault,f.root),d=r.draft;
  assert.equal(r.duplicate,false);assert.notEqual(d.id,id);assert.equal(d.accountId,'guest');assert.equal(d.state,'draft');assert.equal(d.attempts,0);assert.equal(d.nextRetryAt,0);assert.equal(d.receipt,undefined);assert.equal(d.fields.mv_accept_responsibility,'');assert.equal(d.fields._wpnonce,undefined);
  assert.deepEqual(f.vault.read(d.attachments[0].path),png);assert.notDeepEqual(fs.readFileSync(d.attachments[0].path),png);assert.equal(d.attachments[0].storedSize,png.length+33);
  assert.equal(JSON.stringify(d).includes('SECRET'),false);assert.equal(f.store.getDrafts('guest').length,1);
});
test('same archive is idempotent after reopening; another owner receives an independent copy',t=>{
  const f=fixture(t);f.store.setProfile({id:17,name:'Cuenta 17'});
  const first=importDraftArchive(android,'guest',f.store,f.vault,f.root);f.reopen();
  const repeat=importDraftArchive(android,'guest',f.store,f.vault,f.root);assert.equal(repeat.duplicate,true);assert.equal(repeat.draft.id,first.draft.id);
  const other=importDraftArchive(android,'17',f.store,f.vault,f.root);assert.equal(other.duplicate,false);assert.notEqual(other.draft.id,first.draft.id);assert.notEqual(other.draft.attachments[0].path,first.draft.attachments[0].path);
  assert.deepEqual(f.vault.read(other.draft.attachments[0].path),png);assert.equal(f.store.getDrafts('guest').length,1);assert.equal(f.store.getDrafts('17').length,1);
});
test('export contains only author content and fresh archive IDs; original remains untouched',t=>{
  const f=fixture(t),d=importDraftArchive(android,'guest',f.store,f.vault,f.root).draft;
  d.fields._wpnonce='SECRET';d.fields.cookie='SECRET';d.fields.mv_accept_responsibility='1';d.receipt={state:'received',post_id:999};d.lastError='SECRET';
  const bytes=exportDraftArchive(d,file=>f.vault.read(file.path)),doc=manifest(bytes);
  assert.notEqual(doc.draft.id,d.id);assert.notEqual(doc.files[0].id,d.attachments[0].id);assert.equal(doc.draft.formFields.mv_accept_responsibility,'');assert.equal(doc.draft.formFields._wpnonce,undefined);assert.equal(doc.draft.cookie,undefined);assert.equal(doc.draft.receipt,undefined);assert.equal(JSON.stringify(doc).includes(f.root),false);assert.equal(JSON.stringify(doc).includes('SECRET'),false);
  assert.equal(inspectDraftArchive(bytes).attachmentCount,1);assert.equal(f.store.getDraft('guest',d.id).fields.mv_accept_responsibility,'');
});
test('summary-only Android content maps to Windows fields and preserves extras/plan',t=>{
  const f=fixture(t),doc=document();doc.draft={id,title:'Solo resumen',description:'Texto de resumen',category:'12',location:'Bata',price:'5000',currency:'XAF',phone:'555',extras:'Detalles',plan:'Basic'};
  const d=importDraftArchive(archive(doc),'guest',f.store,f.vault,f.root).draft;
  assert.equal(d.fields.content,'Texto de resumen');assert.equal(d.fields.category_id,'12');assert.equal(d.fields.mv_city,'Bata');assert.equal(d.fields.mv_price,'5000');assert.equal(d.fields.extras,'Detalles');assert.equal(d.fields.plan,'Basic');
});
test('all native ZIP encodings supported by the Android contract are accepted',()=>{
  for(const options of [{stored:true},{descriptor:true},{stored:true,descriptor:true},{}])assert.equal(inspectDraftArchive(archive(document(),[[mediaName,png]],options)).attachmentCount,1);
  const doc=document();doc.files=[];assert.equal(inspectDraftArchive(archive(doc,[])).attachmentCount,0);
});
test('rejects corrupt media SHA and declared byte count',()=>{
  for(const patch of [{sha256:'0'.repeat(64)},{bytes:png.length+1},{type:'image/jpeg'}]){const doc=document();Object.assign(doc.files[0],patch);rejection(()=>inspectDraftArchive(archive(doc)));}
});
test('rejects unsafe paths, unexpected files and duplicate ZIP names',()=>{
  for(const entries of [[['../x',png]],[[mediaName,png],['x.png',png]],[[mediaName,png],[mediaName,png]],[[mediaName,png],['/tmp/private',png]]])rejection(()=>inspectDraftArchive(archive(document(),entries)));
});
test('rejects missing files, duplicate media IDs and order mismatches',()=>{
  rejection(()=>inspectDraftArchive(archive(document(),[])));
  const doc=document();doc.files.push({...doc.files[0],file:`media/2-${mediaId}.png`});rejection(()=>inspectDraftArchive(archive(doc,[[mediaName,png],[doc.files[1].file,png]])));
  const wrong=document();wrong.files[0].file=`media/2-${mediaId}.png`;rejection(()=>inspectDraftArchive(archive(wrong,[[wrong.files[0].file,png]])));
});
test('rejects missing central directory, truncation, appended bytes and prepended bytes',()=>{
  const bytes=archive();for(const invalid of [bytes.subarray(0,-1),bytes.subarray(0,bytes.readUInt32LE(bytes.length-6)),Buffer.concat([bytes,Buffer.from('x')]),Buffer.concat([Buffer.from('x'),bytes])])rejection(()=>inspectDraftArchive(invalid));
});
test('rejects mismatched local header or descriptor and symbolic links',()=>{
  const original=archive();const central=original.readUInt32LE(original.length-6);
  for(const mutate of [b=>b.writeUInt16LE(0,8),b=>b.writeUInt32LE(1,14),b=>b.writeUInt32LE(0xa1ff0000,central+38),b=>b.writeUInt16LE(1,central+8),b=>b.writeUInt32LE(0,central+42)]){
    const bytes=Buffer.from(original);mutate(bytes);if(bytes.equals(original))continue;rejection(()=>inspectDraftArchive(bytes));
  }
  const bytes=archive(document(),[[mediaName,png]],{descriptor:true});const centralStart=bytes.readUInt32LE(bytes.length-6);bytes[centralStart-8]^=1;rejection(()=>inspectDraftArchive(bytes));
});
test('rejects local byte corruption even when the central directory is present',()=>{
  const bytes=archive(document(),[[mediaName,png]],{stored:true});const start=30+bytes.readUInt16LE(26);bytes[start+10]^=1;rejection(()=>inspectDraftArchive(bytes));
});
test('rejects oversized entries and ZIP expansion beyond advertised bounds',()=>{
  const b=archive();const cd=b.readUInt32LE(b.length-6);b.writeUInt32LE(262145,cd+24);rejection(()=>inspectDraftArchive(b));
  const data=zip([['draft.json',Buffer.alloc(100000,'x')]]);const c=data.readUInt32LE(data.length-6);data.writeUInt32LE(1,22);data.writeUInt32LE(1,c+24);rejection(()=>inspectDraftArchive(data));
});
test('rejects invalid manifest types, versions, invalid UTF8 and deep nesting',()=>{
  for(const mutate of [d=>d.formatVersion=2,d=>d.draft=null,d=>d.draft.id='../x',d=>d.files={},d=>d.draft.formFields.title=123,d=>d.draft.formFields.content='a\0b']){const doc=document();mutate(doc);rejection(()=>inspectDraftArchive(archive(doc)));}
  rejection(()=>inspectDraftArchive(zip([['draft.json',Buffer.from([0xff,0xfe])]])));
  const doc=document();doc.extra=JSON.parse('['.repeat(17)+'0'+']'.repeat(17));rejection(()=>inspectDraftArchive(archive(doc)));
});
test('rejects Android-only media explicitly without modifying existing drafts',t=>{
  const f=fixture(t);f.store.saveDraft('guest',{fields:{title:'Conservar'}});const doc=document();doc.files[0].type='image/heic';
  assert.throws(()=>importDraftArchive(archive(doc),'guest',f.store,f.vault,f.root),error=>error.code==='UNSUPPORTED_DRAFT_MEDIA');assert.equal(f.store.getDrafts('guest').length,1);
});
test('enforces Android editor byte limits, including duplicated mapped content',t=>{
  const f=fixture(t);const d=f.store.saveDraft('guest',{fields:{title:'Prueba',content:'a'.repeat(40000)}});
  rejection(()=>exportDraftArchive(d,()=>{throw Error('No media expected');}));
  const doc=document();doc.draft.formFields.content='a'.repeat(40000);rejection(()=>inspectDraftArchive(archive(doc)));
});
test('failed Store commit removes staged encrypted copies and preserves existing drafts',t=>{
  const f=fixture(t);f.store.saveDraft('guest',{fields:{title:'Conservar'}});
  f.store.importDraftCopy=()=>{throw Error('Synthetic storage failure');};
  assert.throws(()=>importDraftArchive(android,'guest',f.store,f.vault,f.root),/Synthetic storage failure/);
  assert.deepEqual(fs.readdirSync(path.join(f.root,'attachments')),[]);assert.equal(f.store.getDrafts('guest').length,1);
});
test('draft and encrypted import ledger commit atomically when encryption fails',t=>{
  const vault=new Vault(crypto.randomBytes(32)),codec=vault.codec(),failLedger={encrypt:value=>{if(value.startsWith('[{"hash"'))throw Error('Synthetic ledger failure');return codec.encrypt(value);},decrypt:codec.decrypt};
  const f=fixture(t,failLedger);
  assert.throws(()=>importDraftArchive(android,'guest',f.store,f.vault,f.root),/Synthetic ledger failure/);assert.equal(f.store.getDrafts('guest').length,0);assert.equal(f.store.findImportedDraft('guest',sha(android)),null);assert.deepEqual(fs.readdirSync(path.join(f.root,'attachments')),[]);
});
test('uncertain storage result retains committed encrypted media for recovery',t=>{
  const f=fixture(t),commit=f.store.importDraftCopy.bind(f.store);
  f.store.importDraftCopy=(...args)=>{commit(...args);throw Error('Synthetic uncertain outcome');};
  assert.throws(()=>importDraftArchive(android,'guest',f.store,f.vault,f.root),/Synthetic uncertain outcome/);
  const d=f.store.findImportedDraft('guest',sha(android));assert.ok(d);assert.deepEqual(f.vault.read(d.attachments[0].path),png);
});
test('invalid owner or corrupt encrypted ledger cannot reset receipt history',t=>{
  const f=fixture(t);assert.throws(()=>importDraftArchive(android,'../guest',f.store,f.vault,f.root),error=>error.code==='INVALID_ACCOUNT');
  f.store.setMeta('draftImports:guest','enc1:damaged');assert.throws(()=>importDraftArchive(android,'guest',f.store,f.vault,f.root),error=>error.code==='PRIVATE_DATA_LOCKED');assert.equal(f.store.getMeta('draftImports:guest'),'enc1:damaged');
});
test('Store refuses imported media outside the protected data directory',t=>{
  const f=fixture(t),outside=path.join(os.tmpdir(),crypto.randomUUID());f.vault.write(outside,png);t.after(()=>fs.rmSync(outside,{force:true}));
  assert.throws(()=>f.store.importDraftCopy('guest',{title:'Prueba'},[{id:crypto.randomUUID(),name:'image.png',mime:'image/png',size:png.length,storedSize:png.length+33,path:outside}],sha(android)),error=>error.code==='INVALID_ATTACHMENT');assert.equal(f.store.getDrafts('guest').length,0);
});
