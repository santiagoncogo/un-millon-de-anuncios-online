'use strict';
(() => {
  const node = (tag,text,className) => {const n=document.createElement(tag);if(text)n.textContent=text;if(className)n.className=className;return n;};
  function append(container,{call,snapshot,language='es',compact=false}) {
    const t=key=>window.UMA_I18N.words[language]?.[key]||window.UMA_I18N.words.es[key]||key;
    const section=node('section',null,'desktop-permissions');section.dataset.permissions='true';
    section.append(node('h3',t('permissionsTitle')),node('p',t('permissionsBody')));
    const status=node('p',t(snapshot.settings.notifications?'permissionsEnabled':'permissionsDisabled'),'desktop-muted');status.setAttribute('role','status');
    const buttons=node('div',null,'desktop-actions');
    const add=(key,fn,secondary=false)=>{const b=node('button',t(key),'desktop-button'+(secondary?' secondary':''));b.type='button';b.dataset.permission=key;b.onclick=async()=>{b.disabled=true;try{await fn();}catch(error){status.textContent=error.message||t('error');}finally{b.disabled=false;}};buttons.append(b);return b;};
    add('permissionsEnable',async()=>{await call('permissions:notifications',{enabled:true});status.textContent=t('permissionsEnabled');});
    add('permissionsLater',async()=>{await call('permissions:notifications',{enabled:false});status.textContent=t('permissionsDisabled');},true);
    if(!compact){
      add('permissionsTest',async()=>{const r=await call('permissions:test');status.textContent=t(r.supported?'permissionsRequested':'permissionsUnavailable');},true);
      add('permissionsWindows',()=>call('permissions:settings'),true);
    }
    const background=node('label',null,'desktop-field checkbox-field'),check=node('input');check.type='checkbox';check.checked=snapshot.settings.background;check.dataset.permission='background';
    check.onchange=async()=>{const chosen=check.checked;check.disabled=true;try{await call('settings:update',{background:chosen});}catch(error){check.checked=!chosen;status.textContent=error.message||t('error');}finally{check.disabled=false;}};
    background.append(check,document.createTextNode(t('permissionsBackground')));
    section.append(status,buttons,background);
    if(!compact)section.append(node('p',t('permissionsFiles'),'desktop-muted'));
    if(snapshot.permissions?.notificationsSupported===false)section.append(node('p',t('permissionsUnavailable'),'desktop-muted'));
    container.append(section);return section;
  }
  window.UMA_PERMISSIONS=Object.freeze({append});
})();
