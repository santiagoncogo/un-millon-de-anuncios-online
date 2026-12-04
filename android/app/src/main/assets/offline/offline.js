'use strict';
const site='https://unmillondeanuncios.online';
const names=['home','plans','directories','community','publish','transport','jobs','account','menu','more','lang','notices','storage','retry','offline','hint','last','recover','updated','missing','login','save','draft','media','empty','read','settings','categories','contact','privacy','profile','favorites','requests','bookings','listings','history','help','terms','rules','theme','catalog','sync','wifi','clean','photos','bytes','pending','again'];
const lines={
 es:'Inicio|Planes|Directorios|Canales y grupos WhatsApp|Publicar|Transporte|Empleos|Cuenta|Menú|Más opciones|Idioma|Notificaciones|Almacenamiento y funcionamiento offline|Reintentar|Estás sin conexión|Puedes seguir navegando por tu contenido guardado. Estamos esperando que regrese tu conexión.|Última actualización|Conexión recuperada. Actualizando tu información…|Tu información está actualizada|Todavía no se ha descargado esta información.|Inicia sesión una vez con Internet para guardar tus datos en este teléfono.|Guardar borrador|Borradores|Añadir fotografías o vídeos|Todavía no hay datos guardados.|Marcar como leída|Configuración|Categorías|Contacto|Política de privacidad|Mi perfil|Favoritos|Solicitudes|Reservas|Mis publicaciones|Actividad|Ayuda|Términos y condiciones|Normas de publicación|Día / noche|Catálogo descargado|Sincronizar ahora|Descargar solo por Wi-Fi|Limpiar imágenes temporales|Imágenes|Espacio utilizado|Guardado en el teléfono. Pendiente de enviar a revisión.|Abrir con conexión',
 en:'Home|Plans|Directories|WhatsApp groups|Post|Transport|Jobs|Account|Menu|More options|Language|Notifications|Storage and offline access|Retry|You are offline|You can browse saved content while waiting for a connection.|Last update|Connection restored. Updating…|Your information is up to date|This information has not been downloaded yet.|Sign in online once to save your information on this phone.|Save draft|Drafts|Add photos or videos|No saved information yet.|Mark as read|Settings|Categories|Contact|Privacy policy|My profile|Favorites|Requests|Bookings|My listings|Activity|Help|Terms and conditions|Posting rules|Day / night|Downloaded listings|Sync now|Download on Wi-Fi only|Clear temporary images|Images|Storage used|Saved on this phone. Awaiting submission for review.|Open online',
 fr:'Accueil|Forfaits|Annuaires|Groupes WhatsApp|Publier|Transport|Emplois|Compte|Menu|Plus d’options|Langue|Notifications|Stockage et accès hors ligne|Réessayer|Vous êtes hors ligne|Consultez le contenu enregistré en attendant la connexion.|Dernière mise à jour|Connexion rétablie. Mise à jour…|Informations à jour|Ces informations ne sont pas encore téléchargées.|Connectez-vous en ligne une fois pour enregistrer vos données.|Enregistrer le brouillon|Brouillons|Ajouter des photos ou vidéos|Aucune donnée enregistrée.|Marquer comme lue|Paramètres|Catégories|Contact|Confidentialité|Mon profil|Favoris|Demandes|Réservations|Mes annonces|Activité|Aide|Conditions|Règles de publication|Jour / nuit|Catalogue téléchargé|Synchroniser|Wi-Fi uniquement|Effacer les images temporaires|Images|Espace utilisé|Enregistré sur le téléphone. En attente d’envoi.|Ouvrir en ligne',
 pt:'Início|Planos|Diretórios|Grupos WhatsApp|Publicar|Transporte|Empregos|Conta|Menu|Mais opções|Idioma|Notificações|Armazenamento e acesso offline|Tentar novamente|Está sem ligação|Consulte o conteúdo guardado enquanto aguarda ligação.|Última atualização|Ligação recuperada. A atualizar…|Informação atualizada|Informação ainda não descarregada.|Inicie sessão online uma vez para guardar dados neste telefone.|Guardar rascunho|Rascunhos|Adicionar fotos ou vídeos|Sem dados guardados.|Marcar como lida|Definições|Categorias|Contacto|Privacidade|O meu perfil|Favoritos|Pedidos|Reservas|Os meus anúncios|Atividade|Ajuda|Termos|Regras de publicação|Dia / noite|Catálogo descarregado|Sincronizar|Apenas Wi-Fi|Limpar imagens temporárias|Imagens|Espaço utilizado|Guardado no telefone. A aguardar envio.|Abrir online',
 zh:'首页|套餐|目录|WhatsApp 群组|发布|交通|招聘|账户|菜单|更多选项|语言|通知|存储与离线功能|重试|网络未连接|等待网络时，您仍可浏览已保存的内容。|最近更新|网络已恢复，正在更新…|信息已更新|尚未下载此信息。|请先联网登录一次以保存个人信息。|保存草稿|草稿|添加照片或视频|暂无已保存的数据。|标为已读|设置|分类|联系|隐私政策|个人资料|收藏|申请|预订|我的广告|活动|帮助|条款|发布规则|日间／夜间|已下载的目录|立即同步|仅 Wi-Fi 下载|清除临时图片|图片|已用空间|已保存在手机上，等待提交审核。|联网打开',
 ar:'الرئيسية|الباقات|الأدلة|مجموعات واتساب|نشر|النقل|الوظائف|الحساب|القائمة|المزيد|اللغة|الإشعارات|التخزين والعمل دون اتصال|إعادة المحاولة|أنت غير متصل|يمكنك تصفح المحتوى المحفوظ إلى حين عودة الاتصال.|آخر تحديث|عاد الاتصال. جارٍ تحديث المعلومات…|معلوماتك محدثة|لم تُنزّل هذه المعلومات بعد.|سجّل الدخول مرة واحدة عبر الإنترنت لحفظ معلوماتك.|حفظ المسودة|المسودات|إضافة صور أو مقاطع فيديو|لا توجد بيانات محفوظة بعد.|تحديد كمقروء|الإعدادات|الفئات|اتصل بنا|الخصوصية|ملفي|المفضلة|الطلبات|الحجوزات|إعلاناتي|النشاط|المساعدة|الشروط|قواعد النشر|نهاري / ليلي|الدليل المحفوظ|مزامنة الآن|التنزيل عبر واي فاي فقط|مسح الصور المؤقتة|الصور|المساحة المستخدمة|حُفظ على الهاتف بانتظار الإرسال للمراجعة.|فتح عبر الإنترنت'};
