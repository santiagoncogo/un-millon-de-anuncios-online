'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { randomBytes, randomUUID, createHash } = require('node:crypto');
const { Store } = require('../dist/main/store.js');
const { Vault } = require('../dist/main/vault.js');
const { Client, HTTPError } = require('../dist/main/network.js');
const { GuestPublishingEngine, validateGuestFields, validateGuestReceipt } = require('../dist/main/guest-publishing.js');

const COOKIE = '4'.repeat(64), TAG = '5'.repeat(64), RECEIPT = '6'.repeat(64);
const REFERENCE = 'G-ABCDEF123456';
function fixture(t) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'uma-guest-040-'));
  const vault = new Vault(randomBytes(32)); let store = new Store(root, vault.codec());
  let epoch = 'guest:0', handler; const calls = [], notices = [], allowedCookies = new Set([COOKIE]);
  const client = { request: async (url, init, limit) => {
    const action = init.body.get('action');
    assert.equal(url, 'https://unmillondeanuncios.online/wp-admin/admin-ajax.php');
    assert.equal(init.method, 'POST'); assert.equal(init.credentials, 'omit'); assert.equal(init.cache, 'no-store');
    assert.equal(init.headers.Origin, 'https://unmillondeanuncios.online');
    assert.equal(init.headers['X-UMA-Guest'], '1'); assert.equal(init.headers.Authorization, undefined);
    assert.equal(limit, 2 * 1024 * 1024);
    if (init.headers.Cookie) { assert.match(init.headers.Cookie, /^__Host-umagp_guest=[a-f0-9]{64}$/); assert.ok(allowedCookies.has(init.headers.Cookie.slice('__Host-umagp_guest='.length))); }
    const call = { url, action, form: init.body, headers: init.headers, signal: init.signal };
    calls.push(call); return handler(call);
  } };
  const ok = (data, cookie = false) => ({ body: Buffer.from(JSON.stringify({ success: true, data })), response: new Response('', {
    headers: { 'Content-Type': 'application/json; charset=UTF-8', ...(cookie ? { 'Set-Cookie': `__Host-umagp_guest=${typeof cookie === 'string' ? cookie : COOKIE}; Path=/; Secure; HttpOnly; SameSite=Lax` } : {}) },
  }) });
  const context = (patch = {}, cookie = true) => {
    const now = Math.floor(Date.now() / 1000), expires = now + 7200;
    return ok({ context_token: `1.${now}.${expires}.${'7'.repeat(32)}.${'8'.repeat(64)}`, expires_at: expires, session_tag: TAG, signed_in: false, enabled: true, ...patch }, cookie);
  };
  handler = call => {
    if (call.action === 'umagp_context') return context({}, !call.headers.Cookie);
    if (call.action === 'umagp_status') return ok({ found: false });
    if (call.action === 'umagp_submit') return ok({ receipt_token: RECEIPT, reference: REFERENCE, status: 'pending' });
    throw new Error('Unexpected guest action');
  };
  const f = { root, vault, client, calls, notices, ok, context,
    allowCookie(value) { allowedCookies.add(value); },
    get store() { return store; }, get epoch() { return epoch; }, set epoch(value) { epoch = value; },
    get handler() { return handler; }, set handler(value) { handler = value; },
    reopen() { store.close(); store = new Store(root, vault.codec()); },
    engine(extra = {}) { return new GuestPublishingEngine({ root, store, vault, client, currentGuest: () => epoch,
      changed: () => {}, notify: (notice, owner) => notices.push({ notice, owner }), ...extra }); },
    draft(fields = {}, files = ['image/png']) {
      const draft = store.saveDraft('guest', { fields: { guest_name: 'Persona invitada de prueba', title: 'Anuncio local de prueba', content: 'Contenido local guardado para una prueba aislada.',
        category_id: '19', mv_country: 'Guinea Ecuatorial', mv_city: 'Malabo', mv_phone: '+240 222 123 456', mv_currency: 'XAF',
        mv_accept_responsibility: '1', guest_account_consent: '1', ...fields } });
      for (const [index, mime] of files.entries()) {
        const id = randomUUID(), name = `prueba-${index}.${mime === 'image/png' ? 'png' : mime === 'image/avif' ? 'avif' : mime === 'video/mp4' ? 'mp4' : 'webm'}`;
        const file = path.join(root, 'attachments', draft.id, id + '.uma');
        const bytes = mime === 'image/png' ? Buffer.from([0x89, 0x50, 0x4e, 0x47, 13, 10, 26, 10, index]) : Buffer.from('test-media-' + index);
        vault.write(file, bytes); store.addAttachment('guest', draft.id, { id, path: file, name, mime, size: bytes.length, storedSize: fs.statSync(file).size });
      }
      return store.getDraft('guest', draft.id);
    },
  };
  t.after(() => { store.close(); fs.rmSync(root, { recursive: true, force: true }); }); return f;
}
const actions = f => f.calls.map(call => call.action);

