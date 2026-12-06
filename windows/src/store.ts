import { DatabaseSync } from 'node:sqlite';
import { mkdirSync, chmodSync, existsSync, realpathSync, statSync } from 'node:fs';
import { resolve, join, relative, isAbsolute } from 'node:path';
import { randomUUID } from 'node:crypto';
import type { Settings, Profile, Draft, DraftState, Listing, Notice, Attachment, Receipt, Language } from './shared';

/** The main process supplies Windows safeStorage. Omit only in tests/development. */
export interface PrivateCodec { encrypt(value: string): string; decrypt(value: string): string }
type DraftInput = { id?: string; fields: Record<string, string> };
type StatePatch = { lastError?: string; receipt?: Receipt; nextRetryAt?: number };
interface DraftRow {
  id: string; account_id: string; state: DraftState; created_at: number; updated_at: number;
  attempts: number; next_retry_at: number; payload: string;
}
interface NoticeRow { id: string; payload: string; time: number; read: number }
type PrivateDraft = Pick<Draft, 'fields' | 'attachments' | 'lastError' | 'receipt'>;

const LANGUAGES = new Set<Language>(['es', 'fr', 'en', 'pt', 'zh', 'ar']);
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const STATES = new Set<DraftState>(['draft', 'queued', 'sending', 'received', 'rejected', 'auth_required', 'conflict']);
const ATTACHMENT_MIMES = new Set(['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'image/avif', 'video/mp4', 'video/webm']);
const DEFAULT_SETTINGS: Settings = {
  language: 'es', notifications: true, background: false, autoLaunch: false,
  maxCacheMb: 250, downloadImages: true, autoSync: true, theme: 'light',
};

export class StoreError extends Error {
  constructor(public readonly code: string, message: string) { super(message); this.name = 'StoreError'; }
}
function fail(code: string, message: string): never { throw new StoreError(code, message); }
function account(value: string): string {
  if (typeof value !== 'string' || (value !== 'guest' && !/^[1-9]\d{0,19}$/.test(value))) {
    fail('INVALID_ACCOUNT', 'La cuenta local no es válida.');
  }
  return value;
}
function id(value: string): string {
  if (typeof value !== 'string' || !UUID.test(value)) fail('INVALID_ID', 'El identificador del borrador no es válido.');
  return value;
}
function itemId(value: string): string {
  if (typeof value !== 'string' || !/^[\w:.-]{1,180}$/.test(value)) fail('INVALID_ID', 'El identificador no es válido.');
  return value;
}
function language(value: Language): Language {
  if (!LANGUAGES.has(value)) fail('INVALID_LANGUAGE', 'El idioma no está disponible.');
  return value;
}
function textFields(value: Record<string, string>): Record<string, string> {
  if (!value || typeof value !== 'object' || Array.isArray(value)) fail('INVALID_FIELDS', 'Los campos del borrador no son válidos.');
  const entries = Object.entries(value);
  if (entries.length > 100) fail('INVALID_FIELDS', 'El borrador contiene demasiados campos.');
  const clean: Record<string, string> = Object.create(null);
  for (const [key, val] of entries) {
    if (!/^[a-zA-Z_][a-zA-Z0-9_]{0,79}$/.test(key) || ['__proto__', 'constructor', 'prototype'].includes(key)) {
      fail('INVALID_FIELDS', 'El nombre de un campo no es válido.');
    }
    if (typeof val !== 'string' || val.includes('\0') || val.length > (key === 'content' ? 100000 : 10000)) {
      fail('INVALID_FIELDS', 'El contenido de un campo no es válido o es demasiado largo.');
    }
    clean[key] = val;
  }
  if (Buffer.byteLength(JSON.stringify(clean), 'utf8') > 256 * 1024) fail('INVALID_FIELDS', 'El borrador es demasiado grande.');
  return clean;
}

/** Local persistence only. The sync service is responsible for server authentication. */
export class Store {
  private readonly db: DatabaseSync;
  private readonly root: string;
  private readonly codec?: PrivateCodec;

  constructor(root: string, codec?: PrivateCodec) {
    this.root = resolve(root);
    this.codec = codec;
    mkdirSync(this.root, { recursive: true, mode: 0o700 });
    this.db = new DatabaseSync(join(this.root, 'uma.sqlite'));
    this.db.exec('PRAGMA busy_timeout = 5000; PRAGMA foreign_keys = ON; PRAGMA journal_mode = WAL; PRAGMA synchronous = FULL;');
    const version = Number((this.db.prepare('PRAGMA user_version').get() as { user_version: number }).user_version);
    if (version > 1) { this.db.close(); fail('NEWER_DATABASE', 'Estos datos pertenecen a una versión más reciente de la aplicación.'); }
    if (version === 0) this.transaction(() => {
      this.db.exec(`
        CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        CREATE TABLE profiles (account_id TEXT PRIMARY KEY, payload TEXT NOT NULL);
        CREATE TABLE drafts (
          id TEXT PRIMARY KEY, account_id TEXT NOT NULL, state TEXT NOT NULL,
          created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL,
          attempts INTEGER NOT NULL DEFAULT 0, next_retry_at INTEGER NOT NULL DEFAULT 0,
          payload TEXT NOT NULL
        );
        CREATE INDEX drafts_owner ON drafts(account_id, updated_at DESC);
        CREATE INDEX drafts_queue ON drafts(account_id, state, next_retry_at);
        CREATE TABLE catalog (language TEXT NOT NULL, id TEXT NOT NULL, ordinal INTEGER NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(language,id));
        CREATE TABLE favorites (account_id TEXT PRIMARY KEY, payload TEXT NOT NULL);
        CREATE TABLE notices (account_id TEXT NOT NULL, id TEXT NOT NULL, time INTEGER NOT NULL, read INTEGER NOT NULL DEFAULT 0, payload TEXT NOT NULL, PRIMARY KEY(account_id,id));
        CREATE INDEX notices_owner ON notices(account_id, time DESC);
        PRAGMA user_version = 1;
      `);
    });
    this.db.exec(`CREATE TABLE IF NOT EXISTS workspace_records (
      owner TEXT NOT NULL, area TEXT NOT NULL, id TEXT NOT NULL, payload TEXT NOT NULL,
      PRIMARY KEY(owner,area,id));
      CREATE TABLE IF NOT EXISTS listing_visits (owner TEXT NOT NULL, visited INTEGER NOT NULL, payload TEXT NOT NULL);
      CREATE INDEX IF NOT EXISTS visits_period ON listing_visits(owner,visited);`);
    for (const suffix of ['', '-wal', '-shm']) {
      const path = join(this.root, `uma.sqlite${suffix}`);
      if (existsSync(path)) { try { chmodSync(path, 0o600); } catch { /* Windows uses the inherited user ACL. */ } }
    }
  }

  private transaction<T>(fn: () => T): T {
    this.db.exec('BEGIN IMMEDIATE');
    try { const result = fn(); this.db.exec('COMMIT'); return result; }
    catch (error) { this.db.exec('ROLLBACK'); throw error; }
  }

  private encode(value: unknown): string {
    const json = JSON.stringify(value);
    return this.codec ? `enc1:${this.codec.encrypt(json)}` : `json1:${json}`;
  }
  private decode<T>(value: string): T {
    try {
      if (value.startsWith('enc1:')) {
        if (!this.codec) return fail('PRIVATE_DATA_LOCKED', 'No se pueden desbloquear los datos de esta cuenta.');
        return JSON.parse(this.codec.decrypt(value.slice(5))) as T;
      }
      if (value.startsWith('json1:')) return JSON.parse(value.slice(6)) as T;
    } catch { fail('PRIVATE_DATA_LOCKED', 'No se pueden desbloquear los datos de esta cuenta.'); }
    return fail('PRIVATE_DATA_LOCKED', 'El formato de los datos locales no se puede abrir.');
  }

  moveWorkspaceRecords(owner:string,from:string,to:string):void {
    if(from===to)return;
    this.transaction(()=>{
      this.db.prepare('INSERT OR IGNORE INTO workspace_records SELECT owner,?,id,payload FROM workspace_records WHERE owner=? AND area=?').run(to,account(owner),from);
      this.db.prepare('DELETE FROM workspace_records WHERE owner=? AND area=?').run(account(owner),from);
    });
  }
  workspaceGet<T>(owner:string, area:string, key:string):T|null {
    const row=this.db.prepare('SELECT payload FROM workspace_records WHERE owner=? AND area=? AND id=?').get(account(owner),area,key) as {payload:string}|undefined;
    return row ? this.decode<T>(row.payload) : null;
  }
  workspacePut(owner:string, area:string, key:string, value:unknown):void {
    this.db.prepare('INSERT INTO workspace_records VALUES(?,?,?,?) ON CONFLICT(owner,area,id) DO UPDATE SET payload=excluded.payload')
      .run(account(owner),area,key,this.encode(value));
  }
  workspaceList<T>(owner:string, area:string):T[] {
    const rows=this.db.prepare('SELECT payload FROM workspace_records WHERE owner=? AND area=?').all(account(owner),area) as {payload:string}[];
    return rows.map(row=>this.decode<T>(row.payload));
  }
  workspaceRemove(owner:string, area:string, key:string):void {
    this.db.prepare('DELETE FROM workspace_records WHERE owner=? AND area=? AND id=?').run(account(owner),area,key);
  }
  noteListingVisit(owner:string, item:Listing, at=Date.now()):void {
    this.db.prepare('INSERT INTO listing_visits VALUES(?,?,?)').run(account(owner),at,
      this.encode({id:item.id,title:item.title,country:item.country||'',city:item.location||''}));
  }
  visitCounts(owner:string, since:number, until:number) {
    const rows=this.db.prepare('SELECT payload FROM listing_visits WHERE owner=? AND visited>=? AND visited<?')
      .iterate(account(owner),since,until);
    const totals=new Map<string,{id:string;title:string;country:string;city:string;views:number}>();
    for(const row of rows){
      const item=this.decode<{id:string;title:string;country:string;city:string}>(String(row.payload));
      const key=JSON.stringify([item.id,item.country,item.city]);
      const prior=totals.get(key);
      if(prior)prior.views++;else totals.set(key,{...item,views:1});
    }
    return [...totals.values()].sort((a,b)=>b.views-a.views);
  }
  getMeta<T = unknown>(key: string): T | null {
    const row = this.db.prepare('SELECT value FROM meta WHERE key=?').get(key) as { value: string } | undefined;
    return row ? JSON.parse(row.value) as T : null;
  }
  setMeta(key: string, value: unknown): void {
    if (!/^[\w:.-]{1,180}$/.test(key)) fail('INVALID_META', 'La clave de configuración no es válida.');
    const json = JSON.stringify(value);
    if (json === undefined || Buffer.byteLength(json) > 1024 * 1024) fail('INVALID_META', 'El valor de configuración no es válido.');
    this.db.prepare('INSERT INTO meta(key,value) VALUES(?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value').run(key, json);
  }
  getSettings(): Settings {
    return { ...DEFAULT_SETTINGS, ...this.getMeta<Partial<Settings>>('settings') };
  }
  updateSettings(patch: Partial<Settings>): Settings {
    if (!patch || typeof patch !== 'object' || Array.isArray(patch)) fail('INVALID_SETTINGS', 'Los ajustes no son válidos.');
    const result = this.getSettings();
    const booleanKeys = new Set(['notifications', 'background', 'autoLaunch', 'downloadImages', 'autoSync']);
    for (const [key, value] of Object.entries(patch)) {
      if (booleanKeys.has(key)) {
        if (typeof value !== 'boolean') fail('INVALID_SETTINGS', 'El ajuste debe estar activado o desactivado.');
        (result as unknown as Record<string, unknown>)[key] = value;
      } else if (key === 'language') result.language = language(value as Language);
      else if (key === 'theme') {
        if (value !== 'light' && value !== 'dark') fail('INVALID_SETTINGS', 'El tema no es válido.');
        result.theme = value;
      } else if (key === 'maxCacheMb') {
        if (typeof value !== 'number' || !Number.isInteger(value) || value < 25 || value > 4096) fail('INVALID_SETTINGS', 'El espacio debe estar entre 25 y 4096 MB.');
        result.maxCacheMb = value;
      } else fail('INVALID_SETTINGS', 'Ese ajuste no está disponible.');
    }
    this.setMeta('settings', result);
    return result;
  }

  getProfile(accountId: string): Profile | null {
    const row = this.db.prepare('SELECT payload FROM profiles WHERE account_id=?').get(account(accountId)) as { payload: string } | undefined;
    return row ? this.decode<Profile>(row.payload) : null;
  }
  setProfile(profile: Profile): Profile {
    if (!profile || !Number.isSafeInteger(profile.id) || profile.id <= 0 || typeof profile.name !== 'string') fail('INVALID_PROFILE', 'La información de la cuenta no es válida.');
    const owner = account(String(profile.id));
    this.db.prepare('INSERT INTO profiles(account_id,payload) VALUES(?,?) ON CONFLICT(account_id) DO UPDATE SET payload=excluded.payload').run(owner, this.encode(profile));
    return this.getProfile(owner)!;
  }

  private readDraft(row: DraftRow): Draft {
    const data = this.decode<PrivateDraft>(row.payload);
    return { id: row.id, accountId: row.account_id, state: row.state, createdAt: row.created_at,
      updatedAt: row.updated_at, attempts: row.attempts, nextRetryAt: row.next_retry_at,
      fields: data.fields, attachments: data.attachments, lastError: data.lastError, receipt: data.receipt };
  }
  private requireDraft(accountId: string, draftId: string): Draft {
    const result = this.getDraft(accountId, draftId);
    if (!result) fail('DRAFT_NOT_FOUND', 'No se encuentra el borrador en esta cuenta.');
    return result;
  }
  private editable(draft: Draft): void {
    if (draft.state !== 'draft' || draft.attempts > 0) fail('DRAFT_LOCKED', 'Este envío ya está preparado o enviado. Crea un nuevo borrador para corregirlo.');
  }
  private writeDraft(draft: Draft): Draft {
    const payload: PrivateDraft = { fields: draft.fields, attachments: draft.attachments,
      lastError: draft.lastError, receipt: draft.receipt };
    this.db.prepare(`UPDATE drafts SET state=?,updated_at=?,attempts=?,next_retry_at=?,payload=? WHERE id=? AND account_id=?`)
      .run(draft.state, draft.updatedAt, draft.attempts, draft.nextRetryAt, this.encode(payload), draft.id, draft.accountId);
    return this.requireDraft(draft.accountId, draft.id);
  }
  getDrafts(accountId: string): Draft[] {
    const rows = this.db.prepare('SELECT * FROM drafts WHERE account_id=? ORDER BY updated_at DESC, id').all(account(accountId)) as unknown as DraftRow[];
    return rows.map(row => this.readDraft(row));
  }
  getDraft(accountId: string, draftId: string): Draft | null {
    const row = this.db.prepare('SELECT * FROM drafts WHERE account_id=? AND id=?').get(account(accountId), id(draftId)) as unknown as DraftRow | undefined;
    return row ? this.readDraft(row) : null;
  }
  saveDraft(accountId: string, input: DraftInput): Draft {
    account(accountId);
    if (!input || typeof input !== 'object') fail('INVALID_FIELDS', 'El borrador no es válido.');
    const fields = textFields(input.fields);
    return this.transaction(() => {
      if (input.id) {
        const draft = this.requireDraft(accountId, input.id);
        this.editable(draft);
        return this.writeDraft({ ...draft, fields, updatedAt: Date.now(), lastError: undefined });
      }
      const draftId = randomUUID();
      const now = Date.now();
      this.db.prepare('INSERT INTO drafts(id,account_id,state,created_at,updated_at,attempts,next_retry_at,payload) VALUES(?,?,?,?,?,0,0,?)')
        .run(draftId, accountId, 'draft', now, now, this.encode({ fields, attachments: [] }));
      return this.requireDraft(accountId, draftId);
    });
  }
  /** Explicit user action; anonymous work is never silently assigned at sign-in. */
  adoptGuestDraft(accountId: string, draftId: string): Draft {
    if (account(accountId) === 'guest' || !this.getProfile(accountId)) fail('AUTH_REQUIRED', 'Inicia sesión para asociar este borrador a tu cuenta.');
    return this.transaction(() => {
      const draft = this.requireDraft('guest', draftId);
      this.editable(draft);
      this.db.prepare('UPDATE drafts SET account_id=?,updated_at=? WHERE id=? AND account_id=?').run(accountId, Date.now(), draft.id, 'guest');
      return this.requireDraft(accountId, draft.id);
    });
  }
  deleteDraft(accountId: string, draftId: string): boolean {
    return this.transaction(() => {
      const draft = this.requireDraft(accountId, draftId);
      // An uncertain submission remains queryable until its server receipt is resolved.
      if (['queued', 'sending', 'auth_required'].includes(draft.state) || (draft.state === 'conflict' && draft.attempts > 0)) {
        fail('DRAFT_LOCKED', 'Resuelve o cancela el envío pendiente antes de eliminarlo.');
      }
      this.db.prepare('DELETE FROM drafts WHERE id=? AND account_id=?').run(draftId, accountId);
      return true;
    });
  }
  queueDraft(accountId: string, draftId: string): Draft {
    if (account(accountId) === 'guest' || !this.getProfile(accountId)) fail('AUTH_REQUIRED', 'Inicia sesión para enviar este anuncio a revisión.');
    return this.transaction(() => {
      const draft = this.requireDraft(accountId, draftId);
      if (draft.state === 'queued') return draft;
      this.editable(draft);
      const required = ['title', 'content', 'category_id', 'mv_city', 'mv_phone'];
      if (required.some(key => !draft.fields[key]?.trim()) || draft.fields.mv_accept_responsibility !== '1') {
        fail('REQUIRED_FIELDS', 'Completa los campos obligatorios y acepta la responsabilidad del anuncio.');
      }
      if (!/^[1-9]\d*$/.test(draft.fields.category_id)) fail('REQUIRED_FIELDS', 'Selecciona una categoría válida.');
      if (!draft.attachments.some(file => file.mime.startsWith('image/'))) fail('IMAGE_REQUIRED', 'Añade una imagen principal antes de enviar.');
      if (draft.fields.needs_flyer === '1') fail('ONLINE_REQUIRED', 'La solicitud de un diseño publicitario debe revisarse en la web.');
      return this.writeDraft({ ...draft, state: 'queued', updatedAt: Date.now(), nextRetryAt: 0, lastError: undefined });
    });
  }
  /** An explicit guest submission stays owned by the guest, even after sign-in. */
  queueGuestDraft(draftId: string): Draft {
    return this.transaction(() => {
      const draft = this.requireDraft('guest', draftId);
      if (draft.state === 'queued') return draft;
      this.editable(draft);
      const required = ['title', 'content', 'category_id', 'mv_city', 'mv_phone', 'guest_name'];
      if (required.some(key => !draft.fields[key]?.trim()) || draft.fields.mv_accept_responsibility !== '1' || draft.fields.guest_account_consent !== '1') {
        fail('REQUIRED_FIELDS', 'Completa tus datos y acepta la revisión del anuncio y la creación de tu cuenta.');
      }
      if (!/^[1-9]\d*$/.test(draft.fields.category_id)) fail('REQUIRED_FIELDS', 'Selecciona una categoría válida.');
      if (!draft.attachments.some(file => file.mime.startsWith('image/'))) fail('IMAGE_REQUIRED', 'Añade una imagen principal antes de enviar.');
      return this.writeDraft({ ...draft, state: 'queued', updatedAt: Date.now(), nextRetryAt: 0, lastError: undefined });
    });
  }
  unqueueDraft(accountId: string, draftId: string): Draft {
    return this.transaction(() => {
      const draft = this.requireDraft(accountId, draftId);
      if (draft.attempts > 0 || !['queued', 'auth_required'].includes(draft.state)) {
        fail('SUBMISSION_STARTED', 'El envío puede haber llegado al servidor. Espera su confirmación antes de preparar otro.');
      }
      return this.writeDraft({ ...draft, state: 'draft', updatedAt: Date.now(), nextRetryAt: 0, lastError: undefined });
    });
  }
  claimDraft(accountId: string, draftId: string): Draft {
    return this.transaction(() => {
      const draft = this.requireDraft(accountId, draftId);
      if (draft.state !== 'queued') fail('DRAFT_NOT_QUEUED', 'Este borrador no está pendiente de envío.');
      if (draft.nextRetryAt > Date.now()) fail('RETRY_LATER', 'El próximo intento se realizará más tarde.');
      return this.writeDraft({ ...draft, state: 'sending', attempts: draft.attempts + 1, updatedAt: Date.now(), lastError: undefined });
    });
  }
  setDraftState(accountId: string, draftId: string, state: DraftState, patch: StatePatch = {}): Draft {
    if (!STATES.has(state) || state === 'draft' || state === 'sending') fail('INVALID_STATE', 'El estado de envío no es válido.');
    return this.transaction(() => {
      const draft = this.requireDraft(accountId, draftId);
      if (draft.state === 'draft' || (['received', 'rejected', 'conflict'].includes(draft.state) && draft.state !== state)) {
        fail('INVALID_STATE', 'Un envío resuelto no puede enviarse de nuevo con el mismo identificador.');
      }
      if (state === 'received') {
        const receipt = patch.receipt ?? draft.receipt;
        const guestReceipt = draft.accountId === 'guest' && receipt?.kind === 'guest';
        const validIdentity = guestReceipt
          ? typeof receipt.reference === 'string' && /^G-[A-F0-9]{12}$/.test(receipt.reference) && ['pending','processing','approved','rejected'].includes(String(receipt.status))
          : Number.isSafeInteger(receipt?.post_id) && Number(receipt?.post_id) > 0;
        if (!receipt || receipt.state !== 'received' || !validIdentity || (receipt.kind === 'guest' && !guestReceipt)) {
          fail('INVALID_RECEIPT', 'Falta la confirmación válida del servidor.');
        }
        if (draft.receipt?.reference && draft.receipt.reference !== receipt.reference) fail('INVALID_RECEIPT', 'La confirmación no coincide con el envío guardado.');
        if (draft.receipt?.post_id && draft.receipt.post_id !== receipt.post_id) fail('INVALID_RECEIPT', 'La confirmación no coincide con el envío guardado.');
      }
      const nextRetryAt = patch.nextRetryAt ?? draft.nextRetryAt;
      if (!Number.isSafeInteger(nextRetryAt) || nextRetryAt < 0) fail('INVALID_STATE', 'La fecha de reintento no es válida.');
      return this.writeDraft({ ...draft, state, updatedAt: Date.now(),
        nextRetryAt: ['received', 'rejected', 'conflict'].includes(state) ? 0 : nextRetryAt,
        lastError: patch.lastError === undefined ? draft.lastError : String(patch.lastError).slice(0, 2000),
        receipt: patch.receipt ?? draft.receipt });
    });
  }
  recoverInterrupted(accountId: string): number {
    const result = this.db.prepare("UPDATE drafts SET state='queued',updated_at=?,next_retry_at=0 WHERE account_id=? AND state='sending'").run(Date.now(), account(accountId));
    return Number(result.changes);
  }

  addAttachment(accountId: string, draftId: string, file: Attachment & { path: string }): Draft {
    id(file.id);
    if (!ATTACHMENT_MIMES.has(file.mime) || typeof file.name !== 'string' || !file.name || file.name.length > 200 || /[\0/\\]/.test(file.name)) {
      fail('INVALID_ATTACHMENT', 'El archivo seleccionado no es compatible.');
    }
    if (!Number.isSafeInteger(file.size) || file.size <= 0 || file.size > 64 * 1024 * 1024 || typeof file.path !== 'string') {
      fail('INVALID_ATTACHMENT', 'El archivo está vacío o supera los 64 MB.');
    }
    let actual: string;
    try { actual = realpathSync(file.path); } catch { return fail('ATTACHMENT_MISSING', 'No se encuentra la copia local del archivo.'); }
    const rel = relative(realpathSync(this.root), actual);
    if (!rel || rel === '..' || rel.startsWith(`..${process.platform === 'win32' ? '\\' : '/'}`) || isAbsolute(rel)) {
      fail('INVALID_ATTACHMENT', 'El archivo debe estar guardado dentro de los datos de la aplicación.');
    }
    const storedSize = file.storedSize ?? file.size;
    if (!Number.isSafeInteger(storedSize) || storedSize < file.size || storedSize > file.size + 1024) {
      fail('INVALID_ATTACHMENT', 'El tamaño de la copia protegida no es válido.');
    }
    const stat = statSync(actual);
    if (!stat.isFile() || stat.size !== storedSize) fail('INVALID_ATTACHMENT', 'El archivo local ha cambiado. Selecciónalo de nuevo.');
    return this.transaction(() => {
      const draft = this.requireDraft(accountId, draftId);
      this.editable(draft);
      if (draft.attachments.some(existing => existing.id === file.id)) fail('ATTACHMENT_EXISTS', 'Este archivo ya está adjunto.');
      if (draft.attachments.length >= 12 || draft.attachments.reduce((sum, item) => sum + item.size, 0) + file.size > 100 * 1024 * 1024) {
        fail('ATTACHMENT_LIMIT', 'Cada borrador admite hasta 12 archivos y 100 MB en total.');
      }
      const attachment: Attachment = { id: file.id, name: file.name, mime: file.mime, size: file.size, storedSize, path: actual };
      return this.writeDraft({ ...draft, attachments: [...draft.attachments, attachment], updatedAt: Date.now() });
    });
  }
  removeAttachment(accountId: string, draftId: string, attachmentId: string): Draft {
    id(attachmentId);
    return this.transaction(() => {
      const draft = this.requireDraft(accountId, draftId);
      this.editable(draft);
      if (!draft.attachments.some(file => file.id === attachmentId)) fail('ATTACHMENT_MISSING', 'No se encuentra este archivo en el borrador.');
      return this.writeDraft({ ...draft, attachments: draft.attachments.filter(file => file.id !== attachmentId), updatedAt: Date.now() });
    });
  }

  getCatalog(lang: Language = this.getSettings().language): Listing[] {
    const rows = this.db.prepare('SELECT payload FROM catalog WHERE language=? ORDER BY ordinal,id').all(language(lang)) as { payload: string }[];
    return rows.map(row => JSON.parse(row.payload) as Listing);
  }
  hasCatalog(lang: Language): boolean {
    language(lang);
    // Recognize pre-0.2 downloads, including an authoritative empty result.
    return this.getMeta<boolean>(`catalogInitialized:${lang}`) === true
      || (this.getMeta<number>(`publicAt:${lang}`) || 0) > 0
      || !!this.db.prepare('SELECT 1 FROM catalog WHERE language=? LIMIT 1').get(lang);
  }
  seedCatalog(listings: Listing[], lang: Language): boolean {
    if (this.hasCatalog(lang)) return false;
    this.replaceCatalog(listings, lang);
    return true;
  }
  replaceCatalog(listings: Listing[], lang: Language): void {
    language(lang);
    if (!Array.isArray(listings) || listings.length > 10000) fail('INVALID_CATALOG', 'La descarga del catálogo no es válida.');
    const encoded = new Map<string, string>();
    for (const listing of listings) {
      itemId(listing.id);
      if (typeof listing.title !== 'string' || typeof listing.url !== 'string') fail('INVALID_CATALOG', 'La ficha descargada no es válida.');
      const json = JSON.stringify(listing);
      if (Buffer.byteLength(json) > 512 * 1024) fail('INVALID_CATALOG', 'Una ficha del catálogo es demasiado grande.');
      encoded.set(listing.id, json);
    }
    this.transaction(() => {
      this.db.prepare('DELETE FROM catalog WHERE language=?').run(lang);
      const insert = this.db.prepare('INSERT INTO catalog(language,id,ordinal,payload) VALUES(?,?,?,?)');
      let order = 0;
      for (const [listingId, payload] of encoded) insert.run(lang, listingId, order++, payload);
      this.setMeta(`catalogInitialized:${lang}`, true);
    });
  }
  getFavorites(accountId: string): string[] {
    const row = this.db.prepare('SELECT payload FROM favorites WHERE account_id=?').get(account(accountId)) as { payload: string } | undefined;
    return row ? this.decode<string[]>(row.payload) : [];
  }
  toggleFavorite(accountId: string, listingId: string): string[] {
    account(accountId); itemId(listingId);
    return this.transaction(() => {
      const current = this.getFavorites(accountId);
      const next = current.includes(listingId) ? current.filter(value => value !== listingId) : [...current, listingId];
      this.db.prepare('INSERT INTO favorites(account_id,payload) VALUES(?,?) ON CONFLICT(account_id) DO UPDATE SET payload=excluded.payload').run(accountId, this.encode(next));
      return next;
    });
  }
  getNotices(accountId: string): Notice[] {
    const rows = this.db.prepare('SELECT id,payload,time,read FROM notices WHERE account_id=? ORDER BY time DESC,id LIMIT 1000').all(account(accountId)) as unknown as NoticeRow[];
    return rows.map(row => ({ ...this.decode<Notice>(row.payload), id: row.id, time: row.time, read: !!row.read }));
  }
  getNotice(accountId: string, noticeId: string): Notice | null {
    const row = this.db.prepare('SELECT id,payload,time,read FROM notices WHERE account_id=? AND id=?').get(account(accountId), itemId(noticeId)) as unknown as NoticeRow | undefined;
    return row ? { ...this.decode<Notice>(row.payload), id: row.id, time: row.time, read: !!row.read } : null;
  }
  upsertNotices(accountId: string, notices: Notice[]): void {
    account(accountId);
    if (!Array.isArray(notices) || notices.length > 1000) fail('INVALID_NOTICES', 'La lista de avisos no es válida.');
    const safe = notices.map(notice => {
      itemId(notice.id);
      if (typeof notice.title !== 'string' || notice.title.length > 1000 || typeof notice.body !== 'string' || notice.body.length > 20000 || !Number.isSafeInteger(notice.time) || notice.time < 0) {
        fail('INVALID_NOTICES', 'El aviso recibido no es válido.');
      }
      return { ...notice, read: !!notice.read };
    });
    this.transaction(() => {
      const insert = this.db.prepare('INSERT INTO notices(account_id,id,time,read,payload) VALUES(?,?,?,?,?) ON CONFLICT(account_id,id) DO UPDATE SET time=excluded.time,read=MAX(notices.read,excluded.read),payload=excluded.payload');
      for (const notice of safe) insert.run(accountId, notice.id, notice.time, notice.read ? 1 : 0, this.encode(notice));
    });
  }
  markNoticeRead(accountId: string, noticeId: string): Notice | null {
    this.db.prepare('UPDATE notices SET read=1 WHERE account_id=? AND id=?').run(account(accountId), itemId(noticeId));
    const row = this.db.prepare('SELECT id,payload,time,read FROM notices WHERE account_id=? AND id=?').get(accountId, noticeId) as unknown as NoticeRow | undefined;
    return row ? { ...this.decode<Notice>(row.payload), id: row.id, time: row.time, read: !!row.read } : null;
  }

  /** Import receipts are private and scoped to the destination account. */
  findImportedDraft(accountId: string, archiveHash: string): Draft | null {
    account(accountId);
    if (!/^[a-f0-9]{64}$/.test(archiveHash)) fail('INVALID_ARCHIVE_HASH', 'La copia no tiene un identificador válido.');
    const encoded = this.getMeta<string>(`draftImports:${accountId}`);
    if (encoded === null || encoded === undefined) return null;
    if (typeof encoded !== 'string') fail('PRIVATE_DATA_LOCKED', 'No se puede abrir el registro de importaciones.');
    const rows = this.decode<{ hash: string; id: string }[]>(encoded);
    if (!Array.isArray(rows) || rows.length > 1000 || rows.some(row => !row || typeof row.hash !== 'string' || !/^[a-f0-9]{64}$/.test(row.hash) || typeof row.id !== 'string' || !UUID.test(row.id))) {
      fail('PRIVATE_DATA_LOCKED', 'No se puede abrir el registro de importaciones.');
    }
    const row = rows.find(row => row.hash === archiveHash);
    return row ? this.getDraft(accountId, row.id) : null;
  }

  /** Files are already encrypted and fsynced; draft + receipt become durable together. */
  importDraftCopy(accountId: string, input: Record<string, string>, files: Attachment[], archiveHash: string): { draft: Draft; duplicate: boolean } {
    account(accountId);
    const existing = this.findImportedDraft(accountId, archiveHash);
    if (existing) return { draft: existing, duplicate: true };
    const fields = textFields(input);
    fields.mv_accept_responsibility = '';
    if (!Array.isArray(files) || files.length > 12) fail('ATTACHMENT_LIMIT', 'La copia admite como máximo 12 archivos.');
    const seen = new Set<string>(); let total = 0;
    const attachments: Attachment[] = files.map(file => {
      id(file.id);
      if (seen.has(file.id) || !ATTACHMENT_MIMES.has(file.mime) || typeof file.name !== 'string' || !file.name || file.name.length > 200 || /[\0/\\]/.test(file.name)) fail('INVALID_ATTACHMENT', 'Un archivo de la copia no es válido.');
      seen.add(file.id);
      if (!Number.isSafeInteger(file.size) || file.size < 1 || file.size > 25000000 || (total += file.size) > 100000000 || typeof file.path !== 'string') fail('ATTACHMENT_LIMIT', 'Cada archivo admite 25 MB y la copia completa 100 MB.');
      let actual: string;
      try { actual = realpathSync(file.path); } catch { return fail('ATTACHMENT_MISSING', 'No se encuentra un archivo de la copia.'); }
      const rel = relative(realpathSync(this.root), actual);
      if (!rel || rel === '..' || rel.startsWith(`..${process.platform === 'win32' ? '\\' : '/'}`) || isAbsolute(rel)) fail('INVALID_ATTACHMENT', 'El archivo debe estar guardado dentro de los datos de la aplicación.');
      if (!Number.isSafeInteger(file.storedSize) || file.storedSize !== file.size + 33) fail('INVALID_ATTACHMENT', 'La copia del archivo debe estar protegida.');
      const stat = statSync(actual);
      if (!stat.isFile() || stat.size !== file.storedSize) fail('INVALID_ATTACHMENT', 'La copia del archivo ha cambiado.');
      return { id: file.id, name: file.name, mime: file.mime, size: file.size, storedSize: file.storedSize, path: actual };
    });
    return this.transaction(() => {
      const duplicate = this.findImportedDraft(accountId, archiveHash);
      if (duplicate) return { draft: duplicate, duplicate: true };
      const draftId = randomUUID(), now = Date.now();
      this.db.prepare('INSERT INTO drafts(id,account_id,state,created_at,updated_at,attempts,next_retry_at,payload) VALUES(?,?,?,?,?,0,0,?)')
        .run(draftId, accountId, 'draft', now, now, this.encode({ fields, attachments }));
      const encoded = this.getMeta<string>(`draftImports:${accountId}`);
      const ledger = encoded ? this.decode<{ hash: string; id: string }[]>(encoded) : [];
      const next = [...ledger.filter(row => row.hash !== archiveHash), { hash: archiveHash, id: draftId }].slice(-1000);
      this.setMeta(`draftImports:${accountId}`, this.encode(next));
      return { draft: this.requireDraft(accountId, draftId), duplicate: false };
    });
  }

  close(): void { this.db.close(); }
}
