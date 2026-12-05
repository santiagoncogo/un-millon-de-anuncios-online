const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { randomBytes } = require('node:crypto');
const { DatabaseSync } = require('node:sqlite');
const { Store } = require('../dist/main/store.js');
const { Vault } = require('../dist/main/vault.js');
const { mergeAccountSnapshot, markAccountUnavailable, accountViewFromProfile } = require('../dist/main/account-snapshot.js');
const fixture = require('./fixtures/account-backend-wire65.json');
const copy = value => JSON.parse(JSON.stringify(value));
const NOW = fixture.generated_at * 1000 + 1000;
const identity = { id: 101, name: 'Cuenta guardada', email: 'cuenta@example.test', roles: ['subscriber'] };
const listing = { id: 7, title: 'Mi borrador remoto', state: 'pending', url: '' };
const legacy = () => ({ ...identity, listings: [listing], requests: [], bookings: [] });

test('the exact Android V2 schema-1 backend fixture yields all four bounded sections', () => {
  const profile = mergeAccountSnapshot(identity, fixture, 101, NOW);
  const view = accountViewFromProfile(profile, 101, NOW);
  assert.equal(view.protocolVersion, 2);
  assert.equal(view.status, 'ready');
  assert.equal(view.sections.profile.data.email, 'fixture@example.test');
  assert.equal(view.sections.listings.items.length, 2);
  assert.equal(view.sections.requests.items[0].id, 21);
  assert.equal(view.sections.bookings.items[0].id, 31);
  for (const section of Object.values(view.sections)) {
    assert.equal(section.hasData, true);
    assert.equal(section.freshness, 'fresh');
    assert.equal(section.receivedAt, NOW);
  }
});

test('deployed V1 responses support private collections and confirmed empty collections', () => {
  const profile = mergeAccountSnapshot(identity, legacy(), 101, NOW);
  const view = accountViewFromProfile(profile, 101, NOW);
  assert.equal(view.status, 'ready');
  assert.equal(view.sections.listings.items[0].id, 7);
  assert.equal(view.sections.requests.hasData, true);
  assert.deepEqual(view.sections.requests.items, []);
  assert.equal(view.sections.requests.complete, null);
  const empty = mergeAccountSnapshot(profile, { ...legacy(), listings: [] }, 101, NOW + 1000);
  assert.deepEqual(accountViewFromProfile(empty, 101).sections.listings.items, []);
});

test('missing legacy collections preserve prior data without pretending a fresh download', () => {
  const profile = mergeAccountSnapshot(identity, legacy(), 101, NOW);
  const next = mergeAccountSnapshot(profile, identity, 101, NOW + 2000);
  const view = accountViewFromProfile(next, 101, NOW + 2000);
  assert.equal(view.status, 'partial');
  assert.equal(view.sections.listings.state, 'unsupported');
  assert.equal(view.sections.listings.items[0].id, 7);
  assert.equal(view.sections.listings.receivedAt, NOW);
  assert.equal(view.sections.profile.receivedAt, NOW + 2000);
});

test('partial V2 errors preserve the previously confirmed section and its original timestamps', () => {
  const profile = mergeAccountSnapshot(identity, fixture, 101, NOW);
  const response = copy(fixture);
  response.sections.listings = { state: 'unavailable', code: 'query_failed' };
  response.sections.bookings = { state: 'unsupported', code: 'post_type_missing' };
  const next = mergeAccountSnapshot(profile, response, 101, NOW + 3000);
  const view = accountViewFromProfile(next, 101, NOW + 3000);
  assert.equal(view.status, 'partial');
  assert.equal(view.sections.listings.state, 'unavailable');
  assert.equal(view.sections.listings.code, 'query_failed');
  assert.equal(view.sections.listings.receivedAt, NOW);
  assert.equal(view.sections.listings.items.length, 2);
  assert.equal(view.sections.profile.receivedAt, NOW + 3000);
});

test('failed refresh preserves collections, and only the attempt time changes', () => {
  const profile = mergeAccountSnapshot(identity, fixture, 101, NOW);
  const failed = markAccountUnavailable(profile, 'http_401', NOW + 1000000);
  const view = accountViewFromProfile(failed, 101, NOW + 1000000);
  assert.equal(view.status, 'unavailable');
  assert.equal(view.code, 'http_401');
  assert.equal(view.attemptedAt, NOW + 1000000);
  assert.equal(view.sections.listings.receivedAt, NOW);
  assert.equal(view.sections.listings.freshness, 'stale');
  assert.equal(view.sections.listings.items.length, 2);
});

test('an owner mismatch is rejected and never exposes a previous owner snapshot', () => {
  const previous = mergeAccountSnapshot(identity, fixture, 101, NOW), before = JSON.stringify(previous);
  assert.throws(() => mergeAccountSnapshot(previous, { ...legacy(), id: 202 }, 101, NOW), { code: 'ACCOUNT_OWNER_MISMATCH' });
  assert.throws(() => mergeAccountSnapshot(previous, { ...fixture, user_id: 202 }, 101, NOW), { code: 'ACCOUNT_OWNER_MISMATCH' });
  assert.equal(accountViewFromProfile(previous, 202, NOW), null);
  assert.equal(accountViewFromProfile(previous, 0, NOW), null);
  assert.equal(JSON.stringify(previous), before);
});

test('no successful lastSync or authentication identity creates an invented account timestamp', () => {
  const view = accountViewFromProfile({ ...identity, listings: [listing], lastSync: NOW }, 101, NOW);
  assert.equal(view.sections.profile.freshness, 'unknown');
  assert.equal(view.sections.listings.freshness, 'unknown');
  assert.equal(view.sections.listings.receivedAt, 0);
  assert.equal(view.sections.requests.hasData, false);
  assert.equal(view.sections.requests.freshness, 'never');
});

