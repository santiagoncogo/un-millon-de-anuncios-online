const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { randomBytes, createHash } = require('node:crypto');
const { Store } = require('../dist/main/store.js');
const { Vault } = require('../dist/main/vault.js');
const { OfflineReminders } = require('../dist/main/offline-reminders.js');

function fixture(t) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'uma-reminders-'));
  const vault = new Vault(randomBytes(32));
  let store = new Store(root, vault.codec()), now = 1796500000000;
  const service = () => new OfflineReminders({ root, vault, store, now: () => now });
  t.after(() => { try { store.close(); } catch {} fs.rmSync(root, { recursive: true, force: true }); });
  return { root, vault, get store() { return store; }, service,
    get now() { return now; }, advance(ms) { now += ms; },
    reopen() { store.close(); store = new Store(root, vault.codec()); },
    draft(owner = 'guest') { return store.saveDraft(owner, { fields: { title: 'Título confidencial de mi anuncio' } }); },
    file(owner = 'guest') { return path.join(root, 'reminders-v1', createHash('sha256').update(owner).digest('hex') + '.bin'); },
  };
}
const hasCode = code => error => error && error.code === code;

test('encrypted reminders survive a fresh service and Store restart without exposing draft content', t => {
  const f = fixture(t), draft = f.draft(), reminder = f.service().set('guest', draft.id, f.now + 10000);
  const bytes = fs.readFileSync(f.file());
  assert.equal(bytes.subarray(0, 5).toString(), 'UMAW1');
  assert.equal(bytes.includes(Buffer.from(draft.id)), false);
  assert.equal(bytes.includes(Buffer.from('Título confidencial')), false);
  f.reopen();
  assert.deepEqual(f.service().list('guest'), [reminder]);
});

test('owners cannot read, reschedule or remove another owner reminder', t => {
  const f = fixture(t), draft = f.draft('101');
  f.service().set('101', draft.id, f.now + 10000);
  assert.deepEqual(f.service().list('202'), []);
  assert.throws(() => f.service().set('202', draft.id, f.now + 12000), hasCode('DRAFT_NOT_FOUND'));
  assert.equal(f.service().remove('202', draft.id), false);
  assert.equal(f.service().list('101').length, 1);
  assert.throws(() => f.service().list('../101'), hasCode('INVALID_ACCOUNT'));
});

test('one draft has one reminder; repeated identical scheduling is idempotent', t => {
  const f = fixture(t), draft = f.draft(), first = f.service().set('guest', draft.id, f.now + 10000);
  assert.deepEqual(f.service().set('guest', draft.id, first.dueAt), first);
  const next = f.service().set('guest', draft.id, f.now + 20000);
  assert.notEqual(next.id, first.id);
  assert.deepEqual(f.service().list('guest'), [next]);
  assert.equal(f.service().remove('guest', draft.id), true);
  assert.equal(f.service().remove('guest', draft.id), false);
});

test('dates must be future safe integers no more than 730 days ahead', t => {
  const f = fixture(t), draft = f.draft(), max = 730 * 86400000;
  for (const value of [f.now, f.now - 1, NaN, Infinity, String(f.now + 10000), f.now + .5, f.now + max + 1]) {
    assert.throws(() => f.service().set('guest', draft.id, value), hasCode('INVALID_REMINDER_TIME'));
  }
  assert.equal(f.service().set('guest', draft.id, f.now + max).dueAt, f.now + max);
});

test('due reminders persist generic notices once and remain read after another poll', t => {
  const f = fixture(t), draft = f.draft();
  f.service().set('guest', draft.id, f.now + 1000);
  assert.deepEqual(f.service().poll('guest'), []);
  f.advance(1000);
  const notices = f.service().poll('guest');
  assert.equal(notices.length, 1);
  assert.match(notices[0].id, /^local:reminder:[a-f0-9]{64}$/);
  assert.equal(notices[0].draftId, draft.id);
  assert.equal(notices[0].body.includes(draft.fields.title), false);
  assert.equal(notices[0].title.includes(draft.fields.title), false);
  f.store.markNoticeRead('guest', notices[0].id);
  f.reopen();
  assert.deepEqual(f.service().poll('guest'), []);
  assert.equal(f.store.getNotice('guest', notices[0].id).read, true);
  assert.equal(f.service().list('guest')[0].deliveredAt, f.now);
});

