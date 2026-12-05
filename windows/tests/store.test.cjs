const test = require('node:test');
const assert = require('node:assert/strict');
const { mkdtempSync, mkdirSync, writeFileSync, truncateSync, rmSync } = require('node:fs');
const { tmpdir } = require('node:os');
const { join } = require('node:path');
const { randomUUID, randomBytes, createCipheriv, createDecipheriv } = require('node:crypto');
const { DatabaseSync } = require('node:sqlite');
const { Store } = require('../dist/main/store.js');

function fixture(t, codec) {
  const root = mkdtempSync(join(tmpdir(), 'uma-store-'));
  let store = new Store(root, codec);
  t.after(() => { try { store.close(); } catch {} rmSync(root, { recursive: true, force: true }); });
  return {
    root,
    get store() { return store; },
    reopen(replacementCodec = codec) { store.close(); store = new Store(root, replacementCodec); return store; },
    photo() {
      const photoId = randomUUID();
      mkdirSync(join(root, 'attachments'), { recursive: true });
      const path = join(root, 'attachments', photoId + '.jpg');
      const bytes = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0, 0, 0xff, 0xd9]);
      writeFileSync(path, bytes);
      return { id: photoId, name: 'fotografia.jpg', mime: 'image/jpeg', size: bytes.length, path };
    },
  };
}
const required = (title = 'Anuncio de prueba') => ({
  title, content: 'Descripción que no debe perderse al cerrar la aplicación.', category_id: '19',
  mv_city: 'Malabo', mv_phone: '555000000', mv_accept_responsibility: '1', mv_currency: 'XAF',
});
const hasCode = code => error => error && error.code === code;
function registered(store, userId = 101) {
  store.setProfile({ id: userId, name: `Usuario ${userId}`, email: `user${userId}@example.test`, roles: ['subscriber'] });
  return String(userId);
}
function ready(f, owner = registered(f.store)) {
  let draft = f.store.saveDraft(owner, { fields: required() });
  draft = f.store.addAttachment(owner, draft.id, f.photo());
  return { owner, draft };
}
function encryptedCodec(key = randomBytes(32)) {
  return {
    encrypt(value) {
      const iv = randomBytes(12);
      const cipher = createCipheriv('aes-256-gcm', key, iv);
      const bytes = Buffer.concat([cipher.update(value, 'utf8'), cipher.final()]);
      return Buffer.concat([iv, cipher.getAuthTag(), bytes]).toString('base64');
    },
    decrypt(value) {
      const bytes = Buffer.from(value, 'base64');
      const cipher = createDecipheriv('aes-256-gcm', key, bytes.subarray(0, 12));
      cipher.setAuthTag(bytes.subarray(12, 28));
      return Buffer.concat([cipher.update(bytes.subarray(28)), cipher.final()]).toString('utf8');
    },
  };
}

test('a first offline guest can save a partial draft and durable attachment across a restart', t => {
  const f = fixture(t);
  const draft = f.store.saveDraft('guest', { fields: { title: 'Trabajo sin conexión' } });
  const photo = f.photo();
  f.store.addAttachment('guest', draft.id, photo);
  f.store.updateSettings({ language: 'fr', maxCacheMb: 400 });
  f.store.setMeta('lastSync', 123456789);
  f.reopen();
  const saved = f.store.getDraft('guest', draft.id);
  assert.equal(saved.fields.title, 'Trabajo sin conexión');
  assert.equal(saved.attachments[0].path, photo.path);
  assert.equal(saved.state, 'draft');
  assert.equal(f.store.getSettings().language, 'fr');
  assert.equal(f.store.getMeta('lastSync'), 123456789);
  assert.throws(() => f.store.queueDraft('guest', draft.id), hasCode('AUTH_REQUIRED'));
});

test('one account cannot read, change, remove or enqueue another account draft', t => {
  const f = fixture(t);
  const { owner, draft } = ready(f);
  const other = registered(f.store, 202);
  assert.equal(f.store.getDraft(other, draft.id), null);
  assert.deepEqual(f.store.getDrafts(other), []);
  for (const operation of [
    () => f.store.saveDraft(other, { id: draft.id, fields: required('Intrusión') }),
    () => f.store.deleteDraft(other, draft.id),
    () => f.store.queueDraft(other, draft.id),
    () => f.store.addAttachment(other, draft.id, f.photo()),
    () => f.store.removeAttachment(other, draft.id, draft.attachments[0].id),
    () => f.store.claimDraft(other, draft.id),
  ]) assert.throws(operation, hasCode('DRAFT_NOT_FOUND'));
  assert.equal(f.store.getDraft(owner, draft.id).fields.title, draft.fields.title);
});

