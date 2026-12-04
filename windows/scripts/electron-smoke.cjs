'use strict';
const {spawn}=require('node:child_process');
const {randomUUID}=require('node:crypto');
const fs=require('node:fs');
const path=require('node:path');
const root=path.resolve(__dirname,'..');
const output=path.resolve(process.env.UMA_TEST_OUTPUT||path.join(root,'test-results'));
fs.mkdirSync(output,{recursive:true});
const runtimeFile=path.join(output,'smoke-runtime.json');
fs.rmSync(runtimeFile,{force:true});
fs.rmSync(path.join(output,'windows-offline-startup.png'),{force:true});
const runId=randomUUID();
const packaged=!!process.env.UMA_SMOKE_EXE;
const executable=process.env.UMA_SMOKE_EXE||require('electron');
const args=packaged?['--uma-smoke-test']:[root,'--uma-smoke-test'];
if(process.platform==='linux')args.push('--ozone-platform=headless','--disable-gpu');
const child=spawn(executable,args,{cwd:root,env:{...process.env,UMA_TEST_OUTPUT:output,UMA_SMOKE_RUN_ID:runId},stdio:['ignore','pipe','pipe']});
let logs='',launchError='',timedOut=false;
const timer=setTimeout(()=>{timedOut=true;child.kill();console.error('El arranque offline excedió 45 segundos.');},45000);
child.stdout.on('data',data=>{logs+=data.toString();process.stdout.write(data);});
child.stderr.on('data',data=>{logs+=data.toString();process.stderr.write(data);});
child.on('error',error=>{clearTimeout(timer);launchError=error.message;console.error(launchError);});
child.on('close',(code,signal)=>{
  clearTimeout(timer);
  let result=null,error=launchError;
  try {result=JSON.parse(fs.readFileSync(runtimeFile,'utf8'));}
  catch(readError){error=error||'Falta un resultado estructurado válido: '+readError.message;}
  const validResult=result?.runId===runId&&result.passed===true&&result.platform===process.platform&&result.packaged===packaged&&result.persistence===true&&result.vaultReopened===true&&result.runtime?.offline===true;
  const keyVerified=process.platform==='win32'?result?.keyProtection==='windows-dpapi'&&result.protectedKeyReopened===true:process.platform==='linux'?result?.keyProtection==='test-key':result?.protectedKeyReopened===true;
  const passed=code===0&&!timedOut&&!launchError&&validResult&&keyVerified;
  if(!passed&&!error)error=result?.error||'El proceso o su comprobación de almacenamiento no superaron la prueba.';
  const report={passed,exitCode:code,signal,platform:process.platform,packaged,timedOut,runId,error:error||null,result};
  fs.writeFileSync(path.join(output,'smoke.log'),logs);
  fs.writeFileSync(path.join(output,'smoke-result.json'),JSON.stringify(report,null,2));
  console.log('UMA_SMOKE_RESULT '+JSON.stringify(report));
  process.exitCode=passed?0:1;
});