test('first-run guest queue is entirely local, encrypted and independent of an account', t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine();
  assert.equal(engine.queue(draft.id).state, 'queued'); assert.deepEqual(f.calls, []);
  assert.equal(f.store.getDraft('guest', draft.id).attempts, 0);
  const bytes = fs.readFileSync(path.join(f.root, 'guest-publishing-v1.umaw'));
  assert.equal(bytes.subarray(0, 5).toString(), 'UMAW1'); assert.equal(bytes.includes(Buffer.from('bodyHash')), false);
  f.reopen(); assert.equal(f.store.getDraft('guest', draft.id).state, 'queued');
  assert.equal(f.store.getDraft('guest', draft.id).fields.guest_account_consent, '1');
});

test('queue requires both explicit consents, real contact, name and a principal image', t => {
  const f = fixture(t);
  for (const fields of [{ guest_account_consent: '' }, { mv_accept_responsibility: '' }, { guest_name: '' }, { mv_phone: '222123456' }, { mv_email: 'anonymous@phone.local' }]) {
    const draft = f.draft(fields); assert.throws(() => f.engine().queue(draft.id));
    assert.equal(f.store.getDraft('guest', draft.id).state, 'draft');
  }
  assert.throws(() => f.engine().queue(f.draft({}, []).id), /imagen principal/);
  assert.throws(() => f.engine().queue(f.draft({}, ['image/avif']).id), /JPG/);
  assert.equal(f.calls.length, 0);
});

test('guest canonical fields exclude injected credentials and preserve the actual guest protocol', () => {
  const fields = validateGuestFields({ guest_name: 'Invitado', title: 'Prueba', content: 'Texto', category_id: '19', mv_city: 'Malabo', mv_phone: '+240222123456',
    mv_accept_responsibility: '1', guest_account_consent: '1', password: 'must-not-be-sent', context_token: 'must-not-be-sent', access_token: 'must-not-be-sent' });
  assert.equal(fields.password, undefined); assert.equal(fields.context_token, undefined); assert.equal(fields.access_token, undefined);
  assert.deepEqual(Object.keys(fields), Object.keys(fields).sort());
  assert.equal(validateGuestReceipt({ state: 'received', kind: 'guest', reference: REFERENCE, status: 'pending' }), true);
  assert.equal(validateGuestReceipt({ state: 'received', kind: 'guest', reference: 'bad', status: 'pending' }), false);
  assert.equal(validateGuestReceipt({ state: 'received', kind: 'guest', reference: REFERENCE, status: 'published' }), false);
});

test('guest publication sends complete real multipart bytes, manifest and browser-compatible body hash', async t => {
  const f = fixture(t), draft = f.draft({ needs_flyer: '1', flyer_details: 'Solicitud de diseño de prueba.' }, ['image/png', 'video/mp4', 'image/png']);
  const engine = f.engine(); engine.queue(draft.id);
  let expectedHash;
  f.handler = async call => {
    if (call.action === 'umagp_context') return f.context();
    assert.equal(call.action, 'umagp_submit'); assert.equal(call.headers.Cookie, '__Host-umagp_guest=' + COOKIE);
    assert.equal(call.form.get('guest_account_consent'), '1'); assert.equal(call.form.get('needs_flyer'), '1');
    assert.deepEqual(JSON.parse(call.form.get('upload_manifest')), { featured_image: 1, gallery: 1, videos: 1 });
    assert.match(call.form.get('submission_key'), /^[a-f0-9]{32}$/);
    const fields = validateGuestFields(draft.fields), files = [];
    for (const field of ['featured_image', 'gallery[]', 'videos[]']) for (const file of call.form.getAll(field)) {
      const bytes = Buffer.from(await file.arrayBuffer());
      files.push({ field, name: file.name, type: file.type, size: bytes.length, sha256: createHash('sha256').update(bytes).digest('hex') });
    }
    expectedHash = createHash('sha256').update(JSON.stringify({ fields, files })).digest('hex');
    assert.equal(call.form.get('client_body_hash'), expectedHash);
    return f.ok({ receipt_token: RECEIPT, reference: REFERENCE, status: 'pending' });
  };
  await engine.run();
  assert.deepEqual(actions(f), ['umagp_context', 'umagp_submit']);
  const saved = f.store.getDraft('guest', draft.id); assert.equal(saved.state, 'received');
  assert.equal(saved.receipt.status, 'pending'); assert.equal(saved.receipt.post_id, undefined); assert.equal(saved.receipt.receipt_token, undefined);
  assert.equal(saved.attachments.length, 3); assert.equal(f.notices.length, 1);
  const envelope = fs.readFileSync(path.join(f.root, 'guest-publishing-v1.umaw'));
  assert.equal(envelope.includes(Buffer.from(COOKIE)), false); assert.equal(envelope.includes(Buffer.from(RECEIPT)), false); assert.equal(envelope.includes(Buffer.from(expectedHash)), false);
});

