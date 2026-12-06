'use strict';
// Runs only on an ephemeral GitHub Windows runner. No production account is used.
const {spawn}=require('node:child_process');
const {createHash,randomUUID}=require('node:crypto');
const {DatabaseSync}=require('node:sqlite');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {Readable}=require('node:stream');
const {pipeline}=require('node:stream/promises');
const {StringDecoder}=require('node:string_decoder');
const {isDeepStrictEqual}=require('node:util');
const {runSmoke,runRestart}=require('./electron-smoke.cjs');

const root=path.resolve(__dirname,'..');
const previous={
  version:'0.3.0',repository:'santiagoncogo/un-millon-de-anuncios-online',
  runId:'47552471330',artifactId:'15946706932',artifactName:'UMA-Windows-0.3.0-Executables-x64',
  archiveSha256:'1ab8c13b5cdc3d7e18d82c7a97c57a662a3a3c2a909eac6b14c73d38eb841ab1',
  installerSha256:'fcf690990d753eb6a05ca21631a13334f30d85f30cdb44c611c2ea20c3ffc0b6',
};
function check(value,message){if(!value)throw new Error(message);}
function fileHash(file){return createHash('sha256').update(fs.readFileSync(file)).digest('hex');}
function saveJSON(file,value){fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,JSON.stringify(value,null,2));}
function delay(ms){return new Promise(resolve=>setTimeout(resolve,ms));}
function localStateMetadata(profile) {
  const file=path.join(profile,'Local State');
  try {
    const bytes=fs.readFileSync(file),state=JSON.parse(bytes.toString('utf8'));
    // Never report the DPAPI-wrapped key or the contents of Chromium's profile.
    return {present:true,bytes:bytes.length,sha256:createHash('sha256').update(bytes).digest('hex'),
      encryptedKeyPresent:typeof state.os_crypt?.encrypted_key==='string'&&state.os_crypt.encrypted_key.length>0};
  } catch {return {present:false,encryptedKeyPresent:false};}
}

