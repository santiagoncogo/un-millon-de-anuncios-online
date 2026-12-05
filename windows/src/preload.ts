import { contextBridge, ipcRenderer } from 'electron';
import type { AppSnapshot } from './shared';
const allowed = new Set(['state','settings:update','draft:save','draft:delete','draft:queue','draft:unqueue','draft:attach','draft:adopt','attachment:remove','sync','auth:start','auth:logout','favorite:toggle','notice:read','open:external','cache:clear','diagnostics:export','updates:check','updates:install','page:get','welcome:update','welcome:restart','reminder:set','reminder:remove','network:hint','draft:import','draft:export']);
contextBridge.exposeInMainWorld('uma',Object.freeze({
  async call(action:string,payload:unknown={}) {
    if(!allowed.has(action))throw new Error('Operación no disponible.');
    const response=await ipcRenderer.invoke('uma:request',action,payload);
    if(!response?.ok)throw new Error(response?.error||'La operación no se pudo completar.');
    return response.value;
  },
  onState(callback:(snapshot:AppSnapshot)=>void) {
    if(typeof callback!=='function')throw new Error('Callback no válido.');
    const listener=(_event:Electron.IpcRendererEvent,state:AppSnapshot)=>callback(state);
    ipcRenderer.on('uma:state',listener);
    return ()=>ipcRenderer.removeListener('uma:state',listener);
  },
}));
