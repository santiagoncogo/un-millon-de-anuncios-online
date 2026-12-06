const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { spawn } = require('node:child_process');

test('saved page controls operate on real bundled markup in a sandboxed Electron renderer', { timeout: 30000 }, async t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'uma-page-actions-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const output = path.join(dir, 'result.json'), env = { ...process.env }; delete env.ELECTRON_RUN_AS_NODE;
  const args = [path.join(__dirname, 'helpers/page-actions-browser.cjs'), output];
  if (process.platform === 'linux') args.push('--ozone-platform=headless', '--disable-gpu');
  const child = spawn(require('electron'), args, { cwd: path.resolve(__dirname, '..'), env, stdio: ['ignore', 'pipe', 'pipe'] });
  let logs = ''; child.stdout.on('data', chunk => { logs += chunk; }); child.stderr.on('data', chunk => { logs += chunk; });
  const timer = setTimeout(() => child.kill(), 22000);
  const code = await new Promise((resolve, reject) => { child.once('error', reject); child.once('exit', resolve); }); clearTimeout(timer);
  assert.equal(code, 0, logs.slice(-4000));
  const result = JSON.parse(fs.readFileSync(output, 'utf8'));
  await t.test('directory filters and reset preserve the two genuine saved cards without remote navigation', () => {
    assert.deepEqual(result.directories, { start: 2, eden: ['EDEN GALLERY SL'], reset: 2, company: ['MSV SL'], empty: 0, emptyVisible: true, navigation: 0 });
  });
  await t.test('community distinguishes the stored channel from groups without creating records', () => {
    assert.deepEqual(result.community, { start: 3, channels: 2, groups: 1, reset: 3 });
  });
  await t.test('jobs search and calendar-day filters use only the stored listing', () => {
    assert.deepEqual(result.jobs, { start: 1, search: 1, otherPlace: 0, month: 1, today: 0, todayLabel: 'Hoy (fecha guardada)' });
  });
  await t.test('contact prepares literal private text locally and opens only a clean web URL on a separate click', () => {
    assert.ok(result.contact.reasonCount > 2);
    assert.equal(result.contact.prepared, true);
    assert.equal(result.contact.includesPrivateMessage, true);
    assert.equal(result.contact.literalName, true);
    assert.equal(result.contact.callsAfterPrepare, 0);
    assert.deepEqual(result.contact.web, ['open:external', { url: 'https://unmillondeanuncios.online/contacto/' }]);
    assert.equal(result.contact.scripts, 0);
  });
  await t.test('transport supports manual places and swap without requesting GPS or claiming live capacity', () => {
    assert.deepEqual(result.transport, { origin: 'Bata', destination: 'Malabo', gps: 0, localOnly: 0,
      radiusDisabled: true, missingHierarchyDisabled: true, live: 'Sin datos en directo', honestEmpty: true,
      map: ['open:external', { url: 'https://www.google.com/maps/search/?api=1&query=Bata%20a%20Malabo' }] });
  });
  await t.test('the rectangular carousel updates its link and the contact CTA restores the three-option local dialog', () => {
    assert.deepEqual(result.home, { title: 'KIT RECUPERACIÓN PREMIUM IPIPI SPORT', link: 'https://unmillondeanuncios.online/kit-recuperacion-premium-ipipi-sport/', first: 'ALQUILER DE MOBILIARIO PARA EVENTOS',
      opened: true, labels: ['Malabo', 'Bata', 'Internacional', 'Cerrar'], closed: true,
      whatsapp: ['open:external', { url: 'https://wa.me/240222554541' }] });
  });
  await t.test('all fixtures run without network requests or Node privileges in the renderer', () => {
    assert.equal(result.networkRequests, 0);
    assert.equal(result.sandboxed, true);
  });
});