test('lost ACK survives restart and recovers the same private receipt without another submit', async t => {
  const f = fixture(t), draft = f.draft(); let committed = false, originalKey;
  let engine = f.engine(); engine.queue(draft.id);
  f.handler = call => {
    if (call.action === 'umagp_context') return f.context({}, !call.headers.Cookie);
    if (call.action === 'umagp_submit') { committed = true; originalKey = call.form.get('submission_key'); throw new Error('ACK lost after commit'); }
    assert.equal(call.action, 'umagp_status'); assert.equal(call.form.get('submission_key'), originalKey); assert.equal(committed, true);
    return f.ok({ found: true, receipt_token: RECEIPT, reference: REFERENCE, status: 'pending' });
  };
  await engine.run(); assert.equal(f.store.getDraft('guest', draft.id).state, 'queued'); assert.equal(f.store.getDraft('guest', draft.id).attempts, 1);
  f.reopen(); engine = f.engine(); await engine.run(undefined, true);
  assert.deepEqual(actions(f), ['umagp_context', 'umagp_submit', 'umagp_context', 'umagp_status']);
  assert.equal(f.store.getDraft('guest', draft.id).state, 'received'); assert.equal(f.store.getDraft('guest', draft.id).receipt.reference, REFERENCE);
});

test('a durable private receipt repairs a crash before the SQLite receipt commit without network', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  const original = f.store.setDraftState.bind(f.store); let failOnce = true;
  f.store.setDraftState = (...args) => { if (args[2] === 'received' && failOnce) { failOnce = false; throw new Error('Simulated durable DB write failure'); } return original(...args); };
  await engine.run(); assert.equal(f.store.getDraft('guest', draft.id).state, 'queued');
  const priorRequests = f.calls.length; f.reopen(); f.handler = () => { throw new Error('No network should be needed'); };
  await f.engine().run(undefined, true); assert.equal(f.calls.length, priorRequests);
  assert.equal(f.store.getDraft('guest', draft.id).state, 'received');
});

test('a known incomplete upload resumes under the same idempotency key and hash', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  let submits = 0, key, hash;
  f.handler = call => {
    if (call.action === 'umagp_context') return f.context();
    if (call.action === 'umagp_status') { assert.equal(call.form.get('submission_key'), key); return f.ok({ found: false, resume_required: true }); }
    if (submits++ === 0) { key = call.form.get('submission_key'); hash = call.form.get('client_body_hash'); throw new HTTPError(503, 'Carga interrumpida'); }
    assert.equal(call.form.get('submission_key'), key); assert.equal(call.form.get('client_body_hash'), hash);
    return f.ok({ receipt_token: RECEIPT, reference: REFERENCE, status: 'pending' });
  };
  await engine.run(); await engine.run(undefined, true);
  assert.deepEqual(actions(f), ['umagp_context', 'umagp_submit', 'umagp_status', 'umagp_submit']); assert.equal(submits, 2);
  assert.equal(f.store.getDraft('guest', draft.id).state, 'received');
});

test('a server session change never silently creates another guest identity or duplicate submission', async t => {
  const f = fixture(t), draft = f.draft(); let engine = f.engine(); engine.queue(draft.id);
  f.handler = call => call.action === 'umagp_context' ? f.context() : Promise.reject(new Error('Connection lost'));
  await engine.run(); const before = f.vault.read(path.join(f.root, 'guest-publishing-v1.umaw'));
  f.reopen(); engine = f.engine(); f.handler = () => f.context({ session_tag: '9'.repeat(64) }, false);
  await engine.run(undefined, true);
  assert.equal(f.store.getDraft('guest', draft.id).state, 'conflict');
  assert.equal(actions(f).filter(action => action === 'umagp_submit').length, 1);
  assert.deepEqual(f.vault.read(path.join(f.root, 'guest-publishing-v1.umaw')), before);
});

