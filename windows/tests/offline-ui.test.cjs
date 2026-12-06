const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const os=require('node:os');
const {spawn}=require('node:child_process');

test('sandboxed Electron commits saved CSS atomically, survives failed/stale loads and opens local fonts under production CSP',{timeout:35000},async t=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'uma-offline-ui-'));t.after(()=>fs.rmSync(dir,{recursive:true,force:true}));
  const file=path.join(dir,'result.json'),root=path.resolve(__dirname,'..'),env={...process.env};delete env.ELECTRON_RUN_AS_NODE;
  const args=[path.join(__dirname,'helpers/offline-ui-browser.cjs'),file];if(process.platform==='linux')args.push('--ozone-platform=headless','--disable-gpu');
  const child=spawn(require('electron'),args,{cwd:root,env,stdio:['ignore','pipe','pipe']});let logs='';
  child.stdout.on('data',chunk=>logs+=chunk);child.stderr.on('data',chunk=>logs+=chunk);
  const timer=setTimeout(()=>child.kill(),28000);const code=await new Promise((resolve,reject)=>{child.once('error',reject);child.once('exit',resolve);});clearTimeout(timer);
  assert.equal(code,0,logs.slice(-6000));const result=JSON.parse(fs.readFileSync(file,'utf8'));
  for(const [check,value]of Object.entries(result))assert.equal(value,check==='httpRequests'?0:true,check);
});
