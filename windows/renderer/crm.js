/* Desktop CRM controller. Private records and queue are owned by the main process. */
(() => {
  'use strict';
  const SITE = 'https://unmillondeanuncios.online';
  const words = {
    personal: ['Mi CRM en este ordenador','My CRM on this computer','Mon CRM sur cet ordinateur','O meu CRM neste computador','此电脑上的 CRM','إدارة أعمالي على هذا الكمبيوتر'],
    account: ['CRM de mi cuenta','My account CRM','CRM de mon compte','CRM da minha conta','我的账户 CRM','إدارة أعمال حسابي'],
    localNote: ['Crea contactos, productos, documentos y tareas sin conexión. Se guardan aquí; tú decides cuándo copiarlos a tu cuenta.','Create contacts, products, documents and tasks offline. They stay here until you choose to copy them to your account.','Créez contacts, produits, documents et tâches hors ligne. Ils restent ici jusqu’à votre décision de les copier vers votre compte.','Crie contactos, produtos, documentos e tarefas sem ligação. Ficam aqui até decidir copiá-los para a sua conta.','离线创建联系人、产品、文档和任务。数据保存在此处，由您决定何时复制到账户。','أنشئ جهات اتصال ومنتجات ومستندات ومهام دون اتصال. تبقى هنا حتى تختار نسخها إلى حسابك.'],
    connect: ['Conectar mi CRM','Connect my CRM','Connecter mon CRM','Ligar o meu CRM','连接我的 CRM','ربط إدارة أعمالي'],
    prepare: ['Preparar mi cuenta','Prepare my account','Préparer mon compte','Preparar a minha conta','准备我的账户','تجهيز حسابي'],
    sync: ['Sincronizar ahora','Sync now','Synchroniser','Sincronizar agora','立即同步','المزامنة الآن'],
    copied: ['Copiar mi trabajo local a esta cuenta','Copy my local work to this account','Copier mon travail local vers ce compte','Copiar o meu trabalho local para esta conta','将我的本地工作复制到此账户','نسخ عملي المحلي إلى هذا الحساب'],
    copyGuest: ['Copiar el trabajo guardado como invitado','Copy work saved as a guest','Copier le travail enregistré comme invité','Copiar trabalho guardado como visitante','复制访客保存的工作','نسخ العمل المحفوظ كزائر'],
    copyConfirm: ['Se copiarán tus fichas locales a la cuenta conectada. Los originales permanecen en este ordenador. Después podrás sincronizarlas.','Your local records will be copied to the connected account. Originals stay on this computer. You can then sync them.','Vos fiches locales seront copiées vers le compte connecté. Les originaux restent sur cet ordinateur. Vous pourrez ensuite les synchroniser.','As fichas locais serão copiadas para a conta ligada. Os originais ficam neste computador. Depois poderá sincronizar.','本地记录将复制到已连接账户，原件仍保留在此电脑上。随后可以同步。','ستُنسخ سجلاتك المحلية إلى الحساب المرتبط. تبقى الأصول على هذا الكمبيوتر، ثم يمكنك مزامنتها.'],
    confirm: ['Confirmar copia','Confirm copy','Confirmer la copie','Confirmar cópia','确认复制','تأكيد النسخ'],
    cancel: ['Cancelar','Cancel','Annuler','Cancelar','取消','إلغاء'],
    pending: ['Pendientes de enviar','Pending upload','En attente d’envoi','Envios pendentes','待发送','بانتظار الإرسال'],
    localSaved: ['Guardado en este ordenador','Saved on this computer','Enregistré sur cet ordinateur','Guardado neste computador','已保存在此电脑','محفوظ على هذا الكمبيوتر'],
    review: ['Revisar cambios pendientes','Review pending changes','Revoir les modifications','Rever alterações pendentes','检查待处理更改','مراجعة التغييرات المعلقة'],
    open: ['Abrir mi CRM','Open my CRM','Ouvrir mon CRM','Abrir o meu CRM','打开我的 CRM','فتح إدارة أعمالي'],
    ready: ['Tu CRM está listo para trabajar sin conexión.','Your CRM is ready to work offline.','Votre CRM est prêt à fonctionner hors ligne.','O seu CRM está pronto para trabalhar sem ligação.','您的 CRM 已可离线使用。','إدارة أعمالك جاهزة للعمل دون اتصال.'],
    accountNote: ['Conecta tu cuenta y confirma tu acceso para descargar las fichas autorizadas. Después podrás seguir trabajando sin conexión.','Connect your account and confirm access to download your authorized records. Then you can keep working offline.','Connectez votre compte et confirmez l’accès pour télécharger vos fiches autorisées. Vous pourrez ensuite travailler hors ligne.','Ligue a sua conta e confirme o acesso para descarregar as fichas autorizadas. Depois poderá trabalhar sem ligação.','连接账户并确认访问权限，下载已授权的记录，随后即可离线工作。','اربط حسابك وأكّد الوصول لتنزيل سجلاتك المسموح بها، ثم تابع العمل دون اتصال.'],
    username: ['Usuario o correo electrónico','Username or email','Identifiant ou e-mail','Utilizador ou e-mail','用户名或电子邮件','اسم المستخدم أو البريد الإلكتروني'],
    password: ['Contraseña','Password','Mot de passe','Palavra-passe','密码','كلمة المرور'],
    unlock: ['Confirmar mi acceso','Confirm my access','Confirmer mon accès','Confirmar o meu acesso','确认我的访问权限','تأكيد وصولي'],
    unlockNote: ['Usa la misma cuenta conectada. Tu contraseña no se guarda. La autorización para sincronizar dura treinta minutos.','Use the same connected account. Your password is not saved. Sync authorization lasts thirty minutes.','Utilisez le même compte connecté. Votre mot de passe n’est pas conservé. L’autorisation de synchronisation dure trente minutes.','Use a mesma conta ligada. A palavra-passe não é guardada. A autorização de sincronização dura trinta minutos.','请使用相同的已连接账户。不会保存密码。同步授权有效期为三十分钟。','استخدم الحساب المرتبط نفسه. لا تُحفظ كلمة مرورك. يستمر إذن المزامنة ثلاثين دقيقة.'],
    server: ['Conservar la versión del servidor','Keep server version','Conserver la version du serveur','Manter versão do servidor','保留服务器版本','الاحتفاظ بنسخة الخادم'],
    retry: ['Revisar y reenviar mi cambio','Review and resend my change','Revoir et renvoyer ma modification','Rever e reenviar a alteração','检查并重新发送更改','مراجعة التغيير وإعادة إرساله'],
    uncertain: ['Se conserva esta operación hasta comprobar su confirmación al sincronizar.','This operation is kept until its receipt can be checked during sync.','Cette opération est conservée jusqu’à vérification de sa confirmation lors de la synchronisation.','Esta operação é guardada até verificar a confirmação ao sincronizar.','此操作将保留，直到同步时核实确认信息。','تُحفظ هذه العملية حتى التحقق من تأكيدها أثناء المزامنة.'],
    emptyQueue: ['No hay cambios pendientes.','No pending changes.','Aucune modification en attente.','Não há alterações pendentes.','没有待处理更改。','لا توجد تغييرات معلقة.'],
    working: ['Guardando…','Saving…','Enregistrement…','A guardar…','正在保存…','جارٍ الحفظ…'],
  };
  const languages = ['es','en','fr','pt','zh','ar'];
  const entityNames = {contacts:'Clientes y proveedores',products:'Productos y servicios',documents:'Documentos',ledger:'Caja e inversiones',tasks:'Tareas y seguimiento',stock:'Existencias',notifications:'Avisos',admin_proposals:'Propuestas administrativas'};
  const e = (tag,text,cls) => { const node=document.createElement(tag); if(text!=null)node.textContent=text; if(cls)node.className=cls; return node; };
  const esc = value => String(value??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const t = value => window.UMAMSVI18N?.t(value)||value;
  function formValue(form) {
    const fields={}, lines=[];
    for(const input of form.elements) if(input.name && input.type!=='password' && !/nonce|token|password|secret/i.test(input.name))fields[input.name]=input.type==='checkbox'?input.checked:input.value;
    for(const line of form.querySelectorAll('.msv-line')) { const row={}; for(const key of ['product','description','quantity','price']) { const input=line.querySelector('[data-msv-line-'+key+']'); if(input)row[key]=input.value; } lines.push(row); }
    return {fields,lines,version:form.dataset.msvVersion||''};
  }
  function shell() {
    const nav=[['overview','Resumen'],['contacts','Clientes y proveedores'],['products','Productos y servicios'],['review','Pendientes de aprobación'],['quotes','Presupuestos'],['sales','Ventas'],['purchases','Compras'],['jobs','Pedidos y trabajos'],['stock','Existencias'],['ledger','Caja e inversiones'],['tasks','Tareas y seguimiento'],['notifications','Avisos'],['activity','Actividad de la web'],['reports','Informes'],['audit','Registro de cambios'],['users','Equipo y permisos'],['access_requests','Solicitudes de acceso'],['settings','Mi empresa'],['admin_proposals','Propuestas administrativas']];
    return '<div class="uma-msv uma-crm-desktop" id="uma-msv-crm"><div class="msv-topline"><strong data-crm-scope-title></strong><button type="button" class="msv-button msv-button-outline msv-button-small" data-msv-lock hidden>'+esc(t('Bloquear CRM'))+'</button></div><div class="msv-layout"><aside class="msv-sidebar"><div class="msv-brand"><img src="assets/logo.png" width="48" height="48" alt="Un Millón de Anuncios"><div><strong>CRM</strong><small>'+esc(t('Gestión de mi empresa'))+'</small></div></div><nav aria-label="'+esc(t('Secciones del CRM'))+'">'+nav.map(([route,label])=>'<a href="#msv-'+route+'" data-msv-nav="'+route+'"><span>'+esc(t(label))+'</span>'+(route==='notifications'?'<span data-msv-unread class="msv-badge" hidden></span>':'')+(route==='access_requests'?'<span data-msv-access-pending class="msv-badge" hidden></span>':'')+'</a>').join('')+'</nav><p class="msv-sidebar-note">'+esc(t('Importes en francos CFA (XAF)'))+'</p></aside><section class="msv-main" aria-labelledby="msv-page-title"><header class="msv-heading"><div><p class="msv-eyebrow" data-msv-user data-user-content="true"></p><h1 id="msv-page-title">'+esc(t('Resumen'))+'</h1><p data-msv-subtitle class="msv-muted"></p></div><button type="button" class="msv-button msv-button-outline" data-msv-refresh>'+esc(t('Actualizar'))+'</button></header><div data-msv-notice class="msv-notice" role="status" aria-live="polite" hidden></div><div data-msv-content aria-busy="true"><p>'+esc(t('Abriendo tu CRM…'))+'</p></div></section></div><dialog class="msv-dialog" data-msv-dialog aria-labelledby="msv-dialog-title"><div class="msv-dialog-head"><h2 id="msv-dialog-title"></h2><button type="button" class="msv-close" data-msv-close aria-label="'+esc(t('Cerrar'))+'">×</button></div><div data-msv-dialog-body></div></dialog><section class="msv-print-sheet" data-msv-print hidden></section></div>';
  }
  function mount(container,options) {
    let disposed=false, scope=options.scope==='account'?'account':'local', generation=0, web=null, root=null, status=null, owner=null, autoTimer=null, busy=false;
    const expectedOwner=typeof options.owner==='string'?options.owner:'guest';
    let controller=null, opening=Promise.resolve(), lastSummary='';
    const drafts=new WeakMap(), tasks=new Map();
    const word=key=>(words[key]||[key])[Math.max(0,languages.indexOf(options.language||'es'))];
    window.UMAMSVI18N?.setLanguage(options.language||document.documentElement.lang,false);
    const outer=e('section',null,'crm-workspace'), controls=e('div',null,'crm-desktop-controls'), notice=e('p','', 'crm-desktop-message'), host=e('div');
    notice.setAttribute('role','status');notice.hidden=true; outer.append(controls,notice,host);container.append(outer);
    const button=(label,action,cls='msv-button')=>{const node=e('button',label,cls);node.type='button';node.onclick=()=>Promise.resolve().then(action).catch(showError);return node;};
    function showError(error) { if(disposed)return;notice.textContent=error?.message||String(error);notice.hidden=false;notice.classList.add('is-error'); }
    function showMessage(message) { if(disposed)return;notice.textContent=message;notice.hidden=false;notice.classList.remove('is-error'); }
    function guard(gen) { if(disposed||gen!==generation)throw Object.assign(new Error('La vista del CRM ha cambiado.'),{code:'identity'}); }
    async function invokeAction(action,params={},gen=generation) {
      guard(gen);const response=await options.call(action,{...params,expectedOwner});guard(gen);return response;
    }
    async function call(operation,params={},gen=generation) {
      const response=await invokeAction('crm',{operation,scope,...params},gen);
      if(!response?.ok)throw Object.assign(new Error(response?.error?.message||'No se ha podido abrir el CRM.'),{code:response?.error?.code||'crm',status:response?.error?.status||0});
      return response.value;
    }
    async function updateStatus() { const current=await call('status'); if(owner!==null&&owner!==current.owner)throw Object.assign(new Error('La cuenta ha cambiado.'),{code:'identity'});owner=current.owner;status=current;paintControls();return current; }
    async function connect() { const gen=generation;if(!await flush())return;await invokeAction('crm:connect',{},gen);showMessage(word('accountNote')); }
    async function prepare() { try { await call('prepare');scope='account';await open(); } catch(error) { if(['uma_crm_unlock','uma_crm_credentials','uma_crm_auth_rate'].includes(error.code))showUnlock();else throw error; } }
    async function sync() { if(busy)return;busy=true;paintControls();try{if(!await flush())return;await call('sync');await updateStatus();root?.dispatchEvent(new CustomEvent('uma:crm:updated'));showMessage(word('ready'));}catch(error){if(error.code==='uma_crm_unlock')showUnlock();else throw error;}finally{busy=false;paintControls();} }
    function paintControls() {
      if(disposed)return;controls.replaceChildren();
      const tabs=e('div',null,'crm-scope-tabs');
      for(const target of ['local','account']) { const node=button(word(target==='local'?'personal':'account'),async()=>{if(scope===target)return;if(!await flush())return;scope=target;await open();},'crm-scope-tab');node.setAttribute('aria-pressed',String(scope===target));tabs.append(node); }
      controls.append(tabs);
      const actions=e('div',null,'crm-actions');actions.append(button(word('connect'),connect,'msv-button msv-button-outline'));
      if(scope==='account')actions.append(button(word(status?.available?'sync':'prepare'),status?.available?sync:prepare));
      if(status?.available&&scope==='account') {
        actions.append(button(word('copied'),()=>confirmCopy('current'),'msv-button msv-button-outline'));
        if(status.guestAvailable)actions.append(button(word('copyGuest'),()=>confirmCopy('guest'),'msv-button msv-button-outline'));
      }
      if(status?.available)actions.append(button(word('review')+' ('+(status.pending||0)+')',showQueue,'msv-button msv-button-outline'));
      controls.append(actions);if(busy)for(const b of actions.querySelectorAll('button'))b.disabled=true;
      const detail=e('p',scope==='local'?word('localNote'):word('accountNote'),'crm-desktop-intro');controls.append(detail);
      if(status?.lastError)controls.append(e('p',status.lastError,'crm-desktop-message is-error'));
      if(root)root.querySelector('[data-crm-scope-title]').textContent=word(scope==='local'?'personal':'account');
    }
    function dialog(title,content) {
      outer.querySelectorAll('dialog[data-crm-panel]').forEach(node=>{node.close();node.remove();});
      const box=e('dialog',null,'crm-desktop-dialog');box.dataset.crmPanel='';const head=e('header');head.append(e('h2',title),button(t('Cerrar'),()=>{box.close();box.remove();},'msv-button msv-button-outline'));box.append(head,content);outer.append(box);box.addEventListener('cancel',()=>box.remove());box.showModal();return box;
    }
    function confirmCopy(source) { const body=e('div');body.append(e('p',word('copyConfirm')));const confirm=button(word('confirm'),async()=>{confirm.disabled=true;try{const result=await call('copy-local',{source});box.close();box.remove();await updateStatus();root.dispatchEvent(new CustomEvent('uma:crm:updated'));showMessage(word('localSaved')+' · '+result.copied+' / '+(result.copied+result.unchanged));}finally{confirm.disabled=false;}});body.append(confirm);const box=dialog(word(source==='guest'?'copyGuest':'copied'),body); }
    async function showQueue() {
      await updateStatus();const body=e('div',null,'crm-queue');if(!status.queue.length)body.append(e('p',word('emptyQueue')));
      for(const operation of status.queue){const row=e('article');row.append(e('h3',t(entityNames[operation.entity]||operation.entity)),e('p',scope==='local'?word('localSaved'):operation.error||word('pending')));
        if(scope==='account'&&operation.phase==='review'&&operation.definitive&&!operation.scopeReview){for(const mode of ['server','retry'])row.append(button(word(mode==='server'?'server':'retry'),async()=>{await call('review',{operationId:operation.operationId,mode});await showQueue();root?.dispatchEvent(new CustomEvent('uma:crm:updated'));},'msv-button msv-button-outline'));}
        else if(scope==='account'&&operation.phase!=='pending')row.append(e('small',word('uncertain')));body.append(row);
      }
      dialog(word('review'),body);
    }
    function showUnlock() {
      const form=e('form');form.append(e('p',word('unlockNote')));
      for(const [name,type]of [['username','text'],['password','password']]){const label=e('label',word(name));const field=e('input');field.name=name;field.type=type;field.required=true;field.maxLength=name==='username'?190:4096;field.autocomplete=name==='username'?'username':'current-password';label.append(field);form.append(label);}
      const error=e('p','', 'crm-desktop-message is-error');error.setAttribute('role','alert');form.append(error);const submit=e('button',word('unlock'),'msv-button');submit.type='submit';form.append(submit);
      const box=dialog(word('unlock'),form);form.onsubmit=async event=>{event.preventDefault();if(!form.reportValidity())return;submit.disabled=true;let password=form.elements.password.value;form.elements.password.value='';try{await call('unlock',{username:form.elements.username.value,password});password='';box.close();box.remove();scope='account';await open();}catch(reason){error.textContent=reason.message;}finally{password='';submit.disabled=false;}};
      box.addEventListener('close',()=>{form.elements.password.value='';});
    }
    function formKey(form) { const entity=form.dataset.msvForm;if(entity==='settings'||entity==='access-requests')return 'admin_proposals/new/'+(entity==='settings'?'settings':'access_request');return /^(contacts|products|documents|ledger|tasks|stock)$/.test(entity)?entity+'/'+(form.dataset.msvId||'new')+'/'+(entity==='documents'&&form.elements.type?form.elements.type.value:''):null; }
    async function restore(form,lineMarkup,updateTotal) {
      const key=formKey(form);if(!key)return;const previous=drafts.get(form), record={restoring:true,edited:!!previous?.edited,initial:previous?.initial||JSON.stringify(formValue(form)),lineMarkup,updateTotal,promise:null,error:null};drafts.set(form,record);
      let hint=form.querySelector('[data-offline-draft]');if(!hint){hint=e('p',word('localSaved'),'msv-draft-state');hint.dataset.offlineDraft='';hint.setAttribute('role','status');form.prepend(hint);}
      record.promise=(async()=>{const draft=await call('draft',{key,read:true});if(disposed||!form.isConnected||record.edited||record.initial!==JSON.stringify(formValue(form)))return;if(!draft)return;
        const value=draft.value;for(const [name,val]of Object.entries(value.fields||{})){const input=form.elements.namedItem(name);if(input&&input.type!=='password'){if(input.type==='checkbox')input.checked=!!val;else input.value=val;}}
        if(value.lines?.length&&lineMarkup&&form.querySelector('[data-msv-lines]'))form.querySelector('[data-msv-lines]').innerHTML=value.lines.map(line=>lineMarkup({product_id:Number(line.product),description:line.description,quantity_milli:Math.round(Number(line.quantity)*1000),unit_price:Number(line.price)})).join('');
        if(value.version)form.dataset.msvVersion=value.version;if(updateTotal)updateTotal();hint.textContent=t('Borrador recuperado')+' · '+new Date(draft.updatedAt).toLocaleString(options.language||'es');
      })().catch(error=>{record.error=error;hint.textContent=error.message;throw error;}).finally(()=>{record.restoring=false;});return record.promise;
    }
    function capture(form,edited=false) {
      if(!form||!form.isConnected||disposed||!controller?.engine||controller.locked||form.dataset.msvSaving||form.dataset.msvCommitted)return Promise.resolve();const key=formKey(form);if(!key)return Promise.resolve();const record=drafts.get(form);if(record&&edited)record.edited=true;
      if(record&&(record.restoring||record.error)){if(JSON.stringify(formValue(form))!==record.initial)record.edited=true;return (record.error?restore(form,record.lineMarkup,record.updateTotal):record.promise).then(()=>capture(form));}
      const gen=generation,value=formValue(form), pending=(tasks.get(key)||Promise.resolve()).catch(()=>undefined).then(()=>call('draft',{key,value},gen)).then(()=>{const hint=form.querySelector('[data-offline-draft]');if(hint)hint.textContent=word('localSaved');});tasks.set(key,pending);void pending.finally(()=>{if(tasks.get(key)===pending)tasks.delete(key);}).catch(()=>undefined);return pending;
    }
    async function flush() {
      if(disposed)return true;if(autoTimer){clearTimeout(autoTimer);autoTimer=null;}
      await opening;
      const forms=root?Array.from(root.querySelectorAll('form[data-msv-form]')):[];
      if(forms.some(form=>form.dataset.msvSaving||form.dataset.msvWaitingSave))return false;
      for(const form of forms)await capture(form);await Promise.all([...tasks.values()]);return true;
    }
    function showGate(message) {
      if(!root)return;web?.dispose();web=null;controller.engine=null;controller.locked=true;root.querySelector('[data-msv-user]').textContent='';root.querySelector('[data-msv-print]').replaceChildren();root.querySelectorAll('[data-msv-lock]').forEach(node=>{node.hidden=true;});const content=root.querySelector('[data-msv-content]');content.replaceChildren();content.setAttribute('aria-busy','false');
      const panel=e('section',null,'msv-panel');panel.append(e('h2',word('open')),e('p',message||word(scope==='local'?'localNote':'accountNote')));
      if(status?.locked&&!status?.revoked)panel.append(button(word('open'),async()=>{await call('local-unlock');await open();}));
      else {panel.append(button(word('connect'),connect));panel.append(button(word('prepare'),prepare,'msv-button msv-button-outline'));}
      content.append(panel);
    }
    async function open() {
      const gen=++generation;web?.dispose();web=null;root=null;owner=null;host.replaceChildren(e('p',t('Abriendo tu CRM…')));notice.hidden=true;
      const current=await updateStatus();if(disposed||gen!==generation)return;host.innerHTML=shell();root=host.querySelector('#uma-msv-crm');paintControls();
      controller={native:true,locked:false,engine:{remember:async()=>undefined},request:async(path,method='GET',data)=>{
        if(path==='auth/lock'){await call('lock');await updateStatus();return {locked:true};}
        if(path==='auth/unlock'){await call('unlock',data);await updateStatus();return {};}
        if(!current.available||status?.locked){showGate();throw Object.assign(new Error(word('accountNote')),{code:'uma_local_locked'});}
        return call('request',{path,method,data});
      },online:(path,method='GET',data)=>call('online',{path,method,data}),refresh:async()=>{if(scope==='local'){await updateStatus();return;}await sync();},
      formKey,restore,capture,flush,formReady:form=>{const record=drafts.get(form);return record?.error?restore(form,record.lineMarkup,record.updateTotal):record?.promise||Promise.resolve();},
      saved:async form=>{const key=formKey(form);if(!key)return;await tasks.get(key);await call('draft',{key,value:null});},
      localOperation:async(_engine,fn)=>fn(),showGate,downloadReport:async data=>{if(typeof data?.content!=='string'||!/^text\/csv/.test(data.mime||''))throw new Error('El informe no es válido.');return invokeAction('crm:report',{content:data.content,mime:data.mime,filename:data.filename});}};
      if(!current.available||current.locked){showGate();return;}
      const config={root:new URL('./crm-api/',location.href).href,initialRoute:'overview',crm:SITE+'/crm-msv/',account:SITE+'/perfil/',canRepair:false};
      web=window.UMA_CRM_WEB(root,config,controller);
      root.addEventListener('input',event=>onEdit(event));root.addEventListener('change',event=>onEdit(event));
    }
    function onEdit(event){const form=event.target.closest('form[data-msv-form]');if(!form)return;const record=drafts.get(form);if(record)record.edited=true;clearTimeout(autoTimer);autoTimer=setTimeout(()=>{autoTimer=null;capture(form,true).catch(showError);},300);}
    outer.addEventListener('click',event=>{event.stopPropagation();const link=event.target.closest('a[href]');if(!link)return;const href=link.getAttribute('href');if(href?.startsWith('#msv-')){event.preventDefault();history.replaceState(null,'',href);window.dispatchEvent(new HashChangeEvent('hashchange'));}else if(href?.startsWith('https://')){event.preventDefault();void flush().then(ok=>ok&&options.call('open:external',{url:href})).catch(showError);}});
    opening=open().catch(showError);
    function dispose(){if(disposed)return;disposed=true;generation++;clearTimeout(autoTimer);web?.dispose();outer.querySelectorAll('dialog').forEach(node=>{if(node.open)node.close();});outer.remove();}
    return {flush,dispose,update(snapshot){if(disposed)return;if(snapshot?.accountId&&snapshot.accountId!==expectedOwner){dispose();return;}const next=snapshot?.crm?.[scope];if(!next)return;const stamp=JSON.stringify(next);if(stamp!==lastSummary){lastSummary=stamp;const permissionsChanged=status?.permissionsRevision&&status.permissionsRevision!==next.permissionsRevision;status={...status,...next};paintControls();if(next.locked&&controller&&!controller.locked)showGate(next.lastError);else if(permissionsChanged&&root)root.dispatchEvent(new CustomEvent('uma:crm:permissions'));}}};
  }
  window.UMA_CRM={mount};
})();
