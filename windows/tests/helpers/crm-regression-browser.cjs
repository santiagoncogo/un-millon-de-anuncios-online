const {app,BrowserWindow,ipcMain,protocol}=require('electron');
const fs=require('node:fs'),path=require('node:path'),{randomBytes}=require('node:crypto');
const {Vault}=require('../../dist/main/vault'),{CrmService}=require('../../dist/main/crm-service');
const {CrmEncryptedStore,CrmCore,createPersonalCrm}=require('../../dist/main/crm-store');
const root=path.resolve(__dirname,'../..'),output=process.argv[2],directory=path.dirname(output),dataRoot=path.join(directory,'profile');
app.setPath('userData',path.join(directory,'electron'));
protocol.registerSchemesAsPrivileged([{scheme:'uma',privileges:{standard:true,secure:true,supportFetchAPI:true}}]);
const timer=setTimeout(()=>app.exit(1),26000);
let crm,win,owner='42',blocked=false,release,network=0,lockCalls=0,failNextWrite=false;
const calls=[],firstWriteReleased=new Promise(resolve=>{release=resolve;});
app.whenReady().then(async()=>{
  const vault=new Vault(randomBytes(32)),write=vault.write.bind(vault);
  vault.write=(file,data)=>{if(failNextWrite&&file.includes(path.sep+'crm-v1'+path.sep)){failNextWrite=false;throw new Error('Synthetic disk failure');}return write(file,data);};
  const snapshot=()=>({accountId:owner,crm:{local:crm.statusSummary('local'),account:crm.statusSummary('account')}});
  const changed=()=>{if(win&&!win.isDestroyed())win.webContents.send('fixture:state',snapshot());};
  crm=new CrmService({root:dataRoot,vault,owner:()=>owner,autoSync:()=>false,changed,transport:async(_owner,route)=>{if(route==='auth/lock'){lockCalls++;return {unlocked:false};}throw new Error('Unexpected network request '+route);}});
  const preload=path.join(directory,'crm-preload.cjs');
  fs.writeFileSync(preload,"const {contextBridge,ipcRenderer}=require('electron');contextBridge.exposeInMainWorld('uma',{call:(action,input)=>ipcRenderer.invoke('fixture:crm',action,input),onState:handler=>ipcRenderer.on('fixture:state',(_event,state)=>handler(state))});");
  ipcMain.handle('fixture:crm',async(_event,action,input)=>{
    if(action==='crm'){
      calls.push({owner,input:structuredClone(input)});
      const result=await crm.handle(input);
      if(!blocked&&input.operation==='draft'&&input.value?.fields?.name==='First account edit'){blocked=true;await firstWriteReleased;}
      return result;
    }
    if(action==='fixture:blocked')return blocked;
    if(action==='fixture:switch'){owner='43';crm.accountChanged();changed();return true;}
    if(action==='fixture:release'){release();return true;}
    if(action==='fixture:prepare'){
      owner='42';crm.accountChanged();
      const model=createPersonalCrm();delete model.windowsPersonal;model.boot.user={id:42,name:'Synthetic account',level:'manager'};
      Object.assign(model.boot.permissions,{settings:true,admin_proposals:true,admin_proposals_write:true});
      const store=new CrmEncryptedStore(dataRoot,vault,'42','account');await store.initialize(model);
      await new CrmCore.Engine(store).remember('settings',{item:{company_name:'Initial company'},revision:'a'.repeat(64)});
      return true;
    }
    if(action==='fixture:fail-next-write'){failNextWrite=true;return true;}
    if(action==='fixture:inspect')return {locked:crm.statusSummary('account').locked,lockCalls,draft:new CrmEncryptedStore(dataRoot,vault,'42','account').readSync().drafts['admin_proposals/new/settings']||null};
    throw new Error('Unexpected action '+action);
  });
  protocol.handle('uma',request=>{
    const url=new URL(request.url);if(url.pathname==='/index.html')return new Response('<!doctype html><html lang="es"><head><meta http-equiv="Content-Security-Policy" content="default-src \'none\'; style-src \'self\' \'unsafe-inline\'; img-src \'self\'"></head><body><main id="container"></main></body></html>',{headers:{'Content-Type':'text/html'}});
    const rel=url.pathname.slice(1),base=path.resolve(root,'renderer'),file=path.resolve(base,rel);if(!file.startsWith(base+path.sep)||!fs.existsSync(file))return new Response('',{status:404});
    return new Response(fs.readFileSync(file),{headers:{'Content-Type':rel.endsWith('.css')?'text/css':'image/png'}});
  });
  win=new BrowserWindow({width:1440,height:1000,show:false,webPreferences:{sandbox:true,nodeIntegration:false,contextIsolation:true,preload}});
  win.webContents.session.webRequest.onBeforeRequest({urls:['http://*/*','https://*/*']},(_details,done)=>{network++;done({cancel:true});});
  await win.loadURL('uma://app/index.html');
  for(const file of ['crm/crm-i18n.js','crm/crm-web.js','crm.js'])await win.webContents.executeJavaScript(fs.readFileSync(path.join(root,'renderer',file),'utf8')+'\n;void 0;');
  const result=await win.webContents.executeJavaScript(`(async()=>{
    const delay=ms=>new Promise(resolve=>setTimeout(resolve,ms));
    const wait=async fn=>{for(let i=0;i<180;i++){if(await fn())return;await delay(20);}throw new Error('CRM regression timeout: '+fn.toString()+' '+document.body.innerText.slice(-1500));};
    for(const file of ['crm/crm.css','crm-desktop.css']){const link=document.createElement('link');link.rel='stylesheet';link.href=file;document.head.append(link);}
    const container=document.querySelector('#container');let view=UMA_CRM.mount(container,{call:window.uma.call,language:'es',owner:'42'});window.uma.onState(snapshot=>view?.update(snapshot));
    await wait(()=>document.querySelector('[data-msv-nav="contacts"]')&&document.querySelector('[data-msv-content]')?.getAttribute('aria-busy')==='false');
    document.querySelector('[data-msv-nav="contacts"]').click();await wait(()=>document.querySelector('[data-msv-create]'));
    document.querySelector('[data-msv-create]').click();await wait(()=>document.querySelector('form[data-msv-form="contacts"]'));await delay(50);
    let form=document.querySelector('form[data-msv-form="contacts"]');form.elements.name.value='First account edit';form.elements.name.dispatchEvent(new Event('input',{bubbles:true}));
    const first=view.flush().catch(error=>error.code);await wait(()=>window.uma.call('fixture:blocked'));
    form.elements.name.value='Second queued account edit';form.elements.name.dispatchEvent(new Event('input',{bubbles:true}));
    const second=view.flush().catch(error=>error.code);await delay(20);await window.uma.call('fixture:switch');view.dispose();await window.uma.call('fixture:release');
    const pendingResults=await Promise.all([first,second]);await delay(20);const disposed=container.children.length===0;
    await window.uma.call('fixture:prepare');history.replaceState(null,'','#msv-settings');
    view=UMA_CRM.mount(container,{call:window.uma.call,language:'es',owner:'42',scope:'account'});
    await wait(()=>document.querySelector('form[data-msv-form="settings"]'));await delay(50);
    form=document.querySelector('form[data-msv-form="settings"]');form.elements.company_name.value='Unsaved company before failure';form.elements.company_name.dispatchEvent(new Event('input',{bubbles:true}));
    await window.uma.call('fixture:fail-next-write');document.querySelector('[data-msv-lock]').click();
    await wait(()=>document.querySelector('[data-msv-notice]')?.innerText.includes('Synthetic disk failure'));
    const afterFailure=await window.uma.call('fixture:inspect');const failureKeptOpen=!afterFailure.locked&&afterFailure.lockCalls===0&&document.querySelector('form[data-msv-form="settings"]')?.elements.company_name.value==='Unsaved company before failure';
    const typedAt=performance.now();form.elements.company_name.value='Final edit before immediate lock';form.elements.company_name.dispatchEvent(new Event('input',{bubbles:true}));
    document.querySelector('[data-msv-lock]').click();const lockClickedWithinDebounce=performance.now()-typedAt<300;
    await wait(()=>!document.querySelector('form[data-msv-form="settings"]')&&document.querySelector('[data-msv-content]')?.innerText.includes('Abrir mi CRM'));
    const afterLock=await window.uma.call('fixture:inspect');const lockPreservedLastEdit=afterLock.locked&&afterLock.draft?.value.fields.company_name==='Final edit before immediate lock';
    const reopen=[...document.querySelectorAll('[data-msv-content] button')].find(button=>button.textContent==='Abrir mi CRM');if(!reopen)throw new Error('No local unlock button');reopen.click();
    await wait(()=>document.querySelector('form[data-msv-form="settings"]')?.elements.company_name.value==='Final edit before immediate lock');
    const restoredAfterUnlock=true;await view.flush();view.dispose();
    return {pendingResults,disposed,failureKeptOpen,lockClickedWithinDebounce,lockPreservedLastEdit,restoredAfterUnlock};
  })()`);
  const personalA=new CrmEncryptedStore(dataRoot,vault,'42','local'),personalB=new CrmEncryptedStore(dataRoot,vault,'43','local');
  result.firstEditStayedInOriginalAccount=personalA.readSync().drafts['contacts/new/']?.value.fields.name==='First account edit';
  result.secondQueuedWriteWasNeverDispatched=calls.filter(call=>call.input.value?.fields?.name==='Second queued account edit').length===0;
  result.otherAccountWasNeverCreated=!personalB.exists();result.everyCallPinnedOwner=calls.every(call=>call.input.expectedOwner==='42');
  result.networkRequests=network;result.lockCalls=lockCalls;
  fs.writeFileSync(output,JSON.stringify(result));win.destroy();crm.cancel();clearTimeout(timer);app.exit(0);
}).catch(error=>{console.error(error);release?.();crm?.cancel();clearTimeout(timer);app.exit(1);});
