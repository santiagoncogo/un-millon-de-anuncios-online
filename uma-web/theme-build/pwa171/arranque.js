// Embedded before the Flutter loader, so even a missing JS file can show a recovery action.
// Never cache HTML, credentials or account state and never navigate without a user's action.
(() => {
  'use strict';
  const labels = {
    es:['UMA tarda en abrir','No se pudo cargar la aplicación.','Sin conexión. Comprueba la red antes de volver a intentarlo.','Conexión recuperada. Ya puedes volver a intentarlo.','Reintentar','Web clásica','Cerrar'],
    en:['UMA is taking longer to open','The app could not load.','You are offline. Check your connection before trying again.','Back online. You can now try again.','Try again','Classic website','Close'],
    fr:['UMA met du temps à s’ouvrir','Impossible de charger l’application.','Hors ligne. Vérifiez la connexion et réessayez.','Connexion rétablie. Vous pouvez réessayer.','Réessayer','Site classique','Fermer'],
    pt:['A UMA está a demorar a abrir','Não foi possível abrir a aplicação.','Sem ligação. Verifique a rede e tente novamente.','Ligação recuperada. Já pode tentar novamente.','Tentar de novo','Site clássico','Fechar'],
    zh:['UMA 启动时间较长','应用加载失败。','当前离线，请检查网络后重试。','已恢复联网，可以重试。','重试','经典网页','关闭'],
    ar:['يستغرق فتح UMA وقتًا أطول','تعذر تحميل التطبيق.','لا يوجد اتصال. تحقّق من الشبكة قبل إعادة المحاولة.','عاد الاتصال. يمكنك إعادة المحاولة الآن.','إعادة المحاولة','الموقع الكلاسيكي','إغلاق']
  };
  const requested = new URL(location.href).searchParams.get('mv_lang') || document.documentElement.lang.split('-')[0];
  const lang = Object.prototype.hasOwnProperty.call(labels, requested) ? requested : 'es';
  const l = labels[lang];
  let done=false, box=null, prompt=0;
  const late=setTimeout(() => show(0), 14000);
  const offline=()=>show(2);
  const online=()=>{if(prompt===2)show(3);};
  const fail=e=>{
    if(e.target?.tagName!=='SCRIPT' || !e.target.src)return;
    const url=new URL(e.target.src);
    if(url.origin===location.origin && /\/(flutter_bootstrap|main\.dart|canvaskit)\.js$/.test(url.pathname))show(1);
  };
  function finish(){
    if(done)return;
    done=true;clearTimeout(late);box?.remove();
    window.removeEventListener('error',fail,true);
    window.removeEventListener('offline',offline);
    window.removeEventListener('online',online);
    for(const evt of ['flutter-first-frame','pagehide','input','submit'])window.removeEventListener(evt,finish,true);
  }
  function show(value){
    if(done)return;
    if(value===0 && box)return;
    prompt=navigator.onLine===false?2:value;
    if(!document.body){
      document.addEventListener('DOMContentLoaded',()=>show(prompt),{once:true});return;
    }
    if(!box){
      box=document.createElement('aside');
      box.id='uma-start-recovery';box.lang=lang;box.dir=lang==='ar'?'rtl':'ltr';
      box.style.cssText='position:fixed;z-index:2147483646;top:50%;left:50%;transform:translate(-50%,-50%);box-sizing:border-box;width:min(460px,94vw);background:white;color:#133327;border:1px solid #b5d8c3;border-radius:16px;box-shadow:0 6px 30px #16352422;padding:20px;font:16px/1.5 system-ui,sans-serif;max-height:90vh;overflow:auto';
      const title=document.createElement('strong');title.textContent='Un Millón de Anuncios';
      title.style.cssText='display:block;font-size:18px;color:#08633a;border-inline-start:4px solid #19a560;padding-inline-start:10px';
      const text=document.createElement('p');text.setAttribute('role','status');text.style.margin='14px 0 18px';
      const bar=document.createElement('div');bar.style.cssText='display:flex;gap:6px;align-items:center;flex-wrap:wrap';
      const retry=document.createElement('button'),classic=document.createElement('a'),close=document.createElement('button');
      retry.type=close.type='button';
      retry.textContent=l[4];classic.textContent=l[5];close.textContent=l[6];
      retry.onclick=()=>{if(!done)location.reload();};close.onclick=finish;
      classic.href='/?uma2027=classic&mv_lang='+lang;classic.rel='noreferrer';
      for(const link of [retry,classic,close]){
        link.style.cssText='box-sizing:border-box;cursor:pointer;margin:0;font:600 15px/1.4 system-ui,sans-serif;padding:11px 9px;border-radius:10px;border:0;min-height:44px;background:#eef6f2;color:#08633a';
        bar.append(link);
      }
      retry.style.background='#08633a';retry.style.color='#fff';
      close.style.background='transparent';
      box.append(title,text,bar);document.body.append(box);
    }
    box.querySelector('p').textContent=l[prompt];
  }
  window.addEventListener('error',fail,true);
  window.addEventListener('offline',offline);
  window.addEventListener('online',online);
  for(const evt of ['flutter-first-frame','pagehide','input','submit'])window.addEventListener(evt,finish,true);
  if(navigator.onLine===false)offline();
})();