const words=Object.fromEntries(Object.entries(lines).map(([k,v])=>[k,Object.fromEntries(v.split('|').map((s,i)=>[names[i],s]))]));
const $=id=>document.getElementById(id), el=(tag,text)=>{const n=document.createElement(tag);if(text!=null)n.textContent=text;return n;};
let info,device,personal,lang='es',route='home',stack=[],draftId='',timer,alertTimer,editing=false;
let viewGeneration=0,displayedRevision='',refreshRequested='',editorIdentity='',lastSavedDraft='',draftSaveFailed=false;
const t=k=>words[lang]?.[k]||words.es[k]||k;
const keys=['home','plans','directories','community','publish','transport','jobs','account'];
const extra={notices:'/notificaciones/',storage:'/app-almacenamiento/',settings:'/configuracion/',profile:'/mi-perfil/',favorites:'/favoritos/',requests:'/mis-solicitudes/',bookings:'/mis-reservas/',listings:'/mis-publicaciones/',history:'/actividad/',help:'/ayuda/',terms:'/terminos-y-condiciones/',rules:'/normas-de-publicacion/'};
const paths=()=>({...extra,...info.paths});
function button(text,fn){const b=el('button',text);b.type='button';b.onclick=fn;return b;}
function tell(text){const f=$('feedback');f.textContent=text;f.hidden=false;clearTimeout(alertTimer);alertTimer=setTimeout(()=>f.hidden=true,4600);}
function panel(title,items){const box=$('panel-content');box.replaceChildren(el('h2',title),...items);if(!$('panel').open)$('panel').showModal();}
function choose(k){$('panel').close();go(k);}
function listMenu(){panel(t('menu'),[...keys,'categories','notices','settings','storage','contact','help','terms','privacy','rules'].map(k=>button(t(k),()=>choose(k))).concat(button(t('lang'),languages),button(t('theme'),()=>{document.body.classList.toggle('offline-night');Device.night(document.body.classList.contains('offline-night'));}),button(t('catalog'),()=>Device.catalog())));}
function languages(){panel(t('lang'),Object.entries({es:'Español',fr:'Français',en:'English',pt:'Português',zh:'中文',ar:'العربية'}).map(([k,v])=>button(v,()=>{if(!saveBeforeLeaving())return;lang=k;Device.language(k);$('panel').close();render();})));}
function routeFor(url){const u=new URL(url,site);const p=u.pathname.replace(/\/+$/,'')+'/';if(['/login/','/mi-cuenta/','/perfil/'].includes(p))return 'account';const sector=u.searchParams.get('sector');if(p==='/directorios/'&&sector&&paths()['sector-'+sector])return 'sector-'+sector;return Object.keys(paths()).find(k=>paths()[k]===p)||p;}
function addr(k){return site+(paths()[k]||k);}
function go(k,push=true){if(!saveBeforeLeaving()){Device.remember(addr(route));return Promise.resolve(false);}if(k!==route&&push)stack.push(route);route=k;if(k==="notices")Device.syncReads();Device.remember(addr(k));return render().then(()=>window.scrollTo(0,0));}
window.routeFromDevice=()=>{if(info)return go(routeFor(Device.url()),false);};
window.portalBack=()=>{if($('panel').open){$('panel').close();return true;}if(stack.length){go(stack.pop(),false);return true;}if(route!=='home'){go('home',false);return true;}return false;};
const photoMap=new Map(),originalByFile=new Map();
function trustedMarkup(node,content){
 const tpl=document.createElement('template');tpl.innerHTML=content;node.replaceChildren(tpl.content);
 const pictures=[...node.querySelectorAll('[data-picture],[data-original]')];
 const sources=[...new Set(pictures.map(im=>im.dataset.original||originalByFile.get(im.dataset.picture)).filter(Boolean))];
 const available=Object.create(null);
 for(let i=0;i<sources.length;i+=256){
  Object.assign(available,JSON.parse(Device.images(JSON.stringify(sources.slice(i,i+256)))));
 }
 for(const im of pictures){
  const original=im.dataset.original||originalByFile.get(im.dataset.picture)||'';
  const packaged=im.dataset.picture||photoMap.get(original.split('?')[0]);
  const cached=available[original];
  if(cached)im.src=cached;
  else if(packaged&&info.images.includes(packaged))im.src='img/'+packaged;
 }
}
// Load a new sheet without applying it to the currently visible document.
function stageDesign(source){
 const current=$('live-design');
 if(!source||current.getAttribute('href')===source&&current.sheet)return Promise.resolve({ok:true,source,link:source?current:null});
 return new Promise(resolve=>{
  const link=el('link');link.rel='stylesheet';link.media='not all';
  let settled=false;
  const finish=ok=>{if(settled)return;settled=true;clearTimeout(timeout);link.onload=link.onerror=null;if(!ok)link.remove();resolve({ok,source,link:ok?link:null});};
  const timeout=setTimeout(()=>finish(false),8000);
  link.onload=()=>finish(true);link.onerror=()=>finish(false);link.href=source;
  current.after(link);
 });
}
function activateDesign(design){
 const current=$('live-design');
 if(!design.source||!design.ok){current.removeAttribute('href');return;}
 if(current!==design.link){current.remove();design.link.id='live-design';}
 design.link.removeAttribute('media');
}
const frame=()=>new Promise(resolve=>requestAnimationFrame(resolve));
function visibleImages(){
 return [...document.images].filter(image=>{const box=image.getBoundingClientRect();return box.width>0&&box.height>0&&box.bottom>0&&box.right>0&&box.top<innerHeight&&box.left<innerWidth;});
}
function decoded(image){
 return new Promise(resolve=>{
  let settled=false;
  const finish=()=>{if(settled)return;settled=true;clearTimeout(timeout);image.removeEventListener('load',loaded);image.removeEventListener('error',finish);resolve();};
  const loaded=()=>{if(image.naturalWidth&&typeof image.decode==='function')image.decode().then(finish,finish);else finish();};
  const timeout=setTimeout(finish,8000);
  image.addEventListener('load',loaded,{once:true});image.addEventListener('error',finish,{once:true});
  if(image.complete)loaded();
 });
}
async function settleVisuals(){
 await frame();
 await Promise.all(visibleImages().map(decoded));
 await frame();await frame();
}
const revisionKey=state=>[lang,state.revision||'',state.contentUpdated||0].join(':');
function refreshAllowed(){
 const focused=document.activeElement;
 return !editing&&!$('panel').open&&!(focused&&(focused.matches('input,textarea,select')||focused.isContentEditable));
}
async function render(keepScroll=false){
 readPersonal();
 const request=++viewGeneration,target=route,language=lang;
 const scroll=keepScroll?[window.scrollX,window.scrollY]:null;
 const path=paths()[target];
 const snapshot={state:JSON.parse(Device.state()),source:Device.style(path||'/',language),page:path?Device.page(path,language):''};
 const design=await stageDesign(snapshot.source);
 if(request!==viewGeneration||target!==route||language!==lang){if(design.link&&design.link!==$('live-design'))design.link.remove();return false;}
 // A failed refresh keeps the complete document already on screen.
 if(keepScroll&&(!design.ok||!refreshAllowed())){if(design.link&&design.link!==$('live-design'))design.link.remove();return false;}
 // Native synchronization can finish while the stylesheet is loading. Never mark newer HTML as displayed with an older sheet.
 if(snapshot.source!==Device.style(path||'/',language)||revisionKey(snapshot.state)!==revisionKey(JSON.parse(Device.state()))){
  if(design.link&&design.link!==$('live-design'))design.link.remove();
  return render(keepScroll);
 }
 activateDesign(design);
 renderBody(design.ok,snapshot);
 displayedRevision=revisionKey(snapshot.state);
 if(scroll)window.scrollTo(...scroll);
 await settleVisuals();
 if(request!==viewGeneration||target!==route||language!==lang)return false;
 if(scroll)window.scrollTo(...scroll);
 Device.rendered();
 return true;
}