/** Private parent/child pipes; no TCP listener and no changes to the old application. */
async function runLegacyFixture(executable,profile,output,acceptanceRunId) {
  fs.mkdirSync(output,{recursive:true});
  check(!fs.existsSync(profile),'El perfil anterior debe estar ausente antes de arrancar 0.3.0.');
  const env={...process.env};
  for(const key of ['GITHUB_TOKEN','GH_TOKEN','UMA_SMOKE_PHASE','UMA_SMOKE_PROFILE','UMA_SMOKE_MANIFEST','UMA_ACCEPTANCE_RUN_ID','UMA_SMOKE_RUN_ID','UMA_TEST_OUTPUT'])delete env[key];
  const child=spawn(executable,[
    '--remote-debugging-pipe','--user-data-dir='+profile,'--host-resolver-rules=MAP * ~NOTFOUND',
  ],{cwd:root,env,stdio:['ignore','pipe','pipe','pipe','pipe']});
  const report={passed:false,acceptanceRunId,processId:child.pid||null,mode:'normal',transport:'private-parent-child-pipes',
    debugTcpPortOpened:false,profile,physicalNetworkDisconnected:false,dnsBlockingRequested:true,
    rendererURL:null,applicationVersion:null,draftId:null,guestFavorites:[],localState:null,
    gracefulCloseRequested:false,exitCode:null,signal:null,timedOut:false,error:null};
  let log='',closed=false,closing=false,nextId=0,pendingText='';
  const decoder=new StringDecoder('utf8'),pending=new Map();
  let resolveClosed;
  const closedPromise=new Promise(resolve=>{resolveClosed=resolve;});
  function rejectPending(error){for(const entry of pending.values()){clearTimeout(entry.timer);entry.reject(error);}pending.clear();}
  child.stdout.on('data',data=>{log+=data.toString();});child.stderr.on('data',data=>{log+=data.toString();});
  child.on('error',error=>{report.error=error.message;rejectPending(error);});
  child.on('close',(code,signal)=>{closed=true;report.exitCode=code;report.signal=signal;rejectPending(new Error('El proceso anterior terminó.'));resolveClosed();});
  child.stdio[3].on('error',error=>{if(!closing)rejectPending(error);});
  child.stdio[4].on('error',error=>{if(!closing)rejectPending(error);});
  child.stdio[4].on('data',chunk=>{
    pendingText+=decoder.write(chunk);let end;
    while((end=pendingText.indexOf('\0'))>=0) {
      const frame=pendingText.slice(0,end);pendingText=pendingText.slice(end+1);
      let message;try{message=JSON.parse(frame);}catch{rejectPending(new Error('Respuesta de depuración no válida.'));continue;}
      const entry=pending.get(message.id);if(!entry)continue;
      pending.delete(message.id);clearTimeout(entry.timer);
      if(message.error)entry.reject(new Error('CDP: '+message.error.message));else entry.resolve(message.result);
    }
  });
  function request(method,params={},sessionId) {
    return new Promise((resolve,reject)=>{
      if(closed){reject(new Error('El proceso anterior no está ejecutándose.'));return;}
      const id=++nextId,timer=setTimeout(()=>{pending.delete(id);reject(new Error('La operación CDP excedió el tiempo permitido: '+method));},10000);
      pending.set(id,{resolve,reject,timer});
      child.stdio[3].write(JSON.stringify({id,method,params,...(sessionId?{sessionId}:{})})+'\0',error=>{
        if(error&&pending.has(id)){clearTimeout(timer);pending.delete(id);reject(error);}
      });
    });
  }
  const deadline=setTimeout(()=>{report.timedOut=true;child.kill();rejectPending(new Error('El fixture 0.3.0 excedió 60 segundos.'));},60000);
  try {
    let target;
    const rendererDeadline=Date.now()+15000;
    while(Date.now()<rendererDeadline&&!target) {
      const targets=await request('Target.getTargets');
      target=targets.targetInfos?.find(item=>item.type==='page'&&item.url==='uma://app/index.html');
      if(!target)await delay(100);
    }
    check(target,'No apareció el renderer local de la aplicación 0.3.0.');
    report.rendererURL=target.url;
    const {sessionId}=await request('Target.attachToTarget',{targetId:target.targetId,flatten:true});
    let ready=false;
    while(Date.now()<rendererDeadline&&!ready) {
      const result=await request('Runtime.evaluate',{expression:"document.readyState === 'complete' && typeof window.uma?.call === 'function'",returnByValue:true},sessionId);
      ready=result.result?.value===true;if(!ready)await delay(100);
    }
    check(ready,'La interfaz 0.3.0 no expuso su API pública local.');
    const result=await request('Runtime.evaluate',{awaitPromise:true,returnByValue:true,expression:`(async()=>{
      const before=await window.uma.call('state');
      if(before.version!=='0.3.0'||before.accountId!=='guest'||before.profile!==null||before.drafts.length||before.favorites.length)throw new Error('Se requiere una cuenta invitada nueva de 0.3.0.');
      const saved=await window.uma.call('draft:save',{fields:{title:'Prueba local sin internet',content:'Persistencia comprobada'}});
      await window.uma.call('favorite:toggle',{id:'acceptance-upgrade-legacy'});
      const after=await window.uma.call('state');
      const draft=after.drafts.find(item=>item.id===saved.savedDraftId);
      if(!draft||draft.fields.title!=='Prueba local sin internet'||draft.fields.content!=='Persistencia comprobada'||after.favorites.length!==1||after.favorites[0]!=='acceptance-upgrade-legacy')throw new Error('El proceso 0.3.0 no confirmó el borrador y favorito.');
      return {version:after.version,draftId:draft.id,guestFavorites:after.favorites};
    })()`},sessionId);
    check(!result.exceptionDetails,'La preparación por IPC del fixture 0.3.0 falló: '+(result.exceptionDetails?.exception?.description||result.exceptionDetails?.text||''));
    const fixture=result.result?.value;
    check(fixture?.version==='0.3.0'&&typeof fixture.draftId==='string','El proceso anterior no devolvió su fixture.');
    report.applicationVersion=fixture.version;report.draftId=fixture.draftId;report.guestFavorites=fixture.guestFavorites;
    const stateDeadline=Date.now()+25000;
    do {
      report.localState=localStateMetadata(profile);
      if(report.localState.present&&report.localState.encryptedKeyPresent)break;
      check(!closed,'0.3.0 terminó antes de persistir la protección de su perfil.');
      await delay(100);
    } while(Date.now()<stateDeadline);
    check(report.localState.present&&report.localState.encryptedKeyPresent,'0.3.0 no persistió Local State/os_crypt.encrypted_key.');
    // Electron's pipe-disconnect callback requests Browser::Quit(), including profile flush.
    closing=true;report.gracefulCloseRequested=true;child.stdio[3].end();
    await Promise.race([closedPromise,delay(15000)]);
    check(closed&&report.exitCode===0&&!report.timedOut,'El proceso 0.3.0 no completó su salida ordenada.');
    report.localState=localStateMetadata(profile);
    check(report.localState.present&&report.localState.encryptedKeyPresent,'Falta la protección del perfil después de cerrar 0.3.0.');
    report.passed=true;
  } catch(error){report.error=error.message;}
  finally {
    clearTimeout(deadline);rejectPending(new Error('Terminó el fixture 0.3.0.'));
    if(!closed){child.kill();await Promise.race([closedPromise,delay(5000)]);}
    for(const stream of child.stdio)stream?.destroy();
    fs.writeFileSync(path.join(output,'legacy-process.log'),log);
    saveJSON(path.join(output,'legacy-process-result.json'),report);
  }
  return report;
}
function powerShell(script,env={}) {
  return new Promise((resolve,reject)=>{
    const child=spawn('pwsh',['-NoLogo','-NoProfile','-NonInteractive','-Command',"$ErrorActionPreference = 'Stop'; "+script],{
      cwd:root,env:{...process.env,...env},stdio:['ignore','pipe','pipe'],
    });
    let stdout='',stderr='',settled=false;
    const timer=setTimeout(()=>{child.kill();if(!settled){settled=true;reject(new Error('La operación del instalador excedió 120 segundos.'));}},120000);
    child.stdout.on('data',data=>{stdout+=data;});child.stderr.on('data',data=>{stderr+=data;});
    child.on('error',error=>{clearTimeout(timer);if(!settled){settled=true;reject(error);}});
    child.on('close',code=>{clearTimeout(timer);if(settled)return;settled=true;
      if(code!==0)reject(new Error('PowerShell terminó con código '+code+': '+stderr.trim()));else resolve(stdout.trim());
    });
  });
}
async function obtainPrevious(work) {
  if(process.env.UMA_PREVIOUS_INSTALLER) {
    const file=path.resolve(process.env.UMA_PREVIOUS_INSTALLER);
    check(fileHash(file)===previous.installerSha256,'El instalador anterior local no coincide con el SHA-256 publicado.');
    return {file,source:'local-installer-with-pinned-sha256',installerSha256:previous.installerSha256};
  }
  const token=process.env.GITHUB_TOKEN;
  check(token,'Se necesita GITHUB_TOKEN con actions:read para descargar el artefacto anterior autenticado.');
  const archive=path.join(work,'previous-artifact.zip');
  const api='https://api.github.com/repos/'+previous.repository+'/actions/artifacts/'+previous.artifactId+'/zip';
  console.log('Descargando el artefacto autenticado de Windows 0.3.0.');
  const response=await fetch(api,{headers:{Authorization:'Bearer '+token,Accept:'application/vnd.github+json'},redirect:'follow',signal:AbortSignal.timeout(120000)});
  check(response.ok&&response.body,'No se pudo descargar el artefacto 0.3.0 (HTTP '+response.status+'). No se sustituirá por una recompilación.');
  await pipeline(Readable.fromWeb(response.body),fs.createWriteStream(archive,{flags:'wx'}));
  check(fileHash(archive)===previous.archiveSha256,'El ZIP anterior no coincide con el SHA-256 de la entrega 0.3.0.');
  const extracted=path.join(work,'previous-artifact');
  await powerShell('Expand-Archive -LiteralPath $env:UMA_BASELINE_ZIP -DestinationPath $env:UMA_BASELINE_DIRECTORY',{
    UMA_BASELINE_ZIP:archive,UMA_BASELINE_DIRECTORY:extracted,
  });
  const file=path.join(extracted,'release','UMA-Windows-Setup-x64-0.3.0.exe');
  check(fs.existsSync(file)&&fileHash(file)===previous.installerSha256,'El EXE del artefacto no coincide con el SHA-256 publicado.');
  return {file,source:'authenticated-github-actions-artifact',archiveSha256:previous.archiveSha256,installerSha256:previous.installerSha256};
}
async function install(installer,installDirectory,expectedVersion) {
  const json=await powerShell(`
    # NSIS requires /D= last and unquoted, even when the directory contains spaces.
    $arguments = '/S /D=' + $env:UMA_INSTALL_DIRECTORY
    $process = Start-Process -FilePath $env:UMA_INSTALLER -ArgumentList $arguments -Wait -PassThru
    $executable = Join-Path $env:UMA_INSTALL_DIRECTORY 'UnMillonDeAnuncios.exe'
    $found = Test-Path -LiteralPath $executable -PathType Leaf
    $version = if ($found) { [System.Diagnostics.FileVersionInfo]::GetVersionInfo($executable).ProductVersion } else { $null }
    @{ exitCode = $process.ExitCode; executableFound = $found; executable = $executable; productVersion = $version; installDirectory = $env:UMA_INSTALL_DIRECTORY } | ConvertTo-Json -Compress
  `,{UMA_INSTALLER:installer,UMA_INSTALL_DIRECTORY:installDirectory});
  const result=JSON.parse(json);
  check(result.exitCode===0&&result.executableFound,'La instalación NSIS no terminó correctamente: '+json);
  const versionPattern=new RegExp('^'+expectedVersion.replace(/\./g,'\\.')+'(?:$|[.+-])');
  check(versionPattern.test(result.productVersion||''),'La versión del ejecutable instalado no es '+expectedVersion+': '+result.productVersion);
  return result;
}
function hashesIn(directory) {
  const entries=[];
  function visit(folder,prefix='') {
    for(const item of fs.readdirSync(folder,{withFileTypes:true})) {
      const relative=prefix?prefix+'/'+item.name:item.name;
      check(!item.isSymbolicLink(),'El perfil sintético contiene un enlace inesperado: '+relative);
      if(item.isDirectory())visit(path.join(folder,item.name),relative);
      else if(item.isFile())entries.push([relative,fileHash(path.join(folder,item.name))]);
    }
  }
  visit(directory);entries.sort(([a],[b])=>a.localeCompare(b));return Object.fromEntries(entries);
}
function legacyDraft(dataRoot) {
  const db=new DatabaseSync(path.join(dataRoot,'uma.sqlite'),{readOnly:true});
  try {
    check(db.prepare('PRAGMA quick_check').get().quick_check==='ok','SQLite 0.3.0 no superó quick_check.');
    check(db.prepare('PRAGMA user_version').get().user_version===1,'El esquema del perfil anterior no es el publicado en 0.3.0.');
    const rows=db.prepare("SELECT id,state,created_at,updated_at,payload FROM drafts WHERE account_id='guest'").all();
    check(rows.length===1&&rows[0].payload.startsWith('enc1:'),'El EXE anterior no dejó exactamente un borrador invitado cifrado.');
    const favorites=db.prepare("SELECT payload FROM favorites WHERE account_id='guest'").all();
    check(favorites.length===1&&favorites[0].payload.startsWith('enc1:'),'El proceso 0.3.0 no dejó los favoritos cifrados esperados.');
    return rows[0];
  } finally {db.close();}
}

