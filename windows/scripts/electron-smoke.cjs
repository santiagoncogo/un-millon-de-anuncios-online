'use strict';
const {spawn}=require('node:child_process');
const {randomUUID}=require('node:crypto');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const root=path.resolve(__dirname,'..');

function phaseIsValid(result,options) {
  if(!options.phase)return true;
  const acceptance=result?.acceptance;
  if(acceptance?.phase!==options.phase||acceptance.acceptanceRunId!==options.acceptanceRunId||acceptance.keyProtection!=='windows-dpapi'||path.resolve(acceptance.profile||'')!==path.resolve(options.profile))return false;
  const checks=acceptance.checks||{};
  if(options.phase==='seed'||options.phase==='verify') {
    const desktop=result?.desktopAcceptance,dc=desktop?.checks||{};
    if(desktop?.phase!==options.phase||desktop.passed!==true||dc.crmNetworkRequests!==0||dc.guestNetworkRequests!==0)return false;
    if(!['guestQueuedOffline','guestConsent','encryptedAttachment','guestIdempotencyIdentity','personalContact','personalProduct','crmDurableOperationUUIDs','privateFieldsEncrypted'].every(key=>dc[key]===true))return false;
    if(options.phase==='verify'&&!['sameProfile','reopenedProtectedContent','encryptedFilesUnchanged','verificationDidNotSeedData'].every(key=>dc[key]===true))return false;
  }
  if(options.phase==='seed')return checks.manifestWritten===true;
  if(options.phase==='verify')return ['sameProfile','persistedContentKey','guestDraft','queuedDraft','encryptedAttachment','settings','account','favorites','catalog','readNotice','resumedOnboarding','importedDraft','importedEncryptedAttachment','importLedger','privateAccountCollections','encryptedReminder','verificationDidNotSeedData'].every(key=>checks[key]===true);
  if(options.phase==='verify-upgrade')return ['legacyDraft','legacyDraftMetadata','legacyContentKey','legacyGuestFavoritesState','verificationDidNotSeedData'].every(key=>checks[key]===true);
  return false;
}

/** Each call launches and waits for one independent Electron process. */
function runSmoke(options={}) {
  const output=path.resolve(options.output||process.env.UMA_TEST_OUTPUT||path.join(root,'test-results'));
  fs.mkdirSync(output,{recursive:true});
  const runtimeFile=path.join(output,'smoke-runtime.json');
  fs.rmSync(runtimeFile,{force:true});
  fs.rmSync(path.join(output,'windows-offline-startup.png'),{force:true});
  const runId=randomUUID();
  const selectedExe=options.executable||process.env.UMA_SMOKE_EXE;
  const packaged=!!selectedExe;
  const executable=selectedExe||require('electron');
  const args=packaged?['--uma-smoke-test']:[root,'--uma-smoke-test'];
  if(process.platform==='linux')args.push('--ozone-platform=headless','--disable-gpu');
  const env={...process.env,...options.env,UMA_TEST_OUTPUT:output,UMA_SMOKE_RUN_ID:runId};
  // The desktop process does not need the token used to retrieve the baseline artifact.
  delete env.GITHUB_TOKEN;delete env.GH_TOKEN;
  // A baseline 0.1.0 process must never inherit the new phase configuration.
  for(const key of ['UMA_SMOKE_PHASE','UMA_SMOKE_PROFILE','UMA_SMOKE_MANIFEST','UMA_ACCEPTANCE_RUN_ID'])delete env[key];
  if(options.phase)Object.assign(env,{
    UMA_SMOKE_PHASE:options.phase,UMA_SMOKE_PROFILE:options.profile,
    UMA_SMOKE_MANIFEST:options.manifest,UMA_ACCEPTANCE_RUN_ID:options.acceptanceRunId,
  });
  return new Promise(resolve=>{
    const child=spawn(executable,args,{cwd:root,env,stdio:['ignore','pipe','pipe']});
    let logs='',launchError='',timedOut=false,finished=false,killTimer;
    const timer=setTimeout(()=>{
      timedOut=true;child.kill();
      killTimer=setTimeout(()=>finish(null,'timeout'),5000);
    },45000);
    function finish(code,signal) {
      if(finished)return;
      finished=true;clearTimeout(timer);clearTimeout(killTimer);
      let result=null,error=launchError;
      try {result=JSON.parse(fs.readFileSync(runtimeFile,'utf8'));}
      catch(readError){error=error||'Falta un resultado estructurado válido: '+readError.message;}
      const validResult=result?.runId===runId&&result.passed===true&&result.platform===process.platform&&result.packaged===packaged&&result.persistence===true&&result.vaultReopened===true&&result.runtime?.offline===true;
      const keyVerified=process.platform==='win32'?result?.keyProtection==='windows-dpapi'&&result.protectedKeyReopened===true:process.platform==='linux'?result?.keyProtection==='test-key':result?.protectedKeyReopened===true;
      const featuresVerified=!!options.phase||['localProfile','mailDraft','statistics','welcomeLanguage','countryPreference','pageActions','guestConsentNotPrechecked','guestFieldsPersisted','guestLanguageRerender','guestRequiresSeparateResponsibility','guestEmailOptional','reminderEditor','reminderInputPreserved','syncPaused','noAutomaticSubmission','accountTransitionInert','accountTransitionLastEdit','crmPersonalFirstLaunch','crmLocalContact','crmStatePreservesForm','crmTransitionLastEdit','crmModalTransitionInert','crmDraftNavigationRestore'].every(key=>result?.features?.[key]===true);
      const versionVerified=!options.expectedVersion||result?.version===options.expectedVersion;
      const expectedChannel=options.expectedChannel||process.env.UMA_EXPECTED_CHANNEL;
      const distributionVerified=!expectedChannel||result?.distribution?.channel===expectedChannel;
      const passed=code===0&&!timedOut&&!launchError&&validResult&&keyVerified&&versionVerified&&distributionVerified&&featuresVerified&&phaseIsValid(result,options);
      if(!passed&&!error)error=result?.error||'El proceso o su comprobación de almacenamiento no superaron la prueba.';
      const report={passed,exitCode:code,signal,platform:process.platform,packaged,timedOut,runId,processId:child.pid||null,phase:options.phase||'startup',error:error||null,result};
      fs.writeFileSync(path.join(output,'smoke.log'),logs);
      fs.writeFileSync(path.join(output,'smoke-result.json'),JSON.stringify(report,null,2));
      console.log('UMA_SMOKE_RESULT '+JSON.stringify(report));
      resolve(report);
    }
    child.stdout.on('data',data=>{logs+=data.toString();process.stdout.write(data);});
    child.stderr.on('data',data=>{logs+=data.toString();process.stderr.write(data);});
    child.on('error',error=>{launchError=error.message;console.error(launchError);});
    child.on('close',finish);
  });
}

