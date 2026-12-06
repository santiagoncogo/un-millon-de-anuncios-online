import type { WebContents } from 'electron';

/** Exercises the shipped UI against the real isolated smoke profile, without a server. */
export async function verifyOfflineUI(contents:WebContents):Promise<Record<string,boolean>> {
  return contents.executeJavaScript(String.raw`(async()=>{
    let stage='inicio';
    const wait=async(test)=>{for(let n=0;n<120;n++){if(await test())return;await new Promise(resolve=>setTimeout(resolve,40));}throw new Error('Ensayo offline ['+stage+'] espera '+test.toString()+'. Estado '+JSON.stringify({lang:document.documentElement.lang,welcomeLanguage:document.querySelector('#welcome-language')?.value,welcomeHidden:document.querySelector('#welcome')?.hidden,feedback:document.querySelector('#feedback')?.innerText})+'. Vista: '+(document.querySelector('#local-content')?.innerText||'').slice(-600));};
    const state=()=>window.uma.call('state');
    const original=await state();
    if(original.accountId!=='guest'||original.drafts.length)throw new Error('El ensayo de interfaz requiere un perfil invitado limpio.');
    const button=text=>[...document.querySelectorAll('button')].find(node=>node.textContent===text);
    const required=selector=>{const node=document.querySelector(selector);if(!node)throw new Error('Falta un control de la interfaz offline: '+selector);return node;};
    const crm=async(operation,params={})=>{const response=await window.uma.call('crm',{operation,scope:'local',expectedOwner:original.accountId,...params});if(!response?.ok)throw new Error(response?.error?.message||'La API local del CRM no respondió.');return response.value;};
    let created='';
    try{
      stage='bienvenida e idioma';
      await window.uma.call('welcome:restart');
      await wait(()=>document.querySelector('#welcome-language'));
      const languages=document.querySelector('#welcome-language');languages.value='fr';languages.dispatchEvent(new Event('change',{bubbles:true}));
      await wait(()=>document.documentElement.lang==='fr');
      const words=window.UMA_I18N.words.fr;
      button(words.guideNext).click();await wait(()=>document.querySelector('#welcome-country'));
      const country=document.querySelector('#welcome-country');country.value='GQ';country.dispatchEvent(new Event('change',{bubbles:true}));
      await wait(async()=>((await state()).onboarding.country==='GQ'));
      document.querySelector('[data-welcome-skip]').click();await wait(()=>document.querySelector('#welcome').hidden);
      stage='contacto en portada';
      required('#offline-header [data-route="home"]').click();await wait(()=>document.querySelector('#uma2337-contact-dialog'));
      required('.uma2337-contact-cta').click();await wait(()=>document.querySelector('#uma2337-contact-dialog').open);
      const contact=document.querySelector('#uma2337-contact-dialog');
      if(contact.querySelectorAll('button').length!==4)throw new Error('No se montaron los destinos de contacto guardados.');
      contact.close();
      stage='editor de invitado';
      required('#offline-header .mv-desktop-master-btn--publish').click();await wait(()=>document.querySelector('#draft-form'));
      if(document.querySelector('#uma2337-contact-dialog'))throw new Error('El diálogo de la página anterior no se retiró.');
      const guestName=required('#field-guest-name'),guestConsent=required('#field-guest-account-consent'),responsibility=required('#field-responsibility');
      if(!guestName.required||guestName.value||!guestConsent.required||guestConsent.checked||!responsibility.required||responsibility.checked)throw new Error('Los datos y consentimientos del invitado no deben estar rellenados o aceptados previamente.');
      if(required('#field-mv_email').required)throw new Error('El correo de invitado debe seguir siendo opcional.');
      const title=document.querySelector('#field-title');title.value='Essai local sans publication';title.dispatchEvent(new Event('input',{bubbles:true}));
      const content=document.querySelector('#field-content');content.value='Ce brouillon reste local pendant le contrôle.';content.dispatchEvent(new Event('input',{bubbles:true}));
      guestName.value='Invité synthétique';guestName.dispatchEvent(new Event('input',{bubbles:true}));
      guestConsent.checked=true;guestConsent.dispatchEvent(new Event('change',{bubbles:true}));
      await window.UMA_FLUSH();
      await wait(async()=>{const saved=await state();created=saved.drafts[0]?.id||'';return !!created;});
      const guestSaved=(await state()).drafts.find(d=>d.id===created);
      if(guestSaved.fields.guest_name!=='Invité synthétique'||guestSaved.fields.guest_account_consent!=='1'||guestSaved.fields.mv_accept_responsibility==='1')throw new Error('Los campos del invitado no se guardaron con sus consentimientos separados.');
      await window.uma.call('settings:update',{language:'en'});
      await wait(()=>document.documentElement.lang==='en'&&document.querySelector('label[for="field-guest-name"]')?.textContent===window.UMA_GUEST_UI.message('name','en'));
      if(required('#field-guest-name').value!=='Invité synthétique'||!required('#field-guest-account-consent').checked||required('#field-responsibility').checked)throw new Error('Cambiar el idioma alteró los datos o la aceptación del invitado.');
      await window.uma.call('settings:update',{language:'fr'});
      await wait(()=>document.documentElement.lang==='fr'&&document.querySelector('label[for="field-guest-name"]')?.textContent===window.UMA_GUEST_UI.message('name','fr'));
      const input=document.querySelector('#draft-reminder-at'),future=new Date(Date.now()+600000);
      const value=new Date(future.getTime()-future.getTimezoneOffset()*60000).toISOString().slice(0,16);input.value=value;input.focus();
      await window.uma.call('settings:update',{notifications:false});await new Promise(resolve=>setTimeout(resolve,100));
      if(document.querySelector('#draft-reminder-at')!==input||input.value!==value)throw new Error('Una actualización borró la fecha del recordatorio.');
      button(words.reminderSet).click();await wait(async()=>(await state()).reminders.some(item=>item.draftId===created));
      await window.uma.call('settings:update',{autoSync:false});await wait(()=>document.querySelector('#connection').textContent.includes(words.syncPaused));
      const saved=await state();
      if(saved.drafts[0].state!=='draft'||saved.drafts[0].attempts!==0)throw new Error('El ensayo no debe publicar ni encolar el borrador.');
      if(!document.querySelector('#field-mv_country').value)throw new Error('El país elegido no llegó al formulario nuevo.');
      stage='transición de anuncio';
      // Exercise the real account-transition hook before its debounce can fire.
      const lastTitle='Dernière saisie avant changement de compte';
      required('#field-title').value=lastTitle;required('#field-title').dispatchEvent(new Event('input',{bubbles:true}));
      const transition=window.UMA_ACCOUNT_TRANSITION.begin();
      if(!document.body.inert)throw new Error('La transición no bloqueó la edición antes de guardar.');
      if(await transition!==true||(await state()).drafts.find(d=>d.id===created)?.fields.title!==lastTitle)throw new Error('La transición perdió la última edición del anuncio.');
      window.UMA_ACCOUNT_TRANSITION.end();
      if(document.body.inert||document.body.hasAttribute('aria-busy'))throw new Error('La transición dejó la interfaz bloqueada.');

      const tool=key=>{const node=[...document.querySelectorAll('#desktop-tools button')].find(item=>item.textContent===words[key]);if(!node)throw new Error('Falta la herramienta de escritorio '+key);return node;};
      stage='abrir CRM desde escritorio';
      tool('crm').click();
      await wait(()=>document.querySelector('#uma-msv-crm [data-msv-content]')?.getAttribute('aria-busy')==='false');
      const before=await crm('status');
      if(before.scope!=='local'||before.owner!=='guest'||!before.available||before.locked)throw new Error('El CRM personal no está disponible desde el primer arranque offline.');
      stage='crear contacto local';
      required('[data-msv-nav="contacts"]').click();await wait(()=>document.querySelector('[data-msv-create]'));
      required('[data-msv-create]').click();await wait(()=>document.querySelector('form[data-msv-form="contacts"]'));
      let form=required('form[data-msv-form="contacts"]');
      const contactName='Client synthétique du parcours Windows';
      form.elements.name.value=contactName;form.elements.name.dispatchEvent(new Event('input',{bubbles:true}));form.requestSubmit();
      await wait(()=>!document.querySelector('[data-msv-dialog]')?.open&&document.querySelector('[data-msv-content]')?.textContent.includes(contactName));
      const contacts=await crm('request',{path:'contacts'});
      if(contacts.items.filter(item=>item.name===contactName).length!==1||(await crm('status')).pending!==before.pending+1)throw new Error('La ficha del CRM no se guardó una sola vez en la cola personal.');

      stage='edición CRM durante onState';
      required('[data-msv-create]').click();await wait(()=>document.querySelector('form[data-msv-form="contacts"]'));
      form=required('form[data-msv-form="contacts"]');const nameInput=form.elements.name;
      const pendingName='Brouillon CRM avant changement de compte';
      nameInput.value=pendingName;nameInput.dispatchEvent(new Event('input',{bubbles:true}));
      await window.uma.call('settings:update',{notifications:false});
      if(required('form[data-msv-form="contacts"]')!==form||nameInput.value!==pendingName)throw new Error('onState reemplazó o borró el formulario del CRM.');
      stage='transición de CRM modal';
      const crmTransition=window.UMA_ACCOUNT_TRANSITION.begin();
      if(!document.body.inert)throw new Error('La transición no bloqueó el CRM.');
      nameInput.blur();nameInput.focus();
      if(document.activeElement===nameInput)throw new Error('El diálogo modal del CRM sigue editable durante el cambio de cuenta.');
      if(await crmTransition!==true||(await crm('draft',{key:'contacts/new/',read:true}))?.value?.fields?.name!==pendingName)throw new Error('La transición no conservó la última edición del CRM.');
      window.UMA_ACCOUNT_TRANSITION.end();nameInput.focus();
      if(document.body.inert||required('[data-msv-dialog]').inert||document.activeElement!==nameInput)throw new Error('El CRM no recuperó la interacción después de la transición.');

      stage='guardar al salir del CRM';
      const navigatedName='Brouillon CRM conservé en quittant la page';
      nameInput.value=navigatedName;nameInput.dispatchEvent(new Event('input',{bubbles:true}));
      required('[data-msv-dialog] [data-msv-close]').click();await wait(()=>!document.querySelector('[data-msv-dialog]')?.open);
      tool('catalog').click();await wait(()=>document.querySelector('#catalog-query'));
      if(document.querySelector('#uma-msv-crm'))throw new Error('La vista CRM anterior no se retiró al navegar.');
      stage='recuperar borrador del CRM';
      tool('crm').click();await wait(()=>document.querySelector('[data-msv-create]'));
      required('[data-msv-create]').click();
      await wait(()=>document.querySelector('form[data-msv-form="contacts"]')?.elements.name.value===navigatedName);
      if((await crm('status')).pending!==before.pending+1)throw new Error('La recuperación del formulario duplicó la ficha guardada.');
      stage='limpieza del recorrido CRM';
      required('[data-msv-dialog] [data-msv-close]').click();await wait(()=>!document.querySelector('[data-msv-dialog]')?.open);
      tool('catalog').click();await wait(()=>document.querySelector('#catalog-query'));
      await crm('draft',{key:'contacts/new/',value:null});
      const section=key=>button(window.UMA_WORKSPACE.word(document.documentElement.lang,key));
      stage='profil, courrier et statistiques hors ligne';
      section('localProfile').click();await wait(()=>document.querySelector('.workspace-form input[name=name]'));
      const localName=required('.workspace-form input[name=name]');localName.value='Profil local QA';localName.dispatchEvent(new Event('input',{bubbles:true}));
      section('mail').click();await wait(()=>section('compose'));
      section('compose').click();await wait(()=>document.querySelector('textarea[name=body]'));
      const body=required('textarea[name=body]');body.value='Brouillon privé QA';body.dispatchEvent(new Event('input',{bubbles:true}));
      section('metrics').click();await wait(()=>document.querySelector('.workspace-scroll tbody tr'));
      if(!(await window.uma.call('workspace',{op:'profile'})).name.includes('QA'))throw new Error('El perfil no se guardó al navegar.');
      const letters=await window.uma.call('workspace',{op:'mailList'});
      if(!letters.messages.some(m=>m.preview==='Brouillon privé QA'&&m.status==='draft'))throw new Error('El borrador de correo no sobrevivió a la navegación.');
      tool('catalog').click();await wait(()=>document.querySelector('#catalog-query'));
      return {localProfile:true,mailDraft:true,statistics:true,welcomeLanguage:true,countryPreference:true,pageActions:true,guestConsentNotPrechecked:true,guestFieldsPersisted:true,guestLanguageRerender:true,guestRequiresSeparateResponsibility:true,guestEmailOptional:true,reminderEditor:true,reminderInputPreserved:true,syncPaused:true,noAutomaticSubmission:true,accountTransitionInert:true,accountTransitionLastEdit:true,crmPersonalFirstLaunch:true,crmLocalContact:true,crmStatePreservesForm:true,crmTransitionLastEdit:true,crmModalTransitionInert:true,crmDraftNavigationRestore:true};
    }finally{
      window.UMA_ACCOUNT_TRANSITION?.end();
      if(created){await window.uma.call('reminder:remove',{id:created});await window.uma.call('draft:delete',{id:created});}
      await window.uma.call('settings:update',original.settings);
      await window.uma.call('welcome:update',original.onboarding);
    }
  })()`);
}
