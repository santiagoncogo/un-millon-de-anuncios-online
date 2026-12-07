const { app, session } = require('electron');
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const { Client } = require('../../dist/main/network.js');
const output = process.argv[2];
app.setPath('userData', path.join(path.dirname(output), 'electron-profile'));
const timer = setTimeout(() => { console.error('Guest transport acceptance timed out'); app.exit(1); }, 22000);
let server;
const cookie = 'a'.repeat(64);
function check(value, message) { if (!value) throw new Error(message); }
app.whenReady().then(async () => {
  const incoming = [];
  server = http.createServer((req, res) => {
    let body = '';
    req.on('data', data => { body += data; });
    req.on('end', () => {
      incoming.push({ headers: req.headers, body });
      res.writeHead(200, { 'Content-Type': 'application/json', 'Set-Cookie': `__Host-umagp_guest=${cookie}; Path=/; Secure; HttpOnly; SameSite=Lax` });
      res.end(JSON.stringify({ success: true, data: { accepted: true } }));
    });
  });
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const url = `http://127.0.0.1:${server.address().port}/guest-fixture`;
  const isolated = session.fromPartition('uma-network-guest-acceptance', { cache: false });
  await isolated.cookies.set({ url, name: 'wordpress_logged_in_fixture', value: 'never-send-this-account-cookie' });
  // The guest client intentionally uses Node's main-process fetch with no cookie
  // jar. Replace only the allowed hostname with our local fixture for this test.
  const client = new Client((_target, init) => fetch(url, init));
  const target = 'https://unmillondeanuncios.online/wp-admin/admin-ajax.php';
  const first = await client.request(target, { method: 'POST', body: new URLSearchParams({ action: 'umagp_context' }),
    headers: { 'X-UMA-Guest': '1', Origin: 'https://unmillondeanuncios.online' }, credentials: 'omit' });
  check(first.response.ok, 'Context fixture failed');
  const receivedCookies = first.response.headers.getSetCookie();
  const form = new FormData(); form.set('action', 'umagp_submit'); form.set('title', 'Synthetic offline acceptance');
  form.append('featured_image', new Blob([new Uint8Array([137, 80, 78, 71])], { type: 'image/png' }), 'synthetic.png');
  const second = await client.request(target, { method: 'POST', body: form, credentials: 'omit', headers: {
    Cookie: `__Host-umagp_guest=${cookie}`, Origin: 'https://unmillondeanuncios.online', 'X-UMA-Guest': '1',
  } });
  check(second.response.ok, 'Submission transport fixture failed');
  check(receivedCookies.some(value => value.startsWith('__Host-umagp_guest=' + cookie)), 'Main-process fetch hid the server guest cookie');
  check(!incoming[0].headers.cookie, 'Context sent an ambient account cookie');
  check(incoming[1].headers.cookie === '__Host-umagp_guest=' + cookie, 'Main-process fetch omitted or mixed the explicit guest cookie');
  check(incoming[1].headers.origin === 'https://unmillondeanuncios.online', 'Guest Origin header was not retained');
  check(incoming[1].body.includes('name="featured_image"; filename="synthetic.png"'), 'Guest multipart media was not transmitted');
  fs.writeFileSync(output, JSON.stringify({ passed: true, nativeElectron: true, serverCookieVisible: true,
    noAmbientAccountCookie: true, explicitGuestCookieOnly: true, guestOriginPreserved: true, multipartPreserved: true,
    transport: 'native-node-http', publicSiteMutations: 0 }, null, 2));
  server.close(); clearTimeout(timer); app.exit(0);
}).catch(error => { console.error(error.stack || error); server?.close(); clearTimeout(timer); app.exit(1); });
