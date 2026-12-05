const { app, BrowserWindow } = require('electron');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '../..'), output = process.argv[2];
const timer = setTimeout(() => app.exit(1), 20000);
app.whenReady().then(async () => {
  const win = new BrowserWindow({ show: false, webPreferences: { sandbox: true, contextIsolation: true, nodeIntegration: false } });
  let network = 0;
  win.webContents.session.webRequest.onBeforeRequest({ urls: ['http://*/*', 'https://*/*'] }, (_details, done) => { network++; done({ cancel: true }); });
  await win.loadURL('data:text/html;charset=utf-8,' + encodeURIComponent('<!doctype html><html><head><meta http-equiv="Content-Security-Policy" content="default-src \'none\'; style-src \'unsafe-inline\'"></head><body></body></html>'));
  const source = fs.readFileSync(path.join(root, 'renderer/page-actions.js'), 'utf8');
  const css = fs.readFileSync(path.join(root, 'renderer/page-actions.css'), 'utf8');
  const pages = {};
  for (const name of ['directories', 'community', 'jobs', 'contact', 'transport', 'home']) pages[name] = fs.readFileSync(path.join(root, 'resources/snapshot/pages', name + '.html'), 'utf8');
  const result = await win.webContents.executeJavaScript(`(async () => {
    ${source}
    const pages = ${JSON.stringify(pages)}, style = document.createElement('style'); style.textContent = ${JSON.stringify(css)}; document.head.append(style);
    const output = {}, calls = [], navigation = [];
    function mount(route) {
      const container = document.createElement('div'); container.className = 'desktop-public-content'; container.innerHTML = pages[route]; document.body.append(container);
      for (const target of container.querySelectorAll('.u532search button,.uma538-filter button,.uma-jobs-search-submit,.uma-jobs-country-apply')) target.onclick = () => navigation.push('generic-search');
      for (const target of container.querySelectorAll('input')) target.addEventListener('keydown', event => { if (event.key === 'Enter') navigation.push('generic-enter'); });
      const mounted = UMA_PAGE_ACTIONS.attach(container, { route, language: 'es', navigate: (...args) => navigation.push(args), call: async (...args) => { calls.push(args); }, now: () => new Date(2026, 11, 5, 12).getTime() });
      return { container, dispose: () => { mounted.dispose(); container.remove(); } };
    }
    const input = (element, value) => { element.value = value; element.dispatchEvent(new Event('input', { bubbles: true })); };
    const choose = (element, index) => { element.selectedIndex = index; element.dispatchEvent(new Event('change', { bubbles: true })); };
    const shown = (container, selector) => Array.from(container.querySelectorAll(selector)).filter(item => !item.hidden);
    {
      const page = mount('directories'), c = page.container, query = c.querySelector('.u532search input'), cards = '.u532cards > article';
      const start = shown(c, cards).length; input(query, 'EDEN'); const eden = shown(c, cards).map(item => item.querySelector('h3').textContent);
      query.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true }));
      c.querySelector('.u532search button').click();
      c.querySelector('[data-uma-page-reset]').click(); const reset = shown(c, cards).length;
      const sector = c.querySelectorAll('.u532search select')[1]; choose(sector, 2); const company = shown(c, cards).map(item => item.querySelector('h3').textContent);
      c.querySelector('[data-uma-page-reset]').click(); input(query, 'no existe esta ficha');
      output.directories = { start, eden, reset, company, empty: shown(c, cards).length, emptyVisible: !c.querySelector('.uma-page-empty').hidden, navigation: navigation.length };
      page.dispose();
    }
    {
      const page = mount('community'), c = page.container, type = c.querySelectorAll('.uma538-filter select')[1], cards = '.uma538-grid > article';
      const start = shown(c, cards).length; choose(type, 1); const channels = shown(c, cards).length;
      choose(type, 2); const groups = shown(c, cards).length; c.querySelector('[data-uma-page-reset]').click();
      output.community = { start, channels, groups, reset: shown(c, cards).length }; page.dispose();
    }
    {
      const page = mount('jobs'), c = page.container, cards = '.uma-jobs-grid > article', date = c.querySelector('#uma-jobs-fecha');
      const start = shown(c, cards).length; input(c.querySelector('#uma-jobs-keyword'), 'agentes'); const search = shown(c, cards).length;
      input(c.querySelector('#uma-jobs-location'), 'Bata'); const otherPlace = shown(c, cards).length; c.querySelector('[data-uma-page-reset]').click();
      choose(date, 3); const month = shown(c, cards).length; choose(date, 1); const today = shown(c, cards).length;
      output.jobs = { start, search, otherPlace, month, today, todayLabel: date.options[1].textContent }; page.dispose();
    }
    {
      const page = mount('contact'), c = page.container; calls.length = 0;
      const reason = c.querySelector('#mv-reason'); reason.selectedIndex = 1;
      input(c.querySelector('#mv-c-name'), '<Santiago>'); input(c.querySelector('#mv-c-email'), 'fixture@example.test');
      input(c.querySelector('#mv-c-phone'), '+240 555000000'); input(c.querySelector('#mv-c-message'), 'Consulta privada preparada sin conexión.');
      c.querySelector('.mv-form-grid > button').click(); await Promise.resolve();
      const preview = c.querySelector('.uma-page-message-preview'), callsAfterPrepare = calls.length;
      const text = preview.value, prepared = !preview.hidden;
      Array.from(c.querySelectorAll('button')).find(button => button.textContent === 'Abrir formulario web').click(); await Promise.resolve();
      output.contact = { reasonCount: reason.options.length, prepared, includesPrivateMessage: text.includes('Consulta privada preparada sin conexión.'),
        literalName: text.includes('<Santiago>'), callsAfterPrepare, web: calls[0], scripts: c.querySelectorAll('script').length };
      page.dispose();
    }
    {
      const page = mount('transport'), c = page.container; calls.length = 0;
      let gps = 0; navigator.geolocation.getCurrentPosition = () => { gps++; };
      const routeInputs = c.querySelectorAll('.uma541-route input'); input(routeInputs[0], 'Malabo'); input(routeInputs[1], 'Bata');
      c.querySelector('.uma541-route button[aria-label]').click();
      c.querySelector('.uma541-route .uma-t-btn').click();
      c.querySelector('.uma2216-location-refresh').click();
      const localOnly = calls.length;
      c.querySelectorAll('.uma2216-nearby-buttons button')[1].click(); await Promise.resolve();
      output.transport = { origin: routeInputs[0].value, destination: routeInputs[1].value, gps, localOnly,
        radiusDisabled: c.querySelector('.uma2216-radius-wrap select').disabled,
        missingHierarchyDisabled: c.querySelectorAll('.uma-t-geo-grid select')[1].disabled,
        live: c.querySelector('.uma2247-live-count').textContent,
        honestEmpty: c.querySelector('.uma2216-available .uma-t-empty').textContent.includes('Esta copia no contiene'), map: calls[0] };
      page.dispose();
    }
    {
      const page = mount('home'), c = page.container; calls.length = 0;
      const carousel = c.querySelector('.mv-hero-rect'); carousel.querySelector('.mv-rect-next').click();
      const title = carousel.querySelector('.mv-rect-title').textContent, link = carousel.querySelector('.mv-rect-cta-btn').dataset.link;
      carousel.querySelector('.mv-rect-prev').click(); const first = carousel.querySelector('.mv-rect-title').textContent;
      c.querySelector('.uma2337-contact-cta').click(); const dialog = c.querySelector('#uma2337-contact-dialog'), opened = dialog.open;
      const labels = Array.from(dialog.querySelectorAll('button'), button => button.textContent);
      Array.from(dialog.querySelectorAll('button')).find(button => button.textContent === 'Bata').click(); await Promise.resolve();
      Array.from(dialog.querySelectorAll('button')).find(button => button.textContent === 'Cerrar').click();
      output.home = { title, link, first, opened, labels, closed: !dialog.open, whatsapp: calls[0] }; page.dispose();
    }
    output.sandboxed = typeof require === 'undefined' && typeof process === 'undefined';
    return output;
  })()`);
  result.networkRequests = network;
  fs.writeFileSync(output, JSON.stringify(result));
  win.destroy(); clearTimeout(timer); app.exit(0);
}).catch(error => { console.error(error); clearTimeout(timer); app.exit(1); });
