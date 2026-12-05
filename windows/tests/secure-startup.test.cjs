const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {setTimeout: delay} = require('node:timers/promises');
const {waitForPersistedWindowsKey} = require('../dist/main/secure-startup.js');

test('private storage readiness waits for the Windows wrapped key instead of trusting an empty or partial profile', async t => {
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'uma-key-ready-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const file=path.join(root,'Local State');
  fs.writeFileSync(file,'{"os_crypt":');
  let ready=false;
  const pending=waitForPersistedWindowsKey(root,2000).then(()=>{ready=true;});
  await delay(120);assert.equal(ready,false);
  fs.writeFileSync(file,JSON.stringify({os_crypt:{encrypted_key:''}}));
  await delay(120);assert.equal(ready,false);
  fs.writeFileSync(file,JSON.stringify({os_crypt:{encrypted_key:'synthetic-wrapped-key'}}));
  await pending;assert.equal(ready,true);
});

test('missing Windows key fails closed and preserves existing application files', async t => {
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'uma-key-missing-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const original=Buffer.from('existing protected application data');
  fs.writeFileSync(path.join(root,'key.protected'),original);
  await assert.rejects(waitForPersistedWindowsKey(root,50),/no ha terminado de guardar/);
  assert.deepEqual(fs.readFileSync(path.join(root,'key.protected')),original);
  assert.equal(fs.existsSync(path.join(root,'Local State')),false);
});
