const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),{spawn}=require('node:child_process');
test('desktop CRM forms save encrypted local records, restore drafts and export without network in a sandboxed renderer',{timeout:35000},async t=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'uma-crm-ui-'));t.after(()=>fs.rmSync(dir,{recursive:true,force:true}));const output=path.join(dir,'result.json'),env={...process.env};delete env.ELECTRON_RUN_AS_NODE;
  const args=[path.join(__dirname,'helpers/crm-browser.cjs'),output];if(process.platform==='linux')args.push('--ozone-platform=headless','--disable-gpu');
  const child=spawn(require('electron'),args,{cwd:path.resolve(__dirname,'..'),env,stdio:['ignore','pipe','pipe']});let logs='';child.stdout.on('data',d=>logs+=d);child.stderr.on('data',d=>logs+=d);const timer=setTimeout(()=>child.kill(),28000);
  const code=await new Promise((resolve,reject)=>{child.once('error',reject);child.once('exit',resolve);});clearTimeout(timer);assert.equal(code,0,logs.slice(-5500));const result=JSON.parse(fs.readFileSync(output));
  assert.deepEqual(result,{desktopColumns:2,preservedDuringRestore:true,restored:true,allLocalModules:true,disposed:true,sandboxed:true,networkRequests:0,transportRequests:0,exported:1,csvIncludesLiteral:true,pending:1,draftCount:1});
});
