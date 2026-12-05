import type { WebContents } from 'electron';

/** Exercises the shipped UI against the real isolated smoke profile, without a server. */
export async function verifyOfflineUI(contents:WebContents):Promise<Record<string,boolean>> {
  return contents.executeJavaScript(String.raw`(async()=>{
    const wait=async(test)=>{for(let n=0;n<120;n++){if(await test())return;await new Promise(resolve=>setTimeout(resolve,40));}throw new Error('La interfaz no completó el ensayo offline.');};
    const state=()=>window.uma.call('state');
    const original=await state();
    if(original.accountId!=='guest'||original.drafts.length)throw new Error('El ensayo de interfaz requiere un perfil invitado limpio.');
    const button=text=>[...document.querySelectorAll('button')].find(node=>node.textContent===text);
    let created='';
    try{
      await window.uma.call('welcome:restart');
      await wait(()=>document.querySelector('#welcome-language'));
      const languages=document.querySelector('#welcome-language');languages.value='fr';languages.dispatchEvent(new Event('change',{bubbles:true}));
      await wait(()=>document.documentElement.lang==='fr');
      const words=window.UMA_I18N.words.fr;
      button(words.guideNext).click();await wait(()=>document.querySelector('#welcome-country'));
      const country=document.querySelector('#welcome-country');country.value='GQ';country.dispatchEvent(new Event('change',{bubbles:true}));
      await wait(async()=>((await state()).onboarding.country==='GQ'));
      document.querySelector('[data-welcome-skip]').click();await wait(()=>document.querySelector('#welcome').hidden);
      document.querySelector('#offline-nav [data-route="home"]').click();await wait(()=>document.querySelector('#uma2337-contact-dialog'));
      document.querySelector('.uma2337-contact-cta').click();await wait(()=>document.querySelector('#uma2337-contact-dialog').open);
      const contact=document.querySelector('#uma2337-contact-dialog');
      if(contact.querySelectorAll('button').length!==4)throw new Error('No se montaron los destinos de contacto guardados.');
      contact.close();
      document.querySelector('#offline-nav [data-route="publish"]').click();await wait(()=>document.querySelector('#draft-form'));
      if(document.querySelector('#uma2337-contact-dialog'))throw new Error('El diálogo de la página anterior no se retiró.');
      const title=document.querySelector('#field-title');title.value='Essai local sans publication';title.dispatchEvent(new Event('input',{bubbles:true}));
      const content=document.querySelector('#field-content');content.value='Ce brouillon reste local pendant le contrôle.';content.dispatchEvent(new Event('input',{bubbles:true}));
      await wait(async()=>{const saved=await state();created=saved.drafts[0]?.id||'';return !!created;});
      const input=document.querySelector('#draft-reminder-at'),future=new Date(Date.now()+600000);
      const value=new Date(future.getTime()-future.getTimezoneOffset()*60000).toISOString().slice(0,16);input.value=value;input.focus();
      await window.uma.call('settings:update',{notifications:false});await new Promise(resolve=>setTimeout(resolve,100));
      if(document.querySelector('#draft-reminder-at')!==input||input.value!==value)throw new Error('Una actualización borró la fecha del recordatorio.');
      button(words.reminderSet).click();await wait(async()=>(await state()).reminders.some(item=>item.draftId===created));
      await window.uma.call('settings:update',{autoSync:false});await wait(()=>document.querySelector('#connection').textContent.includes(words.syncPaused));
      const saved=await state();
      if(saved.drafts[0].state!=='draft'||saved.drafts[0].attempts!==0)throw new Error('El ensayo no debe publicar ni encolar el borrador.');
      if(!document.querySelector('#field-mv_country').value)throw new Error('El país elegido no llegó al formulario nuevo.');
      return {welcomeLanguage:true,countryPreference:true,pageActions:true,reminderEditor:true,reminderInputPreserved:true,syncPaused:true,noAutomaticSubmission:true};
    }finally{
      if(created){await window.uma.call('reminder:remove',{id:created});await window.uma.call('draft:delete',{id:created});}
      await window.uma.call('settings:update',original.settings);
      await window.uma.call('welcome:update',original.onboarding);
    }
  })()`);
}
