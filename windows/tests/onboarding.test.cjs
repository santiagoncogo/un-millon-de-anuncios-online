'use strict';
const test=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {Store}=require('../dist/main/store.js');
const {WelcomeGuide}=require('../dist/main/onboarding.js');
test('welcome resumes after reopening, validates country and can be restarted without erasing the preference',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'uma-welcome-'));let store=new Store(root);
  t.after(()=>{store.close();fs.rmSync(root,{recursive:true,force:true});});
  let guide=new WelcomeGuide(store,new Set(['GQ','ES']));
  assert.equal(guide.get().completed,false);guide.update({step:3,country:'GQ'});store.close();store=new Store(root);guide=new WelcomeGuide(store,new Set(['GQ','ES']));
  assert.deepEqual(guide.get(),{version:1,step:3,completed:false,country:'GQ'});
  for(const bad of [{step:8},{step:-1},{country:'ZZ'},{completed:'yes'}])assert.throws(()=>guide.update(bad));
  assert.equal(guide.get().step,3);guide.update({completed:true});assert.equal(guide.get().completed,true);
  assert.deepEqual(guide.reset(),{version:1,step:0,completed:false,country:'GQ'});
});