test('guest work is assigned only by an explicit adoption and retains its attachments and UUID', t => {
  const f = fixture(t);
  const draft = f.store.saveDraft('guest', { fields: required('Borrador de invitado') });
  f.store.addAttachment('guest', draft.id, f.photo());
  const owner = registered(f.store);
  assert.deepEqual(f.store.getDrafts(owner), []);
  assert.equal(f.store.getDrafts('guest').length, 1);
  assert.throws(() => f.store.adoptGuestDraft('202', draft.id), hasCode('AUTH_REQUIRED'));
  const adopted = f.store.adoptGuestDraft(owner, draft.id);
  assert.equal(adopted.id, draft.id);
  assert.equal(adopted.accountId, owner);
  assert.equal(adopted.attachments.length, 1);
  assert.equal(f.store.getDraft('guest', draft.id), null);
  assert.equal(f.store.queueDraft(owner, draft.id).state, 'queued');
  assert.throws(() => f.store.adoptGuestDraft(owner, draft.id), hasCode('DRAFT_NOT_FOUND'));
});

test('queue validation retains incomplete work and requires a featured image and consent', t => {
  const f = fixture(t);
  const owner = registered(f.store);
  let draft = f.store.saveDraft(owner, { fields: { title: 'A medias' } });
  assert.throws(() => f.store.queueDraft(owner, draft.id), hasCode('REQUIRED_FIELDS'));
  assert.equal(f.store.getDraft(owner, draft.id).fields.title, 'A medias');
  draft = f.store.saveDraft(owner, { id: draft.id, fields: required() });
  assert.throws(() => f.store.queueDraft(owner, draft.id), hasCode('IMAGE_REQUIRED'));
  f.store.addAttachment(owner, draft.id, f.photo());
  f.store.saveDraft(owner, { id: draft.id, fields: { ...required(), needs_flyer: '1' } });
  assert.throws(() => f.store.queueDraft(owner, draft.id), hasCode('ONLINE_REQUIRED'));
  assert.equal(f.store.getDraft(owner, draft.id).state, 'draft');
});

test('queueing is idempotent and freezes the payload until cancellation before a first attempt', t => {
  const f = fixture(t);
  const { owner, draft } = ready(f);
  const queued = f.store.queueDraft(owner, draft.id);
  const repeated = f.store.queueDraft(owner, draft.id);
  assert.equal(repeated.id, queued.id);
  assert.equal(repeated.attempts, 0);
  assert.throws(() => f.store.saveDraft(owner, { id: draft.id, fields: required('Otro título') }), hasCode('DRAFT_LOCKED'));
  assert.throws(() => f.store.addAttachment(owner, draft.id, f.photo()), hasCode('DRAFT_LOCKED'));
  assert.throws(() => f.store.removeAttachment(owner, draft.id, draft.attachments[0].id), hasCode('DRAFT_LOCKED'));
  assert.throws(() => f.store.deleteDraft(owner, draft.id), hasCode('DRAFT_LOCKED'));
  assert.equal(f.store.unqueueDraft(owner, draft.id).state, 'draft');
  assert.equal(f.store.saveDraft(owner, { id: draft.id, fields: required('Corregido antes de enviar') }).fields.title, 'Corregido antes de enviar');
});

test('interrupted submission survives restart under the same UUID and cannot be unsafely edited', t => {
  const f = fixture(t);
  const { owner, draft } = ready(f);
  f.store.queueDraft(owner, draft.id);
  assert.equal(f.store.claimDraft(owner, draft.id).attempts, 1);
  f.reopen();
  assert.equal(f.store.getDraft(owner, draft.id).state, 'sending');
  assert.equal(f.store.recoverInterrupted(owner), 1);
  assert.equal(f.store.recoverInterrupted(owner), 0);
  const recovered = f.store.getDraft(owner, draft.id);
  assert.equal(recovered.state, 'queued');
  assert.equal(recovered.attempts, 1);
  assert.equal(recovered.id, draft.id);
  assert.deepEqual(recovered.fields, draft.fields);
  assert.equal(recovered.attachments.length, 1);
  assert.throws(() => f.store.unqueueDraft(owner, draft.id), hasCode('SUBMISSION_STARTED'));
  assert.throws(() => f.store.saveDraft(owner, { id: draft.id, fields: required('Duplicado') }), hasCode('DRAFT_LOCKED'));
});

