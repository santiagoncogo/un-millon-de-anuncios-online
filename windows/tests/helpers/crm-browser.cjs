const {app,BrowserWindow,ipcMain,protocol}=require('electron');
const fs=require('node:fs'),path=require('node:path'),{randomBytes}=require('node:crypto');
const {Vault}=require('../../dist/main/vault'),{CrmService}=require('../../dist/main/crm-service');
const root=path.resolve(__dirname,'../..'),output=process.argv[2],directory=path.dirname(output);
protocol.registerSchemesAsPrivileged([{scheme:'uma',privileges:{standard:true,secure:true,supportFetchAPI:true}}]);
const timer=setTimeout(()=>app.exit(1),26000);
let crm,network=0,requests=0,reports=[];
app.whenReady().then(async()=>{
  const vault=new Vault(randomBytes(32));crm=new CrmService({root:path.join(directory,'profile'),vault,owner:()=>'guest',transport:async()=>{requests++;throw new Error('Offline transport should never run');},autoSync:()=>false});
  const preload=path.join(directory,'crm-preload.cjs');fs.writeFileSync(preload,"const {contextBridge,ipcRenderer}=require('electron');contextBridge.exposeInMainWorld('uma',{call:(action,input)=>ipcRenderer.invoke('fixture:crm',action,input)});");
  let delayed=false;ipcMain.handle('fixture:crm',async(_event,action,input)=>{
    if(action==='crm'){if(input.operation==='draft'&&input.read===true&&!delayed){delayed=true;await new Promise(resolve=>setTimeout(resolve,200));}return crm.handle(input);}
    if(action==='crm:report'){reports.push(input);return {saved:true};}
    throw new Error('Unexpected action '+action);
  });
  protocol.handle('uma',request=>{
    const url=new URL(request.url);if(url.pathname==='/index.html')return new Response('<!doctype html><html lang="es"><head><meta http-equiv="Content-Security-Policy" content="default-src \'none\'; style-src \'self\' \'unsafe-inline\'; img-src \'self\'"></head><body><main id="container"></main></body></html>',{headers:{'Content-Type':'text/html'}});
    const rel=url.pathname.slice(1),base=path.resolve(root,'renderer'),file=path.resolve(base,rel);if(!file.startsWith(base+path.sep)||!fs.existsSync(file))return new Response('',{status:404});return new Response(fs.readFileSync(file),{headers:{'Content-Type':rel.endsWith('.css')?'text/css':'image/png'}});
  });
  const win=new BrowserWindow({width:1440,height:1000,show:false,webPreferences:{sandbox:true,nodeIntegration:false,contextIsolation:true,preload}});
  win.webContents.session.webRequest.onBeforeRequest({urls:['http://*/*','https://*/*']},(_details,done)=>{network++;done({cancel:true});});
  win.webContents.on('console-message',(_event,level,message)=>{if(level>=2)console.error(message);});
  await win.loadURL('uma://app/index.html');
  for(const file of ['crm/crm-i18n.js','crm/crm-web.js','crm.js'])await win.webContents.executeJavaScript(fs.readFileSync(path.join(root,'renderer',file),'utf8')+'\n;void 0;');
  const result=await win.webContents.executeJavaScript(`(async()=>{
    const wait=async fn=>{for(let i=0;i<200;i++){if(fn())return;await new Promise(r=>setTimeout(r,20));}throw new Error('CRM UI timeout: '+fn.toString()+' '+document.body.innerText.slice(-1000));};
    for(const file of ['crm/crm.css','crm-desktop.css']){const link=document.createElement('link');link.rel='stylesheet';link.href=file;document.head.append(link);}
    const container=document.querySelector('#container');let view=UMA_CRM.mount(container,{call:window.uma.call,language:'es'});
    await wait(()=>document.querySelector('[data-msv-nav="contacts"]')&&document.querySelector('[data-msv-content]')?.getAttribute('aria-busy')==='false');
    document.querySelector('[data-msv-nav="contacts"]').click();await wait(()=>document.querySelector('[data-msv-create]'));
    const layout=getComputedStyle(document.querySelector('.msv-layout'));const desktopColumns=layout.gridTemplateColumns.split(' ').length;
    document.querySelector('[data-msv-create]').click();await wait(()=>document.querySelector('form[data-msv-form="contacts"]'));
    let form=document.querySelector('form[data-msv-form="contacts"]');form.elements.name.value='Cliente privado <literal>';form.elements.name.dispatchEvent(new Event('input',{bubbles:true}));
    await view.flush();const preservedDuringRestore=form.elements.name.value==='Cliente privado <literal>';form.requestSubmit();
    await wait(()=>!document.querySelector('[data-msv-dialog]').open&&document.querySelector('[data-msv-content]').innerText.includes('Cliente privado <literal>'));
    document.querySelector('[data-msv-create]').click();await wait(()=>document.querySelector('form[data-msv-form="contacts"]'));
    form=document.querySelector('form[data-msv-form="contacts"]');form.elements.name.value='Borrador para mañana';form.elements.name.dispatchEvent(new Event('input',{bubbles:true}));await view.flush();view.dispose();
    view=UMA_CRM.mount(container,{call:window.uma.call,language:'es'});await wait(()=>document.querySelector('[data-msv-create]'));document.querySelector('[data-msv-create]').click();await wait(()=>document.querySelector('form[data-msv-form="contacts"]')?.elements.name.value==='Borrador para mañana');
    const restored=true;document.querySelector('[data-msv-close]').click();await wait(()=>!document.querySelector('[data-msv-dialog]').open);
    document.querySelector('[data-msv-export]').click();await wait(()=>document.querySelector('[data-msv-notice]').innerText.length>0);
    const labels=['contacts','products','quotes','sales','purchases','jobs','stock','ledger','tasks'].every(route=>!document.querySelector('[data-msv-nav="'+route+'"]').hidden);
    await view.flush();view.dispose();window.dispatchEvent(new HashChangeEvent('hashchange'));
    return {desktopColumns,preservedDuringRestore,restored,allLocalModules:labels,disposed:container.children.length===0,sandboxed:typeof require==='undefined'&&typeof process==='undefined'};
  })()`);
  result.networkRequests=network;result.transportRequests=requests;result.exported=reports.length;result.csvIncludesLiteral=reports[0]?.content.includes('Cliente privado <literal>')===true;
  const state=await crm.handle({operation:'status',scope:'local'});result.pending=state.value.pending;result.draftCount=state.value.drafts.length;
  fs.writeFileSync(output,JSON.stringify(result));win.destroy();crm.cancel();clearTimeout(timer);app.exit(0);
}).catch(error=>{console.error(error);crm?.cancel();clearTimeout(timer);app.exit(1);});