test('a notice recovered after marker-write failure never produces a duplicate OS delivery', t => {
  const f = fixture(t), draft = f.draft();
  f.service().set('guest', draft.id, f.now + 1000); f.advance(1000);
  const broken = new OfflineReminders({ root: f.root, store: f.store, now: () => f.now,
    vault: { read: file => f.vault.read(file), write() { throw new Error('disk full'); } } });
  assert.throws(() => broken.poll('guest'), /disk full/);
  assert.equal(f.store.getNotices('guest').length, 1);
  f.reopen();
  assert.deepEqual(f.service().poll('guest'), []);
  assert.equal(f.store.getNotices('guest').length, 1);
  assert.equal(f.service().list('guest')[0].deliveredAt, f.now);
});

test('closed-process time is recovered on next poll, in batches of ten oldest due', t => {
  const f = fixture(t), ids = [];
  for (let i = 0; i < 12; i++) { const draft = f.draft(); ids.push(draft.id); f.service().set('guest', draft.id, f.now + 1000 + i); }
  f.reopen(); f.advance(100000);
  assert.deepEqual(f.service().poll('guest').map(notice => notice.draftId), ids.slice(0, 10));
  assert.deepEqual(f.service().poll('guest').map(notice => notice.draftId), ids.slice(10));
  assert.deepEqual(f.service().poll('guest'), []);
});

test('deleted drafts no longer appear or generate reminders', t => {
  const f = fixture(t), draft = f.draft();
  f.service().set('guest', draft.id, f.now + 1000);
  f.store.deleteDraft('guest', draft.id); f.advance(1000);
  assert.deepEqual(f.service().list('guest'), []);
  assert.deepEqual(f.service().poll('guest'), []);
});

test('a received draft is not eligible for another reminder or delivery', t => {
  const f = fixture(t), draft = f.draft();
  f.service().set('guest', draft.id, f.now + 1000);
  const original = f.store.getDraft.bind(f.store);
  f.store.getDraft = (owner, id) => { const row = original(owner, id); return row && { ...row, state: 'received' }; };
  f.advance(1000);
  assert.deepEqual(f.service().poll('guest'), []);
  assert.deepEqual(f.service().list('guest'), []);
  assert.throws(() => f.service().set('guest', draft.id, f.now + 2000), hasCode('DRAFT_NOT_FOUND'));
});

test('a corrupt encrypted file is retained and cannot be silently reset by editing', t => {
  const f = fixture(t), draft = f.draft();
  f.service().set('guest', draft.id, f.now + 1000);
  const corrupted = Buffer.from('original file damaged but must be kept');
  fs.writeFileSync(f.file(), corrupted);
  for (const operation of [() => f.service().list('guest'), () => f.service().set('guest', draft.id, f.now + 2000),
    () => f.service().remove('guest', draft.id), () => f.service().poll('guest')]) {
    assert.throws(operation, hasCode('REMINDERS_LOCKED'));
    assert.deepEqual(fs.readFileSync(f.file()), corrupted);
  }
});

test('a different Vault key fails closed and retains the original encrypted bytes', t => {
  const f = fixture(t), draft = f.draft();
  f.service().set('guest', draft.id, f.now + 1000);
  const original = fs.readFileSync(f.file());
  const other = new OfflineReminders({ root: f.root, store: f.store, vault: new Vault(randomBytes(32)), now: () => f.now });
  assert.throws(() => other.list('guest'), hasCode('REMINDERS_LOCKED'));
  assert.deepEqual(fs.readFileSync(f.file()), original);
});

test('100 reminders are permitted per owner; replacing a time does not consume another slot', t => {
  const f = fixture(t), ids = [];
  for (let i = 0; i < 100; i++) { const draft = f.draft(); ids.push(draft.id); f.service().set('guest', draft.id, f.now + 1000 + i); }
  const extra = f.draft();
  assert.throws(() => f.service().set('guest', extra.id, f.now + 10000), hasCode('REMINDER_LIMIT'));
  f.service().set('guest', ids[0], f.now + 20000);
  assert.equal(f.service().list('guest').length, 100);
  f.service().remove('guest', ids[1]);
  f.service().set('guest', extra.id, f.now + 10000);
  assert.equal(f.service().list('guest').length, 100);
});

test('an encrypted file belonging to another owner cannot be transplanted', t => {
  const f = fixture(t), first = f.draft('101');
  f.service().set('101', first.id, f.now + 1000);
  fs.copyFileSync(f.file('101'), f.file('202'));
  assert.throws(() => f.service().list('202'), hasCode('REMINDERS_LOCKED'));
  assert.equal(f.service().list('101').length, 1);
});