test('retry timing and session expiration preserve pending work', t => {
  const f = fixture(t);
  const { owner, draft } = ready(f);
  f.store.queueDraft(owner, draft.id);
  f.store.claimDraft(owner, draft.id);
  f.store.setDraftState(owner, draft.id, 'queued', { lastError: 'Conexión interrumpida', nextRetryAt: Date.now() + 60000 });
  assert.throws(() => f.store.claimDraft(owner, draft.id), hasCode('RETRY_LATER'));
  f.store.setDraftState(owner, draft.id, 'auth_required', { lastError: 'Inicia sesión de nuevo' });
  f.reopen();
  assert.equal(f.store.getDraft(owner, draft.id).state, 'auth_required');
  assert.equal(f.store.getDraft(owner, draft.id).lastError, 'Inicia sesión de nuevo');
  assert.equal(f.store.getDraft(owner, draft.id).attachments.length, 1);
  f.store.setDraftState(owner, draft.id, 'queued', { nextRetryAt: 0, lastError: '' });
  assert.equal(f.store.claimDraft(owner, draft.id).attempts, 2);
});

test('a confirmed receipt is retained with its real moderation status and cannot be resubmitted', t => {
  const f = fixture(t);
  const { owner, draft } = ready(f);
  f.store.queueDraft(owner, draft.id);
  f.store.claimDraft(owner, draft.id);
  assert.throws(() => f.store.setDraftState(owner, draft.id, 'received'), hasCode('INVALID_RECEIPT'));
  f.store.setDraftState(owner, draft.id, 'received', { receipt: { state: 'received', post_id: 453, post_status: 'pending' } });
  f.reopen();
  const received = f.store.getDraft(owner, draft.id);
  assert.equal(received.receipt.post_status, 'pending');
  assert.equal(received.state, 'received');
  assert.throws(() => f.store.claimDraft(owner, draft.id), hasCode('DRAFT_NOT_QUEUED'));
  assert.throws(() => f.store.queueDraft(owner, draft.id), hasCode('DRAFT_LOCKED'));
  assert.throws(() => f.store.setDraftState(owner, draft.id, 'queued'), hasCode('INVALID_STATE'));
  assert.throws(() => f.store.setDraftState(owner, draft.id, 'received', { receipt: { state: 'received', post_id: 999 } }), hasCode('INVALID_RECEIPT'));
});

test('a rejected submission retains fields, images and reason; a user correction gets a new UUID', t => {
  const f = fixture(t);
  const { owner, draft } = ready(f);
  f.store.queueDraft(owner, draft.id);
  f.store.claimDraft(owner, draft.id);
  f.store.setDraftState(owner, draft.id, 'rejected', { lastError: 'La cuota actual está agotada', receipt: { state: 'rejected', message: 'La cuota actual está agotada' } });
  f.reopen();
  const rejected = f.store.getDraft(owner, draft.id);
  assert.equal(rejected.attachments.length, 1);
  assert.equal(rejected.receipt.message, 'La cuota actual está agotada');
  assert.throws(() => f.store.setDraftState(owner, draft.id, 'queued'), hasCode('INVALID_STATE'));
  const corrected = f.store.saveDraft(owner, { fields: { ...rejected.fields, title: 'Revisión explícita' } });
  assert.notEqual(corrected.id, draft.id);
  assert.equal(corrected.state, 'draft');
  assert.equal(f.store.getDraft(owner, draft.id).state, 'rejected');
});

test('catalog replacement is atomic, per language, and handles a confirmed empty result', t => {
  const f = fixture(t);
  const es = [{ id: '42', title: 'Ordenador', url: 'https://unmillondeanuncios.online/anuncio/42/' }];
  f.store.replaceCatalog(es, 'es');
  f.store.replaceCatalog([{ ...es[0], title: 'Computer' }], 'en');
  assert.throws(() => f.store.replaceCatalog([es[0], { id: '43', title: 12 }], 'es'), hasCode('INVALID_CATALOG'));
  assert.deepEqual(f.store.getCatalog('es'), es);
  assert.equal(f.store.getCatalog('en')[0].title, 'Computer');
  f.reopen();
  assert.equal(f.store.getCatalog('es')[0].id, '42');
  f.store.replaceCatalog([], 'es');
  assert.deepEqual(f.store.getCatalog('es'), []);
  assert.equal(f.store.getCatalog('en').length, 1);
});

test('notification reads survive stale server responses and remain separated by account', t => {
  const f = fixture(t);
  const notice = { id: 'moderation-453', title: 'Recibido', body: 'Pendiente de revisión', time: Date.now(), read: false };
  f.store.upsertNotices('101', [notice]);
  f.store.markNoticeRead('101', notice.id);
  f.store.upsertNotices('101', [notice]);
  f.store.upsertNotices('202', [notice]);
  f.store.toggleFavorite('101', '453');
  f.reopen();
  assert.equal(f.store.getNotices('101')[0].read, true);
  assert.equal(f.store.getNotices('202')[0].read, false);
  assert.deepEqual(f.store.getNotices('guest'), []);
  assert.deepEqual(f.store.getFavorites('101'), ['453']);
  assert.deepEqual(f.store.getFavorites('202'), []);
  assert.deepEqual(f.store.toggleFavorite('101', '453'), []);
});

