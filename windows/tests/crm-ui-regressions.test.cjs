const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),{spawn}=require('node:child_process');
test('desktop CRM pins queued writes to their owner and saves inline edits before lock, including write-failure recovery',{timeout:35000},async t=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'uma-crm-ui-regression-'));t.after(()=>fs.rmSync(dir,{recursive:true,force:true}));
  const output=path.join(dir,'result.json'),env={...process.env};delete env.ELECTRON_RUN_AS_NODE;
  const args=[path.join(__dirname,'helpers/crm-regression-browser.cjs'),output];if(process.platform==='linux')args.push('--ozone-platform=headless','--disable-gpu');
  const child=spawn(require('electron'),args,{cwd:path.resolve(__dirname,'..'),env,stdio:['ignore','pipe','pipe']});let logs='';child.stdout.on('data',value=>logs+=value);child.stderr.on('data',value=>logs+=value);const timer=setTimeout(()=>child.kill(),28000);
  const code=await new Promise((resolve,reject)=>{child.once('error',reject);child.once('exit',resolve);});clearTimeout(timer);assert.equal(code,0,logs.slice(-6500));
  const result=JSON.parse(fs.readFileSync(output));
  assert.deepEqual(result,{pendingResults:['identity','identity'],disposed:true,failureKeptOpen:true,lockClickedWithinDebounce:true,lockPreservedLastEdit:true,restoredAfterUnlock:true,
    firstEditStayedInOriginalAccount:true,secondQueuedWriteWasNeverDispatched:true,otherAccountWasNeverCreated:true,everyCallPinnedOwner:true,networkRequests:0,lockCalls:1});
});
