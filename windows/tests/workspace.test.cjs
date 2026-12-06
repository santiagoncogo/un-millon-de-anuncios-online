'use strict';
const test=require('node:test'), assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {Store}=require('../dist/main/store'),{Vault}=require('../dist/main/vault'),{Mailbox}=require('../dist/main/mailbox');
const {publicCounts}=require('../dist/main/workspace-stats');
function fixture(t){
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'uma-mail-')),key=new Vault(require('node:crypto').randomBytes(32));
  let store=new Store(root,key.codec());t.after(()=>{store.close();fs.rmSync(root,{recursive:true,force:true});});
  return {root,get store(){return store;},reopen(){store.close();store=new Store(root,key.codec());return new Mailbox(store);}};
}
const input={to:'recipient@example.test',subject:'Offline subject',body:'Private offline message'};
const connection={provider:'gmail',address:'sender@example.test',password:'synthetic-not-a-real-key'};
test('a fresh mailbox works offline, preserves attachments and drafts across restarts, and isolates owners',t=>{
  const f=fixture(t);let m=new Mailbox(f.store);
  const draft=m.save('guest',input,false);
  m.attach('guest',draft.id,'factura.txt',Buffer.from('Private attached bytes'));
  assert.throws(()=>m.read('17',draft.id));
  m.configure('guest',connection);m=f.reopen();
  const letter=m.read('guest',draft.id);assert.equal(letter.body,input.body);
  assert.equal(m.file('guest',draft.id,letter.files[0].id).bytes.toString(),'Private attached bytes');
  m.save('guest',{...input,id:draft.id},true);
  assert.throws(()=>m.save('guest',{...input,id:draft.id},true));
  assert.throws(()=>m.configure('guest',{...connection,address:'other@example.test'}));
  assert.equal(m.list('guest').messages[0].status,'queued');assert.equal(m.list('17').messages.length,0);
  assert.ok(!JSON.stringify(m.list('guest')).includes(connection.password));
  m.cancel('guest',draft.id);m.disconnect('guest');assert.equal(m.list('guest').connected,false);
  assert.equal(m.read('guest',draft.id).files.length,1);
  m=f.reopen();for(const name of fs.readdirSync(f.root)){const b=fs.readFileSync(path.join(f.root,name));for(const phrase of [input.subject,input.body,connection.password])assert.ok(!b.includes(Buffer.from(phrase)));}
});
test('SMTP confirmation, interrupted transmission and cached IMAP bodies use different states',async t=>{
  const f=fixture(t);const m=new Mailbox(f.store);m.configure('guest',connection);
  const smtp=require('nodemailer'),{ImapFlow}=require('imapflow');
  let sends=0,loss=false,fetchBodies=0;
  t.mock.method(smtp,'createTransport',()=>({close(){},async sendMail(msg){sends++;if(loss)throw Object.assign(new Error('lost'),{command:'DATA'});return {messageId:msg.messageId,rejected:[]};}}));
  for(const [method,fn] of Object.entries({
    connect:async()=>{},list:async()=>[],mailboxOpen:async()=>({exists:1,uidValidity:5n}),
    fetchAll:async()=>[{uid:2,size:200,envelope:{messageId:'<fixture@test>',from:[{address:'site@example.test'}],subject:'Cached'}}],
    fetchOne:async()=>{fetchBodies++;return {source:Buffer.from('From: site@example.test\r\nSubject: Cached\r\n\r\nMessage from provider')};},close:()=>{}
  }))t.mock.method(ImapFlow.prototype,method,fn);
  const first=m.save('guest',input,true),signal=new AbortController().signal;
  await Promise.all([m.sync('guest',signal),m.sync('guest',signal)]);
  assert.equal(sends,1);assert.equal(m.read('guest',first.id).status,'sent');assert.match(m.read('guest','inbox-5-2').body,/Message from provider/);
  loss=true;const second=m.save('guest',input,true);await m.sync('guest',signal);
  assert.equal(m.read('guest',second.id).status,'review');await m.sync('guest',signal);
  assert.equal(sends,2);assert.equal(fetchBodies,1);
});
test('view periods use the listing geography recorded at open, including exact date boundaries',t=>{
  const f=fixture(t);const x={id:'12',title:'Test',country:'Guinea Ecuatorial',location:'Bata'};
  f.store.noteListingVisit('guest',x,100);f.store.noteListingVisit('guest',x,200);f.store.noteListingVisit('2',x,150);
  f.store.noteListingVisit('guest',{...x,location:'Malabo'},210);
  assert.equal(f.store.visitCounts('guest',100,200)[0].views,1);
  const result=f.store.visitCounts('guest',0,211);assert.equal(result.length,2);assert.equal(result[0].city,'Bata');assert.equal(result[0].views,2);
  assert.equal(f.store.visitCounts('3',0,300).length,0);
  assert.throws(()=>publicCounts({status:'error'},{}));assert.throws(()=>publicCounts({schema:1,status:'ready',generated_at:new Date().toISOString(),periods:{}},{}));
});