test('private payloads use the injected codec and fail closed when the key is unavailable', t => {
  const codec = encryptedCodec();
  const f = fixture(t, codec);
  const owner = registered(f.store);
  const draft = f.store.saveDraft(owner, { fields: required('Contenido privado que no debe quedar en texto claro') });
  f.store.upsertNotices(owner, [{ id: 'private-1', title: 'Aviso privado', body: 'Información personal', time: Date.now(), read: false }]);
  const reader = new DatabaseSync(join(f.root, 'uma.sqlite'), { readOnly: true });
  for (const table of ['profiles', 'drafts', 'notices']) {
    const payload = reader.prepare(`SELECT payload FROM ${table} LIMIT 1`).get().payload;
    assert.ok(payload.startsWith('enc1:'));
    assert.ok(!payload.includes('Información personal'));
    assert.ok(!payload.includes('Contenido privado'));
    assert.ok(!payload.includes('example.test'));
  }
  reader.close();
  f.reopen(codec);
  assert.equal(f.store.getDraft(owner, draft.id).fields.title, 'Contenido privado que no debe quedar en texto claro');
  f.reopen(encryptedCodec());
  assert.throws(() => f.store.getDraft(owner, draft.id), hasCode('PRIVATE_DATA_LOCKED'));
});

test('attachment metadata cannot point outside the app data directory or silently change byte size', t => {
  const f = fixture(t);
  const draft = f.store.saveDraft('guest', { fields: { title: 'Archivos' } });
  const outside = mkdtempSync(join(tmpdir(), 'uma-outside-'));
  t.after(() => rmSync(outside, { recursive: true, force: true }));
  const path = join(outside, 'secret.jpg');
  writeFileSync(path, 'outside');
  assert.throws(() => f.store.addAttachment('guest', draft.id, { id: randomUUID(), name: 'secret.jpg', mime: 'image/jpeg', size: 7, path }), hasCode('INVALID_ATTACHMENT'));
  const local = f.photo();
  assert.throws(() => f.store.addAttachment('guest', draft.id, { ...local, size: local.size + 1 }), hasCode('INVALID_ATTACHMENT'));
  assert.equal(f.store.getDraft('guest', draft.id).attachments.length, 0);
});

test('encrypted attachments retain plaintext size while validating the protected file bytes', t => {
  const f = fixture(t);
  const draft = f.store.saveDraft('guest', { fields: { title: 'Fotografía cifrada' } });
  const photo = f.photo();
  writeFileSync(photo.path, Buffer.alloc(photo.size + 33, 1));
  const saved = f.store.addAttachment('guest', draft.id, { ...photo, storedSize: photo.size + 33 });
  assert.equal(saved.attachments[0].size, photo.size);
  assert.equal(saved.attachments[0].storedSize, photo.size + 33);
  f.reopen();
  assert.equal(f.store.getDraft('guest', draft.id).attachments[0].storedSize, photo.size + 33);
});

test('the aggregate attachment size respects the server 100 MiB bound', t => {
  const f = fixture(t);
  const draft = f.store.saveDraft('guest', { fields: { title: 'Archivos grandes' } });
  const first = f.photo(), second = f.photo();
  for (const photo of [first, second]) {
    photo.size = 55 * 1024 * 1024;
    truncateSync(photo.path, photo.size);
  }
  f.store.addAttachment('guest', draft.id, first);
  assert.throws(() => f.store.addAttachment('guest', draft.id, second), hasCode('ATTACHMENT_LIMIT'));
  assert.equal(f.store.getDraft('guest', draft.id).attachments.length, 1);
});

test('opening a database from a newer app version is rejected without replacing its schema', t => {
  const root = mkdtempSync(join(tmpdir(), 'uma-newer-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const db = new DatabaseSync(join(root, 'uma.sqlite'));
  db.exec("CREATE TABLE future_data (value TEXT); INSERT INTO future_data VALUES ('keep'); PRAGMA user_version=99;");
  db.close();
  assert.throws(() => new Store(root), hasCode('NEWER_DATABASE'));
  const reader = new DatabaseSync(join(root, 'uma.sqlite'));
  assert.equal(reader.prepare('SELECT value FROM future_data').get().value, 'keep');
  reader.close();
});