async function runRestart(options={}) {
  if(process.platform!=='win32')throw new Error('El ensayo de reinicio persistente requiere Windows y DPAPI real.');
  const output=path.resolve(options.output||process.env.UMA_TEST_OUTPUT||path.join(root,'test-results/restart'));
  fs.mkdirSync(output,{recursive:true});
  const profile=fs.mkdtempSync(path.join(os.tmpdir(),'uma-restart-'));
  const manifest=path.join(output,'restart-manifest.json');
  fs.rmSync(manifest,{force:true});
  fs.rmSync(manifest+'.desktop.json',{force:true});
  const acceptanceRunId=options.acceptanceRunId||randomUUID();
  const common={executable:options.executable,expectedVersion:options.expectedVersion,profile,manifest,acceptanceRunId};
  const seeded=await runSmoke({...common,phase:'seed',output:path.join(output,'seed')});
  // Awaiting the first process's close is essential: reopening in the same process does not qualify.
  const verified=seeded.passed?await runSmoke({...common,phase:'verify',output:path.join(output,'verify')}):null;
  const passed=seeded.passed&&verified?.passed===true&&seeded.runId!==verified.runId;
  const result={passed,acceptanceRunId,profile,platform:process.platform,osVersion:os.version(),
    independentProcessLaunches:verified?2:1,firstProcessExitedBeforeVerification:!!verified,
    operatingSystemRestarted:false,physicalNetworkDisconnected:false,
    seed:seeded,verify:verified};
  fs.writeFileSync(path.join(output,'restart-result.json'),JSON.stringify(result,null,2));
  console.log('UMA_RESTART_RESULT '+JSON.stringify({passed,acceptanceRunId,profile}));
  return result;
}

if(require.main===module) {
  const options={executable:process.env.UMA_SMOKE_EXE,output:process.env.UMA_TEST_OUTPUT,
    expectedVersion:process.env.UMA_EXPECTED_VERSION};
  const task=process.argv.includes('--restart')?runRestart(options):runSmoke({...options,
    phase:process.env.UMA_SMOKE_PHASE,profile:process.env.UMA_SMOKE_PROFILE,
    manifest:process.env.UMA_SMOKE_MANIFEST,acceptanceRunId:process.env.UMA_ACCEPTANCE_RUN_ID});
  task.then(result=>{process.exitCode=result.passed?0:1;}).catch(error=>{console.error(error.message);process.exitCode=1;});
}
module.exports={runSmoke,runRestart};