test('an expired guest cookie permits a fresh submission but never retries old uncertain work under its replacement', async t => {
  let now = Date.now(); t.mock.method(Date, 'now', () => now);
  const f = fixture(t), oldDraft = f.draft(), engine = f.engine(); engine.queue(oldDraft.id);
  f.handler = call => call.action === 'umagp_context' ? f.context() : Promise.reject(new Error('Lost original receipt'));
  await engine.run(); assert.equal(f.store.getDraft('guest', oldDraft.id).state, 'queued');
  now += 31 * 86400_000;
  const fresh = f.draft({ title: 'Otra publicación autorizada' }); engine.queue(fresh.id);
  const newCookie = 'b'.repeat(64), newTag = 'c'.repeat(64); f.allowCookie(newCookie);
  const earlierCalls = f.calls.length;
  f.handler = call => {
    if (call.action === 'umagp_context') { assert.equal(call.headers.Cookie, undefined); return f.context({ session_tag: newTag }, newCookie); }
    assert.equal(call.action, 'umagp_submit'); assert.equal(call.form.get('title'), 'Otra publicación autorizada');
    assert.equal(call.headers.Cookie, '__Host-umagp_guest=' + newCookie);
    return f.ok({ receipt_token: RECEIPT, reference: REFERENCE, status: 'pending' });
  };
  await engine.run(undefined, true);
  assert.deepEqual(actions(f).slice(earlierCalls), ['umagp_context', 'umagp_submit']);
  assert.equal(f.store.getDraft('guest', oldDraft.id).state, 'conflict');
  assert.equal(f.store.getDraft('guest', fresh.id).state, 'received');
  assert.equal(f.store.getDraft('guest', oldDraft.id).attempts, 1);
});

test('withdrawal during context acquisition prevents POST and preserves an editable local draft', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  f.handler = () => { f.store.unqueueDraft('guest', draft.id); return f.context(); };
  await engine.run(); assert.deepEqual(actions(f), ['umagp_context']); assert.equal(f.store.getDraft('guest', draft.id).state, 'draft');
});

for (const editFields of [false, true]) test(`reauthorizing ${editFields ? 'edited' : 'unchanged'} content during context preparation defers the new identity and recovers a lost ACK without duplication`, { timeout: 5000 }, async t => {
  const f = fixture(t), draft = f.draft(); let engine = f.engine(); engine.queue(draft.id);
  const ledger = () => JSON.parse(f.vault.read(path.join(f.root, 'guest-publishing-v1.umaw')).toString('utf8')).records[draft.id];
  const original = ledger(), submitted = new Map(); let replacement, contexts = 0;
  const fields = editFields ? { ...draft.fields, title: 'Título corregido tras retirar el envío', content: 'Contenido y consentimiento guardados para el nuevo envío.', mv_city: 'Bata' } : draft.fields;
  f.handler = call => {
    if (call.action === 'umagp_context') {
      if (contexts++ === 0) {
        f.store.unqueueDraft('guest', draft.id);
        if (editFields) f.store.saveDraft('guest', { id: draft.id, fields });
        engine.queue(draft.id); replacement = ledger();
      }
      return f.context({}, !call.headers.Cookie);
    }
    const key = call.form.get('submission_key'), hash = call.form.get('client_body_hash');
    if (call.action === 'umagp_status') {
      const receipt = submitted.get(key);
      return receipt && receipt.hash === hash ? f.ok({ found: true, ...receipt.data }) : f.ok({ found: false });
    }
    assert.equal(call.action, 'umagp_submit');
    assert.equal(key, replacement.key); assert.equal(hash, replacement.bodyHash);
    assert.equal(call.form.get('title'), fields.title); assert.equal(call.form.get('content'), fields.content); assert.equal(call.form.get('mv_city'), fields.mv_city);
    submitted.set(key, { hash, data: { receipt_token: RECEIPT, reference: REFERENCE, status: 'pending' } });
    throw new HTTPError(0, 'ACK lost after commit');
  };
  await engine.run(undefined, true);
  assert.notEqual(replacement.key, original.key);
  assert.equal(replacement.bodyHash === original.bodyHash, !editFields);
  assert.deepEqual(actions(f), ['umagp_context'], 'The obsolete operation must finish without submitting or looping over its replacement.');
  assert.deepEqual(ledger(), replacement, 'The obsolete attempt must not claim or alter the replacement record.');
  let saved = f.store.getDraft('guest', draft.id);
  assert.equal(saved.state, 'queued'); assert.equal(saved.attempts, 0); assert.equal(saved.nextRetryAt, 0); assert.equal(saved.lastError, undefined);
  assert.equal(engine.status.syncing, false); assert.equal(engine.status.lastError, '');
  await engine.run(undefined, true);
  assert.deepEqual(actions(f), ['umagp_context', 'umagp_submit']);
  saved = f.store.getDraft('guest', draft.id); assert.equal(saved.state, 'queued'); assert.equal(saved.attempts, 1);
  f.reopen(); engine = f.engine(); await engine.run(undefined, true);
  assert.deepEqual(actions(f), ['umagp_context', 'umagp_submit', 'umagp_context', 'umagp_status']);
  assert.equal(submitted.size, 1); assert.equal(actions(f).filter(action => action === 'umagp_submit').length, 1);
  saved = f.store.getDraft('guest', draft.id); assert.equal(saved.state, 'received'); assert.equal(saved.receipt.reference, REFERENCE);
  assert.equal(saved.fields.content, fields.content); assert.equal(saved.attachments.length, 1);
});

