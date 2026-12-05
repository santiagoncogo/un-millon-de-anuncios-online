(() => {
  'use strict';
  const bundled=[...document.querySelectorAll('link[rel="stylesheet"]')].filter(link=>/\/assets\/(?:styles\/|wordpress\.css)/.test(new URL(link.href).pathname));
  const anchor=document.querySelector('link[href="desktop.css"]');
  const originalClasses=document.body.className;
  let active=[],generation='',serial=0;
  function classes(value){
    const dark=document.body.classList.contains('desktop-dark');
    document.body.className=value+' uma-windows'+(dark?' desktop-dark':'');
  }
  function bundledView(){serial++;for(const link of active)link.remove();active=[];generation='';for(const link of bundled)link.disabled=false;classes(originalClasses);}
  function localStyle(value){try{const url=new URL(value);return url.protocol==='uma:'&&url.hostname==='app'&&!url.search&&!url.hash&&/^\/public\/[a-f0-9]{32}\/[a-f0-9]{64}$/.test(url.pathname);}catch{return false;}}
  async function apply(page,paint,isCurrent){
    if(!page?.generation||!Array.isArray(page.styles)||!page.styles.length||page.styles.length>1200)throw new Error('Copia visual incompleta.');
    if(page.generation===generation&&active.length){if(isCurrent())paint();return;}
    const ticket=++serial,links=[];
    try{
      await Promise.all(page.styles.map(style=>new Promise((resolve,reject)=>{
        if(!localStyle(style.href)||typeof style.media!=='string')return reject(new Error('Estilos guardados no válidos.'));
        const link=document.createElement('link');link.rel='stylesheet';link.media='not all';link.href=style.href;link.dataset.publicGeneration=page.generation;links.push(link);
        const timer=setTimeout(()=>{link.onload=null;link.onerror=null;reject(new Error('No se pudo abrir el diseño guardado.'));},8000);
        link.onload=()=>{clearTimeout(timer);resolve();};link.onerror=()=>{clearTimeout(timer);reject(new Error('Falta un archivo del diseño guardado.'));};
        document.head.insertBefore(link,anchor);
      })));
      if(ticket!==serial||!isCurrent()){for(const link of links)link.remove();return;}
      // Commit styles and markup in the same task, after every stylesheet loaded.
      for(const link of bundled)link.disabled=true;
      for(const link of active)link.remove();
      active=links;generation=page.generation;links.forEach((link,index)=>{link.media=page.styles[index].media||'all';});
      classes(page.bodyClasses||'');paint();
    }catch(error){for(const link of links)link.remove();throw error;}
  }
  window.UMA_PUBLIC_VIEW=Object.freeze({apply,bundled:bundledView});
})();