test('freshness handles the 900-second threshold and clocks that move backward or disagree', () => {
  const profile = mergeAccountSnapshot(identity, fixture, 101, NOW);
  assert.equal(accountViewFromProfile(profile, 101, NOW + 899999).sections.profile.freshness, 'fresh');
  assert.equal(accountViewFromProfile(profile, 101, NOW + 900000).sections.profile.freshness, 'stale');
  assert.equal(accountViewFromProfile(profile, 101, NOW - 1).sections.profile.freshness, 'unknown');
  const skewed = mergeAccountSnapshot(identity, fixture, 101, NOW + 600000);
  assert.equal(accountViewFromProfile(skewed, 101, NOW + 600000).sections.profile.freshness, 'unknown');
});

test('malformed V2 payloads fail atomically without replacing a good saved copy', () => {
  const previous = mergeAccountSnapshot(identity, fixture, 101, NOW), before = JSON.stringify(previous);
  const invalid = [
    wire => { wire.protocol_version = 3; }, wire => { wire.account_schema = 2; },
    wire => { wire.user_id = '101'; }, wire => { wire.sections.profile.complete = false; },
    wire => { wire.sections.requests.limit = 41; }, wire => { wire.sections.profile.refresh_after = 60; },
    wire => { wire.sections.profile.checked_at -= 1; }, wire => { wire.sections.listings.items[0].id = '12'; },
    wire => { wire.sections.listings.items.push(wire.sections.listings.items[0]); },
    wire => { wire.sections.requests.items[0].type = 'mv_listing'; },
    wire => { wire.sections.bookings.items[0].modified_at = -1; },
    wire => { wire.sections.profile.data.roles = Array(21).fill('subscriber'); },
    wire => { wire.sections.listings = { state: 'unavailable', code: '<private>' }; },
    wire => { delete wire.sections.requests; },
  ];
  for (const mutate of invalid) { const wire = copy(fixture); mutate(wire); assert.throws(() => mergeAccountSnapshot(previous, wire, 101, NOW)); }
  assert.equal(JSON.stringify(previous), before);
});

test('collections reject unsafe URLs, private links and duplicate records', () => {
  for (const url of ['https://evil.example/record/11', 'javascript:alert(1)', 'https://user:pass@unmillondeanuncios.online/x',
    'https://unmillondeanuncios.online\\@evil.example/', 'https://unmillondeanuncios.online/x y']) {
    const wire = copy(fixture); wire.sections.listings.items[1].url = url;
    assert.throws(() => mergeAccountSnapshot(identity, wire, 101, NOW));
  }
  const wire = copy(fixture); wire.sections.listings.items[0].url = 'https://unmillondeanuncios.online/private/';
  assert.throws(() => mergeAccountSnapshot(identity, wire, 101, NOW));
  assert.throws(() => mergeAccountSnapshot(identity, { ...legacy(), listings: [listing, listing] }, 101, NOW));
});

test('V2 explicitly reports a bounded incomplete page of 40 and rejects inconsistent limits', () => {
  const wire = copy(fixture);
  wire.sections.listings.items = Array.from({ length: 40 }, (_, i) => ({ ...wire.sections.listings.items[0], id: 500 + i }));
  wire.sections.listings.complete = false;
  const view = accountViewFromProfile(mergeAccountSnapshot(identity, wire, 101, NOW), 101, NOW);
  assert.equal(view.sections.listings.items.length, 40);
  assert.equal(view.sections.listings.complete, false);
  wire.sections.listings.items.pop();
  assert.throws(() => mergeAccountSnapshot(identity, wire, 101, NOW));
  assert.throws(() => mergeAccountSnapshot(identity, { ...legacy(), listings: Array.from({ length: 41 }, (_, i) => ({ ...listing, id: 800 + i })) }, 101, NOW));
});

test('unknown server properties and tokens never enter the stored profile or its UI view', () => {
  const wire = copy(fixture);
  wire.token = 'server-secret'; wire.sections.profile.data.access_token = 'profile-secret';
  wire.sections.listings.items[0].password = 'post-secret';
  const profile = mergeAccountSnapshot(identity, wire, 101, NOW);
  const serialized = JSON.stringify(profile) + JSON.stringify(accountViewFromProfile(profile, 101, NOW));
  assert.equal(serialized.includes('server-secret'), false);
  assert.equal(serialized.includes('profile-secret'), false);
  assert.equal(serialized.includes('post-secret'), false);
});

test('saved account collections use the encrypted profile storage and survive reopening', t => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'uma-account-'));
  const vault = new Vault(randomBytes(32));
  let store = new Store(root, vault.codec());
  t.after(() => { try { store.close(); } catch {} fs.rmSync(root, { recursive: true, force: true }); });
  store.setProfile(mergeAccountSnapshot(identity, fixture, 101, NOW));
  const reader = new DatabaseSync(path.join(root, 'uma.sqlite'), { readOnly: true });
  const payload = reader.prepare('SELECT payload FROM profiles WHERE account_id=?').get('101').payload;
  reader.close();
  assert.ok(payload.startsWith('enc1:'));
  assert.equal(payload.includes('fixture@example.test'), false);
  assert.equal(payload.includes('Revisión sintética'), false);
  store.close(); store = new Store(root, vault.codec());
  const view = accountViewFromProfile(store.getProfile('101'), 101, NOW);
  assert.equal(view.sections.listings.items[0].id, 12);
  assert.equal(view.sections.requests.items[0].id, 21);
});