test('a failed obsolete context operation cannot attach an error or retry delay to a replacement queue', { timeout: 5000 }, async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  f.handler = () => {
    f.store.unqueueDraft('guest', draft.id); engine.queue(draft.id);
    throw new HTTPError(503, 'Failure belongs to the withdrawn operation');
  };
  await engine.run(undefined, true);
  assert.deepEqual(actions(f), ['umagp_context']);
  const saved = f.store.getDraft('guest', draft.id);
  assert.equal(saved.state, 'queued'); assert.equal(saved.attempts, 0); assert.equal(saved.nextRetryAt, 0); assert.equal(saved.lastError, undefined);
  assert.equal(engine.status.syncing, false); assert.equal(engine.status.lastError, '');
});

test('a changed guest view stops the current attempt, and an authorized guest queue resumes while signed in', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  f.handler = () => { f.epoch = null; return f.context(); };
  await engine.run(); assert.deepEqual(actions(f), ['umagp_context']); assert.equal(f.store.getDraft('guest', draft.id).state, 'queued');
  f.store.setProfile({ id: 202, name: 'Cuenta distinta' });
  f.handler = () => f.ok({ receipt_token: RECEIPT, reference: REFERENCE, status: 'pending' });
  await engine.run(); assert.equal(f.store.getDraft('guest', draft.id).state, 'received');
  assert.equal(f.store.getDraft('202', draft.id), null); assert.equal(f.notices.length, 0); assert.equal(f.store.getNotices('202').length, 0);
});

test('a late receipt after sign-in remains guest-owned and displays no account notification', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  f.handler = call => {
    if (call.action === 'umagp_context') return f.context();
    f.epoch = null; return f.ok({ receipt_token: RECEIPT, reference: REFERENCE, status: 'pending' });
  };
  await engine.run(); assert.equal(f.store.getDraft('guest', draft.id).state, 'received'); assert.equal(f.notices.length, 0);
});

test('server unavailable or disabled leaves an authorized durable queue and never claims it was received', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  f.handler = () => { throw new HTTPError(404, 'Servicio no disponible'); };
  await engine.run(); assert.equal(f.store.getDraft('guest', draft.id).state, 'queued'); assert.equal(f.store.getDraft('guest', draft.id).receipt, undefined);
  f.handler = () => f.context({ enabled: false }); await engine.run(undefined, true);
  assert.equal(f.store.getDraft('guest', draft.id).state, 'queued'); assert.equal(actions(f).includes('umagp_submit'), false);
});

test('offline mode and paused synchronization make no unintended publication', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  f.store.updateSettings({ autoSync: false }); await engine.run(); assert.deepEqual(f.calls, []);
  f.store.updateSettings({ autoSync: true }); f.handler = () => { throw new HTTPError(0, 'Sin conexión'); };
  await engine.run(); assert.equal(f.store.getDraft('guest', draft.id).state, 'queued'); assert.equal(f.store.getDraft('guest', draft.id).attempts, 0);
});