function header(){trustedMarkup($('offline-header'),info.header);trustedMarkup($('offline-nav'),info.nav);const links=[...$('offline-nav').querySelectorAll('a')];keys.forEach((k,i)=>{const a=links[i];if(!a)return;a.dataset.key=k;const name=a.querySelector('.mv-abn-lbl');if(name)name.textContent=t(k);a.setAttribute('aria-label',t(k));});const trigger=$('uma2266-menu-trigger');if(trigger)trigger.onclick=listMenu;
for(const b of $('offline-header').querySelectorAll('.uma2218-bell-button')){b.onclick=()=>go('notices');const unread=(personal.notices||[]).filter(n=>!n.read).length;if(unread)b.append(el('small',String(unread)));}
for(const b of $('offline-header').querySelectorAll('[class*="lang"] summary,[aria-label*="idioma"]'))b.onclick=e=>{e.preventDefault();languages();};
const more=$('offline-header').querySelector('details.uma523-more summary');if(more){more.textContent=t('more')+' ▾';more.onclick=e=>{e.preventDefault();listMenu();};}}
function connection(){device=JSON.parse(Device.state());$('connection').hidden=!!device.online&&!device.syncing;$('net-title').textContent=device.online?t('recover'):'⌁ '+t('offline');$('net-body').textContent=device.online?'':t('hint');$('net-date').textContent=t('last')+' · '+new Date(device.updated||info.captured).toLocaleString(lang);$('retry').setAttribute('aria-label',t('retry'));}
window.connectionChanged=()=>{
 if(!info)return;
 if(readPersonal()){render();return;}
 connection();
 const revision=revisionKey(device),path=paths()[route];
 const publicPage=!!info.pages[route]||!!(path&&Device.page(path,lang));
 if(device.syncing||!device.designReady||displayedRevision===revision||refreshRequested===revision||!publicPage||!refreshAllowed())return;
 refreshRequested=revision;
 render(true).then(applied=>{if(applied&&device.online&&device.confirmed)tell(t('updated'));}).finally(()=>{if(refreshRequested===revision)refreshRequested='';});
};
$('panel').addEventListener('close',()=>window.connectionChanged());

