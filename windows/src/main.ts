import { app, BrowserWindow, dialog, ipcMain, Menu, nativeImage, net, Notification, powerMonitor, protocol, safeStorage, screen, session, shell, Tray } from 'electron';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { Mailbox, MAX_ATTACHMENT } from './mailbox';
import { refreshCounts, type PublicCounts } from './workspace-stats';
import { Store } from './store';
import { WelcomeGuide } from './onboarding';
import { validatePublicationFields } from './form-schema';
import { verifyOfflineUI } from './renderer-acceptance';
import { OfflineReminders } from './offline-reminders';
import { accountViewFromProfile } from './account-snapshot';
import { inspectDraftArchive, exportDraftArchive, importDraftArchive, DRAFT_ARCHIVE_LIMITS } from './draft-transfer';
import { seedBundledCatalog, visibleCatalog } from './bundled-catalog';
import { resolveSmokeProfile, runAcceptancePhase } from './acceptance';
import { runDesktopAcceptance } from './desktop-acceptance';
import { waitForPersistedWindowsKey } from './secure-startup';
import { detectDistribution, distributionSettings, distributionUserData, readMsixMetadata, updateRoute } from './distribution';
import { Vault, atomicWrite } from './vault';
import { Client, HTTPError } from './network';
import { SyncEngine, Authentication } from './sync';
import { CrmService } from './crm-service';
import { CrmTransport } from './crm-transport';
import { GuestPublishingEngine } from './guest-publishing';
import { SITE, UUID, LANGUAGES, cleanRecord, externalURL, idFrom, inside, message, siteURL } from './security';
import type { AppSnapshot, Draft, Language, Notice, Settings } from './shared';

const APP_ID='online.unmillondeanuncios.windows';
const SMOKE=process.argv.includes('--uma-smoke-test');
// AppModel activation does not reliably inherit the launching shell's environment.
// These arguments exist only in the explicit synthetic acceptance-test mode.
if(SMOKE) {
  const mappings:Record<string,string>={
    '--uma-smoke-output':'UMA_TEST_OUTPUT','--uma-smoke-run-id':'UMA_SMOKE_RUN_ID',
    '--uma-smoke-phase':'UMA_SMOKE_PHASE','--uma-smoke-profile':'UMA_SMOKE_PROFILE',
    '--uma-smoke-manifest':'UMA_SMOKE_MANIFEST','--uma-acceptance-run-id':'UMA_ACCEPTANCE_RUN_ID',
  };
  for(const [flag,key] of Object.entries(mappings)) {
    const values=process.argv.filter(argument=>argument.startsWith(flag+'='));
    if(values.length>1)throw new Error('Argumento de prueba repetido: '+flag);
    if(!values.length)continue;
    const value=values[0].slice(flag.length+1);
    const valid=key==='UMA_SMOKE_PHASE'?['seed','verify','verify-upgrade'].includes(value):key.endsWith('RUN_ID')?UUID.test(value):path.isAbsolute(value)&&!value.includes('\0');
    if(!valid)throw new Error('Argumento de prueba no válido: '+flag);
    process.env[key]=value;
  }
  if(process.argv.includes('--uma-store-screenshots'))process.env.UMA_STORE_SCREENSHOTS='1';
}
const distribution=detectDistribution({platform:process.platform,packaged:app.isPackaged,
  windowsStore:process.windowsStore,portableExecutableDir:process.env.PORTABLE_EXECUTABLE_DIR,
  metadata:process.windowsStore===true?readMsixMetadata(process.resourcesPath):undefined});
const UI_ROOT=path.resolve(__dirname,'../renderer');
let window:BrowserWindow|null=null;
let tray:Tray|null=null;
let quitting=false;
let dataRoot='';
let store:Store;
let vault:Vault;
let mailbox:Mailbox;
let includedCounts:PublicCounts;
const mailControllers=new Map<string,AbortController>();
function mailSync(owner:string){
  if(SMOKE)return Promise.resolve();
  let controller=mailControllers.get(owner);
  if(!controller){controller=new AbortController();mailControllers.set(owner,controller);}
  return mailbox.sync(owner,controller.signal).finally(()=>{if(mailControllers.get(owner)===controller)mailControllers.delete(owner);});
}
let client:Client;
let sync:SyncEngine;
let auth:Authentication|null=null;
let authFlow=0;
let updateReady=false;
let updateClient:import('electron-updater').AppUpdater|null=null;
let bundle:{version:string;captured:number;paths:Record<string,string>;images:string[]};
let syncTimer:ReturnType<typeof setInterval>|undefined;
let smokeLinuxKey:Buffer|undefined;
let bundledCatalogLanguage:Language='es';
let reminders:OfflineReminders;
let welcomeGuide:WelcomeGuide;
let countryCodes=new Set<string>();
let remindersError='';
let reconnectTimer:ReturnType<typeof setTimeout>|undefined;
let lastReconnectHint=0;
let crm:CrmService;
let crmTransport:CrmTransport;
let guestPublishing:GuestPublishingEngine;
let crmSession:Electron.Session;
let crmWindow:BrowserWindow|null=null;
let closeRequest:Promise<void>|null=null;
let quitApproved=false;
let accountTransition=false;
let localNetworkResponses=0;

app.setName('Un Millón de Anuncios');
// Packaged AppModel activation supplies its own AUMID. Do not replace it with
// the unrelated NSIS shortcut identity or manufacture a package family name.
if(distribution.channel!=='msix')app.setAppUserModelId(APP_ID+(distribution.channel==='portable'?'.portable':''));
protocol.registerSchemesAsPrivileged([{scheme:'uma',privileges:{standard:true,secure:true,supportFetchAPI:true,stream:true}}]);
const profilePath=SMOKE?resolveSmokeProfile():distributionUserData(app.getPath('userData'),app.getPath('appData'),distribution);
if(SMOKE||distribution.profileNamespace) {
  fs.mkdirSync(profilePath,{recursive:true});app.setPath('userData',profilePath);app.setPath('sessionData',profilePath);
}
if(!SMOKE&&!app.requestSingleInstanceLock())app.quit();
else {
  app.on('second-instance',()=>{window?.show();window?.focus();});
  app.whenReady().then(start).catch(error=>{
    if(SMOKE){finishSmoke(false,{error:message(error)});return;}
    dialog.showErrorBox('Un Millón de Anuncios',message(error));app.quit();
  });
}
app.on('before-quit',event=>{
  if(!SMOKE&&!quitApproved&&window&&!window.isDestroyed()){event.preventDefault();void requestClose(false);return;}
  quitting=true;authFlow++;for(const c of mailControllers.values())c.abort();sync?.cancel();crm?.cancel();guestPublishing?.cancel();
  if(syncTimer)clearInterval(syncTimer);if(reconnectTimer)clearTimeout(reconnectTimer);
});
app.on('will-quit',()=>{try{store?.close();}catch{}});
app.on('window-all-closed',()=>{if(!store?.getSettings().background)app.quit();});
app.on('activate',()=>{if(window)window.show();else if(store)createWindow();});

