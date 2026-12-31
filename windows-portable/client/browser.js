// Loaded only in the explicit local-browser fallback, before Flutter.
(async () => {
  'use strict';
  const ticket = location.hash.slice(1);
  history.replaceState(null, '', location.pathname);
  const send = window.fetch.bind(window);
  const init = token => ({
    method: 'POST', headers: {'X-UMA-Session': token}, credentials: 'omit',
    cache: 'no-store', redirect: 'error', referrerPolicy: 'no-referrer'
  });
  let endSession = () => {};
  const closed = (startupFailed = false) => {
    endSession();
    document.body.replaceChildren();
    const message = document.createElement('p');
    message.setAttribute('role', 'alert');
    message.textContent = (startupFailed ? 'No se pudo completar el inicio de UMA. ' : '') +
      'Esta sesión temporal de UMA ha terminado. Cierra la pestaña y abre UMA desde el menú Inicio.';
    message.style.cssText = 'max-width:34em;margin:12vh auto;padding:2em;font:18px/1.6 system-ui;color:#102e4c';
    document.body.append(message);
  };
  try {
    if (!/^[a-zA-Z0-9_-]{43}$/.test(ticket)) throw new Error();
    const opened = await send('/_open', init(ticket));
    if (!opened.ok) throw new Error();
    const key = await opened.text();
    if (!/^[a-zA-Z0-9_-]{43}$/.test(key)) throw new Error();
    let active = true, heartbeat, startupTimer;
    const loading = document.createElement('div');
    loading.setAttribute('role', 'status');
    loading.textContent = 'Iniciando UMA…';
    loading.style.cssText = 'position:fixed;inset:0;display:grid;place-items:center;pointer-events:none;font:600 18px system-ui;color:#075936';
    document.body.append(loading);
    const scriptFailed = event => {
      const tag = event.target;
      if (active && tag instanceof HTMLScriptElement &&
          /\/(flutter_bootstrap|main\.dart|canvaskit)\.js$/.test(tag.src.split(/[?#]/)[0])) {
        closed(true);
      }
    };
    // A successful bootstrap download does not guarantee a working engine.
    // Stop watching after Flutter paints, so later network errors and normal
    // user activity can never trigger this startup timeout.
    const finishStartup = () => {
      clearTimeout(startupTimer);
      removeEventListener('error', scriptFailed, true);
      removeEventListener('flutter-first-frame', finishStartup);
      loading.remove();
    };
    endSession = () => {
      if (!active) return;
      active = false;
      finishStartup();
      clearInterval(heartbeat);
      send('/_end', {...init(key), keepalive:true}).catch(() => {});
    };
    addEventListener('error', scriptFailed, true);
    addEventListener('flutter-first-frame', finishStartup);
    startupTimer = setTimeout(() => { if (active) closed(true); }, 120000);
    // Keep preferences in this tab. The desktop fallback must not leave
    // localStorage credentials at an ephemeral loopback origin.
    Object.defineProperty(window, 'localStorage', {value: window.sessionStorage});
    window.fetch = (input, options = {}) => {
      if (!active) return Promise.reject(new Error('Sesión terminada'));
      const uri = new URL(typeof input === 'string' ? input : input.url || input, location.href);
      if (uri.origin !== 'https://unmillondeanuncios.online' || !uri.pathname.startsWith('/wp-json/')) {
        return send(input, options);
      }
      const headers = new Headers(options.headers || input.headers);
      headers.set('X-UMA-Session', key);
      return send(uri.pathname + uri.search, {...options, headers, credentials:'omit', redirect:'error', cache:'no-store', referrerPolicy:'no-referrer'});
    };
    heartbeat = setInterval(async () => {
      try { if ((await send('/_ping', init(key))).ok) return; } catch (_) {}
      if (active) closed();
    }, 30000);
    // A tab can disappear before a final fetch is delivered. Reading a
    // pending response lets the server also detect the socket disconnect.
    send('/_live', init(key)).then(async response => {
      if (!response.ok || !response.body) return;
      const reader = response.body.getReader();
      while (!(await reader.read()).done) { /* wait for session end */ }
      if (active) closed();
    }).catch(() => { /* heartbeat still handles a failed connection */ });
    addEventListener('pagehide', endSession, {once:true});
    addEventListener('pageshow', event => { if (event.persisted && !active) closed(); });
    const boot = document.createElement('script');
    boot.src = 'flutter_bootstrap.js';
    document.body.append(boot);
  } catch (_) { closed(true); }
})();