// An editor is bound to the verified identity that opened it. A later account must never receive its text.
function readPersonal(){
 const next=JSON.parse(Device.personal());next.notices||=[];
 const changed=!!personal&&(personal.identity||'')!==(next.identity||'');
 personal=next;
 if(changed){editing=false;draftId='';editorIdentity='';lastSavedDraft='';draftSaveFailed=false;++viewGeneration;$('local-content').replaceChildren();if(info)header();}
 return changed;
}
window.accountChanged=()=>{
 if(!info)return;
 const changed=readPersonal();
 if(changed||!editing&&['notices','account','profile','listings','favorites','requests','bookings','publish'].includes(route))return render();
 header();
};
function card(title){const c=el('section');c.className='offline-card';c.append(el('h1',title));return c;}
function links(c,values){for(const k of values)c.append(button(t(k),()=>go(k)));}
window.noticesUpdated=()=>{if(route==="notices")render();};
function notices(c){if(!personal.notices?.length)c.append(el('p',t('empty')));for(const n of personal.notices||[]){const row=el('article');row.append(el('strong',n.title),el('p',n.body),el('time',new Date(n.time).toLocaleString(lang)));if(!n.read)row.append(button(t('read'),()=>{Device.read(n.id);render();}));if(n.url)row.append(button('↗',()=>{Device.read(n.id);go(routeFor(n.url));}));c.append(row);}c.append(button(t('settings'),()=>Device.notices()));}
const fields='category subcategory title description price currency condition location phone whatsapp extras plan'.split(' ');
const fieldText={es:'Categoría|Subcategoría|Título|Descripción|Precio|Moneda|Estado del producto|Ubicación|Teléfono|WhatsApp|Datos adicionales|Plan',en:'Category|Subcategory|Title|Description|Price|Currency|Condition|Location|Phone|WhatsApp|Additional details|Plan',fr:'Catégorie|Sous-catégorie|Titre|Description|Prix|Devise|État|Lieu|Téléphone|WhatsApp|Détails|Forfait',pt:'Categoria|Subcategoria|Título|Descrição|Preço|Moeda|Estado|Localização|Telefone|WhatsApp|Detalhes|Plano',zh:'分类|子分类|标题|描述|价格|货币|状况|位置|电话|WhatsApp|补充信息|套餐',ar:'الفئة|الفئة الفرعية|العنوان|الوصف|السعر|العملة|الحالة|الموقع|الهاتف|واتساب|تفاصيل|الباقة'};
let formSchema=[];
const mapped={content:'description',category_id:'category',subcategory_id:'subcategory',mv_city:'location',mv_price:'price',mv_currency:'currency',mv_condition:'condition',mv_phone:'phone',mv_whatsapp:'whatsapp'};
const formStatus={
 es:['Enviar a revisión','Completa los campos obligatorios y acepta la responsabilidad del anuncio.','Añade una imagen destacada.','Esta opción requiere revisión online.','Guardado en este dispositivo','Pendiente de envío','Recibido por WordPress','Revisar el envío','Nuevo borrador','Selecciona una imagen principal y, después, la galería y los vídeos.'],
 en:['Submit for review','Complete all required fields and accept responsibility.','Add a featured image.','Review this option online.','Saved on this device','Queued','Received by WordPress','Review submission','New draft','Select the main image first, then gallery images and videos.'],
 fr:['Envoyer pour révision','Remplissez les champs obligatoires et acceptez votre responsabilité.','Ajoutez une image principale.','Vérifiez cette option en ligne.','Enregistré sur cet appareil','En attente','Reçu par WordPress','Vérifier l’envoi','Nouveau brouillon','Choisissez l’image principale en premier, puis les photos et vidéos.'],
 pt:['Enviar para revisão','Preencha os campos obrigatórios e aceite a responsabilidade.','Adicione uma imagem principal.','Reveja esta opção online.','Guardado neste dispositivo','Em espera','Recebido pelo WordPress','Rever envio','Novo rascunho','Selecione a imagem principal primeiro e depois as fotos e vídeos.'],
 zh:['提交审核','请填写必填项并确认责任。','请添加主图。','请联网确认此选项。','已保存到设备','等待发送','WordPress 已接收','检查提交','新草稿','请先选择主图，再添加图库和视频。'],
 ar:['إرسال للمراجعة','أكمل الحقول المطلوبة ووافق على المسؤولية.','أضف صورة رئيسية.','راجع هذا الخيار عبر الإنترنت.','محفوظ على هذا الجهاز','بانتظار الإرسال','استلمه ووردبريس','مراجعة الإرسال','مسودة جديدة','اختر الصورة الرئيسية أولاً ثم صور المعرض ومقاطع الفيديو.']
};
const saveFailure={es:'No se pudo guardar el último cambio. Mantén abierto el borrador y vuelve a intentarlo.',en:'The latest change could not be saved. Keep the draft open and try again.',fr:'La dernière modification n’a pas pu être enregistrée. Gardez le brouillon ouvert et réessayez.',pt:'Não foi possível guardar a última alteração. Mantenha o rascunho aberto e tente novamente.',zh:'无法保存最新更改。请保持草稿打开并重试。',ar:'تعذر حفظ آخر تعديل. أبقِ المسودة مفتوحة وأعد المحاولة.'};
function saveBeforeLeaving(){if(editing)persist(false);return !draftSaveFailed;}
function persist(notify=true){
 if(!editing)return false;
 const row={id:draftId,formFields:{}};
 for(const input of document.querySelectorAll('[data-field]')){
   const key=input.dataset.field,v=input.type==='checkbox'?(input.checked?'1':''):input.value;
   row.formFields[key]=v;row[mapped[key]||key]=v;
 }
 if(!row.title&&!row.description&&!draftId&&!Object.entries(row.formFields).some(([k,v])=>v&&!['mv_currency','mv_is_offer'].includes(k))){draftSaveFailed=false;return false;}
 const value=JSON.stringify(row);
 if(value===lastSavedDraft)return true;
 const id=Device.saveDraft(value,editorIdentity);
 if(!/^[\da-f-]{36}$/.test(id)){draftSaveFailed=true;if(id==='login')window.accountChanged();tell(id==='login'?t('login'):saveFailure[lang]);return false;}
 draftId=id;row.id=id;lastSavedDraft=JSON.stringify(row);draftSaveFailed=false;if(notify)tell(formStatus[lang][4]);return true;
}
window.flushDraft=()=>{if(readPersonal())return false;return persist(false);};
document.addEventListener('visibilitychange',()=>{if(document.hidden)window.flushDraft();});
window.addEventListener('pagehide',()=>window.flushDraft());
function editor(c){
 editorIdentity=personal.identity||'';lastSavedDraft='';draftSaveFailed=false;
 if(!personal.profile){c.append(el('p',t('login')));return;}
 const drafts=personal.drafts||{},old=drafts[draftId]||{},labels=fieldText[lang].split('|'),s=formStatus[lang];
 for(const d of Object.values(drafts)){
   const state={draft:s[4],queued:s[5],received:s[6],rejected:s[7]}[d.state]||'';
   c.append(button((d.title||t('draft'))+' · '+state,()=>{if(!saveBeforeLeaving())return;draftId=d.id;render();}));
 }
 if(draftId)c.append(button(s[8],()=>{if(!saveBeforeLeaving())return;draftId='';render();}));
 editing=!old.state||old.state==='draft';
 for(const f of formSchema){
   if(f.type==='file')continue;
   const key=mapped[f.name]||f.name,position=fields.indexOf(key),label=el('label',position>=0?labels[position]:f.label);
   const input=el(f.type==='select'?'select':f.type==='textarea'?'textarea':'input');
   if(input.tagName==='INPUT')input.type=f.type;
   for(const opt of f.options||[])input.add(new Option(opt.label,opt.value));
   input.id='field-'+key;input.dataset.field=f.name;label.htmlFor=input.id;input.required=f.required;input.disabled=!editing;
   const prior=old.formFields?.[f.name]??old[key];if(input.type==='checkbox')input.checked=prior==='1';else if(prior!=null)input.value=prior;
   input.oninput=()=>persist(false);input.onchange=()=>persist(false);c.append(label,input);
 }
 const parent=$('field-category'),child=$('field-subcategory'),groups=formSchema.find(f=>f.name==='subcategory_id')?.byCategory;
 if(parent&&child&&groups){
   function options(value){child.replaceChildren(new Option('—',''));for(const x of groups[parent.value]||[])child.add(new Option(x.label,x.value));child.value=value||'';}
   options(old.formFields?.subcategory_id||old.subcategory);
   parent.onchange=()=>{options('');persist(false);};
 }
 if(old.attachments)c.append(el('p',t('media')+' · '+old.attachments.length));
 if(!editing){c.append(el('p',old.receipt?.post_id?'WordPress #'+old.receipt.post_id+' · '+old.receipt.post_status:(old.receipt?.message||s[5])));return;}
 c.append(el('p',s[9]),button(t('media'),()=>{if(persist(false))Device.attach(draftId,editorIdentity);}),button(t('save'),()=>persist()),button(s[0],()=>{
   if(!persist(false)){tell(s[1]);return;}
   const result=Device.enqueue(draftId,editorIdentity);
   tell(({queued:s[5],required:s[1],image:s[2],online:s[3]})[result]||s[7]);if(result==='queued')render();
 }));
}
function storage(c){for(const [name,v] of [[t('bytes'),((device.bytes+info.bytes)/1048576).toFixed(1)+' MB'],[t('photos'),info.images.length],[t('notices'),personal.notices.length],[t('draft'),Object.keys(personal.drafts||{}).length],['WordPress',device.theme||info.version],...(device.probe>=0?[['Revisión',device.probe]]:[]),[t('last'),new Date(device.updated||info.captured).toLocaleString(lang)]])c.append(el('p',name+' · '+v));const label=el('label',t('wifi'));const cb=el('input');cb.type='checkbox';cb.checked=device.wifi;cb.onchange=()=>Device.wifi(cb.checked);label.prepend(cb);c.append(label,button(t('sync'),()=>Device.sync()),button(t('clean'),()=>Device.clean()),button(t('draft'),()=>go('publish')));}
function renderBody(useDownloaded,snapshot){device=snapshot.state;readPersonal();document.documentElement.lang=lang;document.documentElement.dir=lang==='ar'?'rtl':'ltr';document.body.classList.toggle('offline-night',!!device.night);header();connection();clearInterval(timer);editing=false;const main=$('local-content');main.replaceChildren();
 const path=paths()[route];const fresh=useDownloaded?snapshot.page:'';if(info.pages[route]||fresh){trustedMarkup(main,fresh||Device.packaged(route));const slides=[...main.querySelectorAll('.uma519-mobile .uma515-slide')];if(slides.length){let index=0;slides[0].classList.add('offline-active');timer=setInterval(()=>{slides[index].classList.remove('offline-active');index=(index+1)%slides.length;slides[index].classList.add('offline-active');},5000);}return;}
 const c=card(t(route.startsWith('/')?decodeURIComponent(route.replaceAll('/',' ').replaceAll('-',' ')).trim():route));main.append(c);
 if(route==='notices')notices(c);else if(route==='storage'||route==='settings'){storage(c);c.append(button(t('help'),()=>Device.guide()));}else if(route==='publish')editor(c);
 else if(route==='account'||route==='profile'){if(personal.profile){for(const k of ['name','slug','email','roles']){const v=personal.profile[k];if(v)c.append(el('p',String(v)));}}else c.append(el('p',t('login')));links(c,['profile','listings','favorites','requests','bookings','notices','publish','storage']);}
 else if(route==='favorites'&&personal.favoriteIds){if(!personal.favoriteIds.length)c.append(el('p',t('empty')));for(const id of personal.favoriteIds){const item=(device.recent||[]).find(x=>String(x.id)===String(id));c.append(item?button(item.title,()=>go(routeFor(item.url))):el('p','#'+id));}}
 else if(['listings','bookings','requests'].includes(route)&&Array.isArray(personal[route])){if(route==='listings')for(const [k,v] of Object.entries(personal.listingCounts||{}))c.append(el('p',k+' · '+v));if(!personal[route].length)c.append(el('p',t('empty')));for(const item of personal[route])c.append(item.url?button(item.title,()=>go(routeFor(item.url))):el('p',item.title+' · '+item.state));}
 else {const item=(device.recent||[]).find(x=>routeFor(x.url)===route);if(item){c.append(el('h2',item.title),el('p',item.body||item.excerpt));}else c.append(el('p',t('missing')));}
 if(path||route.startsWith('/'))c.append(button(t('again'),()=>{if(device.online)Device.visit(addr(route));else tell(t('hint'));}));}
document.addEventListener('click',e=>{const a=e.target.closest('a[data-link]');if(!a)return;e.preventDefault();if(a.dataset.key){go(a.dataset.key);return;}let u;try{u=new URL(a.dataset.link,site);}catch{return;}if(u.origin===site){go(routeFor(u.href));}else tell(t('hint'));});
$('retry').onclick=()=>Device.sync();$('close').onclick=()=>$('panel').close();
Promise.all(['bundle.json','form.json'].map(p=>fetch(p).then(r=>r.json()))).then(([data,form])=>{
 info=data;formSchema=form;device=JSON.parse(Device.state());lang=words[device.lang]?device.lang:'es';
 for(const [url,n] of Object.entries(info.imageMap||{})){photoMap.set(url.split('?')[0],n);originalByFile.set(n,url);}
 return routeFromDevice();
}).catch(()=>{
 const c=card('Un Millón de Anuncios');c.append(button('↻',()=>location.reload()));$('local-content').replaceChildren(c);
 return settleVisuals().then(()=>Device.rendered());
});