test('missing or modified encrypted media is never replaced with a partial upload', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  fs.unlinkSync(draft.attachments[0].path); await engine.run();
  assert.equal(f.store.getDraft('guest', draft.id).state, 'rejected'); assert.equal(actions(f).includes('umagp_submit'), false);
  assert.equal(f.store.getDraft('guest', draft.id).attachments.length, 1);
});

test('a truncated or unconfirmed receipt stays queued for recovery under the same identity', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  f.handler = call => call.action === 'umagp_context' ? f.context() : f.ok({ reference: REFERENCE, status: 'pending' });
  await engine.run(); assert.equal(f.store.getDraft('guest', draft.id).state, 'queued'); assert.equal(f.store.getDraft('guest', draft.id).receipt, undefined);
});

test('moderation state updates and activation credentials remain private until explicit access', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id); await engine.run();
  const activation = 'https://unmillondeanuncios.online/wp-login.php?action=rp&key=private-reset-key&login=test-guest';
  f.handler = call => { assert.equal(call.action, 'umagp_status'); assert.equal(call.form.get('receipt_token'), RECEIPT); return f.ok({ reference: REFERENCE, status: 'approved', activation_url: activation, publication_url: 'https://unmillondeanuncios.online/anuncio-de-prueba/' }); };
  await engine.run(undefined, true);
  const saved = f.store.getDraft('guest', draft.id); assert.equal(saved.receipt.status, 'approved'); assert.equal(saved.receipt.activationAvailable, true);
  assert.equal(saved.receipt.activation_url, undefined); assert.equal(JSON.stringify(saved).includes('private-reset-key'), false);
  assert.equal(engine.activationURL(draft.id), activation); f.epoch = null; assert.throws(() => engine.activationURL(draft.id), /Invitado/);
});

test('foreign activation or publication URLs are discarded, never exposed to the UI', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  f.handler = call => call.action === 'umagp_context' ? f.context() : f.ok({ receipt_token: RECEIPT, reference: REFERENCE, status: 'approved', activation_url: 'https://attacker.test/wp-login.php?action=rp&key=k&login=l', publication_url: 'https://attacker.test/listing' });
  await engine.run(); const receipt = f.store.getDraft('guest', draft.id).receipt;
  assert.equal(receipt.activationAvailable, false); assert.equal(receipt.publication_url, undefined); assert.throws(() => engine.activationURL(draft.id));
});

test('an expired context renews once without changing the submission identity', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id); let posts = 0, key;
  f.handler = call => {
    if (call.action === 'umagp_context') return f.context({}, !call.headers.Cookie);
    if (posts++ === 0) { key = call.form.get('submission_key'); throw new HTTPError(403, 'Sesión caducada', 'umagp_context'); }
    assert.equal(call.form.get('submission_key'), key); return f.ok({ receipt_token: RECEIPT, reference: REFERENCE, status: 'pending' });
  };
  await engine.run(); assert.deepEqual(actions(f), ['umagp_context', 'umagp_submit', 'umagp_context', 'umagp_submit']);
  assert.equal(f.store.getDraft('guest', draft.id).state, 'received');
});

test('corrupt private state is preserved and prevents every network request', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  const file = path.join(f.root, 'guest-publishing-v1.umaw'); fs.writeFileSync(file, 'CORRUPT-DO-NOT-DELETE');
  const fresh = f.engine(); await fresh.run(); assert.deepEqual(f.calls, []); assert.match(fresh.status.lastError, /historial/);
  assert.equal(fs.readFileSync(file, 'utf8'), 'CORRUPT-DO-NOT-DELETE'); assert.equal(f.store.getDraft('guest', draft.id).state, 'queued');
});

test('concurrent runs share one operation and never submit the same draft twice', async t => {
  const f = fixture(t), draft = f.draft(), engine = f.engine(); engine.queue(draft.id);
  await Promise.all([engine.run(), engine.run(), engine.run()]);
  assert.equal(actions(f).filter(action => action === 'umagp_submit').length, 1); assert.equal(f.store.getDraft('guest', draft.id).state, 'received');
});

test('the real HTTP client keeps guest AJAX error codes without leaking nested HTML', async () => {
  const client = new Client(async () => new Response(JSON.stringify({ success: false, data: { code: 'umagp_context', message: '<b>Renueva la sesión</b>' } }), { status: 403, headers: { 'Content-Type': 'application/json' } }));
  await assert.rejects(() => client.request('https://unmillondeanuncios.online/wp-admin/admin-ajax.php', { method: 'POST', body: new FormData() }), error => error instanceof HTTPError && error.code === 'umagp_context' && error.message === 'Renueva la sesión');
});