async function main() {
  check(process.platform==='win32','La aceptación de actualización requiere un ejecutor Windows nativo.');
  check(process.env.GITHUB_ACTIONS==='true'&&process.env.RUNNER_TEMP&&process.env.APPDATA,'Esta prueba de instalación usa exclusivamente un runner efímero de GitHub Actions.');
  const output=path.resolve(process.env.UMA_TEST_OUTPUT||path.join(root,'test-results/upgrade'));
  fs.mkdirSync(output,{recursive:true});
  const acceptanceRunId=randomUUID();
  const version=require('../package.json').version;
  const report={passed:false,acceptanceRunId,expectedVersion:version,platform:process.platform,osVersion:os.version(),
    github:{runId:process.env.GITHUB_RUN_ID,runAttempt:process.env.GITHUB_RUN_ATTEMPT,commit:process.env.GITHUB_SHA},
    baseline:previous,operatingSystemRestarted:false,physicalNetworkDisconnected:false,
    nativeNotificationVisualDeliveryVerified:false,steps:{},error:null};
  const reportFile=path.join(output,'acceptance-result.json');
  function record(name,value){report.steps[name]=value;saveJSON(reportFile,report);}
  try {
    check(version!=='0.3.0','El ensayo requiere una versión posterior a 0.3.0.');
    const work=fs.mkdtempSync(path.join(process.env.RUNNER_TEMP,'uma-upgrade-'));
    const installDirectory=path.join(work,'Installed Application');
    const baseline=await obtainPrevious(work);record('baseline',baseline);
    const release=path.join(root,'release');
    const installers=fs.readdirSync(release).filter(name=>/^UMA-Windows-Setup-x64-.*\.exe$/.test(name));
    check(installers.length===1,'Debe existir exactamente un instalador de la versión actual.');
    const currentInstaller=path.join(release,installers[0]);
    record('currentInstaller',{file:currentInstaller,sha256:fileHash(currentInstaller)});
    const originalInstallation=await install(baseline.file,installDirectory,previous.version);
    record('previousInstallation',originalInstallation);
    const profile=path.join(process.env.APPDATA,'Un Millón de Anuncios');
    check(!fs.existsSync(profile),'El perfil normal ya existe; se detiene el ensayo para no sobrescribir datos ajenos.');
    const oldProcess=await runLegacyFixture(originalInstallation.executable,profile,path.join(output,'previous'),acceptanceRunId);
    record('previousProcess',oldProcess);check(oldProcess.passed,'El EXE 0.3.0 no creó y cerró su perfil persistente: '+oldProcess.error);
    const dataRoot=path.join(profile,'data');
    const oldDraft=legacyDraft(dataRoot);
    check(oldDraft.id===oldProcess.draftId,'El borrador persistido no coincide con el UUID confirmado por el proceso 0.3.0.');
    const manifestFile=path.join(output,'upgrade-manifest.json');
    const manifest={schemaVersion:1,kind:'upgrade',acceptanceRunId,profile,
      keyProtectedSha256:fileHash(path.join(dataRoot,'key.protected')),
      previousVersion:previous.version,expectedVersion:version,expected:{
        draftId:oldDraft.id,draftState:oldDraft.state,createdAt:oldDraft.created_at,updatedAt:oldDraft.updated_at,
        fields:{title:'Prueba local sin internet',content:'Persistencia comprobada'},
        guestFavorites:oldProcess.guestFavorites,protectedKeyPresentBeforeUpgrade:true,
      }};
    saveJSON(manifestFile,manifest);
    const beforeInstallation=hashesIn(dataRoot);
    const profileBeforeInstallation=hashesIn(profile);
    record('legacyFixture',{origin:'installed-0.3.0-public-ipc',profile,
      createdInNormalAppData:true,profileRelocated:false,legacyDraftId:oldDraft.id,legacyPayloadEncrypted:true,
      fixtureContainsSavedFavorites:true,guestFavorites:oldProcess.guestFavorites,dataFileHashes:beforeInstallation,
      localState:localStateMetadata(profile),profileRootFileHashes:Object.fromEntries(Object.entries(profileBeforeInstallation).filter(([name])=>!name.includes('/'))),
      profileFileCount:Object.keys(profileBeforeInstallation).length});
    const upgradedInstallation=await install(currentInstaller,installDirectory,version);
    record('upgradedInstallation',upgradedInstallation);
    const afterInstallation=hashesIn(dataRoot);
    check(isDeepStrictEqual(beforeInstallation,afterInstallation),'El instalador modificó o eliminó datos del perfil antes de abrir la nueva aplicación.');
    const profileAfterInstallation=hashesIn(profile);
    check(isDeepStrictEqual(profileBeforeInstallation,profileAfterInstallation),'El instalador modificó el perfil de Electron o su Local State antes de abrir la aplicación.');
    record('installerDataPreservation',{passed:true,allExistingDataFilesUnchanged:true,allExistingProfileFilesUnchanged:true,
      files:Object.keys(beforeInstallation),profileFileCount:Object.keys(profileBeforeInstallation).length,
      localState:localStateMetadata(profile)});
    const upgradeVerification=await runSmoke({executable:upgradedInstallation.executable,
      expectedVersion:version,phase:'verify-upgrade',profile,manifest:manifestFile,acceptanceRunId,
      output:path.join(output,'verify-upgrade')});
    record('upgradeVerification',upgradeVerification);
    check(upgradeVerification.passed,'El proceso nuevo no recuperó los datos del EXE 0.3.0.');
    const restarted=await runRestart({executable:upgradedInstallation.executable,expectedVersion:version,
      acceptanceRunId,output:path.join(output,'restart')});
    record('restartVerification',restarted);check(restarted.passed,'Falló la conservación de datos entre dos procesos nuevos.');
    report.passed=true;
  } catch(error) {report.error=error.message;console.error('UMA_ACCEPTANCE_ERROR '+error.message);}
  finally {saveJSON(reportFile,report);}
  console.log('UMA_ACCEPTANCE_RESULT '+JSON.stringify({passed:report.passed,acceptanceRunId,reportFile,error:report.error}));
  process.exitCode=report.passed?0:1;
}
main().catch(error=>{console.error(error.message);process.exitCode=1;});
