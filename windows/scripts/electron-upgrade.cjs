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
const {isDeepStrictEqual}=require('node:util');
const {runSmoke,runRestart}=require('./electron-smoke.cjs');

const root=path.resolve(__dirname,'..');
const previous={
  version:'0.1.0',repository:'santiagoncogo/un-millon-de-anuncios-online',
  runId:'47318579707',artifactId:'15831329390',artifactName:'UMA-Windows-0.1.0-x64',
  archiveSha256:'9f0cd0f5272e4cbe0e2308704a750315b20b2b6a32bb01f04196f3501933e15b',
  installerSha256:'60fc3c0bbdc57aa53146767b9489cb37d05a0421969ae2618b4d398a9040bfd4',
};
function check(value,message){if(!value)throw new Error(message);}
function fileHash(file){return createHash('sha256').update(fs.readFileSync(file)).digest('hex');}
function saveJSON(file,value){fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,JSON.stringify(value,null,2));}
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
  console.log('Descargando el artefacto autenticado de Windows 0.1.0.');
  const response=await fetch(api,{headers:{Authorization:'Bearer '+token,Accept:'application/vnd.github+json'},redirect:'follow',signal:AbortSignal.timeout(120000)});
  check(response.ok&&response.body,'No se pudo descargar el artefacto 0.1.0 (HTTP '+response.status+'). No se sustituirá por una recompilación.');
  await pipeline(Readable.fromWeb(response.body),fs.createWriteStream(archive,{flags:'wx'}));
  check(fileHash(archive)===previous.archiveSha256,'El ZIP anterior no coincide con el SHA-256 de la entrega 0.1.0.');
  const extracted=path.join(work,'previous-artifact');
  await powerShell('Expand-Archive -LiteralPath $env:UMA_BASELINE_ZIP -DestinationPath $env:UMA_BASELINE_DIRECTORY',{
    UMA_BASELINE_ZIP:archive,UMA_BASELINE_DIRECTORY:extracted,
  });
  const file=path.join(extracted,'release','UMA-Windows-Setup-x64-0.1.0.exe');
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
      if(item.isDirectory())visit(path.join(folder,item.name),relative);
      else if(item.isFile())entries.push([relative,fileHash(path.join(folder,item.name))]);
    }
  }
  visit(directory);entries.sort(([a],[b])=>a.localeCompare(b));return Object.fromEntries(entries);
}
function legacyDraft(dataRoot) {
  const db=new DatabaseSync(path.join(dataRoot,'uma.sqlite'),{readOnly:true});
  try {
    check(db.prepare('PRAGMA quick_check').get().quick_check==='ok','SQLite 0.1.0 no superó quick_check.');
    check(db.prepare('PRAGMA user_version').get().user_version===1,'El esquema del perfil anterior no es el publicado en 0.1.0.');
    const rows=db.prepare("SELECT id,state,created_at,updated_at,payload FROM drafts WHERE account_id='guest'").all();
    check(rows.length===1&&rows[0].payload.startsWith('enc1:'),'El EXE anterior no dejó exactamente un borrador invitado cifrado.');
    check(db.prepare("SELECT COUNT(*) AS count FROM favorites WHERE account_id='guest'").get().count===0,'El fixture 0.1.0 contiene favoritos inesperados.');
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
    check(version!=='0.1.0','El ensayo requiere una versión posterior a 0.1.0.');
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
    const previousTemp=path.join(work,'old-process-temp');fs.mkdirSync(previousTemp);
    const oldSmoke=await runSmoke({executable:originalInstallation.executable,output:path.join(output,'previous'),env:{TEMP:previousTemp,TMP:previousTemp}});
    record('previousProcess',oldSmoke);check(oldSmoke.passed,'El EXE 0.1.0 instalado no superó su propio ensayo.');
    const profiles=fs.readdirSync(previousTemp,{withFileTypes:true}).filter(item=>item.isDirectory()&&item.name.startsWith('uma-smoke-'));
    check(profiles.length===1,'No se pudo identificar un único perfil creado por el proceso 0.1.0.');
    const legacyProfile=path.join(previousTemp,profiles[0].name);
    const legacyData=path.join(legacyProfile,'data');
    const oldDraft=legacyDraft(legacyData);
    const profile=path.join(process.env.APPDATA,'Un Millón de Anuncios');
    check(!fs.existsSync(profile),'El perfil normal ya existe; se detiene el ensayo para no sobrescribir datos ajenos.');
    const dataRoot=path.join(profile,'data');
    fs.cpSync(legacyData,dataRoot,{recursive:true,errorOnExist:true,force:false});
    const manifestFile=path.join(output,'upgrade-manifest.json');
    const manifest={schemaVersion:1,kind:'upgrade',acceptanceRunId,profile,
      keyProtectedSha256:fileHash(path.join(dataRoot,'key.protected')),
      previousVersion:previous.version,expectedVersion:version,expected:{
        draftId:oldDraft.id,draftState:oldDraft.state,createdAt:oldDraft.created_at,updatedAt:oldDraft.updated_at,
        fields:{title:'Prueba local sin internet',content:'Persistencia comprobada'},
        guestFavorites:[],protectedKeyPresentBeforeUpgrade:true,
      }};
    saveJSON(manifestFile,manifest);
    const beforeInstallation=hashesIn(dataRoot);
    record('legacyFixture',{origin:'installed-0.1.0-executable-smoke',profile,
      copiedIntoNormalAppData:true,legacyDraftId:oldDraft.id,legacyPayloadEncrypted:true,
      fixtureContainsSavedFavorites:false,dataFileHashes:beforeInstallation});
    const upgradedInstallation=await install(currentInstaller,installDirectory,version);
    record('upgradedInstallation',upgradedInstallation);
    const afterInstallation=hashesIn(dataRoot);
    check(isDeepStrictEqual(beforeInstallation,afterInstallation),'El instalador modificó o eliminó datos del perfil antes de abrir la nueva aplicación.');
    record('installerDataPreservation',{passed:true,allExistingDataFilesUnchanged:true,files:Object.keys(beforeInstallation)});
    const upgradeVerification=await runSmoke({executable:upgradedInstallation.executable,
      expectedVersion:version,phase:'verify-upgrade',profile,manifest:manifestFile,acceptanceRunId,
      output:path.join(output,'verify-upgrade')});
    record('upgradeVerification',upgradeVerification);
    check(upgradeVerification.passed,'El proceso nuevo no recuperó los datos del EXE 0.1.0.');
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
