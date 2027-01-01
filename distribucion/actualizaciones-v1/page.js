'use strict';
(function(){
 const el=id=>document.getElementById(id), status=el('status'),download=el('download'), notes=el('notes'),details=el('details'),later=el('later');
 let serial=0,visibleOffer=null;
 const storage=(key,value)=>{try{if(value===undefined)return localStorage.getItem(key);localStorage.setItem(key,String(value));return true}catch{return null}};
 const clear=()=>{visibleOffer=null;download.hidden=true;download.removeAttribute('href');details.textContent='';notes.replaceChildren();later.hidden=true};
 const readBuild=()=>{const value=el('installed').value.trim();if(!value)return null;if(!/^[1-9][0-9]{0,9}$/.test(value)||Number(value)>2147483647)throw Error('Compilación inválida');return Number(value)};
 async function refresh(manual=false){
  const id=++serial;clear();status.textContent='Verificando actualización…';
  try{
   if(!navigator.onLine)throw Error('Sin conexión. Vuelve a comprobar al conectarte.');
   const platform=el('platform').value,conf=UmaUpdate.config(platform,UMA_UPDATE_KEYS),manifest=await UmaUpdate.fetchVerified(conf);
   if(id!==serial)return;
   const key='uma-update-sequence-'+platform,previous=Number(storage(key)||0);
   if(!Number.isSafeInteger(previous)||previous<0)throw Error('Referencia guardada inválida');
   const decision=UmaUpdate.decision(manifest,readBuild(),previous,el('version').value.trim()||null);
   if(!storage(key,Math.max(previous,manifest.sequence)))throw Error('No se pudo guardar la referencia verificada');
   if(!decision.allowDownload){status.textContent=decision.status==='current'?'Tu compilación ya está actualizada.':'No hay una descarga verificada disponible.';return}
   const postponeKey='uma-update-later-'+platform+'-'+manifest.sequence;
   if(!manual&&Number(storage(postponeKey)||0)>Date.now()){status.textContent='Actualización aplazada. Puedes verificarla manualmente.';return}
   visibleOffer={manifest,postponeKey};status.textContent=decision.status==='critical'?'Actualización de seguridad recomendada antes de continuar.':'Versión disponible: '+manifest.version+' (compilación '+manifest.build+')';
   for(const n of manifest.notes){const li=document.createElement('li');li.textContent=n;notes.appendChild(li)}
   details.textContent='SHA-256: '+manifest.sha256+' · Tamaño: '+manifest.sizeBytes+' bytes';
   download.href=manifest.downloadUrl;download.hidden=false;later.hidden=false;
  }catch(e){if(id===serial){clear();status.textContent='Descarga no habilitada. '+(e.message||'Verificación no disponible.')}}}
 el('refresh').addEventListener('click',()=>refresh(true));el('platform').addEventListener('change',()=>refresh(true));
 el('installed').addEventListener('change',()=>refresh(true));el('version').addEventListener('change',()=>refresh(true));
 later.addEventListener('click',()=>{if(visibleOffer){storage(visibleOffer.postponeKey,Date.now()+86400000);clear();status.textContent='Actualización aplazada durante 24 horas.'}});
 addEventListener('online',()=>refresh());addEventListener('offline',()=>{serial++;clear();status.textContent='Sin conexión. Descarga no disponible.'});
 document.addEventListener('visibilitychange',()=>{if(!document.hidden)refresh()});
 refresh();
})();
