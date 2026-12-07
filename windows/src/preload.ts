import { contextBridge, ipcRenderer } from 'electron';
import type { AppSnapshot } from './shared';
const allowed = new Set(['state','settings:update','draft:save','draft:delete','draft:queue','draft:unqueue','draft:attach','draft:adopt','attachment:remove','sync','auth:start','auth:logout','favorite:toggle','notice:read','open:external','cache:clear','diagnostics:export','updates:check','updates:install','page:get','welcome:update','welcome:restart','reminder:set','reminder:remove','network:hint','draft:import','draft:export']);
for(const action of ['workspace','crm','crm:connect','crm:disconnect','crm:report','permissions:notifications','permissions:test','permissions:settings','guest:activation'])allowed.add(action);
const accountScoped=new Set(['workspace','crm','crm:connect','crm:disconnect','crm:report','guest:activation','draft:save','draft:delete','draft:queue','draft:unqueue','draft:attach','draft:adopt','draft:import','draft:export','attachment:remove','favorite:toggle','notice:read','reminder:set','reminder:remove','auth:logout']);
let activeOwner:string|null=null;
function rememberOwner(value:unknown):void {
  const state=value as Partial<AppSnapshot>|null;
  if(state&&typeof state.accountId==='string'&&state.settings&&Array.isArray(state.drafts))activeOwner=state.accountId;
}
contextBridge.exposeInMainWorld('uma',Object.freeze({
  async call(action:string,payload:unknown={}) {
    if(!allowed.has(action))throw new Error('Operación no disponible.');
    if(accountScoped.has(action)){
      if(!payload||typeof payload!=='object'||Array.isArray(payload))throw new Error('Los datos de la operación no son válidos.');
      const input=payload as Record<string,unknown>;
      payload={...input,expectedOwner:typeof input.expectedOwner==='string'?input.expectedOwner:activeOwner};
    }
    const response=await ipcRenderer.invoke('uma:request',action,payload);
    if(!response?.ok)throw new Error(response?.error||'La operación no se pudo completar.');
    rememberOwner(response.value);
    return response.value;
  },
  onState(callback:(snapshot:AppSnapshot)=>void) {
    if(typeof callback!=='function')throw new Error('Callback no válido.');
    const listener=(_event:Electron.IpcRendererEvent,state:AppSnapshot)=>{rememberOwner(state);callback(state);};
    ipcRenderer.on('uma:state',listener);
    return ()=>ipcRenderer.removeListener('uma:state',listener);
  },
}));
