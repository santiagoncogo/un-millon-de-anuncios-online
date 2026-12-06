'use strict';
(() => {
  const SITE = 'https://unmillondeanuncios.online';
  const $ = id => document.getElementById(id);
  const localeNames = window.UMA_I18N.languages;
  let state, bundle, schema = [], language = 'es', route = 'home', routeArgs = {};
  let renderId = 0, toastTimer, sliderTimer, autosaveTimer, editor = null, authorization = null, saving = Promise.resolve();
  const history = [];
  const packagedPages = new Map();
  let countries=[], welcomeDismissed=false, welcomeKey='', publicChrome=null, pageActions=null, crmView=null;
  const t = key => ['localProfile','mail','metrics'].includes(key)?window.UMA_WORKSPACE.word(language,key):window.UMA_I18N.words[language]?.[key] || window.UMA_I18N.words.es[key] || key;
  const el = (tag,text,className) => { const n=document.createElement(tag); if(text!=null)n.textContent=String(text);if(className)n.className=className;return n; };
  const time = value => { if(!value)return t('never');const d=new Date(value);return Number.isNaN(d.valueOf())?t('never'):new Intl.DateTimeFormat(language,{dateStyle:'medium',timeStyle:'short'}).format(d); };
  const bytes = n => `${((Number(n)||0)/1048576).toLocaleString(language,{maximumFractionDigits:1})} MB`;
  const isSnapshot = value => value && value.settings && Array.isArray(value.drafts);
  const message = error => typeof error==='string'?error:(error?.message||t('error'));
  const pending = () => (state?.drafts||[]).filter(d=>['queued','sending','auth_required','rejected','conflict'].includes(d.state));
  const draftFor = id => (state?.drafts||[]).find(d=>d.id===id);
  const accountScoped=new Set(['workspace','crm','crm:connect','crm:disconnect','crm:report','guest:activation','draft:save','draft:delete','draft:queue','draft:unqueue','draft:attach','draft:adopt','draft:import','draft:export','attachment:remove','favorite:toggle','notice:read','reminder:set','reminder:remove','auth:logout']);

  function button(label,handler,className='desktop-button') {
    const b=el('button',label,className);b.type='button';
    b.addEventListener('click',()=>Promise.resolve().then(()=>handler(b)).catch(showError));return b;
  }
  function tell(text,isError=false) {
    const n=$('feedback');n.textContent=String(text);n.classList.toggle('error',isError);n.hidden=false;
    clearTimeout(toastTimer);toastTimer=setTimeout(()=>n.hidden=true,isError?9000:4800);
  }
  function showError(error){tell(message(error),true);}
  async function call(action,payload={}) {
    if(accountScoped.has(action)&&state&&!Object.hasOwn(payload,'expectedOwner'))payload={...payload,expectedOwner:state.accountId};
    const response=await window.uma.call(action,payload);
    if(action!=='crm'&&response?.error && response.ok===false)throw new Error(typeof response.error==='string'?response.error:response.error.message||t('error'));
    if(isSnapshot(response))acceptState(response);
    else if(isSnapshot(response?.snapshot))acceptState(response.snapshot);
    return response;
  }
  function acceptState(next) {
    const oldAccount=state?.accountId,oldLanguage=language,wasSyncing=state?.connection?.syncing,view=captureView();
    state=next;language=localeNames[next.settings.language]?next.settings.language:'es';
    document.documentElement.lang=language;document.documentElement.dir=language==='ar'?'rtl':'ltr';
    document.body.classList.toggle('desktop-dark',next.settings.theme==='dark');
    if(!bundle)return;
    updateAuthorization();
    if(oldAccount && oldAccount!==next.accountId){
      clearTimeout(autosaveTimer);editor=null;route='account';routeArgs={};if($('panel').open)$('panel').close();renderRoute();
    }else if(oldLanguage!==language){renderRoute({view});}
    else if(route==='crm'&&crmView){paintChrome();crmView.update?.(next);restoreView(view);}
    else if(route==='mail'){paintChrome();window.UMA_WORKSPACE.refresh();}
    else if(editor){paintChrome();renderAttachments();updateEditorStatus();updateReminderStatus();restoreView(view);}
    else if(['drafts','queue','notices','account','favorites','catalog','listing'].includes(route)||(bundle.pages?.[route]&&wasSyncing&&!next.connection?.syncing)){renderRoute({view});}
    else{paintChrome();restoreView(view);}
    welcome();
  }
  function captureView(){
    const focused=document.activeElement;
    const searches=[...document.querySelectorAll('#offline-header [role="search"] input,#local-content .mv-hero-search input,#local-content .u532search input')];
    return {route,x:window.scrollX,y:window.scrollY,searches:searches.map(input=>input.value),focus:{id:focused?.id,key:focused?.dataset?.focusKey,search:searches.indexOf(focused),start:focused?.selectionStart,end:focused?.selectionEnd,direction:focused?.selectionDirection}};
  }
  function restoreView(view){
    if(!view||view.route!==route)return;
    const searches=[...document.querySelectorAll('#offline-header [role="search"] input,#local-content .mv-hero-search input,#local-content .u532search input')];
    searches.forEach((input,i)=>{if(view.searches[i]!==undefined)input.value=view.searches[i];});
    const focus=view.focus;
    const target=(focus.id&&$(focus.id))||(focus.key&&[...document.querySelectorAll('[data-focus-key]')].find(node=>node.dataset.focusKey===focus.key))||(focus.search>=0&&searches[focus.search]);
    if(target&&(!$('panel').open||$('panel').contains(target))){
      target.focus({preventScroll:true});
      if(Number.isInteger(focus.start)&&typeof target.setSelectionRange==='function')try{target.setSelectionRange(focus.start,focus.end,focus.direction);}catch{}
    }
    window.scrollTo({left:view.x,top:view.y,behavior:'instant'});
  }
  function safeMedia(value) {
    if(typeof value!=='string')return '';
    try{const u=new URL(value,location.href);if(u.protocol==='uma:'&&['app','cache','attachments'].includes(u.hostname))return u.href;}catch{}
    return '';
  }
  function setPublicImage(image,localSource,packagedSource){
    const placeholder=safeMedia('assets/logo.png'),originalAlt=image.alt,originalTitle=image.title;
    const sources=[...new Set([localSource,packagedSource,placeholder].map(safeMedia).filter(Boolean))];
    let index=0;
    const show=()=>{
      const missing=sources[index]===placeholder;
      image.classList.toggle('desktop-image-placeholder',missing);
      image.dataset.imageState=missing?'placeholder':'available';
      image.alt=missing?t('imageUnavailable'):originalAlt;
      image.title=missing?t('imageUnavailable'):originalTitle;
      image.src=sources[index];
    };
    image.onerror=()=>{if(++index<sources.length)show();else image.onerror=null;};
    image.decoding='async';show();
  }
  function hydrateMarkup(node,html) {
    const clean=DOMPurify.sanitize(String(html||''),{
      USE_PROFILES:{html:true,svg:true},FORBID_TAGS:['script','style','iframe','object','embed','link','meta','base','foreignObject'],
      FORBID_ATTR:['style','srcset','autofocus','formaction','action','target'],ALLOW_DATA_ATTR:true
    });
    const template=document.createElement('template');template.innerHTML=clean;
    // Web runtime dialogs need scripts and fresh data. They must not become an
    // uncloseable overlay when their saved markup is opened without that runtime.
    for(const popup of template.content.querySelectorAll('[role="dialog"],dialog,.mv-quote-modal,.mv-promo-popup,.mv-wa-panel'))popup.remove();
    for(const n of template.content.querySelectorAll('[src],[poster],[href]')){
      if(n.hasAttribute('src')){const safe=safeMedia(n.getAttribute('src'));n.removeAttribute('src');if(safe)n.dataset.localSource=safe;}
      if(n.hasAttribute('poster'))n.removeAttribute('poster');
      if(n.matches('a')){const url=n.dataset.link||n.getAttribute('href');if(url&&url!=='#')n.dataset.link=url;n.setAttribute('href','#');try{const dest=new URL(url,SITE);if(dest.protocol==='https:'&&!dest.username&&!dest.password)n.setAttribute('href',dest.href);}catch{}}
      else if(n.hasAttribute('href'))n.removeAttribute('href');
    }
    node.replaceChildren(template.content);
    for(const image of node.querySelectorAll('img')){
      const source=image.dataset.original||'';
      const file=image.dataset.picture||bundle.imageMap?.[source]||bundle.imageMap?.[source.split('?')[0]];
      const packaged=!publicChrome && file && /^[a-zA-Z0-9_.-]+\.(webp|png|jpe?g|gif|svg)$/i.test(file) && bundle.images?.includes(file)?`assets/img/${file}`:'';
      setPublicImage(image,image.dataset.local||image.dataset.localSource,packaged);
      image.loading='lazy';image.decoding='async';
    }
  }
  function paintChrome(){
    hydrateMarkup($('offline-header'),publicChrome?.header||bundle.header);
    hydrateMarkup($('offline-banner'),publicChrome?.banner||bundle.banner||'');
    hydrateMarkup($('offline-footer'),publicChrome?.footer||bundle.footer||'');
    if(!$('offline-header').querySelector('header#uma-header-b')){const header=el('header');header.id='uma-header-b';header.className='mv-desktop-master-header';header.dataset.umaHeaderVersion='1.2.2';header.setAttribute('role','banner');header.append(...$('offline-header').childNodes);$('offline-header').append(header);}
    hydrateMarkup($('offline-nav'),publicChrome?.nav||bundle.nav);
    const keys=['home','plans','directories','community','publish','transport','jobs','account'];
    $('offline-nav').querySelectorAll('a').forEach((a,i)=>{const k=keys[i];if(!k)return;a.dataset.route=k;a.setAttribute('aria-label',t(k));const label=a.querySelector('.mv-abn-lbl');if(label)label.textContent=t(k);a.classList.toggle('desktop-active',route===k);if(route===k)a.setAttribute('aria-current','page');});
    for(const menuTrigger of $('offline-header').querySelectorAll('#uma2266-menu-trigger, .uma523-more summary')){if(menuTrigger.tagName==='SUMMARY')menuTrigger.textContent=t('menu');menuTrigger.setAttribute('aria-label',t('menu'));menuTrigger.addEventListener('click',e=>{e.preventDefault();showMenu();});}
    for(const trigger of $('offline-header').querySelectorAll('[class*="lang"] summary')){trigger.textContent=localeNames[language]+' ▾';trigger.addEventListener('click',e=>{e.preventDefault();showLanguages();});}
    for(const bell of $('offline-header').querySelectorAll('.uma2218-bell-button')){
      bell.querySelectorAll('.uma2218-bell-count,.umawe-nav-count').forEach(node=>node.remove());
      bell.addEventListener('click',()=>navigate('notices'));const count=(state.notices||[]).filter(n=>!n.read).length;
      bell.setAttribute('aria-label',`${t('notices')} (${count})`);if(count)bell.append(el('small',count,'desktop-unread'));
    }
    $('offline-header').querySelectorAll('.umawe-nav-count').forEach(node=>node.remove());
    for(const box of $('offline-header').querySelectorAll('[role="search"]')){const query=box.querySelector('input');const search=box.querySelector('button');if(search)search.onclick=()=>navigate('catalog',{query:query?.value||''});if(query)query.addEventListener('keydown',e=>{if(e.key==='Enter'){e.preventDefault();navigate('catalog',{query:query.value});}});}
    for(const b of $('offline-header').querySelectorAll('.umahb-navigation-back'))b.onclick=goBack;
    for(const b of $('offline-header').querySelectorAll('.umahb-navigation-refresh'))b.onclick=()=>call('sync').catch(showError);
    for(const b of $('offline-header').querySelectorAll('.mv-v1039-theme-btn'))b.onclick=async()=>{if(await flushEditor())call('settings:update',{theme:state.settings.theme==='dark'?'light':'dark'}).catch(showError);};
    for(const b of $('offline-header').querySelectorAll('button[aria-label^="Pausar"]'))b.onclick=()=>{const area=b.parentElement;if(!area)return;const paused=area.classList.toggle('desktop-paused');b.textContent=paused?'▶':'Ⅱ';b.setAttribute('aria-pressed',String(paused));};
    const tools=$('desktop-tools');tools.replaceChildren();
    const back=button(`‹ ${t('back')}`,goBack,'desktop-tool');back.disabled=!history.length;tools.append(back);
    for(const key of ['catalog','crm','localProfile','mail','metrics','drafts','queue','settings']){
      const waiting=pending().length+(state.guestDrafts||[]).filter(d=>['queued','sending','auth_required','conflict'].includes(d.state)).length;
      const title=key==='queue'&&waiting?`${t(key)} (${waiting})`:t(key);
      const b=button(title,()=>navigate(key),'desktop-tool');b.classList.toggle('active',route===key);tools.append(b);
    }
    const sync=button(state.connection?.syncing?t('syncing'):t('sync'),()=>call('sync'),'desktop-tool sync');sync.disabled=!!state.connection?.syncing;tools.append(sync);
    const c=state.connection||{},status=$('connection');status.replaceChildren();
    const indicator=el('span','',`status-dot ${c.online?'online':'offline'}`);indicator.setAttribute('aria-hidden','true');
    const title=el('strong',c.syncing?t('syncing'):c.online?t('online'):t('offline'));
    const info=el('div');info.append(title,el('small',c.lastSync?`${t('lastSync')}: ${time(c.lastSync)}`:t('never')));
    if(!c.online)info.append(el('span',t('offlineHint')));
    if(state.settings.autoSync===false)info.append(el('span',t('syncPaused')));
    status.append(indicator,info);
    if(c.authRequired&&state.profile){const renew=button(t('renewConnection'),startAuth,'desktop-tool');renew.id='connection-renew';status.append(renew);}
    if(c.lastError)status.append(button(t('details'),()=>showPanel(t('details'),[el('p',c.lastError)]),'desktop-tool'));
    $('close-panel').setAttribute('aria-label',t('close'));
    window.UMA_DESKTOP_SHELL.refresh({route,resolveRoute:routeFor});
    updateClock();
  }
  function updateClock(){const now=new Date(),date=new Intl.DateTimeFormat(language,{weekday:'long',year:'numeric',month:'long',day:'numeric'}).format(now),hour=new Intl.DateTimeFormat(language,{hour:'2-digit',minute:'2-digit',second:'2-digit'}).format(now);for(const node of $('offline-header').querySelectorAll('.mv-mobile-final-clock,.mv-desktop-master-clock')){const spans=node.querySelectorAll('span');if(spans.length>=3){spans[0].textContent=date;spans[spans.length-1].textContent=hour;}else if(node.querySelector('strong')&&spans.length){node.querySelector('strong').textContent=date;spans[0].textContent=hour;}}}
  function showPanel(title,contents,kind=''){const panel=$('panel');panel.dataset.kind=kind;$('panel-title').textContent=title;$('panel-content').replaceChildren(...contents);if(!panel.open)panel.showModal();}
  function showMenu(){showPanel(t('menu'),['home','catalog','crm','categories','plans','directories','community','publish','transport','jobs','account','localProfile','mail','metrics','favorites','drafts','queue','notices','settings','contact','privacy','terms','help'].map(k=>button(t(k),()=>{$('panel').close();return navigate(k);})).concat(button(t('language'),showLanguages)));}
  function showLanguages(){showPanel(t('language'),Object.entries(localeNames).map(([lang,label])=>button(label,async()=>{if(!await flushEditor())return;await call('settings:update',{language:lang});$('panel').close();})));}
  async function confirmAction(text,action){
    showPanel(t('confirm'),[el('p',text),button(t('confirm'),async b=>{b.disabled=true;try{await action();$('panel').close();}finally{b.disabled=false;}},'desktop-button danger'),button(t('cancel'),()=>$('panel').close(),'desktop-button secondary')]);
  }
  async function navigate(next,args={},push=true){
    if(!await flushEditor())return false;
    if(push&&(next!==route||JSON.stringify(args)!==JSON.stringify(routeArgs)))history.push({route,args:routeArgs});
    if(next==='listing'&&args.id&&(route!=='listing'||routeArgs.id!==args.id))await call('workspace',{op:'visit',id:String(args.id)});
    route=next;routeArgs=args;editor=null;clearTimeout(autosaveTimer);await renderRoute();window.scrollTo(0,0);return true;
  }
  async function goBack(){const opened=document.querySelector('dialog[open]');if(opened){opened.close();return;}const last=history.pop();if(last && !await navigate(last.route,last.args,false))history.push(last);}
  function routeFor(raw){
    let u;try{u=new URL(raw,SITE);}catch{return null;}
    if(u.origin!==SITE)return {external:u.href};
    const p=u.pathname.replace(/\/+$/,'')||'/';
    const aliases={'/buscar':'catalog','/publicar':'publish','/perfil':'account','/mi-cuenta':'account','/login':'account','/notificaciones':'notices','/favoritos':'favorites','/app-almacenamiento':'settings','/configuracion':'settings','/ayuda':'help','/planes':'plans','/crm-msv':'crm','/crm':'crm'};
    Object.assign(aliases,{'/inmobiliaria':'properties','/espacios-publicitarios':'plans','/anuncios':'catalog','/recientes':'catalog','/estadisticas':'metrics','/correo':'mail','/gmail':'mail','/registro':'account','/mi-perfil-local':'localProfile'});
    if(['/vistas-desde-el-inicio','/vistas-24-horas','/anuncios-24-horas','/anuncios-desde-el-inicio','/analitica/pais','/vistas'].includes(p))return {route:'metrics',args:{source:p==='/vistas'?'listings':'site',period:p.includes('24-horas')?'day':'ever'}};
    if(aliases[p])return {route:aliases[p]};
    if(p==='/directorios'&&u.searchParams.get('sector'))return {route:'sector-'+u.searchParams.get('sector')};
    const found=Object.entries(bundle.paths||{}).find(([,path])=>new URL(path,SITE).pathname.replace(/\/+$/,'')===p.replace(/\/+$/,''));
    if(found)return {route:found[0]};
    const listing=(state.catalog||[]).find(item=>{try{return new URL(item.url,SITE).pathname.replace(/\/+$/,'')===p;}catch{return false;}});
    if(listing)return {route:'listing',args:{id:listing.id}};
    if(/^\/(category|categoria)\//.test(p))return {route:'catalog',args:{query:decodeURIComponent(p.split('/').at(-1)||'').replaceAll('-',' ')}};
    if(p.startsWith('/anuncios/')){const match=(state.catalog||[]).find(row=>new URL(row.url,SITE).pathname.split('/').filter(Boolean).at(-1)===p.split('/').at(-1));if(match)return {route:'listing',args:{id:match.id}};}
    return {route:'unavailable',args:{url:u.href}};
  }
  async function follow(raw){const dest=routeFor(raw);if(!dest)return;if(dest.external)return call('open:external',{url:dest.external});return navigate(dest.route,dest.args||{});}
  function card(title,subtitle){const node=el('section',null,'desktop-card');node.append(el('h1',title));if(subtitle)node.append(el('p',subtitle,'desktop-muted'));return node;}
  function actions(...buttons){const box=el('div',null,'desktop-actions');box.append(...buttons);return box;}
  function empty(text){return el('p',text,'desktop-empty');}
  function statusBadge(status){return el('span',t(status),`desktop-badge state-${status}`);}
  function originalNotice(source='es'){return el('p',source==='es'?t('originalLanguage'):`${t('downloadedLanguage')}: ${localeNames[source]||source}`,'desktop-language-note');}

  async function renderRoute(options){
    const view=options?.view;window.UMA_WORKSPACE.dispose();
    if(crmView){crmView.dispose();crmView=null;}
    const ticket=++renderId;clearInterval(sliderTimer);editor=null;paintChrome();
    const main=$('local-content');main.setAttribute('aria-busy','true');
    try{
      if(bundle.pages?.[route]){
        const key=route,result=await call('page:get',{route:key,lang:language});
        if(ticket!==renderId)return;
        if(result?.blocked){disposePageActions();publicChrome=null;window.UMA_PUBLIC_VIEW.bundled();paintChrome();main.replaceChildren(card(t('notDownloaded')));}
        else if(result?.generation){
          try{await window.UMA_PUBLIC_VIEW.apply(result,()=>{publicChrome=result;paintChrome();paintPublicPage(result.html,result.updatedAt,result.sourceLanguage||result.language);},()=>ticket===renderId);}
          catch(error){if(ticket!==renderId)return;await paintBundledPage(key,ticket);}
        }else{await paintBundledPage(key,ticket);}
      }else{
        disposePageActions();publicChrome=null;window.UMA_PUBLIC_VIEW.bundled();paintChrome();main.replaceChildren();
        switch(route){
          case 'localProfile':case 'mail':case 'metrics':
            await window.UMA_WORKSPACE.mount(main,route,{el,button,card,actions,state,tell,language,call,isCurrent:()=>ticket===renderId,args:routeArgs});break;
          case 'catalog':renderCatalog(main);break;
          case 'favorites':renderCatalog(main,true);break;
          case 'listing':renderListing(main);break;
          case 'publish':renderEditor(main);break;
          case 'crm':crmView=await window.UMA_CRM.mount(main,{call,language,navigate,owner:state.accountId});break;
          case 'drafts':renderDrafts(main,false);break;
          case 'queue':renderDrafts(main,true);break;
          case 'account':renderAccount(main);break;
          case 'notices':renderNotices(main);break;
          case 'settings':renderSettings(main);break;
          case 'help':{const c=card(t('help'),t('helpText'));c.append(button(t('settings'),()=>navigate('settings')));main.append(c);break;}
          default:{const c=card(t('notDownloaded'));c.append(button(t('catalog'),()=>navigate('catalog')));if(routeArgs.url)c.append(button(t('openOnline'),()=>call('open:external',{url:routeArgs.url})));main.append(c);}
        }
      }
    }catch(error){if(ticket===renderId){disposePageActions();const c=card(t('error'),message(error));c.append(button(t('retry'),renderRoute));main.replaceChildren(c);}}
    finally{if(ticket===renderId){main.setAttribute('aria-busy','false');restoreView(view);}}
  }
  async function paintBundledPage(key,ticket){
    if(!packagedPages.has(key)){const response=await fetch('assets/pages/'+encodeURIComponent(key)+'.html');if(!response.ok)throw new Error(t('notDownloaded'));packagedPages.set(key,await response.text());}
    if(ticket!==renderId)return;publicChrome=null;window.UMA_PUBLIC_VIEW.bundled();paintChrome();paintPublicPage(packagedPages.get(key),bundle.captured,'es');
  }
  function disposePageActions(){pageActions?.dispose();pageActions=null;}
  function paintPublicPage(html,date,sourceLanguage){
    disposePageActions();
    const main=$('local-content'),content=el('div',null,'desktop-public-content');hydrateMarkup(content,html);
    const stamp=el('div',null,'desktop-snapshot');stamp.append(el('small',`${t('savedCopy')} · ${time(date||bundle.captured)}`),el('small',t('snapshotNote')));
    main.replaceChildren(stamp);if(sourceLanguage!==language)main.append(originalNotice(sourceLanguage));main.append(content);
    // Local search is explicit; forms in saved markup never submit to a network endpoint.
    if(route==='videos'){
      const link=[...content.querySelectorAll('a[data-link]')].find(a=>a.dataset.link?.endsWith('/pharmacie-du-port/'));
      if(link){const player=el('video',null,'workspace-video');player.controls=true;player.preload='metadata';player.src='assets/media/pharmacie-du-port.mp4';link.before(player);}
    }
    for(const form of content.querySelectorAll('form'))form.addEventListener('submit',e=>{e.preventDefault();navigate('catalog',{query:form.querySelector('input[type="search"],input[type="text"]')?.value||''});});
    for(const box of content.querySelectorAll('.mv-hero-search,.u532search')){
      const query=box.querySelector('input');const submit=box.querySelector('button');
      if(submit)submit.onclick=()=>navigate('catalog',{query:query?.value||''});
      if(query)query.addEventListener('keydown',e=>{if(e.key==='Enter'){e.preventDefault();navigate('catalog',{query:query.value});}});
    }
    const slides=[...content.querySelectorAll('.uma519-desktop .uma515-slide')];
    if(slides.length){let i=0,paused=false;slides[0].classList.add('desktop-slide-active');sliderTimer=setInterval(()=>{if(paused||document.hidden)return;slides[i].classList.remove('desktop-slide-active');i=(i+1)%slides.length;slides[i].classList.add('desktop-slide-active');},6000);const pause=content.querySelector('.uma515-pause');if(pause){pause.onclick=()=>{paused=!paused;pause.textContent=paused?'▶':'Ⅱ';pause.setAttribute('aria-pressed',String(paused));};}}
    for(const selector of ['.uma-home-inmo-controls','.mv-v1186-featured-arrows']){const controls=content.querySelector(selector);if(!controls)continue;const section=controls.closest('section');const track=section?.querySelector('.uma-home-inmo-track,.mv-v1186-featured-viewport');if(track)controls.querySelectorAll('button').forEach((b,i)=>{b.onclick=()=>track.scrollBy({left:(i===0?-1:1)*track.clientWidth*.8,behavior:matchMedia('(prefers-reduced-motion:reduce)').matches?'auto':'smooth'});});}
    pageActions=window.UMA_PAGE_ACTIONS.attach(content,{route,language,navigate,call});
  }
  function normalizeText(value){return String(value||'').normalize('NFD').replace(/\p{Diacritic}/gu,'').toLocaleLowerCase(language);}
  function catalogStamp(container){
    const captured=Number(state.catalogCapturedAt)||0,source=state.catalogLanguage||language;
    if(captured||state.catalogBundled)container.append(el('p',[t(state.catalogBundled?'bundledCatalog':'savedCopy'),captured?time(captured):''].filter(Boolean).join(' · '),'desktop-muted desktop-catalog-stamp'));
    if(source!==language)container.append(originalNotice(source));
    if(state.catalogBundled)container.append(el('p',t('snapshotNote'),'desktop-muted'));
  }
  function renderCatalog(main,favoritesOnly=false){
    const c=card(t(favoritesOnly?'favorites':'catalog'),t(favoritesOnly?'savedFavorites':'searchLocal'));
    catalogStamp(c);
    const controls=el('div',null,'desktop-search');const input=el('input');input.id='catalog-query';input.type='search';input.placeholder=t('searchPlaceholder');input.setAttribute('aria-label',t('search'));input.value=routeArgs.query||'';
    const category=el('select');category.id='catalog-category';category.setAttribute('aria-label',t('category'));category.add(new Option(t('allCategories'),''));
    const rows=(state.catalog||[]).filter(x=>!favoritesOnly||(state.favorites||[]).map(String).includes(String(x.id)));
    const itemCategories=item=>Array.isArray(item.category)?item.category.map(String):item.category?[String(item.category)]:[];
    const categories=[...new Set(rows.flatMap(itemCategories))].sort((a,b)=>a.localeCompare(b));
    for(const value of categories)category.add(new Option(value,value));
    if(routeArgs.category&&!categories.includes(routeArgs.category))category.add(new Option(routeArgs.category,routeArgs.category));
    category.value=routeArgs.category||'';
    const results=el('div',null,'desktop-listings');const count=el('p',null,'desktop-muted');
    function filter(){routeArgs={...routeArgs,query:input.value,category:category.value};const query=normalizeText(input.value);const found=rows.filter(x=>normalizeText([x.title,x.body,x.excerpt,x.category].join(' ')).includes(query)&&(!category.value||itemCategories(x).includes(category.value)));count.textContent=`${found.length} / ${rows.length}`;results.replaceChildren();if(!found.length)results.append(empty(rows.length?t('noResults'):t('emptyCatalog')));for(const item of found)results.append(listingCard(item));}
    const search=button(t('search'),filter);search.id='catalog-search';
    input.oninput=filter;category.onchange=filter;controls.append(input,category,search);c.append(controls,count,results);main.append(c);filter();
    if(!rows.length)c.append(button(t('sync'),()=>call('sync')));
  }
  function listingCard(item){
    const row=el('article',null,'desktop-listing');const image=el('img');image.alt='';image.loading='lazy';setPublicImage(image,item.localImage,packagedImage(item.image));
    const details=el('div');details.append(el('h2',item.title),el('p',plainText(item.excerpt||item.body||'').slice(0,180)));
    if(item.price!==undefined&&item.price!=='')details.append(el('strong',`${item.price} ${item.currency||'XAF'}`,'desktop-price'));
    const favorite=(state.favorites||[]).map(String).includes(String(item.id));
    const open=button(t('open'),()=>navigate('listing',{id:item.id}));open.dataset.focusKey=`listing-open-${item.id}`;
    const toggle=button(t(favorite?'removeFavorite':'addFavorite'),()=>call('favorite:toggle',{id:String(item.id)}),'desktop-button secondary');toggle.dataset.focusKey=`listing-favorite-${item.id}`;
    details.append(actions(open,toggle));row.append(image,details);return row;
  }
  function packagedImage(url){const file=bundle.imageMap?.[url]||bundle.imageMap?.[String(url||'').split('?')[0]];return file&&bundle.images?.includes(file)&&/^[\w.-]+$/.test(file)?`assets/img/${file}`:'';}
  function plainText(html){const node=document.createElement('div');node.innerHTML=DOMPurify.sanitize(String(html||''),{ALLOWED_TAGS:[],ALLOWED_ATTR:[]});return node.textContent||'';}
  function renderListing(main){
    const item=(state.catalog||[]).find(x=>String(x.id)===String(routeArgs.id));if(!item){main.append(card(t('notDownloaded')));return;}
    const c=card(item.title);catalogStamp(c);const image=el('img',null,'desktop-detail-image');image.alt=item.title;setPublicImage(image,item.localImage,packagedImage(item.image));c.append(image);
    if(String(item.id)==='849'){const player=el('video',null,'workspace-video');player.controls=true;player.preload='metadata';player.src='assets/media/pharmacie-du-port.mp4';c.append(player);}
    if(item.price!==undefined&&item.price!=='')c.append(el('strong',`${item.price} ${item.currency||'XAF'}`,'desktop-price'));
    const text=el('div',null,'desktop-listing-body');hydrateMarkup(text,item.body||item.excerpt||'');c.append(text,el('p',t('snapshotNote'),'desktop-muted'));
    const favorite=(state.favorites||[]).map(String).includes(String(item.id));
    const toggle=button(t(favorite?'removeFavorite':'addFavorite'),()=>call('favorite:toggle',{id:String(item.id)}));toggle.dataset.focusKey=`listing-favorite-${item.id}`;
    const online=button(t('openOnline'),()=>call('open:external',{url:item.url}),'desktop-button secondary');online.dataset.focusKey=`listing-online-${item.id}`;
    c.append(actions(toggle,online));main.append(c);
  }
  function renderDrafts(main,onlyPending){
    const c=card(t(onlyPending?'queue':'drafts'));const rows=onlyPending?pending():(state.drafts||[]);
    if(state.guestPublishing?.lastError)c.append(el('p',state.guestPublishing.lastError,'desktop-error'));
    c.append(actions(button(t('newDraft'),()=>navigate('publish')),button(t('sync'),()=>call('sync'),'desktop-button secondary')));
    if(!onlyPending)c.append(button(t('importDraft'),importDraft,'desktop-button secondary'));
    if(!rows.length)c.append(empty(t('empty')));
    for(const d of rows){const row=el('article',null,'desktop-row');row.append(el('h2',d.fields?.title||t('draft')),statusBadge(d.state),el('small',time(d.updatedAt)));
      if(d.lastError)row.append(el('p',d.lastError,'desktop-error'));
      if(d.receipt)row.append(el('p',receiptText(d.receipt),'desktop-muted'));
      row.append(actions(button(t(d.state==='draft'?'edit':'details'),()=>navigate('publish',{id:d.id})),...(['queued','auth_required'].includes(d.state)&&!d.attempts?[button(t('cancelQueue'),()=>call('draft:unqueue',{id:d.id}),'desktop-button secondary')]:[]),...(['draft','rejected'].includes(d.state)?[button(t('delete'),()=>confirmAction(t('deleteConfirm'),()=>call('draft:delete',{id:d.id})),'desktop-button danger')]:[])));c.append(row);
    }appendGuestDrafts(c,onlyPending);main.append(c);
  }
  function receiptText(receipt){if(receipt.kind==='guest')return window.UMA_GUEST_UI.receiptText(receipt,language);const id=receipt.post_id||receipt.postId;const status=receipt.post_status||receipt.status;return [t('received'),id?`#${id}`:'',status||'',t('serverReview')].filter(Boolean).join(' · ');}
  function renderEditor(main){
    const old=draftFor(routeArgs.id),locked=old&&old.state!=='draft';
    const c=card(old?.fields?.title||t('newDraft'),t('localDraftHint'));c.append(el('p',state.profile?t('privateData'):t('guestDraft'),'desktop-muted'));
    const status=el('div',null,'desktop-editor-state');status.id='editor-state';c.append(status);
    const form=el('form');form.id='draft-form';form.noValidate=true;form.addEventListener('submit',e=>e.preventDefault());
    const essential=['title','content','excerpt','category_id','subcategory_id','mv_condition','mv_price','mv_currency','mv_country','mv_city','mv_address','mv_phone','mv_whatsapp','mv_email'];
    const advanced=el('details',null,'desktop-advanced');advanced.append(el('summary',t('extraFields')));
    for(const f of schema){
      if(f.type==='file')continue;
      const wrapper=el('div',null,`desktop-field ${f.type==='checkbox'?'checkbox-field':''}`);const id=`field-${f.name.replace(/[^\w-]/g,'')}`;
      const label=el('label',translatedField(f));label.htmlFor=id;
      const input=el(f.type==='select'?'select':f.type==='textarea'?'textarea':'input');input.id=id;input.dataset.field=f.name;input.name=f.name;input.required=!!f.required;input.disabled=!!locked;
      if(input.tagName==='INPUT')input.type=['text','tel','email','url','number','checkbox','date'].includes(f.type)?f.type:'text';
      if(f.type==='textarea')input.rows=f.name==='content'?5:3;
      for(const opt of window.UMA_FORM_UI.options(f,language))input.add(new Option(opt.label,opt.value));
      const value=old?.fields?.[f.name];if(f.type==='checkbox')input.checked=value==='1'||value===true;else if(value!=null){if(input.tagName==='SELECT')window.UMA_FORM_UI.preserveChoice(input,value,language);else input.value=String(value);}
      if(f.type==='checkbox')wrapper.append(input,label);else wrapper.append(label,input);
      if(f.name==='mv_country'){const choices=el('datalist');choices.id='draft-country-options';for(const row of countries){const option=el('option');option.value=row.labels[language]||row.labels.es;choices.append(option);}input.setAttribute('list',choices.id);wrapper.append(choices);if(!old&&state.onboarding?.country){const preferred=countries.find(row=>row.code===state.onboarding.country);if(preferred)input.value=preferred.labels[language]||preferred.labels.es;}}
      if(f.name==='mv_accept_responsibility')continue;
      if(essential.includes(f.name))form.append(wrapper);else advanced.append(wrapper);
    }
    form.append(advanced);
    const responsibility=schema.find(x=>x.name==='mv_accept_responsibility');
    if(responsibility){const row=el('div',null,'desktop-field checkbox-field responsibility');const input=el('input');input.type='checkbox';input.id='field-responsibility';input.name=responsibility.name;input.dataset.field=responsibility.name;input.required=true;input.disabled=!!locked;input.checked=old?.fields?.[responsibility.name]==='1';const label=el('label',window.UMA_FORM_UI.label(responsibility,language));label.htmlFor=input.id;row.append(input,label);form.append(row);}
    const cat=form.querySelector('[data-field="category_id"]'),sub=form.querySelector('[data-field="subcategory_id"]'),groups=schema.find(f=>f.name==='subcategory_id')?.byCategory;
    if(state.accountId==='guest')window.UMA_GUEST_UI.append(form,{fields:old?.fields,locked:!!locked,language});
    if(cat&&sub&&groups){const update=(prior='')=>window.UMA_FORM_UI.populateSubcategories(cat,sub,groups,prior,language);update(old?.fields?.subcategory_id||'');cat.addEventListener('change',()=>{update();markDirty();});}
    form.addEventListener('input',markDirty);form.addEventListener('change',markDirty);
    editor={id:old?.id||'',dirty:false,revision:0,locked:!!locked,accountId:state.accountId};
    const attachments=el('div',null,'desktop-attachments');attachments.id='draft-attachments';
    c.append(form,el('h2',t('photos')),el('p',t('firstPhoto'),'desktop-muted'),attachments);
    if(language!=='es')c.append(el('p',window.UMA_FORM_UI.message('subcategoryOriginal',language),'desktop-language-note'));
    if(!locked){
      c.append(actions(button(t('addPhotos'),async b=>{b.disabled=true;try{await saveEditor(true);if(editor?.id)await call('draft:attach',{id:editor.id});}finally{b.disabled=false;}}),button(t('save'),async()=>{await saveEditor(true);tell(t('saved'));},'desktop-button secondary'),button(t('submit'),async b=>{b.disabled=true;try{await submitDraft();}finally{b.disabled=false;}},'desktop-button primary')));
    }else if(['queued','auth_required'].includes(old.state)&&!old.attempts)c.append(button(t('cancelQueue'),async()=>{await call('draft:unqueue',{id:old.id});await navigate('publish',{id:old.id},false);},'desktop-button secondary'));
    c.append(actions(button(t('returnDrafts'),()=>navigate('drafts'),'desktop-button secondary'),button(t('viewQueue'),()=>navigate('queue'),'desktop-button secondary')));
    c.append(button(t('exportDraft'),async()=>{await saveEditor(true);const r=await call('draft:export',{id:editor.id});if(r.exported)tell(t('exportDone'));},'desktop-button secondary'));
    if(old?.receipt?.kind==='guest'&&old.receipt.activationAvailable)c.append(button(window.UMA_GUEST_UI.message('activate',language),()=>call('guest:activation',{id:old.id}),'desktop-button secondary'));
    if(old?.receipt?.kind==='guest'&&old.receipt.publication_url)c.append(button(window.UMA_GUEST_UI.message('publication',language),()=>call('open:external',{url:old.receipt.publication_url}),'desktop-button secondary'));
    if(!old||old.state!=='received')appendReminder(c);
    main.append(c);renderAttachments();updateEditorStatus();updateReminderStatus();
  }
  function translatedField(f){return window.UMA_FORM_UI.label(f,language);}
  function markDirty(){if(!editor||editor.locked)return;editor.dirty=true;editor.revision++;clearTimeout(autosaveTimer);autosaveTimer=setTimeout(()=>saveEditor().catch(showError),650);}
  function readFields(){const result={};for(const input of document.querySelectorAll('#draft-form [data-field]'))result[input.dataset.field]=input.type==='checkbox'?(input.checked?'1':''):input.value;return result;}
  function saveEditor(force=false){
    if(!editor||editor.locked||(!editor.dirty&&!force))return saving;
    const session=editor,fields=readFields(),revision=editor.revision;
    saving=saving.catch(()=>{}).then(async()=>{
      if(session!==editor||session.accountId!==state.accountId)throw new Error(t('leaveUnsaved'));
      const existing=new Set((state.drafts||[]).map(d=>d.id));
      const response=await call('draft:save',{...(session.id?{id:session.id}:{}),fields});
      if(!session.id){const created=response?.savedDraftId?draftFor(response.savedDraftId):(state.drafts||[]).find(d=>!existing.has(d.id));if(!created)throw new Error(t('error'));session.id=created.id;routeArgs={id:created.id};}
      if(session.revision===revision)session.dirty=false;updateEditorStatus();return session.id;
    });return saving;
  }
  async function flushEditor(){clearTimeout(autosaveTimer);try{await window.UMA_WORKSPACE?.flush();if(crmView&&await crmView.flush()===false)return false;await saveEditor();await saving;return true;}catch(error){showError(t('leaveUnsaved')+' '+message(error));return false;}}
  async function submitDraft(){
    const form=$('draft-form');if(!form.reportValidity()){tell(t('fieldRequired'),true);return;}
    await saveEditor(true);const draft=draftFor(editor?.id);
    if(!draft?.attachments?.some(a=>String(a.mime).startsWith('image/'))){tell(t('imageRequired'),true);return;}
    await call('draft:queue',{id:draft.id});await navigate('queue');
  }
  function renderAttachments(){
    const box=$('draft-attachments');if(!box||!editor)return;box.replaceChildren();
    const draft=draftFor(editor.id);for(const a of draft?.attachments||[]){const item=el('div',null,'desktop-attachment');const src=safeMedia(a.url);if(src&&String(a.mime).startsWith('image/')){const img=el('img');img.src=src;img.alt=a.name;img.onerror=()=>{img.remove();};item.append(img);}else if(src&&String(a.mime).startsWith('video/')){const video=el('video');video.src=src;video.controls=true;video.preload='metadata';video.setAttribute('aria-label',a.name);item.append(video);}item.append(el('span',a.name),el('small',bytes(a.size)));if(!editor.locked)item.append(button(t('remove'),()=>call('attachment:remove',{id:editor.id,attachmentId:a.id}),'desktop-button secondary'));box.append(item);}
  }
  function updateEditorStatus(){const box=$('editor-state');if(!box||!editor)return;const draft=draftFor(editor.id);box.replaceChildren(statusBadge(draft?.state||'draft'));if(draft?.updatedAt)box.append(el('small',`${t('saved')} · ${time(draft.updatedAt)}`));if(draft?.lastError)box.append(el('p',draft.lastError,'desktop-error'));if(draft?.receipt)box.append(el('p',receiptText(draft.receipt)));}
  function updateAuthorization(){
    const pending=authorization;if(!pending)return;
    const expiresAt=Number(state.sessionExpiresAt)||0;
    if(state.profile&&(state.accountId!==pending.accountId||(expiresAt&&expiresAt!==pending.expiresAt))){
      authorization=null;
      if($('panel').open&&$('panel').dataset.kind==='authorization')$('panel').close();
      tell(t('authorizationConnected'));return;
    }
    const phase=state.connection?.authorizationState;
    if(!['waiting','expired','error'].includes(phase)||phase===pending.phase)return;
    pending.phase=phase;
    pending.error=phase==='error'?state.connection?.lastError||t('authorizationFailed'):'';
    if(pending.grant&&$('panel').open&&$('panel').dataset.kind==='authorization')renderAuthorization();
  }
  function renderAuthorization(){
    const pending=authorization;if(!pending?.grant)return;
    const waiting=pending.phase==='waiting';
    const nodes=[el('p',waiting?t('authWait'):pending.phase==='expired'?t('authorizationExpired'):pending.error||t('authorizationFailed'))];
    if(waiting){
      if(pending.grant.user_code)nodes.push(el('strong',pending.grant.user_code,'desktop-auth-code'));
      if(pending.grant.verification_uri)nodes.push(button(t('open'),()=>call('open:external',{url:pending.grant.verification_uri})));
    }else nodes.push(button(t('retry'),startAuth),button(t('close'),()=>$('panel').close(),'desktop-button secondary'));
    showPanel(t(state.profile?'renewConnection':'login'),nodes,'authorization');
  }
  async function startAuth(b){
    if(!await flushEditor())return;if(b)b.disabled=true;
    const pending={accountId:state.accountId,expiresAt:Number(state.sessionExpiresAt)||0,phase:'waiting',grant:null,error:''};authorization=pending;
    try{
      const result=await call('auth:start');if(authorization!==pending)return;
      pending.grant=result;updateAuthorization();if(authorization===pending)renderAuthorization();
    }catch(error){if(authorization===pending)authorization=null;throw error;}
    finally{if(b)b.disabled=false;}
  }
  function renderAccount(main){
    const c=card(t('account'));
    if(state.profile){
      c.append(el('h2',state.profile.name));if(state.profile.email)c.append(el('p',state.profile.email));
      if(state.connection?.authRequired)c.append(el('p',t('renewConnectionHint'),'desktop-session-warning'));
      else if(Number(state.sessionExpiresAt)>0)c.append(el('p',`${t('sessionValidUntil')}: ${time(state.sessionExpiresAt)}`,'desktop-muted'));
      const renew=button(t('renewConnection'),startAuth,state.connection?.authRequired?'desktop-button primary':'desktop-button secondary');renew.id='account-renew';
      c.append(el('p',t('logoutHint'),'desktop-muted'),actions(renew,button(t('logout'),()=>confirmAction(t('logoutConfirm'),()=>call('auth:logout')),'desktop-button secondary')));
    }else c.append(el('h2',t('guest')),el('p',t('guestDraft')),button(t('login'),startAuth,'desktop-button primary'));
    const bridge=state.connection?.bridgeAvailable;
    c.append(el('p',t(bridge===true?'bridgeReady':bridge===false?'bridgeMissing':'bridgeUnknown'),'desktop-muted desktop-bridge-state'));
    c.append(actions(...['localProfile','crm','mail','metrics','drafts','queue','favorites','notices','settings'].map(key=>button(t(key),()=>navigate(key),'desktop-button secondary'))));appendGuestDrafts(c);appendAccountCollections(c);main.append(c);
  }
  function appendGuestDrafts(c,onlyPending=false){
    const rows=(state.guestDrafts||[]).filter(d=>!onlyPending||['queued','sending','auth_required','conflict','rejected'].includes(d.state));
    if(!state.profile||!rows.length)return;c.append(el('h2',t('guestDraftsAvailable')),el('p',t('guestPendingAccount'),'desktop-muted'));
    for(const d of rows){const row=el('article',null,'desktop-row');row.append(el('strong',d.fields?.title||t('draft')),statusBadge(d.state),el('small',time(d.updatedAt)));
      if(d.receipt)row.append(el('p',receiptText(d.receipt)));if(d.lastError)row.append(el('p',d.lastError,'desktop-error'));
      if(d.state==='draft'&&!d.attempts)row.append(button(t('copyGuest'),async()=>{const copied=await call('draft:adopt',{id:d.id});await navigate('publish',{id:copied.savedDraftId});}));c.append(row);}
  }
  function renderNotices(main){
    const c=card(t('notices'));if(!(state.notices||[]).length)c.append(empty(t('noNotices')));
    for(const n of state.notices||[]){const row=el('article',null,`desktop-row ${n.read?'notice-read':'notice-unread'}`);row.append(el('h2',n.title),el('p',n.body),el('small',time(n.time)));const buttons=[];if(!n.read)buttons.push(button(t('markRead'),()=>call('notice:read',{id:n.id})));if(n.url)buttons.push(button(t('open'),async()=>{await call('notice:read',{id:n.id});await follow(n.url);},'desktop-button secondary'));if(buttons.length)row.append(actions(...buttons));c.append(row);}c.append(button(t('settings'),()=>navigate('settings'),'desktop-button secondary'));main.append(c);
  }
  function renderSettings(main){
    const edition=state.distribution||{channel:'installer',supportsAutoLaunch:true,supportsNsisUpdates:true};
    const c=card(t('settings'));const info=el('dl',null,'desktop-info');for(const [label,value] of [[t('version'),state.version],[t('distribution'),t('channel_'+edition.channel)],[t('storage'),bytes(state.stats?.bytes)],[t('catalog'),state.stats?.catalogCount??state.catalog?.length??0],[t('drafts'),state.stats?.draftCount??state.drafts?.length??0],[t('pendingCount'),pending().length],[t('lastSync'),time(state.connection?.lastSync)]])info.append(el('dt',label),el('dd',value));if(edition.packageVersion)info.append(el('dt',t('packageVersion')),el('dd',edition.packageVersion));c.append(info);
    if(edition.channel==='msix'){if(edition.testingOnly)c.append(el('p',t('msixTest'),'desktop-muted'));c.append(el('p',t('msixStorage'),'desktop-muted'));}
    if(edition.channel==='portable')c.append(el('p',t('portableStorage'),'desktop-muted'));
    const form=el('form');form.onsubmit=e=>e.preventDefault();
    const fields={};const add=(key,label,type,options)=>{const row=el('div',null,`desktop-field ${type==='checkbox'?'checkbox-field':''}`),input=el(type==='select'?'select':'input'),name=el('label',label);input.id='setting-'+key;name.htmlFor=input.id;if(type!=='select')input.type=type;for(const [value,text] of options||[])input.add(new Option(text,value));if(type==='checkbox'){input.checked=!!state.settings[key];row.append(input,name);}else{input.value=state.settings[key]??'';row.append(name,input);}fields[key]=input;form.append(row);return input;};
    add('language',t('language'),'select',Object.entries(localeNames));add('theme',t('theme'),'select',[['light',t('light')],['dark',t('dark')]]);
    for(const key of ['downloadImages','autoSync'])add(key,t(key),'checkbox');
    if(edition.supportsAutoLaunch)add('autoLaunch',t('autoLaunch'),'checkbox');else form.append(el('p',t('autoLaunchUnavailable'),'desktop-muted'));
    const limit=add('maxCacheMb',t('cacheLimit'),'number');limit.min='25';limit.max='4096';limit.step='1';
    form.append(button(t('saveSettings'),async()=>{if(!form.reportValidity())return;const values={};for(const [key,input] of Object.entries(fields))values[key]=input.type==='checkbox'?input.checked:input.type==='number'?Number(input.value):input.value;await call('settings:update',values);tell(t('settingsSaved'));}));c.append(form);
    window.UMA_PERMISSIONS.append(c,{call,snapshot:state,language});
    c.append(el('h2',t('storage')),el('p',t('clearCacheHint'),'desktop-muted'),actions(button(t('sync'),()=>call('sync')),button(t(state.settings.autoSync===false?'resumeSync':'pauseSync'),async()=>{await call('settings:update',{autoSync:state.settings.autoSync===false});renderRoute();},'desktop-button secondary'),button(t('clearCache'),()=>confirmAction(t('clearConfirm'),async()=>{await call('cache:clear');renderRoute();}),'desktop-button secondary')));
    const updateLabel=edition.channel==='msix'&&!edition.testingOnly?'openStoreUpdates':edition.supportsNsisUpdates?'checkUpdates':'updateInstructions';
    const updateButtons=[button(t(updateLabel),async()=>{const r=await call('updates:check');tell(r?.messageKey?t(r.messageKey):r?.message||t('updateNone'));})];
    if(edition.supportsNsisUpdates)updateButtons.push(button(t('installUpdate'),async()=>{const r=await call('updates:install');if(r?.message)tell(r.message);},'desktop-button secondary'));
    updateButtons.push(button(t('diagnostics'),async()=>{const r=await call('diagnostics:export');if(r?.message)tell(r.message);},'desktop-button secondary'));
    c.append(el('h2',t('version')),actions(...updateButtons));
    c.append(actions(button(t('help'),()=>navigate('help'),'desktop-button secondary'),button(t('guideRestart'),async()=>{welcomeDismissed=false;welcomeKey='';await call('welcome:restart');welcome();window.scrollTo(0,0);},'desktop-button secondary')));main.append(c);
  }
  async function importDraft(){
    if(!await flushEditor())return;const result=await call('draft:import');
    if(result.imported){tell(t(result.duplicate?'importDuplicate':'importDone'));await navigate('publish',{id:result.savedDraftId});}
  }
  function appendReminder(container){
    const section=el('section',null,'desktop-reminder');section.append(el('h2',t('reminderTitle')),el('p',t('reminderHint'),'desktop-muted'));
    const row=el('div',null,'desktop-field'),label=el('label',t('reminderAt')),input=el('input');input.type='datetime-local';input.id='draft-reminder-at';label.htmlFor=input.id;row.append(label,input);
    const saved=state.reminders?.find(item=>item.draftId===editor?.id);
    if(saved){const d=new Date(saved.dueAt);input.value=new Date(d.getTime()-d.getTimezoneOffset()*60000).toISOString().slice(0,16);}
    const status=el('p',null,'desktop-muted');status.id='draft-reminder-status';
    section.append(row,status,actions(button(t('reminderSet'),async()=>{if(!input.value){input.reportValidity();throw new Error(t('fieldRequired'));}const dueAt=new Date(input.value).getTime();await saveEditor(true);await call('reminder:set',{id:editor.id,dueAt});updateReminderStatus();}),button(t('reminderRemove'),async()=>{await saveEditor(true);await call('reminder:remove',{id:editor.id});input.value='';updateReminderStatus();},'desktop-button secondary')));container.append(section);
  }
  function updateReminderStatus(){
    const node=$('draft-reminder-status');if(!node)return;
    if(state.remindersError){node.textContent=state.remindersError;return;}
    const saved=state.reminders?.find(item=>item.draftId===editor?.id);
    node.textContent=saved?(saved.deliveredAt?t('reminderDelivered')+' · ':'')+time(saved.dueAt):t('reminderNone');
  }
  function appendAccountCollections(container){
    if(!state.profile)return;const account=state.accountView;
    container.append(el('h2',t('accountOffline')));
    if(!account){container.append(el('p',t('accountUnavailable'),'desktop-muted'));return;}
    for(const key of ['listings','requests','bookings']){
      const part=account.sections[key],box=el('section',null,'desktop-account-section');box.append(el('h3',t(key)));
      if(part.receivedAt)box.append(el('small',t('savedCopy')+' · '+time(part.receivedAt)));
      if(part.state==='unsupported')box.append(el('p',t('accountUnsupported'),'desktop-muted'));
      else if(part.state!=='ready')box.append(el('p',t('accountUnavailable'),'desktop-muted'));
      if(part.freshness==='stale')box.append(el('p',t('accountStale'),'desktop-muted'));
      if(part.complete!==true&&part.hasData)box.append(el('p',t('accountPartial'),'desktop-muted'));
      if(part.hasData&&!part.items?.length)box.append(el('p',t('accountEmpty'),'desktop-muted'));
      for(const item of part.items||[]){const row=el('article',null,'desktop-row');row.append(el('strong',item.title||('#'+item.id)),el('span',item.state));if(item.url)row.append(button(t('openOnline'),()=>call('open:external',{url:item.url}),'desktop-button secondary'));box.append(row);}
      container.append(box);
    }
  }
  function welcome(){
    if(!state)return;const progress=state.onboarding||{step:0,completed:false,country:''},box=$('welcome');
    if(progress.completed||welcomeDismissed){box.hidden=true;return;}
    const key=JSON.stringify([language,progress,state.settings.notifications,state.settings.background]);if(key===welcomeKey&&!box.hidden)return;welcomeKey=key;
    const step=Math.max(0,Math.min(7,Number(progress.step)||0));box.hidden=false;
    const logo=el('img');logo.src='assets/logo.png';logo.width=56;logo.height=56;logo.alt='Un Millón de Anuncios';
    box.replaceChildren(logo,el('small',t('guideStep')+' '+(step+1)+' / 8'),el('h2',t('guide'+step+'Title')),el('p',t('guide'+step+'Body')));
    if(step===0){const select=el('select');select.id='welcome-language';select.setAttribute('aria-label',t('language'));for(const [code,name] of Object.entries(localeNames))select.add(new Option(name,code));select.value=language;select.onchange=async()=>{if(!await flushEditor()){select.value=language;return;}call('settings:update',{language:select.value}).catch(showError);};box.append(select);}
    if(step===1){const label=el('label',t('guideCountry')),select=el('select');select.id='welcome-country';label.htmlFor=select.id;select.add(new Option('—',''));for(const row of countries)select.add(new Option(row.labels[language]||row.labels.es,row.code));select.value=progress.country||'';select.onchange=()=>call('welcome:update',{country:select.value}).catch(showError);box.append(label,select);}
    if(step===0||step===6)window.UMA_PERMISSIONS.append(box,{call,snapshot:state,language,compact:step===0});
    const buttons=[];
    if(step>0)buttons.push(button(t('guidePrevious'),()=>call('welcome:update',{step:step-1}),'desktop-button secondary'));
    buttons.push(button(step===7?t('welcomeDone'):t('guideNext'),()=>call('welcome:update',step===7?{step:7,completed:true}:{step:step+1})));
    const skip=button(t('guideSkip'),()=>call('welcome:update',{completed:true}),'desktop-button secondary');skip.dataset.welcomeSkip='true';buttons.push(skip);
    buttons.push(button(t('guideClose'),()=>{welcomeDismissed=true;box.hidden=true;},'desktop-button secondary'));box.append(actions(...buttons));
  }
  document.addEventListener('click',event=>{const a=event.target.closest('a[data-link],a[data-route]');if(!a)return;event.preventDefault();const promise=a.dataset.route?navigate(a.dataset.route):follow(a.dataset.link);Promise.resolve(promise).catch(showError);});
  $('close-panel').onclick=()=>$('panel').close();
  document.addEventListener('keydown',event=>{if(event.key==='s'&&(event.ctrlKey||event.metaKey)&&editor){event.preventDefault();saveEditor(true).then(()=>tell(t('saved'))).catch(showError);}if(event.altKey&&event.key==='ArrowLeft'){event.preventDefault();goBack();}});
  for(const event of ['online','offline'])window.addEventListener(event,()=>call('network:hint',{online:navigator.onLine}).catch(()=>{}));
  window.UMA_FLUSH=flushEditor;
  const transitionDialogs=new Map();
  const freezeTransitionDialogs=()=>{for(const dialog of document.querySelectorAll('dialog')){if(!transitionDialogs.has(dialog))transitionDialogs.set(dialog,dialog.inert);dialog.inert=true;}};
  const transitionObserver=new MutationObserver(freezeTransitionDialogs);
  window.UMA_ACCOUNT_TRANSITION={
    async begin(){document.body.inert=true;document.body.setAttribute('aria-busy','true');freezeTransitionDialogs();transitionObserver.observe(document.body,{childList:true,subtree:true,attributes:true,attributeFilter:['open']});return flushEditor();},
    end(){transitionObserver.disconnect();for(const [dialog,inert] of transitionDialogs)dialog.inert=inert;transitionDialogs.clear();document.body.inert=false;document.body.removeAttribute('aria-busy');}
  };
  window.addEventListener('beforeunload',event=>{if(editor?.dirty){event.preventDefault();event.returnValue='';saveEditor().catch(showError);}});
  setInterval(updateClock,1000);
  async function boot(){
    if(!window.uma?.call)throw new Error('La aplicación de escritorio no ha cargado su conexión local.');
    const [data,form,initial,countryData,formLabels]=await Promise.all([fetch('assets/bundle.json').then(r=>r.json()),fetch('assets/form.json').then(r=>r.json()),window.uma.call('state'),fetch('data/uma-countries.json').then(r=>r.json()),fetch('data/form-labels.json').then(r=>r.json())]);
    bundle=data;schema=form;countries=countryData.countries;window.UMA_FORM_UI.configure(formLabels,countryData);acceptState(initial);window.uma.onState(acceptState);await renderRoute();welcome();
  }
  boot().catch(error=>{const c=card('Un Millón de Anuncios',message(error));c.append(button('Reintentar',()=>location.reload()));$('local-content').replaceChildren(c);$('local-content').setAttribute('aria-busy','false');});
})();
