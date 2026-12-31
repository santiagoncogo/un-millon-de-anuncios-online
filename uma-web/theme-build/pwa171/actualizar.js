(() => {
  'use strict';
  const scope = new URL('/wp-content/themes/uma-flutter-2027-theme/app/', location.origin);
  const here = '__UMA_BUILD__';
  const cacheId = '__UMA_CACHE__';
  const files = ['flutter_bootstrap.js','main.dart.js','manifest.json','actualizar.js',
    'flutter_service_worker.js','assets/FontManifest.json','assets/AssetManifest.bin',
    'canvaskit/canvaskit.js','canvaskit/canvaskit.wasm'];
  const messages = {
    es:['La actualización está preparada. ¿Recargar ahora? Guarda los cambios pendientes antes de continuar.','No se ha recargado la página. Comprueba tu conexión y vuelve a intentarlo.','Verificando archivos','Cancelar'],
    en:['The update is ready. Reload now? Save any changes first.','The page was not reloaded. Check your connection and try again.','Verifying files','Cancel'],
    fr:['Mise à jour prête. Actualiser maintenant ? Enregistrez vos modifications.','La page reste ouverte. Vérifiez la connexion et réessayez.','Vérification des fichiers','Annuler'],
    pt:['A atualização está pronta. Recarregar agora? Guarde as alterações primeiro.','Página mantida aberta. Verifique a ligação e tente de novo.','A verificar ficheiros','Cancelar'],
    ar:['التحديث جاهز. هل تريد إعادة التحميل الآن؟ احفظ أي تغييرات أولاً.','لم تتم إعادة تحميل الصفحة. تحقق من الاتصال وحاول مجدداً.','جارٍ التحقق من الملفات','إلغاء'],
    zh:['更新已就绪。现在重新加载吗？请先保存更改。','页面未重新加载。请检查网络并重试。','正在验证文件','取消']
  };
  const locale=()=>new URL(location.href || location.origin).searchParams.get('mv_lang') || document.documentElement.lang.split('-')[0];
  const label = i => (Object.prototype.hasOwnProperty.call(messages,locale())?messages[locale()]:messages.es)[i];
  const root = document.documentElement;
  if (location.protocol !== 'https:' || root.dataset.umaUpdater === 'ready') return;
  let active = false;
  const endpoint = file => new URL(file, scope);
  // Reject oversized responses while reading, including chunked and decompressed files.
  // Buffer no more than the size previously validated in the resources manifest.
  async function readBounded(response, limit) {
    const length = response.headers.get('Content-Length');
    if (length && !response.headers.get('Content-Encoding') &&
        (!/^\d+$/.test(length) || Number(length) > limit)) throw Error('length');
    if (!response.body?.getReader) {
      const bytes = await response.arrayBuffer();
      if (bytes.byteLength > limit) throw Error('size');
      return bytes;
    }
    const reader = response.body.getReader();
    try {
      const bytes = new Uint8Array(limit);
      let offset = 0;
      for (;;) {
        const {done,value} = await reader.read();
        if (done) return offset === limit ? bytes : bytes.subarray(0,offset);
        if (value.byteLength > limit-offset) {
          await reader.cancel();
          throw Error('size');
        }
        bytes.set(value,offset);
        offset += value.byteLength;
      }
    } finally {reader.releaseLock();}
  }
  const request = async (url, init, limit, cancellation) => {
    if(cancellation?.aborted)throw Error('cancelled');
    const controller = new AbortController();
    const abort=()=>controller.abort();
    cancellation?.addEventListener('abort',abort,{once:true});
    const timeout = setTimeout(abort, 40000);
    try {
      const result = await fetch(url, {credentials:'omit',mode:'same-origin',
        redirect:'error',signal:controller.signal,...init});
      if (result.status !== 200 || result.redirected) throw Error('http');
      if (init.cache === 'no-store' &&
          !/^application\/json(?:;|$)/i.test(result.headers.get('Content-Type') || '')) throw Error('json');
      return await readBounded(result,limit);
    } catch (error) {
      controller.abort();
      throw error;
    } finally {
      clearTimeout(timeout);
      cancellation?.removeEventListener('abort',abort);
    }
  };
  async function current(build, cancellation) {
    const url = endpoint('uma-recursos.json');
    url.searchParams.set('v', String(Date.now()));
    const bytes = await request(url, {cache:'no-store'}, 8192, cancellation);
    const doc = JSON.parse(new TextDecoder().decode(bytes));
    if (doc.schema !== 1 || doc.build !== build || !/^[1-9][0-9]{0,9}$/.test(doc.build) ||
        Number(build)>2147483647 || typeof doc.cache !== 'string' ||
        !new RegExp('^'+build+'(?:rc[1-9][0-9]{0,3})?$').test(doc.cache) ||
        !doc.files || Object.keys(doc.files).length !== files.length) throw Error('release');
    for(const file of files) {
      const f = doc.files[file];
      if (!f || typeof f.sha256 !== 'string' || !/^[a-f0-9]{64}$/.test(f.sha256) ||
          !Number.isSafeInteger(f.bytes) || f.bytes < 1 || f.bytes > 24000000) throw Error('manifest');
    }
    return doc;
  }
  async function verify(file, release, cancellation) {
    const url = endpoint(file);
    if (!file.startsWith('assets/') && !file.startsWith('canvaskit/')) url.searchParams.set('v',release.cache);
    const bytes = await request(url, {cache:'reload'}, release.files[file].bytes, cancellation);
    if(cancellation?.aborted)throw Error('cancelled');
    if(bytes.byteLength !== release.files[file].bytes) throw Error('size');
    const digest = new Uint8Array(await crypto.subtle.digest('SHA-256',bytes));
    const actual = Array.from(digest, x => x.toString(16).padStart(2,'0')).join('');
    if (actual !== release.files[file].sha256) throw Error('integrity');
  }
  async function worker(buildTag) {
    if (!navigator.serviceWorker) return false;
    const url = endpoint('flutter_service_worker.js');
    url.searchParams.set('v',buildTag);
    const registration = await navigator.serviceWorker.register(url.href, {scope:scope.href,updateViaCache:'none'});
    if(registration.scope !== scope.href)throw Error('scope');
    const candidate = registration.installing || registration.waiting || registration.active;
    if (!candidate || candidate.scriptURL !== url.href) throw Error('worker');
    if (candidate.state === 'installing') {
      await new Promise((resolve,reject)=>{
        const timeout=setTimeout(()=>{cleanup();reject(Error('timeout'));},15000);
        const cleanup=()=>{clearTimeout(timeout);candidate.removeEventListener('statechange',observe);};
        const observe=()=>{
          if(candidate.state!=='installing'){
            cleanup();
            candidate.state==='redundant'?reject(Error('obsolete')):resolve();
          }
        };
        candidate.addEventListener('statechange',observe);
        observe();
      });
    }
    if(candidate.state==='redundant')throw Error('obsolete');
    if (candidate.state==='installed')candidate.postMessage({type:'uma-activate',cache:buildTag});
    return true;
  }
  // Show only completed integrity checks, with no estimate from elapsed time.
  function progress(stop) {
    const bar=document.createElement('aside');
    bar.dir=locale()==='ar'?'rtl':'ltr';
    bar.style.cssText='position:fixed;z-index:2147483646;bottom:max(12px,env(safe-area-inset-bottom));left:50%;transform:translateX(-50%);width:min(420px,94vw);box-sizing:border-box;padding:14px 18px;background:white;color:#133327;border:1px solid #b5d8c3;border-radius:16px;box-shadow:0 6px 30px #16352422;font:600 15px/1.4 system-ui,sans-serif';
    const text=document.createElement('div'),meter=document.createElement('progress'),cancel=document.createElement('button');
    text.setAttribute('role','status');
    meter.max=files.length;meter.setAttribute('aria-label',label(2));
    meter.style.cssText='width:100%;display:block;accent-color:#08633a;margin:5px 0';
    cancel.type='button';cancel.textContent=label(3);cancel.onclick=stop;
    cancel.style.cssText='background:#edf5ef;color:#08633a;font:inherit;padding:10px 14px;border:0;border-radius:10px;cursor:pointer;min-height:44px';
    const show=n=>{text.textContent=label(2)+' · '+n+' / '+files.length;meter.value=n;};
    show(0);bar.append(text,meter,cancel);document.body.append(bar);
    return {show,remove:()=>bar.remove()};
  }
  async function prepare() {
    const build = root.getAttribute('data-uma-target');
    root.removeAttribute('data-uma-target');
    if(active || !/^[1-9][0-9]{0,9}$/.test(build || '') || Number(build)<=Number(here))return;
    if(document.visibilityState!=='visible')return;
    if(navigator.onLine===false){window.alert(label(1));return}
    active=true;
    let changed = false;
    const cancellation=new AbortController();
    let view=null,verified=0;
    const stop = () => {changed=true;cancellation.abort();view?.remove();};
    const events=['pagehide','offline','visibilitychange','beforeinput','input','change','submit','pointerdown','keydown','popstate'];
    events.forEach(e=>window.addEventListener(e,stop,true));
    try {
      root.setAttribute('aria-busy','true');
      view=progress(stop);
      const release = await current(build,cancellation.signal);
      for(let i=0;i<files.length;i+=3) {
        if(changed)return;
        await Promise.all(files.slice(i,i+3).map(async file=>{
          await verify(file,release,cancellation.signal);
          if(!cancellation.signal.aborted)view.show(++verified);
        }));
      }
      if (changed || document.visibilityState !== 'visible') return;
      const again = await current(build,cancellation.signal);
      if (JSON.stringify(release) !== JSON.stringify(again)) throw Error('changed');
      if (changed || document.visibilityState !== 'visible') return;
      await worker(release.cache);
      if (!changed && document.visibilityState==='visible' && window.confirm(label(0))) location.reload();
    } catch (_) {
      if(!changed && document.visibilityState==='visible')window.alert(label(1));
    } finally {
      cancellation.abort();
      events.forEach(e=>window.removeEventListener(e,stop,true));
      view?.remove();root.removeAttribute('aria-busy');active=false;
    }
  }
  // No timer, worker event or automatic page navigation can request a reload.
  window.addEventListener('uma:prepare-web-update',prepare);
  root.dataset.umaUpdater='ready';
  if (navigator.onLine!==false && window.matchMedia('(display-mode: standalone)').matches && navigator.serviceWorker) {
    // A still-open, older tab must never roll the current worker back.
    current(here).then(doc=>doc.cache===cacheId && worker(cacheId)).catch(()=>{});
  }
})();
