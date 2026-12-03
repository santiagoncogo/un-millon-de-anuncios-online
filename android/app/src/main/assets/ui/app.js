'use strict';
const words = {
 es:'Explorar|Recientes|Más|Con conexión|Sin conexión|Actualizar|Actualizando…|Buscar anuncios|Todas las categorías|Cargar más|Aún no hay anuncios descargados. Conéctate y pulsa Actualizar.|Ningún anuncio coincide con la búsqueda.|Las últimas diez páginas públicas que abras estarán disponibles aquí sin conexión.|Planes de publicación|Publicar un anuncio|Mi perfil|Mis guardados|Iniciar sesión con mi cuenta|Crear cuenta|Recuperar contraseña|Abrir en la web|Volver|Avisos de nuevas publicaciones|Activar avisos|Desactivar avisos|Activados en este dispositivo|Pendientes de registro|Desactivados|Permite las notificaciones en los ajustes del dispositivo.|Esta acción necesita conexión.|Todavía no hay una copia disponible en este dispositivo.|No se pudo actualizar. Puedes seguir consultando la copia del dispositivo.|Última descarga|Cuenta|Anuncios|No se pudo abrir el navegador.|Elegir idioma|Navegación',
 en:'Explore|Recent|More|Online|Offline|Refresh|Updating…|Search listings|All categories|Load more|No listings downloaded yet. Connect and tap Refresh.|No listings match your search.|The last ten public pages you open will be available here offline.|Listing plans|Post a listing|My profile|My saved listings|Sign in to my account|Create an account|Recover password|Open on the website|Back|New listing notifications|Enable notifications|Disable notifications|Enabled on this device|Registration pending|Disabled|Allow notifications in your device settings.|This action needs a connection.|There is no copy on this device yet.|Update failed. You can keep browsing the copy on this device.|Last download|Account|Listings|Could not open a browser.|Choose language|Navigation',
 fr:'Explorer|Récents|Plus|En ligne|Hors ligne|Actualiser|Mise à jour…|Rechercher une annonce|Toutes les catégories|Charger plus|Aucune annonce téléchargée. Connectez-vous et appuyez sur Actualiser.|Aucune annonce ne correspond.|Retrouvez ici hors ligne les dix dernières pages publiques consultées.|Formules de publication|Publier une annonce|Mon profil|Mes favoris|Me connecter|Créer un compte|Récupérer le mot de passe|Ouvrir sur le site|Retour|Alertes de nouvelles annonces|Activer les alertes|Désactiver les alertes|Activées sur cet appareil|Inscription en attente|Désactivées|Autorisez les notifications dans les réglages.|Une connexion est nécessaire.|Aucune copie disponible sur cet appareil.|Échec de la mise à jour. La copie locale reste disponible.|Dernier téléchargement|Compte|Annonces|Impossible d’ouvrir le navigateur.|Choisir la langue|Navigation',
 pt:'Explorar|Recentes|Mais|Com ligação|Sem ligação|Atualizar|A atualizar…|Pesquisar anúncios|Todas as categorias|Carregar mais|Ainda não há anúncios descarregados. Ligue-se e toque em Atualizar.|Nenhum anúncio corresponde à pesquisa.|As últimas dez páginas públicas consultadas ficarão disponíveis aqui sem ligação.|Planos de publicação|Publicar anúncio|O meu perfil|Os meus favoritos|Iniciar sessão|Criar conta|Recuperar palavra-passe|Abrir no site|Voltar|Avisos de novos anúncios|Ativar avisos|Desativar avisos|Ativados neste dispositivo|Registo pendente|Desativados|Permita notificações nas definições do dispositivo.|Esta ação precisa de ligação.|Ainda não há uma cópia neste dispositivo.|Falha na atualização. Pode continuar a consultar a cópia local.|Última transferência|Conta|Anúncios|Não foi possível abrir o navegador.|Escolher idioma|Navegação',
 zh:'浏览|最近浏览|更多|在线|离线|刷新|正在更新…|搜索广告|所有类别|加载更多|尚未下载广告。请连接网络并点按刷新。|没有匹配的广告。|最近浏览的十个公开页面可在这里离线查看。|发布套餐|发布广告|我的资料|我的收藏|登录我的账户|创建账户|找回密码|在网站中打开|返回|新广告通知|开启通知|关闭通知|已在此设备开启|等待注册|已关闭|请在设备设置中允许通知。|此操作需要联网。|此设备尚无可用副本。|更新失败。仍可浏览设备上保存的内容。|上次下载|账户|广告|无法打开浏览器。|选择语言|导航',
 ar:'استكشف|الأخيرة|المزيد|متصل|غير متصل|تحديث|جارٍ التحديث…|ابحث في الإعلانات|كل الفئات|تحميل المزيد|لم تُنزّل إعلانات بعد. اتصل بالإنترنت واضغط على تحديث.|لا توجد إعلانات مطابقة.|ستتوفر هنا آخر عشر صفحات عامة فتحتها للتصفح دون اتصال.|خطط النشر|نشر إعلان|ملفي الشخصي|محفوظاتي|تسجيل الدخول|إنشاء حساب|استعادة كلمة المرور|فتح الموقع|رجوع|تنبيهات الإعلانات الجديدة|تفعيل التنبيهات|إيقاف التنبيهات|مفعلة على هذا الجهاز|بانتظار التسجيل|متوقفة|اسمح بالتنبيهات في إعدادات الجهاز.|يتطلب هذا الإجراء اتصالاً بالإنترنت.|لا تتوفر نسخة على هذا الجهاز بعد.|تعذر التحديث. يمكنك متابعة تصفح النسخة المحفوظة.|آخر تنزيل|الحساب|الإعلانات|تعذر فتح المتصفح.|اختر اللغة|التنقل'
};
const keys='home recent more online offline refresh busy search all load empty none history plans publish profile saved login register recover original back notifications enable disable on pending off denied connection missing sync last account listings browser language nav'.split(' ');
const translations=Object.fromEntries(Object.entries(words).map(([lang,line])=>[lang,Object.fromEntries(line.split('|').map((v,i)=>[keys[i],v]))]));
const state={lang:'es',tab:'home',feed:{items:[]},recent:[],item:null,query:'',category:'',online:false,busy:false,push:'off',problem:''};
const by=id=>document.getElementById(id), t=k=>translations[state.lang][k]||k;
function el(tag,text,cls){const e=document.createElement(tag);if(text!==undefined)e.textContent=text;if(cls)e.className=cls;return e;}
function btn(text,fn,cls){const b=el('button',text,cls);b.type='button';b.onclick=fn;return b;}
function photo(x){const p=el('div',undefined,'photo');p.append(el('span','▧'));if(/^[a-f0-9]{64}$/.test(x.thumb||'')){const i=el('img');i.alt='';i.dataset.hash=x.thumb;i.onerror=()=>{i.hidden=true;};i.onload=()=>{i.hidden=false;};i.src='/thumb/'+x.thumb+'.webp';p.append(i);}return p;}
function price(x){if(!(x.price>0))return '';return new Intl.NumberFormat(state.lang).format(x.price)+' '+(x.currency||'');}
function card(x){const b=btn('',()=>Uma.openItem(x.id,x.lang),'card');if(x.id!=='plans')b.append(photo(x));const a=el('span',undefined,'text');a.append(el('b',x.id==='plans'?t('plans'):x.title));if(price(x))a.append(el('strong',price(x),'price'));if(x.place)a.append(el('small',x.place));b.append(a);return b;}
function fold(v){return String(v||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLocaleLowerCase(state.lang);}
function updateList(){
 const zone=by('results');if(!zone)return;
 const items=state.feed.items||[], query=fold(state.query.trim()), matches=items.filter(x=>(!state.category||(x.categories||[]).includes(state.category))&&(!query||fold([x.title,x.place,x.excerpt,...(x.categories||[])].join(' ')).includes(query)));
 zone.replaceChildren();if(!matches.length)zone.append(el('p',t(items.length?'none':'empty'),'empty'));
 else{const g=el('div',undefined,'grid');matches.forEach(x=>g.append(card(x)));zone.append(g);}
 if(state.feed.more){const b=btn(t('load'),()=>Uma.synchronize(true),'more');b.disabled=state.busy||!state.online;zone.append(b);}
}
function home(c){
 const h=el('div',undefined,'hero'),im=el('img');im.src='banner.webp';im.alt='Un Millón de Anuncios';h.append(im);c.append(h,el('h1',t('listings')));
 const fields=el('div',undefined,'controls'),q=el('input');q.type='search';q.placeholder=t('search');q.setAttribute('aria-label',t('search'));q.value=state.query;q.oninput=()=>{state.query=q.value;updateList();};
 const cat=el('select');cat.setAttribute('aria-label',t('all'));const any=el('option',t('all'));any.value='';cat.append(any);
 [...new Set((state.feed.items||[]).flatMap(x=>x.categories||[]))].sort((a,b)=>a.localeCompare(b,state.lang)).forEach(v=>{const o=el('option',v);o.value=v;cat.append(o);});
 cat.value=state.category;if(cat.selectedIndex<0){cat.value='';state.category='';}cat.onchange=()=>{state.category=cat.value;updateList();};
 fields.append(q,cat);c.append(fields);if(state.feed.updated)c.append(el('p',t('last')+' · '+new Date(state.feed.updated).toLocaleString(state.lang),'date'));
 const list=el('div');list.id='results';c.append(list);updateList();
}
function detail(c){const x=state.item;const d=el('article',undefined,'detail');d.append(btn('‹ '+t('back'),()=>window.umaBack(),'back'),el('h1',x.id==='plans'?t('plans'):x.title));if(x.thumb)d.append(photo(x));if(price(x))d.append(el('h2',price(x),'price'));if(x.place)d.append(el('p',x.place,'meta'));d.append(el('p',x.body||x.excerpt||''),btn(t('original'),()=>Uma.original(x.id,x.lang),'primary'));c.append(d);}
function more(c){c.append(el('h1',t('more')));const a=el('div',undefined,'actions');
 a.append(btn(t('plans'),()=>Uma.plans()),btn(t('publish'),()=>Uma.external('publish'),'primary'),el('h2',t('account')));
 for(const id of ['profile','saved','login','register','recover'])a.append(btn(t(id),()=>Uma.external(id)));
 const p=el('div',undefined,'panel');p.append(el('h2',t('notifications')),el('p',t(state.push)),btn(t(state.push==='off'?'enable':'disable'),()=>Uma.notifications(state.push==='off')));a.append(p);c.append(a);}
function status(){
 by('net').textContent=t(state.online?'online':'offline');by('net').className=state.online?'live':'';
 by('refresh').textContent=t(state.busy?'busy':'refresh');by('refresh').disabled=state.busy;
 by('message').textContent=state.problem?t(state.problem):'';
}
function draw(){
 const c=by('content');c.replaceChildren();by('lang').value=state.lang;by('lang').setAttribute('aria-label',t('language'));by('tabs').setAttribute('aria-label',t('nav'));
 document.documentElement.lang=state.lang;document.documentElement.dir=state.lang==='ar'?'rtl':'ltr';
 if(state.item)detail(c);else if(state.tab==='home')home(c);else if(state.tab==='recent'){
   c.append(el('h1',t('recent')),el('p',t('history'),'note'));const g=el('div',undefined,'grid');state.recent.forEach(x=>g.append(card(x)));c.append(g);
 }else more(c);
 by('tabs').replaceChildren();for(const [k,icon] of [['home','⌂'],['recent','◷'],['more','☰']]){
   const b=btn('',()=>{state.tab=k;state.item=null;state.problem='';draw();window.scrollTo(0,0);});b.append(el('span',icon),el('b',t(k)));if(state.tab===k)b.setAttribute('aria-current','page');by('tabs').append(b);
 }status();
}
window.umaEvent=(name,d)=>{
 if(name==='language'){if(!translations[d.lang])return;state.lang=d.lang;state.query='';state.category='';state.item=null;state.busy=false;state.problem='';draw();return;}
 if(d.lang && d.lang!==state.lang)return;
 if(name==='feed'){state.feed=d.feed;state.recent=d.recent;state.problem='';draw();}
 if(name==='detail'){state.item=d.item;state.recent=d.recent;state.problem='';draw();window.scrollTo(0,0);}
 if(name==='busy'){state.busy=d.value;status();const b=document.querySelector('.more');if(b)b.disabled=state.busy||!state.online;}
 if(name==='status'){const changed=state.push!==d.push;state.online=d.online;state.push=d.push;if(changed&&state.tab==='more'&&!state.item)draw();else status();const b=document.querySelector('.more');if(b)b.disabled=state.busy||!state.online;}
 if(name==='problem'){state.problem=d.reason==='permission'?'denied':d.reason;status();}
 if(name==='photo'){document.querySelectorAll('img[data-hash]').forEach(i=>{if(i.dataset.hash===d.id)i.src='/thumb/'+d.id+'.webp?ready=1';});}
};
window.umaBack=()=>{if(state.item){state.item=null;}else if(state.tab!=='home'){state.tab='home';}else{return false;}state.problem='';draw();window.scrollTo(0,0);return true;};
by('lang').onchange=e=>Uma.setLanguage(e.target.value);
by('refresh').onclick=()=>{state.problem=state.online?'':'connection';status();Uma.synchronize(false);};
draw();Uma.start();
