const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { Store } = require('../dist/main/store.js');
const { seedBundledCatalog, visibleCatalog } = require('../dist/main/bundled-catalog.js');

const assets = path.resolve(__dirname, '../dist/renderer/assets');
function fixture(t) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'uma-bundled-catalog-'));
  const store = new Store(root);
  t.after(() => { store.close(); fs.rmSync(root, {recursive: true, force: true}); });
  return store;
}

test('a fresh offline profile has the actual bundled catalog and usable local images', t => {
  const store = fixture(t);
  const source = seedBundledCatalog(store, assets);
  const view = visibleCatalog(store, source.language);
  assert.ok(view.catalog.length > 0);
  assert.equal(view.catalog.length, source.listings.length);
  assert.equal(view.catalogCapturedAt, source.captured);
  assert.equal(view.catalogLanguage, 'es');
  assert.equal(view.catalogBundled, true);
  assert.ok(view.catalog.some(row => row.localImage));
  for (const row of view.catalog) {
    assert.equal(new URL(row.url).origin, 'https://unmillondeanuncios.online');
    if (row.localImage) assert.ok(fs.existsSync(path.join(assets, 'img', path.basename(row.localImage))));
  }
  store.updateSettings({language: 'fr'});
  const fallback = visibleCatalog(store, 'es');
  assert.equal(fallback.catalogLanguage, 'es');
  assert.equal(fallback.catalogBundled, true);
  assert.deepEqual(fallback.catalog, view.catalog);
});

test('installer seed cannot replace a newer catalog or an authoritative empty download', t => {
  const store = fixture(t);
  seedBundledCatalog(store, assets);
  const latest = [{id:'9001', title:'Catálogo más reciente', url:'https://unmillondeanuncios.online/anuncio-actual/', language:'es', downloadedAt:Date.now()}];
  store.replaceCatalog(latest, 'es');
  seedBundledCatalog(store, assets);
  assert.deepEqual(store.getCatalog('es'), latest);
  assert.equal(visibleCatalog(store, 'es').catalogBundled, false);
  store.replaceCatalog([], 'es');
  seedBundledCatalog(store, assets);
  assert.deepEqual(store.getCatalog('es'), []);
  store.replaceCatalog([], 'fr');
  store.updateSettings({language:'fr'});
  assert.equal(visibleCatalog(store, 'es').catalogLanguage, 'fr');
  assert.deepEqual(visibleCatalog(store, 'es').catalog, []);
});

test('an empty catalog synchronized by 0.1 remains authoritative during an upgrade', t => {
  const store = fixture(t);
  // 0.1 recorded publicAt but did not yet have catalogInitialized.
  store.setMeta('publicAt:es', Date.now() - 60_000);
  assert.equal(store.getMeta('catalogInitialized:es'), null);
  seedBundledCatalog(store, assets);
  assert.deepEqual(store.getCatalog('es'), []);
  assert.equal(visibleCatalog(store, 'es').catalogBundled, false);
});
