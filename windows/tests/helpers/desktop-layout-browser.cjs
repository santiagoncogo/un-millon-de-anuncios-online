'use strict';
const { app, BrowserWindow, protocol } = require('electron');
const fs = require('node:fs');
const path = require('node:path');
const cheerio = require('cheerio');
const root = path.resolve(__dirname, '../..'), output = process.argv[2], evidence = process.argv[3];
const snapshot = path.join(root, 'resources/snapshot');
const bundle = JSON.parse(fs.readFileSync(path.join(snapshot, 'bundle.json'), 'utf8'));
protocol.registerSchemesAsPrivileged([{ scheme: 'uma', privileges: { standard: true, secure: true, supportFetchAPI: true, stream: true } }]);
const timer = setTimeout(() => { console.error('Desktop geometry acceptance timed out'); app.exit(1); }, 55000);
function markup(value) {
  const $ = cheerio.load(value || '', null, false);
  $('[role="dialog"],dialog,.mv-quote-modal,.mv-promo-popup,.mv-wa-panel').remove();
  $('img').each((_, image) => {
    const item = $(image), name = item.attr('data-picture');
    item.removeAttr('srcset');
    item.attr('src', name && bundle.images.includes(name) ? 'assets/img/' + name : 'assets/logo.png');
    item.attr('loading', 'eager');
  });
  $('a').each((_, link) => { const item = $(link), target = item.attr('data-link'); item.attr('href', target && target.startsWith('https://') ? target : '#'); });
  return $.html();
}
const header = markup(bundle.header), banner = markup(bundle.banner), footer = markup(bundle.footer);
const home = markup(fs.readFileSync(path.join(snapshot, 'pages/home.html'), 'utf8'));
const policy = fs.readFileSync(path.join(root, 'renderer/index.html'), 'utf8').match(/http-equiv="Content-Security-Policy" content="([^"]+)"/)[1];
const source = `<!doctype html><html lang="es"><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="${policy}">
${bundle.cssFiles.map(name => `<link rel="stylesheet" href="assets/${name}">`).join('\n')}
<link rel="stylesheet" href="desktop.css"><script defer src="desktop-shell.js"></script></head>
<body class="home wp-theme-uma2268 uma-header-b umawe-home uma-windows"><div id="app-shell">
<div id="offline-header">${header}</div><div id="offline-banner">${banner}</div>
<div id="desktop-workbar"><div id="desktop-tools" class="desktop-tools"><button class="desktop-tool">Volver</button><button class="desktop-tool">Buscar</button><button class="desktop-tool">Mis borradores</button><button class="desktop-tool">Mi negocio</button><button class="desktop-tool">Pendientes</button><button class="desktop-tool">Ajustes</button><button class="desktop-tool sync">Actualizar</button></div><aside id="connection" class="connection"><span class="status-dot"></span><div><strong>Sin conexión</strong><small>Tu contenido está disponible en este ordenador.</small></div></aside></div>
<div id="local-content"><div class="desktop-public-content">${home}</div></div>
<div id="offline-nav">${markup(bundle.nav)}</div><div id="offline-footer">${footer}</div></div></body></html>`;
app.whenReady().then(async () => {
  let networkRequests = 0;
  protocol.handle('uma', request => {
    const url = new URL(request.url);
    if (url.hostname !== 'app') return new Response('', { status: 404 });
    if (url.pathname === '/' || url.pathname === '/index.html') return new Response(source, { headers: { 'Content-Type': 'text/html; charset=utf-8' } });
    const isAsset = url.pathname.startsWith('/assets/');
    let base = isAsset ? snapshot : path.join(root, 'renderer');
    let relative = isAsset ? url.pathname.slice(8) : url.pathname.slice(1);
    if (relative === 'logo.png') { base = path.resolve(root, '../android/app/src/main/assets/ui'); }
    const file = path.resolve(base, relative);
    if (!file.startsWith(base + path.sep) || !fs.existsSync(file) || !fs.statSync(file).isFile()) return new Response('', { status: 404 });
    const mime = { '.css': 'text/css', '.js': 'text/javascript', '.png': 'image/png', '.svg': 'image/svg+xml', '.webp': 'image/webp', '.jpg': 'image/jpeg', '.woff': 'font/woff', '.woff2': 'font/woff2', '.ttf': 'font/ttf' }[path.extname(file)] || 'application/octet-stream';
    return new Response(fs.readFileSync(file), { headers: { 'Content-Type': mime } });
  });
  const win = new BrowserWindow({ show: false, width: 1440, height: 960, webPreferences: { sandbox: true, contextIsolation: true, nodeIntegration: false } });
  win.webContents.session.webRequest.onBeforeRequest({ urls: ['http://*/*', 'https://*/*'] }, (_request, done) => { networkRequests++; done({ cancel: true }); });
  await win.loadURL('uma://app/index.html');
  await win.webContents.executeJavaScript(`(async()=>{
    document.querySelector('.uma519-desktop .uma515-slide')?.classList.add('desktop-slide-active');
    UMA_DESKTOP_SHELL.refresh({route:'home',resolveRoute(raw){try { const p=new URL(raw,'https://unmillondeanuncios.online').pathname;return {route:p==='/'?'home':p==='/categorias/'?'categories':'unavailable'}; } catch{return null;} }});
    await document.fonts.ready;
    await Promise.all([...document.images].map(image=>image.decode().catch(()=>{})));
    await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
  })()`);
  fs.mkdirSync(evidence, { recursive: true });
  const sizes = [];
  for (const width of [1280, 1440, 1920]) {
    win.setContentSize(width, 960);
    const geometry = await win.webContents.executeJavaScript(`(async()=>{
      scrollTo({top:0,behavior:'instant'});
      await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
      const box=selector=>{const node=document.querySelector(selector);if(!node)return null;const rect=node.getBoundingClientRect(),css=getComputedStyle(node);return {x:rect.x,y:rect.y,width:rect.width,height:rect.height,display:css.display,position:css.position};};
      const before=box('#uma-header-b');
      const result={viewport:innerWidth,documentWidth:document.documentElement.scrollWidth,header:before,workbar:box('#desktop-workbar'),desktopMain:box('.mv-desktop-master-main'),navigation:box('.mv-desktop-master-nav'),navigationCount:document.querySelectorAll('.mv-desktop-master-nav>a').length,mobileHeader:box('.mv-mobile-header-final'),mobileNavigation:box('.mv-app-bottombar'),banner:box('.mv-global-ad-fixed'),left:box('.mv-hero-split-left'),right:box('.mv-hero-split-right'),desktopCampaign:box('.uma519-desktop'),mobileCampaign:box('.uma519-mobile'),activeHome:!!document.querySelector('.mv-desktop-master-nav [data-route="home"][aria-current="page"]'),footer:!!document.querySelector('#offline-footer footer.mv-footer'),localImages:[...document.images].filter(image=>image.getBoundingClientRect().width>0&&image.getBoundingClientRect().height>0&&image.getBoundingClientRect().top<960).map(image=>({src:image.src,loaded:image.naturalWidth>0}))};
      return result;
    })()`);
    await win.webContents.executeJavaScript(`new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)))`);
    fs.writeFileSync(path.join(evidence, `desktop-home-${width}.png`), (await win.webContents.capturePage()).toPNG());
    geometry.headerAfterScroll = await win.webContents.executeJavaScript(`(async()=>{scrollTo({top:700,behavior:'instant'});await new Promise(resolve=>requestAnimationFrame(resolve));const node=document.querySelector('#uma-header-b'),rect=node.getBoundingClientRect();return{x:rect.x,y:rect.y,width:rect.width,height:rect.height,position:getComputedStyle(node).position};})()`);
    sizes.push(geometry);
  }
  const result = { theme: bundle.version, layout: bundle.layout, networkRequests, sizes, tested: 'bundled desktop markup and styles in sandboxed Electron; network requests blocked' };
  fs.writeFileSync(output, JSON.stringify(result, null, 2));
  fs.writeFileSync(path.join(evidence, 'desktop-layout.json'), JSON.stringify(result, null, 2));
  win.destroy(); clearTimeout(timer); app.exit(0);
}).catch(error => { console.error(error); clearTimeout(timer); app.exit(1); });