function accountId():string {return auth?String(auth.profile.id):'guest';}
function validSession():Authentication {
  if(!auth||auth.expiresAt<=Date.now())throw new Error('Inicia sesión con internet para enviar los cambios. Tus borradores están guardados.');
  return auth;
}
function publicDraft(draft:Draft):Draft {
  return {...draft,attachments:draft.attachments.map(({path:_path,storedSize:_size,...file})=>({...file,url:`uma://attachments/${draft.id}/${file.id}`}))};
}
function bytesIn(root:string):number {
  let total=0;if(!fs.existsSync(root))return 0;
  for(const item of fs.readdirSync(root,{withFileTypes:true})) {
    const file=path.join(root,item.name);
    if(item.isDirectory())total+=bytesIn(file);else if(item.isFile())total+=fs.statSync(file).size;
  }return total;
}
function snapshot():AppSnapshot {
  const owner=accountId(),drafts=store.getDrafts(owner).map(publicDraft),catalogView=visibleCatalog(store,bundledCatalogLanguage);
  return Object.assign({version:app.getVersion(),distribution,accountId:owner,profile:auth?store.getProfile(owner):null,sessionExpiresAt:auth?.expiresAt,settings:store.getSettings(),connection:{...sync.state,authRequired:!!auth&&(auth.expiresAt<=Date.now()||!!sync.state.authRequired)},drafts,notices:store.getNotices(owner),favorites:store.getFavorites(owner),...catalogView,stats:{bytes:bytesIn(dataRoot),catalogCount:catalogView.catalog.length,draftCount:drafts.length},bundleVersion:bundle.version,guestDrafts:owner==='guest'?[]:store.getDrafts('guest').map(publicDraft)}, {onboarding:welcomeGuide.get(),accountView:owner==='guest'?null:accountViewFromProfile(store.getProfile(owner),Number(owner)),reminders:localReminders(owner),remindersError,permissions:{notificationsSupported:Notification.isSupported(),notificationChoice:store.getMeta('notificationChoice')},crm:crm?{local:crm.statusSummary('local'),account:crm.statusSummary('account')}:null,guestPublishing:guestPublishing?{...guestPublishing.status}:null});
}
function localReminders(owner:string) {
  try {const rows=reminders.list(owner);remindersError='';return rows;}catch(error){remindersError=message(error);return [];}
}
function pollReminders():void {
  if(!reminders)return;
  try {const owner=accountId(),due=reminders.poll(owner);remindersError='';for(const notice of due)notify(notice,owner);if(due.length)changed();}
  catch(error){remindersError=message(error);changed();}
}
function changed():void {
  if(window&&!window.isDestroyed()&&!window.webContents.isDestroyed())window.webContents.send('uma:state',snapshot());
}
function saveAuth():void {
  const target=path.join(dataRoot,'session.uma');
  if(auth)vault.write(target,Buffer.from(JSON.stringify(auth)));
  else if(fs.existsSync(target))fs.unlinkSync(target);
}
async function initializeVault():Promise<Vault> {
  const file=path.join(dataRoot,'key.protected');
  // Linux CI has no desktop keyring. Windows smoke exercises the production DPAPI path.
  if(SMOKE&&process.platform==='linux')return new Vault(smokeLinuxKey??=randomBytes(32));
  if(process.platform==='linux'&&safeStorage.getSelectedStorageBackend()==='basic_text')throw new Error('Este entorno no dispone de un almacén seguro de claves. La distribución está dirigida a Windows.');
  if(!await safeStorage.isAsyncEncryptionAvailable())throw new Error('Windows no ha permitido desbloquear el almacenamiento seguro. Vuelve a iniciar la aplicación con tu cuenta de Windows.');
  if(fs.existsSync(file)) {
    const decrypted=await safeStorage.decryptStringAsync(fs.readFileSync(file));
    if(!decrypted.result)throw new Error('No se ha podido desbloquear la clave local. Se conservan los datos.');
    if(decrypted.shouldReEncrypt)atomicWrite(file,await safeStorage.encryptStringAsync(decrypted.result));
    return new Vault(Buffer.from(decrypted.result,'base64'));
  }
  const key=randomBytes(32);
  const protectedKey=await safeStorage.encryptStringAsync(key.toString('base64'));
  if(process.platform==='win32')await waitForPersistedWindowsKey(app.getPath('sessionData'));
  atomicWrite(file,protectedKey);
  return new Vault(key);
}
async function start():Promise<void> {
  dataRoot=path.join(app.getPath('userData'),'data');fs.mkdirSync(dataRoot,{recursive:true,mode:0o700});
  vault=await initializeVault();store=new Store(dataRoot,vault.codec());
  mailbox=new Mailbox(store);
  includedCounts=JSON.parse(fs.readFileSync(path.join(UI_ROOT,'data/public-counts.json'),'utf8'));
  const countries=JSON.parse(fs.readFileSync(path.join(UI_ROOT,'data/uma-countries.json'),'utf8'));
  countryCodes=new Set(countries.countries.map((row:{code:string})=>row.code));
  welcomeGuide=new WelcomeGuide(store,countryCodes);reminders=new OfflineReminders({root:dataRoot,vault,store});
  if(!distribution.supportsAutoLaunch&&store.getSettings().autoLaunch)store.updateSettings({autoLaunch:false});
  const sessionFile=path.join(dataRoot,'session.uma');
  if(fs.existsSync(sessionFile)) {
    const stored=JSON.parse(vault.read(sessionFile).toString());
    if(typeof stored.token==='string'&&Number.isSafeInteger(stored.profile?.id)&&stored.profile.id>0)auth=stored;
  }
  if(auth){if(!store.getProfile(accountId()))store.setProfile(auth.profile);store.recoverInterrupted(accountId());}
  bundle=JSON.parse(fs.readFileSync(path.join(UI_ROOT,'assets/bundle.json'),'utf8'));
  bundledCatalogLanguage=seedBundledCatalog(store,path.join(UI_ROOT,'assets')).language;
  const networkSession=session.fromPartition('uma-network',{cache:false});
  networkSession.setPermissionRequestHandler((_contents,_permission,done)=>done(false));
  client=new Client(((url,options)=>networkSession.fetch(url as string,{...options,credentials:'omit'})) as typeof fetch,SMOKE);
  crmSession=session.fromPartition('persist:uma-crm-account');
  crmSession.setPermissionRequestHandler((_contents,_permission,done)=>done(false));
  crmSession.setPermissionCheckHandler(()=>false);
  crmTransport=new CrmTransport({owner:accountId,fetcher:((url:RequestInfo|URL,options?:RequestInit)=>{
    if(SMOKE)return Promise.reject(new HTTPError(0,'Sin conexión. Tus fichas siguen guardadas.'));
    return crmSession.fetch(url as string,{...options,credentials:'include'}).then(response=>{localNetworkResponses++;return response;});
  }) as typeof fetch});
  crm=new CrmService({root:dataRoot,vault,owner:accountId,transport:crmTransport.request.bind(crmTransport),autoSync:()=>store.getSettings().autoSync,changed});
  // The native Node fetch exposes Set-Cookie to this main-only isolated transport.
  // Chromium fetch hides that header; sharing its account cookie jar would be wrong.
  const guestClient=new Client(((url,options)=>fetch(url,options).then(response=>{localNetworkResponses++;return response;})) as typeof fetch,SMOKE);
  guestPublishing=new GuestPublishingEngine({root:dataRoot,vault,store,client:guestClient,changed,notify:notice=>notify(notice,'guest'),currentGuest:()=>accountId()==='guest'?String(authFlow):null});
  sync=new SyncEngine({root:dataRoot,store,client,vault,auth:()=>auth,changed,notify,paths:bundle.paths,localWork:runLocalWork});
  await protocol.handle('uma',serveLocal);
  session.defaultSession.setPermissionRequestHandler((_contents,_permission,done)=>done(false));
  session.defaultSession.setPermissionCheckHandler(()=>false);
  // No renderer-originated HTTP: public downloads and authenticated requests are made in main.
  session.defaultSession.webRequest.onBeforeRequest({urls:['http://*/*','https://*/*','file://*/*']},(_details,done)=>done({cancel:true}));
  ipcMain.handle('uma:request',async(event,action,payload)=>{
    try {
      if(!window||event.sender!==window.webContents||event.senderFrame!==window.webContents.mainFrame)throw new Error('Origen no permitido.');
      const source=new URL(event.senderFrame.url);
      if(source.protocol!=='uma:'||source.hostname!=='app'||source.pathname!=='/index.html')throw new Error('Origen no permitido.');
      return {ok:true,value:await handle(action,payload)};
    }catch(error){return {ok:false,error:message(error)};}
  });
  createWindow();
  powerMonitor.on('resume',()=>{if(!SMOKE){pollReminders();void sync.run();}});
  syncTimer=setInterval(()=>{if(!SMOKE){pollReminders();void sync.run();}},60_000);
  if(!SMOKE)setTimeout(()=>{pollReminders();void sync.run();},2500);
}
function createWindow():void {
  const workArea=screen.getPrimaryDisplay().workAreaSize;
  window=new BrowserWindow({width:Math.max(1100,Math.min(1440,workArea.width)),height:Math.max(700,Math.min(960,workArea.height)),minWidth:640,minHeight:480,show:false,backgroundColor:'#f4f6f5',title:'Un Millón de Anuncios',icon:path.join(UI_ROOT,'assets/logo.png'),autoHideMenuBar:true,webPreferences:{preload:path.join(__dirname,'preload.js'),contextIsolation:true,nodeIntegration:false,sandbox:true,webSecurity:true,spellcheck:true}});
  // Fit the desktop layout to the work area on smaller laptops and in split view.
  const desktop=window;
  let fit=1;
  const fitDesktop=()=>{
    const ratio=Math.min(1,desktop.getContentSize()[0]/1120);
    if(Math.abs(fit-ratio)>0.002){desktop.webContents.setZoomFactor(ratio);fit=ratio;}
  };
  desktop.on('resize',fitDesktop);
  desktop.webContents.on('did-finish-load',()=>{fit=0;fitDesktop();});
  window.webContents.setWindowOpenHandler(()=>({action:'deny'}));
  window.webContents.on('will-navigate',event=>event.preventDefault());
  window.webContents.on('will-attach-webview',event=>event.preventDefault());
  window.on('ready-to-show',()=>{if(!SMOKE){window?.maximize();window?.show();}});
  window.on('close',event=>{
    if(!SMOKE&&!quitApproved){event.preventDefault();void requestClose(!quitting&&store.getSettings().background);}
  });
  window.on('closed',()=>{window=null;});
  const menu=Menu.buildFromTemplate([
    {label:'Archivo',submenu:[{label:'Sincronizar ahora',accelerator:'CmdOrCtrl+R',click:()=>void sync.run(true)},{type:'separator'},{label:'Salir',accelerator:'Alt+F4',click:()=>{quitting=true;app.quit();}}]},
    {label:'Editar',submenu:[{role:'undo'},{role:'redo'},{type:'separator'},{role:'cut'},{role:'copy'},{role:'paste'},{role:'selectAll'}]},
    {label:'Ver',submenu:[{role:'resetZoom'},{role:'zoomIn'},{role:'zoomOut'},{role:'togglefullscreen'}]},
  ]);
  Menu.setApplicationMenu(menu);
  void window.loadURL('uma://app/index.html');
  if(SMOKE)window.webContents.once('did-finish-load',()=>void smoke());
}
async function runLocalWork(signal:AbortSignal,force:boolean):Promise<boolean> {
  const responsesBefore=localNetworkResponses;
  const cancel=()=>{crm.cancel();guestPublishing.cancel();};signal.addEventListener('abort',cancel,{once:true});
  try {
    signal.throwIfAborted();
    const owner=accountId();
    const stopMail=()=>mailControllers.get(owner)?.abort();
    signal.addEventListener('abort',stopMail,{once:true});
    const savedCounts=store.getMeta<PublicCounts>('publicCounts');
    const refresh=(!SMOKE&&(force||Date.now()-(savedCounts?.captured||0)>300000))
      ?refreshCounts(client,store,signal).catch(()=>{}):Promise.resolve();
    const results=await Promise.allSettled([guestPublishing.run(signal,force),crm.sync(force),mailSync(owner),refresh]);
    signal.removeEventListener('abort',stopMail);
    const failed=results.find(result=>result.status==='rejected');
    if(failed?.status==='rejected')throw failed.reason;
    return localNetworkResponses>responsesBefore;
  }finally{signal.removeEventListener('abort',cancel);}
}
async function requestClose(hide:boolean):Promise<void> {
  if(closeRequest)return closeRequest;
  closeRequest=(async()=>{
    try {
      const target=window;
      if(target&&!target.isDestroyed()){
        const saved=await target.webContents.executeJavaScript('window.UMA_FLUSH ? window.UMA_FLUSH() : true');
        if(saved!==true)throw new Error('No se han guardado los últimos cambios. Revisa el formulario antes de cerrar.');
      }
      if(hide){ensureTray();window?.hide();}
      else{quitApproved=true;quitting=true;crmWindow?.close();app.quit();}
    }catch(error){quitting=false;dialog.showErrorBox('Conserva tus cambios',message(error));}
  })().finally(()=>{closeRequest=null;});
  return closeRequest;
}
function connectCrm():{opened:boolean} {
  validSession();
  if(SMOKE)throw new Error('El ensayo sin conexión no abre cuentas reales.');
  if(crmWindow&&!crmWindow.isDestroyed()){crmWindow.show();crmWindow.focus();return {opened:true};}
  crmWindow=new BrowserWindow({parent:window||undefined,width:1100,height:820,minWidth:900,minHeight:650,autoHideMenuBar:true,title:'Conecta tu negocio · Un Millón de Anuncios',webPreferences:{session:crmSession,contextIsolation:true,nodeIntegration:false,sandbox:true,webSecurity:true}});
  const official=(raw:string)=>{try{return new URL(raw).origin===SITE;}catch{return false;}};
  crmWindow.webContents.on('will-navigate',(event,url)=>{if(!official(url))event.preventDefault();});
  crmWindow.webContents.on('will-redirect',(event,url)=>{if(!official(url))event.preventDefault();});
  crmWindow.webContents.on('will-attach-webview',event=>event.preventDefault());
  crmWindow.webContents.setWindowOpenHandler(()=>({action:'deny'}));
  crmWindow.on('closed',()=>{crmWindow=null;crmTransport.clear();changed();});
  void crmWindow.loadURL(SITE+'/wp-login.php?redirect_to='+encodeURIComponent(SITE+'/crm-msv/'));
  return {opened:true};
}
async function disconnectCrm():Promise<void> {
  crm.cancel();crmTransport.clear();crm.accountChanged();crmWindow?.close();
  await crm.idle();await crmSession.clearStorageData();await crmSession.clearCache();
}
function testNotification():{supported:boolean;requested:boolean} {
  const supported=Notification.isSupported();
  if(!supported||SMOKE)return {supported,requested:false};
  const texts:Record<Language,string>={es:'Tus recordatorios aparecerán aquí cuando la aplicación esté abierta o en la bandeja.',en:'Your reminders will appear here while the app is open or in the tray.',fr:'Vos rappels apparaîtront ici lorsque l’application est ouverte ou dans la zone de notification.',pt:'Os seus lembretes aparecerão aqui enquanto a aplicação estiver aberta ou na área de notificação.',zh:'应用打开或在托盘运行时，提醒将显示在这里。',ar:'ستظهر تذكيراتك هنا عندما يكون التطبيق مفتوحاً أو يعمل في شريط النظام.'};
  const notice=new Notification({title:'Un Millón de Anuncios',body:texts[store.getSettings().language],icon:path.join(UI_ROOT,'assets/logo.png')});
  notice.on('failed',()=>{});notice.on('click',()=>window?.show());notice.show();return {supported,requested:true};
}
function ensureTray():void {
  if(tray)return;
  tray=new Tray(nativeImage.createFromPath(path.join(UI_ROOT,'assets/logo.png')).resize({width:20,height:20}));
  tray.setToolTip('Un Millón de Anuncios');
  tray.setContextMenu(Menu.buildFromTemplate([{label:'Abrir',click:()=>window?.show()},{label:'Sincronizar',click:()=>void sync.run(true)},{type:'separator'},{label:'Salir',click:()=>{quitting=true;app.quit();}}]));
  tray.on('double-click',()=>window?.show());
}
function notify(notice:Notice,owner:string):void {
  if(SMOKE||owner!==accountId()||!store.getSettings().notifications||!Notification.isSupported())return;
  const note=new Notification({title:notice.title,body:notice.body,icon:path.join(UI_ROOT,'assets/logo.png')});
  note.on('click',()=>{window?.show();window?.focus();});
  note.on('failed',()=>{});note.show();
}
const MIME:Record<string,string>={'.mp4':'video/mp4','.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.json':'application/json; charset=utf-8','.png':'image/png','.jpg':'image/jpeg','.jpeg':'image/jpeg','.webp':'image/webp','.svg':'image/svg+xml','.woff':'font/woff','.woff2':'font/woff2','.ttf':'font/ttf','.ico':'image/x-icon'};
const CSP="default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' uma: data:; font-src 'self' data:; connect-src 'self'; media-src uma:; object-src 'none'; base-uri 'none'; frame-src 'none'; form-action 'none'";
async function serveLocal(request:Request):Promise<Response> {
  try {
    if(request.method!=='GET')return new Response('',{status:405});
    const url=new URL(request.url);const location=decodeURIComponent(url.pathname);
    if(url.username||url.password||location.includes('\\')||location.includes('\0'))return new Response('',{status:400});
    if(url.hostname==='app'&&url.pathname.startsWith('/public/')){
      const resource=sync.pages.readResource(url.href);if(!resource)return new Response('',{status:404});
      return new Response(new Uint8Array(resource.body),{headers:{'Content-Type':resource.mime,'Cache-Control':'public,max-age=31536000,immutable','X-Content-Type-Options':'nosniff'}});
    }
    if(url.hostname==='app') {
      const file=inside(UI_ROOT,location.replace(/^\//,''));
      const headers:Record<string,string>={'Content-Type':MIME[path.extname(file)]||'application/octet-stream','Content-Security-Policy':CSP,'X-Content-Type-Options':'nosniff'};
      return new Response(new Uint8Array(fs.readFileSync(file)),{headers});
    }
    if(url.hostname==='cache'&&/^\/[a-f0-9]{64}\.img$/.test(location)) {
      const file=inside(path.join(dataRoot,'cache'),location.slice(1));
      return new Response(new Uint8Array(fs.readFileSync(file)),{headers:{'Content-Type':imageMime(fs.readFileSync(file)),'X-Content-Type-Options':'nosniff','Cache-Control':'private,max-age=3600'}});
    }
    if(url.hostname==='attachments') {
      const parts=location.split('/').filter(Boolean);
      if(parts.length!==2||!parts.every(x=>UUID.test(x)))return new Response('',{status:400});
      const draft=store.getDraft(accountId(),parts[0]);
      const attachment=draft?.attachments.find(a=>a.id===parts[1]);
      if(!attachment?.path)return new Response('',{status:404});
      return new Response(new Uint8Array(vault.read(attachment.path)),{headers:{'Content-Type':attachment.mime,'Cache-Control':'no-store','X-Content-Type-Options':'nosniff'}});
    }
  }catch{}
  return new Response('',{status:404});
}
function imageMime(data:Buffer):string {
  if(data.subarray(0,3).equals(Buffer.from([0xff,0xd8,0xff])))return 'image/jpeg';
  if(data.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10])))return 'image/png';
  if(data.subarray(0,4).toString()==='RIFF'&&data.subarray(8,12).toString()==='WEBP')return 'image/webp';
  if(data.subarray(0,3).toString()==='GIF')return 'image/gif';
  if(data.subarray(4,8).toString()==='ftyp'&&data.subarray(8,24).toString().includes('avif'))return 'image/avif';
  return 'application/octet-stream';
}
async function handle(action:unknown,raw:unknown):Promise<unknown> {
  const input=cleanRecord(raw??{},action==='crm:report'?32*1024*1024:240_000);const owner=accountId();
  if(accountTransition&&(action==='auth:start'||action==='auth:logout'))throw new Error('Espera a que termine el cambio de cuenta.');
  const scoped=new Set(['workspace','crm','crm:connect','crm:disconnect','crm:report','guest:activation','draft:save','draft:delete','draft:queue','draft:unqueue','draft:attach','draft:adopt','draft:import','draft:export','attachment:remove','favorite:toggle','notice:read','reminder:set','reminder:remove','auth:logout']);
  if(typeof action==='string'&&scoped.has(action)&&input.expectedOwner!==owner)throw new Error('La cuenta ha cambiado. Vuelve a abrir esta sección; tus datos anteriores se conservan.');
  switch(action) {
    case 'state':return snapshot();
    case 'workspace': {
      const op=input.op, id=String(input.id||''), flow=authFlow;
      if(op==='profile')return store.workspaceGet(owner,'profile','contact')||{};
      if(op==='saveProfile'){
        const values:Record<string,string>={};
        for(const field of ['name','email','phone','country','city']){
          const v=input[field];if(typeof v!=='string'||v.length>250)throw new Error('Campo de perfil no válido.');
          values[field]=v.trim();
        }
        store.workspacePut(owner,'profile','contact',values);return values;
      }
      if(op==='visit'){
        const item=visibleCatalog(store,bundledCatalogLanguage).catalog.find(row=>row.id===id);
        if(item)store.noteListingVisit(owner,item);return {recorded:!!item};
      }
      if(op==='stats'){
        const since=Number(input.since??0),until=Number(input.until??(Date.now()+1));
        if(!Number.isSafeInteger(since)||!Number.isSafeInteger(until)||since<0||until<=since)throw new Error('Periodo no válido.');
        const counts=store.getMeta<PublicCounts>('publicCounts');
        return {site:counts&&counts.captured>includedCounts.captured?counts:includedCounts,local:store.visitCounts(owner,since,until)};
      }
      if(op==='mailList')return mailbox.list(owner);
      if(op==='mailRead')return mailbox.read(owner,id);
      if(op==='mailConfig'){mailbox.configure(owner,input);return mailbox.list(owner);}
      if(op==='mailDisconnect'){mailbox.disconnect(owner);return mailbox.list(owner);}
      if(op==='mailSave'||op==='mailQueue'){
        const m=mailbox.save(owner,input,op==='mailQueue');
        if(op==='mailQueue'&&store.getSettings().autoSync&&sync.state.online)void mailSync(owner);
        return m;
      }
      if(op==='mailCancel'){mailbox.cancel(owner,id);return mailbox.list(owner);}
      if(op==='mailRemove'){mailbox.remove(owner,id);return mailbox.list(owner);}
      if(op==='mailSync'){await mailSync(owner);sameAccount(owner,flow);return mailbox.list(owner);}
      if(op==='mailAttach'){
        const chosen=await dialog.showOpenDialog(window!,{properties:['openFile']});sameAccount(owner,flow);
        if(!chosen.canceled){
          const file=chosen.filePaths[0];if(!fs.statSync(file).isFile()||fs.statSync(file).size>MAX_ATTACHMENT)throw new Error('El máximo por mensaje es de 5 MB.');
          mailbox.attach(owner,id,path.basename(file),fs.readFileSync(file));
        }
        return mailbox.read(owner,id);
      }
      if(op==='mailFile'){
        const part=mailbox.file(owner,id,String(input.fileId));
        const selected=await dialog.showSaveDialog(window!,{defaultPath:path.basename(part.name).replace(/[<>:"/\\|?*\x00-\x1f]/g,'_')||'adjunto'});sameAccount(owner,flow);
        if(!selected.canceled&&selected.filePath)atomicWrite(selected.filePath,part.bytes);
        return {saved:!selected.canceled};
      }
      throw new Error('Acción no disponible.');
    }
    case 'crm':return crm.handle(input);
    case 'crm:connect':return connectCrm();
    case 'crm:disconnect':await disconnectCrm();break;
    case 'crm:report': {
      const flow=authFlow;
      if(input.mime!=='text/csv'||typeof input.content!=='string'||Buffer.byteLength(input.content,'utf8')>16*1024*1024||typeof input.filename!=='string'||!/^[-a-zA-Z0-9_.]{1,120}\.csv$/.test(input.filename))throw new Error('El informe no tiene un formato válido.');
      const target=await dialog.showSaveDialog(window!,{title:'Guardar informe de tu negocio',defaultPath:input.filename,filters:[{name:'CSV',extensions:['csv']}]});
      if(target.canceled||!target.filePath)return {saved:false,cancelled:true};sameAccount(owner,flow);
      atomicWrite(target.filePath,input.content);return {saved:true};
    }
    case 'permissions:notifications': {
      if(typeof input.enabled!=='boolean')throw new Error('Elige si quieres recibir avisos.');
      store.updateSettings({notifications:input.enabled});store.setMeta('notificationChoice',{enabled:input.enabled,chosenAt:Date.now()});break;
    }
    case 'permissions:test':return testNotification();
    case 'permissions:settings':
      if(process.platform!=='win32'||SMOKE)throw new Error('Esta opción está disponible en tu ordenador con Windows.');
      await shell.openExternal('ms-settings:notifications');return {opened:true};
    case 'welcome:update':welcomeGuide.update(input);break;
    case 'welcome:restart':welcomeGuide.reset();break;
    case 'reminder:set':reminders.set(owner,idFrom(input),Number(input.dueAt));break;
    case 'reminder:remove':reminders.remove(owner,idFrom(input));break;
    case 'network:hint': {
      if(typeof input.online!=='boolean')throw new Error('Estado de red no válido.');
      // Renderer connectivity is only a hint; a real server request confirms it.
      if(!SMOKE&&input.online&&store.getSettings().autoSync&&Date.now()-lastReconnectHint>10_000){
        lastReconnectHint=Date.now();if(reconnectTimer)clearTimeout(reconnectTimer);
        reconnectTimer=setTimeout(()=>{void sync.idle().then(()=>sync.run());},1000);
      }return {accepted:true};
    }
    case 'draft:import':return importArchive(owner);
    case 'draft:export':return exportArchive(owner,idFrom(input));
    case 'settings:update': {
      const previous=store.getSettings();
      const settings=store.updateSettings(distributionSettings(input,distribution) as Partial<Settings>);
      if(!settings.autoSync){sync.cancel();crm.cancel();guestPublishing.cancel();}else if(!previous.autoSync&&!SMOKE)void sync.idle().then(()=>sync.run());
      if(typeof input.autoLaunch==='boolean'&&distribution.supportsAutoLaunch)app.setLoginItemSettings({openAtLogin:settings.autoLaunch,path:app.getPath('exe')});
      if(settings.background)ensureTray();else if(tray){tray.destroy();tray=null;}
      changed();return snapshot();
    }
    case 'draft:save': {
      const record=store.saveDraft(owner,{id:typeof input.id==='string'&&input.id?input.id:undefined,fields:cleanRecord(input.fields) as Record<string,string>});
      changed();return {...snapshot(),savedDraftId:record.id};
    }
    case 'draft:delete': {
      const draftId=idFrom(input);store.deleteDraft(owner,draftId);
      fs.rmSync(path.join(dataRoot,'attachments',draftId),{recursive:true,force:true});break;
    }
    case 'draft:adopt': {
      validSession();const source=store.getDraft('guest',idFrom(input));if(!source||source.state!=='draft')throw new Error('Abre un borrador de invitado editable.');
      const fingerprint=createHash('sha256').update(JSON.stringify([source.updatedAt,source.fields,source.attachments])).digest('hex');
      const key='guestCopy:'+owner+':'+source.id;const previous=store.getMeta<{fingerprint:string;id:string}>(key);
      if(previous?.fingerprint===fingerprint&&store.getDraft(owner,previous.id))return {...snapshot(),savedDraftId:previous.id};
      const result=importDraftArchive(exportDraftArchive(source,readAttachment),owner,store,vault,dataRoot);
      store.setMeta(key,{fingerprint,id:result.draft.id});changed();return {...snapshot(),savedDraftId:result.draft.id};
    }
    case 'draft:queue': {
      if(owner!=='guest')validSession();const draft=store.getDraft(owner,idFrom(input));
      if(!draft)throw new Error('El borrador ya no está disponible.');
      validatePublicationFields(JSON.parse(fs.readFileSync(path.join(UI_ROOT,'assets/form.json'),'utf8')),draft.fields);
      const limits=owner==='guest'?null:store.getMeta<{max_file_bytes?:number;max_total_bytes?:number}>('uploadLimits');
      if(limits?.max_file_bytes&&draft?.attachments.some(x=>x.size>limits.max_file_bytes!))throw new Error(`El servidor admite archivos de hasta ${Math.floor(limits.max_file_bytes/1048576)} MB. Reduce ese archivo antes de enviar.`);
      if(limits?.max_total_bytes&&draft&&draft.attachments.reduce((n,x)=>n+x.size,0)>limits.max_total_bytes)throw new Error('Los archivos superan el tamaño total admitido por el servidor.');
      if(owner==='guest')guestPublishing.queue(idFrom(input));else store.queueDraft(owner,idFrom(input));
      changed();void sync.run();return snapshot();
    }
    case 'guest:activation':await shell.openExternal(guestPublishing.activationURL(idFrom(input)));return {opened:true};
    case 'draft:unqueue':store.unqueueDraft(owner,idFrom(input));break;
    case 'attachment:remove': {
      if(typeof input.attachmentId!=='string'||!UUID.test(input.attachmentId))throw new Error('Archivo no válido.');
      const before=store.getDraft(owner,idFrom(input));const file=before?.attachments.find(x=>x.id===input.attachmentId);
      store.removeAttachment(owner,idFrom(input),input.attachmentId);
      if(file?.path)fs.rmSync(file.path,{force:true});break;
    }
    case 'draft:attach':await attach(owner,idFrom(input));break;
    case 'sync':await sync.run(true);return snapshot();
    case 'auth:start':return startLogin();
    case 'auth:logout': {
      await beginAccountTransition();
      try {
        const previous=auth;authFlow++;sync.cancel();await sync.idle();await disconnectCrm();auth=null;saveAuth();crm.accountChanged();
        sync.state.authRequired=false;sync.state.authorizationState='idle';
        if(previous)void client.api('auth/revoke',previous.token,{method:'POST'}).catch(()=>{});
        changed();return snapshot();
      }finally{await endAccountTransition();}
    }
    case 'favorite:toggle':if(typeof input.id!=='string')throw new Error('Anuncio no válido.');store.toggleFavorite(owner,input.id);break;
    case 'notice:read':if(typeof input.id!=='string')throw new Error('Aviso no válido.');store.markNoticeRead(owner,input.id);break;
    case 'open:external':await shell.openExternal(externalURL(input.url));return {opened:true};
    case 'cache:clear': {
      sync.cancel();await sync.idle();sync.pages.clear();
      const cache=path.join(dataRoot,'cache');
      for(const name of fs.readdirSync(cache))if(/^[a-f0-9]{64}\.img$/.test(name))fs.rmSync(path.join(cache,name),{force:true});
      for(const lang of LANGUAGES){
        if(store.hasCatalog(lang))store.replaceCatalog(store.getCatalog(lang).map(({localImage,...row})=>row),lang);
        store.setMeta(`publicAt:${lang}`,0);store.setMeta(`pagesAt:${lang}`,0);
        // A downloaded page may contain data-local references to the removed cache.
        // Drop that copy so offline navigation immediately uses the bundled page.
        for(const route of Object.keys(bundle.paths))store.setMeta(`page:${lang}:${route}`,null);
      }
      break;
    }
    case 'page:get': {
      const route=String(input.route||'');const language=String(input.lang||store.getSettings().language) as Language;
      if(!LANGUAGES.includes(language))throw new Error('Idioma no válido.');
      if(!Object.hasOwn(bundle.paths,route))throw new Error('Página no disponible.');
      if(sync.pages.isBlocked(route,language))return {blocked:true,html:'',language,updatedAt:0};
      return sync.getPage(route,language)||{html:'',language:'es',updatedAt:bundle.captured};
    }
    case 'diagnostics:export': {
      const target=await dialog.showSaveDialog(window!,{title:'Guardar diagnóstico',defaultPath:'UMA-diagnostico.json',filters:[{name:'JSON',extensions:['json']}]});
      if(target.canceled||!target.filePath)return {canceled:true};
      const state=snapshot();
      atomicWrite(target.filePath,JSON.stringify({version:state.version,distribution:state.distribution,platform:process.platform,architecture:process.arch,bundleVersion:state.bundleVersion,connection:state.connection,counts:{catalog:state.catalog.length,drafts:state.drafts.length,pending:state.drafts.filter(x=>['queued','sending','auth_required'].includes(x.state)).length},bytes:state.stats.bytes},null,2));
      return {saved:true};
    }
    case 'updates:check':return checkUpdates();
    case 'updates:install':if(updateRoute(distribution)==='nsis'&&updateReady&&updateClient){quitting=true;updateClient.quitAndInstall();return {installing:true};}throw new Error('No hay una actualización verificada disponible para esta edición.');
    default:throw new Error('Operación no disponible.');
  }
  changed();return snapshot();
}
function readAttachment(file:import('./shared').Attachment):Buffer {
  if(!file.path)throw new Error('No se encuentra un archivo adjunto del borrador.');
  return vault.read(file.path);
}
function sameAccount(owner:string,flow:number):void {
  if(owner!==accountId()||flow!==authFlow)throw new Error('La cuenta ha cambiado. Vuelve a seleccionar el archivo.');
}
async function importArchive(owner:string):Promise<unknown> {
  const flow=authFlow;
  const picked=await dialog.showOpenDialog(window!,{title:'Importar borrador de Android o Windows',properties:['openFile'],filters:[{name:'UMA-Draft ZIP',extensions:['zip']}]});
  if(picked.canceled||picked.filePaths.length!==1)return {canceled:true};
  sameAccount(owner,flow);
  const file=picked.filePaths[0],stat=fs.statSync(file);
  if(!stat.isFile()||stat.size>DRAFT_ARCHIVE_LIMITS.archive)throw new Error('Selecciona un ZIP UMA-Draft de hasta 101 MB.');
  const bytes=fs.readFileSync(file),preview=inspectDraftArchive(bytes);
  const confirm=await dialog.showMessageBox(window!,{type:'question',title:'Crear una copia del borrador',message:preview.title||'Borrador UMA',detail:'Se importará una copia en '+(owner==='guest'?'Invitado':store.getProfile(owner)?.name||'esta cuenta')+'.\n'+preview.attachmentCount+' archivos · '+(preview.totalBytes/1_000_000).toFixed(1)+' MB.\nNo se publicará automáticamente. Revisa los datos y acepta de nuevo la responsabilidad antes de enviar.',buttons:['Importar copia','Cancelar'],defaultId:1,cancelId:1,noLink:true});
  if(confirm.response!==0)return {canceled:true};sameAccount(owner,flow);
  const result=importDraftArchive(bytes,owner,store,vault,dataRoot);changed();
  return {...snapshot(),savedDraftId:result.draft.id,imported:true,duplicate:result.duplicate};
}
async function exportArchive(owner:string,id:string):Promise<unknown> {
  const flow=authFlow,draft=store.getDraft(owner,id);if(!draft)throw new Error('No se encuentra el borrador de esta cuenta.');
  const confirm=await dialog.showMessageBox(window!,{type:'info',title:'Exportar para Android o Windows',message:'El ZIP exportado no estará cifrado.',detail:'Contendrá el texto y los archivos del anuncio. Guárdalo en un lugar privado. La cuenta, los permisos de publicación y los datos de acceso no se exportan.',buttons:['Continuar','Cancelar'],defaultId:1,cancelId:1,noLink:true});
  if(confirm.response!==0)return {canceled:true};sameAccount(owner,flow);
  const target=await dialog.showSaveDialog(window!,{title:'Guardar copia UMA-Draft',defaultPath:'UMA-Draft-'+id+'.zip',filters:[{name:'UMA-Draft ZIP',extensions:['zip']}]});
  if(target.canceled||!target.filePath)return {canceled:true};sameAccount(owner,flow);
  const current=store.getDraft(owner,id);if(!current)throw new Error('El borrador ya no está disponible.');
  atomicWrite(target.filePath,exportDraftArchive(current,readAttachment));return {exported:true};
}
async function attach(owner:string,id:string):Promise<void> {
  const flow=authFlow;
  const draft=store.getDraft(owner,id);if(!draft||draft.state!=='draft')throw new Error('Abre un borrador editable para añadir archivos.');
  const result=await dialog.showOpenDialog(window!,{title:'Añadir fotografías o vídeos',properties:['openFile','multiSelections'],filters:[{name:'Imágenes y vídeos',extensions:['jpg','jpeg','png','webp','gif','avif','mp4','webm']}]});
  if(result.canceled)return;
  sameAccount(owner,flow);
  for(const file of result.filePaths) {
    const info=fs.statSync(file);if(!info.isFile()||info.size>64*1024*1024||info.size===0)throw new Error('Cada archivo debe ocupar entre 1 byte y 64 MB.');
    const bytes=fs.readFileSync(file);let mime=imageMime(bytes);
    if(mime==='application/octet-stream') {
      const ext=path.extname(file).toLowerCase();
      if(ext==='.mp4'&&bytes.subarray(4,8).toString()==='ftyp')mime='video/mp4';
      else if(ext==='.webm'&&bytes.subarray(0,4).equals(Buffer.from([0x1a,0x45,0xdf,0xa3])))mime='video/webm';
      else throw new Error('El contenido del archivo no coincide con un formato compatible.');
    }
    const attachmentId=randomUUID();const destination=path.join(dataRoot,'attachments',id,attachmentId+'.uma');
    vault.write(destination,bytes);
    try { store.addAttachment(owner,id,{id:attachmentId,name:path.basename(file),mime,size:bytes.length,storedSize:fs.statSync(destination).size,path:destination}); }
    catch(error){fs.rmSync(destination,{force:true});throw error;}
  }
}
async function beginAccountTransition():Promise<void> {
  if(accountTransition)throw new Error('Ya se está cambiando la cuenta.');
  accountTransition=true;
  mailControllers.get(accountId())?.abort();
  try {
    if(window&&!window.isDestroyed()) {
      const saved=await window.webContents.executeJavaScript('window.UMA_ACCOUNT_TRANSITION.begin()');
      if(saved!==true)throw new Error('No se han guardado los últimos cambios. Revisa el formulario antes de cambiar de cuenta.');
    }
  }catch(error){await endAccountTransition();throw error;}
}
async function endAccountTransition():Promise<void> {
  accountTransition=false;
  if(window&&!window.isDestroyed())await window.webContents.executeJavaScript('window.UMA_ACCOUNT_TRANSITION?.end()').catch(()=>{});
}
async function startLogin():Promise<unknown> {
  const flow=++authFlow;
  let grant:any;
  try {grant=await client.api('auth/start','',{method:'POST',body:{device_name:'Un Millón de Anuncios · Windows'}});}
  catch(error){if(error instanceof HTTPError&&[404,503].includes(error.status))throw new Error('La conexión con tu cuenta no está disponible ahora. Puedes seguir trabajando con tus anuncios y tu negocio en este ordenador.');throw error;}
  if(typeof grant.device_code!=='string'||typeof grant.verification_uri!=='string'||!Number.isFinite(Number(grant.expires_in)))throw new Error('No se pudo iniciar una autorización válida.');
  if(flow!==authFlow||quitting)throw new Error('La autorización anterior se ha cancelado.');
  const uri=siteURL(grant.verification_uri).href;
  sync.state.bridgeAvailable=true;
  try{await shell.openExternal(uri);}catch(error){if(flow===authFlow&&!quitting){sync.state.authorizationState='error';sync.state.lastError=message(error);changed();}throw error;}
  if(flow!==authFlow||quitting)throw new Error('La autorización anterior se ha cancelado.');
  sync.state.authorizationState='waiting';changed();
  const deadline=Date.now()+Math.min(600,Number(grant.expires_in))*1000;
  const interval=Math.max(5,Math.min(60,Number(grant.interval)||5))*1000;
  const poll=async()=>{
    if(flow!==authFlow||quitting)return;
    if(Date.now()>=deadline){sync.state.authorizationState='expired';sync.state.lastError='La autorización terminó. Puedes volver a iniciar sesión.';changed();return;}
    try {
      const result=await client.api<any>('auth/poll','',{method:'POST',body:{device_code:grant.device_code}});
      if(flow!==authFlow||quitting){
        if(result.status==='approved'&&typeof result.token==='string')void client.api('auth/revoke',result.token,{method:'POST'}).catch(()=>{});
        return;
      }
      if(result.status==='approved'&&typeof result.token==='string'&&Number.isSafeInteger(result.profile?.id)&&result.profile.id>0) {
        const expiresAt=Number(result.expires_at)*1000;
        if(!Number.isFinite(expiresAt)||expiresAt<=Date.now())throw new Error('La autorización ha caducado.');
        let started=false,adopted=false;
        try {
          await beginAccountTransition();started=true;
          sync.cancel();await sync.idle();
          if(flow!==authFlow||quitting)return;
          const previous=auth;
          if(previous&&previous.profile.id!==result.profile.id)await disconnectCrm();
          if(flow!==authFlow||quitting)return;
          auth={token:result.token,profile:result.profile,expiresAt};
          crmTransport.clear();crm.accountChanged();
          store.setProfile({...store.getProfile(accountId()),...auth.profile});saveAuth();adopted=true;
          if(previous&&previous.token!==auth.token)void client.api('auth/revoke',previous.token,{method:'POST'}).catch(()=>{});
          sync.state.authRequired=false;sync.state.authorizationState='idle';sync.state.lastError='';
          store.recoverInterrupted(accountId());pollReminders();changed();window?.show();void sync.run();
        }catch(error){sync.state.authorizationState='error';sync.state.lastError=message(error);changed();}
        finally{
          if(!adopted)void client.api('auth/revoke',result.token,{method:'POST'}).catch(()=>{});
          if(started)await endAccountTransition();
        }
        return;
      }
      if(result.status==='expired'){sync.state.authorizationState='expired';sync.state.lastError='La autorización terminó. Puedes volver a iniciar sesión.';changed();return;}
    }catch(error){if(!(error instanceof HTTPError&&error.status===429)){sync.state.lastError=message(error);changed();}}
    setTimeout(()=>void poll(),interval);
  };
  setTimeout(()=>void poll(),interval);
  return {verification_uri:uri,user_code:grant.user_code,expires_in:grant.expires_in};
}
async function checkUpdates():Promise<unknown> {
  const route=updateRoute(distribution);
  if(route==='store') {
    await shell.openExternal('ms-windows-store://downloadsandupdates');
    return {available:false,messageKey:'updateStore'};
  }
  if(route!=='nsis')return {available:false,messageKey:route==='msix-test'?'updateMsixTest':route==='portable'?'updatePortable':'updateDevelopment'};
  const file=path.join(UI_ROOT,'update-policy.json');
  const policy=fs.existsSync(file)?JSON.parse(fs.readFileSync(file,'utf8')):{};
  if(!app.isPackaged||!policy.url||!policy.publisherName) return {available:false,message:'Esta versión de prueba se actualiza instalando la siguiente versión. El canal automático requiere configurar la firma y la dirección de distribución.'};
  siteURL(policy.url);
  if(!updateClient) {
    const { NsisUpdater }=await import('electron-updater');
    updateClient=new NsisUpdater({provider:'generic',url:policy.url});
    // Keep signature checking enabled. This value must match the production signing certificate.
    updateClient.updateConfigPath=path.join(__dirname,'update-config.yml');
    updateClient.autoDownload=false;updateClient.autoInstallOnAppQuit=false;
    updateClient.on('error',()=>{});updateClient.on('update-downloaded',()=>{updateReady=true;});
  }
  const result=await updateClient.checkForUpdates();
  if(!result||result.updateInfo.version===app.getVersion())return {available:false,message:'Tienes la versión disponible.'};
  await updateClient.downloadUpdate();return {available:true,ready:updateReady,version:result.updateInfo.version,message:'Actualización verificada y lista. Puedes instalarla desde Ajustes.'};
}
function smokeDirectory():string {
  return path.resolve(process.env.UMA_TEST_OUTPUT||path.join(os.tmpdir(),'uma-smoke-results'));
}
function finishSmoke(passed:boolean,details:Record<string,unknown>):void {
  const result:Record<string,unknown>={...details,passed,runId:process.env.UMA_SMOKE_RUN_ID||null,version:app.getVersion(),processId:process.pid,platform:process.platform,packaged:app.isPackaged,distribution,nativeMsix:process.windowsStore===true,userData:app.getPath('userData'),executable:process.execPath,keyProtection:process.platform==='win32'?'windows-dpapi':process.platform==='linux'?'test-key':'system-keystore',node:process.versions.node,electron:process.versions.electron};
  try {
    // Packaged Windows GUI processes may not inherit stdout/stderr pipes.
    atomicWrite(path.join(smokeDirectory(),'smoke-runtime.json'),JSON.stringify(result,null,2));
  }catch(error){result.passed=false;result.error='No se pudo guardar el resultado de la prueba: '+message(error);}
  if(result.passed)console.log('UMA_SMOKE_OK '+JSON.stringify(result));
  else console.error('UMA_SMOKE_ERROR '+JSON.stringify(result));
  // A successful test must finish through Chromium's normal shutdown so its
  // Local State preferences and the wrapped Windows key are committed.
  if(result.passed){quitting=true;app.quit();}
  else app.exit(1);
}
async function smoke():Promise<void> {
  try {
    window!.showInactive();
    const runtime=await window!.webContents.executeJavaScript(`(async()=>{for(let i=0;i<160&&(!document.querySelector('#uma-header-b.mv-desktop-master-header')||document.querySelector('#local-content')?.getAttribute('aria-busy')!=='false');i++)await new Promise(r=>setTimeout(r,50));const state=await window.uma.call('state');const header=document.querySelector('#uma-header-b.mv-desktop-master-header');const mobile=document.querySelector('.mv-mobile-header-final');const mobileNav=document.querySelector('.mv-app-bottombar');return {bridge:!!window.uma,offline:!state.connection.online,assets:document.querySelectorAll('link[rel="stylesheet"]').length,bodyText:document.body.innerText.length,header:!!header&&header.getBoundingClientRect().height>100,desktopHeader:!!header&&getComputedStyle(header).position==='fixed',mobileHidden:!mobile||getComputedStyle(mobile).display==='none',mobileNavigationHidden:!mobileNav||getComputedStyle(mobileNav).display==='none',navigation:document.querySelectorAll('#uma-header-b .mv-desktop-master-nav [data-route]').length,privateNode:typeof window.require};})()`);
    if(!runtime.bridge||!runtime.offline||runtime.assets<1||runtime.privateNode!=='undefined'||!runtime.header||!runtime.desktopHeader||!runtime.mobileHidden||!runtime.mobileNavigationHidden||runtime.navigation<8||runtime.bodyText<1000)throw new Error('El arranque de escritorio sin conexión no superó la comprobación: '+JSON.stringify(runtime));
    await window!.webContents.executeJavaScript(`(async()=>{await document.fonts.ready;await new Promise(r=>setTimeout(r,400));await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)));})()`);
    const screen=await window!.webContents.capturePage();
    const resultDir=smokeDirectory();
    fs.mkdirSync(resultDir,{recursive:true});fs.writeFileSync(path.join(resultDir,'windows-offline-startup.png'),screen.toPNG());
    const storeScreenshots=process.env.UMA_STORE_SCREENSHOTS==='1'&&!process.env.UMA_SMOKE_PHASE?await captureStoreScreenshots():undefined;
    const offlineCatalog=await smokeCatalog();
    const features=!process.env.UMA_SMOKE_PHASE?await verifyOfflineUI(window!.webContents):undefined;
    const acceptance=runAcceptancePhase({store,vault,dataRoot,version:app.getVersion()});
    const desktopAcceptance=await runDesktopAcceptance({store,vault,crm,guestPublishing,dataRoot,version:app.getVersion()});
    const saved=acceptance?null:store.saveDraft('guest',{fields:{title:'Prueba local sin internet',content:'Persistencia comprobada'}});
    store.close();
    // Reopen the protected key as well as SQLite; reusing the existing Vault would miss DPAPI failures.
    vault=await initializeVault();store=new Store(dataRoot,vault.codec());
    reminders=new OfflineReminders({root:dataRoot,vault,store});welcomeGuide=new WelcomeGuide(store,countryCodes);
    if(saved&&store.getDraft('guest',saved.id)?.fields.title!=='Prueba local sin internet')throw new Error('No se conservó el borrador tras reabrir SQLite.');
    const protectedKeyReopened=process.platform!=='linux'&&fs.statSync(path.join(dataRoot,'key.protected')).size>0;
    if(process.platform==='win32'&&!protectedKeyReopened)throw new Error('No se ha reabierto una clave protegida por Windows.');
    finishSmoke(true,{runtime,offlineCatalog,...(features?{features}:{}),persistence:true,vaultReopened:true,protectedKeyReopened,...(storeScreenshots?{storeScreenshots}:{}),...(acceptance?{acceptance}:{}),...(desktopAcceptance?{desktopAcceptance}:{})});
  }catch(error){finishSmoke(false,{error:message(error)});}
}

async function captureStoreScreenshots():Promise<Record<string,unknown>[]> {
  if(!SMOKE)throw new Error('Las capturas de aceptación requieren el modo de prueba.');
  const initial=await window!.webContents.executeJavaScript("window.uma.call('state')");
  if(initial.accountId!=='guest'||initial.profile||initial.drafts.length)throw new Error('Las capturas públicas requieren un perfil invitado nuevo, sin borradores.');
  window!.setContentSize(1440,900);
  const screenshots:Record<string,unknown>[]=[];
  for(const page of ['home','catalog','crm','settings']) {
    await window!.webContents.executeJavaScript(`(async()=>{
      const words=window.UMA_I18N.words.es;
      const welcome=document.querySelector('#welcome');
      if(welcome&&!welcome.hidden){const done=welcome.querySelector('[data-welcome-skip]');if(!done)throw new Error('No se puede cerrar la bienvenida.');done.click();for(let i=0;i<100&&!welcome.hidden;i++)await new Promise(r=>setTimeout(r,30));if(!welcome.hidden)throw new Error('La bienvenida no se cerró.');}
      const route=${JSON.stringify(page)};
      const trigger=route==='home'?document.querySelector('#offline-header .mv-desktop-master-nav [data-route="home"]'):[...document.querySelectorAll('#desktop-tools button')].find(button=>button.textContent===words[route]);
      if(!trigger)throw new Error('No se encontró la navegación real para '+route);
      trigger.click();
      for(let i=0;i<160;i++){
        await new Promise(resolve=>setTimeout(resolve,50));
        const content=document.querySelector('#local-content');
        const ready=content?.getAttribute('aria-busy')==='false'&&(route==='home'?!!content.querySelector('.desktop-public-content'):route==='catalog'?!!document.getElementById('catalog-query'):route==='crm'?content.querySelector('#uma-msv-crm [data-msv-content]')?.getAttribute('aria-busy')==='false':!!document.getElementById('setting-language'));
        if(ready)break;
        if(i===159)throw new Error('La página no terminó de cargar: '+route);
      }
      await document.fonts.ready;
      window.scrollTo(0,0);
      // Let resize and account-state repaint settle before selecting image nodes.
      await new Promise(resolve=>setTimeout(resolve,350));
      const visibleImages=[...document.querySelectorAll('img')].filter(img=>{const bounds=img.getBoundingClientRect();return bounds.width>0&&bounds.height>0&&bounds.top<900&&bounds.bottom>0;});
      await Promise.race([Promise.all(visibleImages.map(img=>img.decode().catch(()=>{}))),new Promise(resolve=>setTimeout(resolve,1500))]);
      await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
      await new Promise(resolve=>setTimeout(resolve,100));
    })()`);
    const screenshot=await window!.webContents.capturePage();
    const dimensions=screenshot.getSize();
    if(dimensions.width<1366||dimensions.height<768)throw new Error('La captura no tiene las dimensiones mínimas para la ficha.');
    const file='store-'+page+'.png';fs.writeFileSync(path.join(smokeDirectory(),file),screenshot.toPNG());
    screenshots.push({file,page,...dimensions,channel:distribution.channel,syntheticAccount:false,guestProfile:true});
  }
  return screenshots;
}

async function smokeCatalog():Promise<Record<string,unknown>> {
  const first=await window!.webContents.executeJavaScript(`(async()=>{
    const state=await window.uma.call('state');
    const label=window.UMA_I18N.words[state.settings.language]?.catalog||window.UMA_I18N.words.es.catalog;
    const entry=state.catalog.find(row=>row.title);
    if(!entry)throw new Error('No hay catálogo en el primer arranque offline.');
    [...document.querySelectorAll('#desktop-tools button')].find(b=>b.textContent===label)?.click();
    for(let i=0;i<100&&!document.querySelector('#catalog-query');i++)await new Promise(r=>setTimeout(r,50));
    const query=document.querySelector('#catalog-query');
    if(!query)throw new Error('No se pudo abrir la búsqueda local.');
    query.value=entry.title.slice(0,24);query.focus();query.setSelectionRange(1,3);query.dispatchEvent(new Event('input',{bubbles:true}));
    await new Promise(r=>setTimeout(r,150));
    const titles=[...document.querySelectorAll('.desktop-listing h2')].map(n=>n.textContent);
    if(!titles.includes(entry.title))throw new Error('La búsqueda offline no encontró una ficha incluida.');
    const image=document.querySelector('.desktop-listing img');
    if(image&&!image.complete)await new Promise(resolve=>{image.addEventListener('load',resolve,{once:true});image.addEventListener('error',resolve,{once:true});setTimeout(resolve,1500);});
    return {count:state.catalog.length,language:state.catalogLanguage,bundled:state.catalogBundled,search:true,localImage:!!image?.naturalWidth,query:query.value};
  })()`);
  if(!first.localImage)throw new Error('No se pudo abrir una imagen del catálogo sin red.');
  let refreshed=false;
  // Exercise renderer updates with a deterministic local fixture only in the basic
  // smoke. Persistent acceptance phases must observe their saved data untouched.
  if(!process.env.UMA_SMOKE_PHASE) {
    const view=visibleCatalog(store,bundledCatalogLanguage);
    const title=String(first.query)+' · comprobación de actualización';
    const fixture={id:'uma-smoke-catalog',title,url:SITE+'/prueba-local/',language:view.catalogLanguage,downloadedAt:Date.now()};
    store.replaceCatalog([...view.catalog,fixture],view.catalogLanguage);changed();
    try {
      refreshed=await window!.webContents.executeJavaScript(`(async()=>{
        for(let i=0;i<80;i++){
          const titles=[...document.querySelectorAll('.desktop-listing h2')].map(n=>n.textContent);
          if(titles.includes(${JSON.stringify(title)})){
            const q=document.querySelector('#catalog-query');
            return q?.value===${JSON.stringify(first.query)}&&document.activeElement===q&&q.selectionStart===1&&q.selectionEnd===3;
          }
          await new Promise(r=>setTimeout(r,50));
        }
        return false;
      })()`);
      if(!refreshed)throw new Error('El catálogo no se actualizó conservando la búsqueda y el foco.');
    } finally {store.replaceCatalog(view.catalog,view.catalogLanguage);changed();}
  }
  const screen=await window!.webContents.capturePage();
  fs.writeFileSync(path.join(smokeDirectory(),'windows-offline-catalog.png'),screen.toPNG());
  const {query:_query,...proof}=first;
  return {...proof,...(!process.env.UMA_SMOKE_PHASE?{refreshPreservesSearchAndFocus:refreshed}:{})};
}
