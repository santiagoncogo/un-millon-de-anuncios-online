import fs from 'node:fs';
import path from 'node:path';
import { createHash, randomBytes } from 'node:crypto';
import type { Store } from './store';
import { Client, HTTPError } from './network';
import { SITE, siteURL } from './security';
import { Vault } from './vault';
import type { Attachment, Draft, Notice, Receipt } from './shared';

/** Protocol implemented by uma-guest-publishing 1.1.2; no account identity is impersonated. */
const AJAX = '/wp-admin/admin-ajax.php';
const COOKIE = '__Host-umagp_guest';
const UUID = /^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/;
const HEX64 = /^[a-f0-9]{64}$/;
const HEX32 = /^[a-f0-9]{32}$/;
const REFERENCE = /^G-[A-F0-9]{12}$/;
const STATES = new Set(['pending', 'processing', 'approved', 'rejected']);
const PENDING = new Set(['queued', 'sending']);
const MAX_PRIVATE_BYTES = 4 * 1024 * 1024;

// The public guest form's allowlist is also used before computing client_body_hash.
export const GUEST_FIELDS: Readonly<Record<string, number>> = Object.freeze({
  guest_name: 120, title: 140, content: 50000, excerpt: 240, mv_country: 120, mv_city: 160,
  mv_address: 500, mv_phone: 40, mv_whatsapp: 40, mv_email: 254, mv_tags: 500, flyer_details: 10000,
  flyer_images: 4000, mv_price: 30, mv_original_price: 30, mv_offer_price: 30, mv_google_maps_url: 2000,
  category_id: 20, subcategory_id: 20, mv_condition: 30, mv_currency: 3, mv_is_offer: 1, needs_flyer: 1,
  uma_original_language: 12, uma_geo_location_id: 20, guest_account_consent: 1, mv_accept_responsibility: 1,
  mv_social_form: 1, _uma_links_public: 1, _uma_social_public: 1, _uma_whatsapp: 300,
  _uma_telegram: 300, _uma_facebook: 300, _uma_instagram: 300, _uma_tiktok: 300, _uma_youtube: 300,
  _uma_x: 300, _uma_linkedin: 300, _uma_website: 300,
});
export const GUEST_LIMITS = Object.freeze({ featured_image: 1, gallery: 30, videos: 10,
  total_files: 41, image_bytes: 10485760, video_bytes: 31457280, total_bytes: 67108864 });
type Limits = { -readonly [K in keyof typeof GUEST_LIMITS]: number };
type FilePart = { field: 'featured_image' | 'gallery[]' | 'videos[]'; name: string; type: string; size: number; sha256: string; bytes: Buffer };
type Payload = { fields: Record<string, string>; files: FilePart[]; bodyHash: string; manifest: { featured_image: number; gallery: number; videos: number } };
interface PrivateRecord { key: string; bodyHash: string; sessionTag: string; attempted: boolean; receiptToken?: string;
  reference?: string; status?: string; activationURL?: string; publicationURL?: string; checkedAt?: number }
interface PrivateState { schema: 1; cookie: string; cookieExpiresAt: number; sessionTag: string; records: Record<string, PrivateRecord> }
interface Context { token: string; expiresAt: number; sessionTag: string; enabled: boolean; limits: Limits }
type GuestStore = Pick<Store, 'getDraft' | 'getDrafts' | 'getSettings' | 'recoverInterrupted' | 'claimDraft' | 'setDraftState' | 'upsertNotices'> & {
  queueGuestDraft(draftId: string): Draft;
};
interface GuestOptions { root: string; store: GuestStore; vault: Vault; client: Pick<Client, 'request'>;
  changed: () => void; notify?: (notice: Notice, owner: string) => void;
  /** A guest-view generation, or null while an account is selected. */
  currentGuest?: () => string | null;
}

export class GuestPublishingError extends Error {
  constructor(public readonly code: string, message: string, public readonly status = 0) { super(message); this.name = 'GuestPublishingError'; }
}
function fail(code: string, message: string, status = 0): never { throw new GuestPublishingError(code, message, status); }
function plain(value: unknown): value is Record<string, any> { return !!value && typeof value === 'object' && !Array.isArray(value); }
function boundedLimits(value: unknown): Limits {
  const result: Limits = { ...GUEST_LIMITS };
  if (plain(value)) for (const key of Object.keys(result) as (keyof Limits)[]) {
    if (Number.isSafeInteger(value[key]) && value[key] > 0) result[key] = Math.min(result[key], value[key]);
  }
  return result;
}
export function cleanGuestFields(value: unknown): Record<string, string> {
  if (!plain(value)) return fail('invalid_fields', 'El formulario guardado no es válido.');
  const fields: Record<string, string> = {};
  for (const key of Object.keys(GUEST_FIELDS).sort()) if (Object.hasOwn(value, key)) {
    const input = value[key];
    if (typeof input !== 'string' || input.includes('\0') || Array.from(input).length > GUEST_FIELDS[key]) return fail('invalid_fields', 'Uno de los campos supera el tamaño permitido: ' + key + '.');
    fields[key] = input;
  }
  if (JSON.stringify(fields).length > 200000) return fail('invalid_fields', 'El formulario supera el tamaño permitido.');
  return fields;
}
/** Local validation remains independent of any network response. */
export function validateGuestFields(value: unknown): Record<string, string> {
  const fields = cleanGuestFields(value);
  for (const key of ['guest_name', 'title', 'content', 'mv_city', 'mv_phone']) if (!fields[key]?.replace(/<[^>]*>/g, '').trim()) return fail('required_fields', 'Completa tu nombre, el anuncio, la ciudad y el teléfono antes de enviarlo.');
  if (fields.guest_account_consent !== '1' || fields.mv_accept_responsibility !== '1') return fail('consent_required', 'Acepta la creación de tu cuenta y la responsabilidad del anuncio antes de enviarlo.');
  for (const key of ['mv_phone', 'mv_whatsapp']) {
    const phone = (fields[key] || '').trim();
    if (!phone && key === 'mv_whatsapp') continue;
    const digits = phone.replace(/\D/g, '').replace(/^00/, '');
    if (!/^(?:\+|00)[0-9() .-]+$/.test(phone) || !/^[1-9][0-9]{6,14}$/.test(digits)) return fail('invalid_phone', 'Introduce el teléfono con su prefijo internacional, por ejemplo +240.');
  }
  const email = (fields.mv_email || '').trim();
  if (email && (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || /(?:\.|@)(?:local|invalid|localhost|test)$/i.test(email))) return fail('invalid_email', 'Introduce tu correo real o deja el correo vacío.');
  if (!/^[1-9]\d{0,19}$/.test(fields.category_id || '')) return fail('invalid_category', 'Selecciona una categoría válida.');
  if (fields.subcategory_id && !/^[1-9]\d{0,19}$/.test(fields.subcategory_id)) return fail('invalid_subcategory', 'Selecciona una subcategoría válida.');
  if (fields.mv_condition && !['nuevo', 'como-nuevo', 'usado', 'reacondicionado'].includes(fields.mv_condition)) return fail('invalid_condition', 'Selecciona un estado válido para el producto.');
  if (fields.mv_currency && !['XAF', 'EUR', 'USD'].includes(fields.mv_currency)) return fail('invalid_currency', 'Selecciona una moneda válida.');
  return fields;
}
export function validateGuestReceipt(receipt: unknown): boolean {
  return plain(receipt) && receipt.state === 'received' && receipt.kind === 'guest' &&
    typeof receipt.reference === 'string' && REFERENCE.test(receipt.reference) && STATES.has(receipt.status);
}
function publicURL(raw: unknown, activation = false): string | undefined {
  if (typeof raw !== 'string' || raw.length > 4096) return undefined;
  try {
    const url = siteURL(raw);
    if (activation) {
      if (url.pathname !== '/wp-login.php' || url.searchParams.get('action') !== 'rp' || !url.searchParams.get('key') || !url.searchParams.get('login')) return undefined;
    } else if (url.pathname === '/wp-login.php' || url.pathname.startsWith('/wp-admin/') || url.searchParams.has('key')) return undefined;
    return url.href;
  } catch { return undefined; }
}
function validatePrivate(value: unknown): PrivateState {
  if (!plain(value) || value.schema !== 1 || typeof value.cookie !== 'string' || (value.cookie && !HEX64.test(value.cookie)) ||
    !Number.isSafeInteger(value.cookieExpiresAt) || value.cookieExpiresAt < 0 || typeof value.sessionTag !== 'string' ||
    (value.sessionTag && !HEX64.test(value.sessionTag)) || !plain(value.records) || Object.keys(value.records).length > 10000) return fail('private_invalid', 'No se puede abrir el historial de envíos de invitado. Sus archivos se conservan.');
  for (const [id, row] of Object.entries(value.records)) {
    if (!UUID.test(id) || !plain(row) || !HEX32.test(row.key) || !HEX64.test(row.bodyHash) || typeof row.sessionTag !== 'string' ||
      (row.sessionTag && !HEX64.test(row.sessionTag)) || typeof row.attempted !== 'boolean' ||
      (row.receiptToken !== undefined && !HEX64.test(row.receiptToken)) || (row.reference !== undefined && !REFERENCE.test(row.reference)) ||
      (row.status !== undefined && !STATES.has(row.status)) || (row.checkedAt !== undefined && (!Number.isSafeInteger(row.checkedAt) || row.checkedAt < 0)) ||
      (row.activationURL !== undefined && publicURL(row.activationURL, true) !== row.activationURL) ||
      (row.publicationURL !== undefined && publicURL(row.publicationURL) !== row.publicationURL)) return fail('private_invalid', 'No se puede abrir el historial de envíos de invitado. Sus archivos se conservan.');
  }
  return value as PrivateState;
}

/** Guest cookies and receipt/activation secrets never enter renderer snapshots or SQLite metadata. */
export class GuestPublishingEngine {
  readonly status = { syncing: false, lastError: '', available: null as boolean | null };
  private state: PrivateState | null = null;
  private context: Context | null = null;
  private running: Promise<void> | null = null;
  private aborter: AbortController | null = null;
  private requestCount = 0;
  private readonly file: string;
  constructor(private readonly o: GuestOptions) { this.file = path.join(o.root, 'guest-publishing-v1.umaw'); }
  get networkRequests(): number { return this.requestCount; }
  private epoch(): string | null { return this.o.currentGuest ? this.o.currentGuest() : 'guest'; }
  private read(): PrivateState {
    if (this.state) return this.state;
    if (!fs.existsSync(this.file)) return this.state = { schema: 1, cookie: '', cookieExpiresAt: 0, sessionTag: '', records: {} };
    const stat = fs.lstatSync(this.file);
    if (!stat.isFile() || stat.size > MAX_PRIVATE_BYTES) return fail('private_invalid', 'No se puede abrir el historial de envíos de invitado. Sus archivos se conservan.');
    try { return this.state = validatePrivate(JSON.parse(this.o.vault.read(this.file).toString('utf8'))); }
    catch { return fail('private_invalid', 'No se puede abrir el historial de envíos de invitado. Sus archivos se conservan.'); }
  }
  private write(change: (next: PrivateState) => void): void {
    const next = structuredClone(this.read()); change(next); validatePrivate(next);
    const bytes = Buffer.from(JSON.stringify(next));
    if (bytes.length > MAX_PRIVATE_BYTES - 64) return fail('private_full', 'El historial de invitado está lleno. Conserva tus archivos y contacta con soporte.');
    this.o.vault.write(this.file, bytes); this.state = next;
  }
  private fileBytes(draft: Draft, attachment: Attachment): Buffer {
    if (!attachment.path || !UUID.test(attachment.id)) return fail('attachment_missing', 'No se encuentra un archivo de este anuncio. El borrador se conserva.');
    const base = path.resolve(this.o.root, 'attachments'); const file = path.resolve(attachment.path);
    const relative = path.relative(base, file);
    const allowed = [path.join(base, draft.id, attachment.id + '.uma'), path.join(base, attachment.id + '.umaw')];
    if (!relative || relative.startsWith('..') || path.isAbsolute(relative) || !allowed.includes(file)) return fail('attachment_invalid', 'No se puede abrir un archivo de este anuncio.');
    try {
      const physical = fs.realpathSync(file), rel = path.relative(fs.realpathSync(base), physical);
      if (!rel || rel.startsWith('..') || path.isAbsolute(rel) || !fs.lstatSync(file).isFile()) return fail('attachment_invalid', 'No se puede abrir un archivo de este anuncio.');
      const bytes = this.o.vault.read(file);
      if (bytes.length !== attachment.size) return fail('attachment_invalid', 'Un archivo no coincide con el tamaño guardado. El borrador se conserva.');
      return bytes;
    } catch (error) {
      if (error instanceof GuestPublishingError) throw error;
      return fail('attachment_missing', 'No se puede abrir un archivo de este anuncio. El borrador se conserva.');
    }
  }
  private payload(draft: Draft, limits: Limits = { ...GUEST_LIMITS }): Payload {
    if (draft.accountId !== 'guest') return fail('guest_owner', 'Abre el borrador desde Invitado.');
    const fields = validateGuestFields(draft.fields);
    const images = draft.attachments.filter(file => file.mime.startsWith('image/'));
    const videos = draft.attachments.filter(file => file.mime.startsWith('video/'));
    if (!images.length) return fail('image_required', 'Añade una imagen principal antes de enviar.');
    if (images.length + videos.length !== draft.attachments.length || draft.attachments.length > limits.total_files || images.length - 1 > limits.gallery || videos.length > limits.videos) return fail('upload_limit', 'La cantidad de archivos supera el límite para publicar como invitado.');
    const files: FilePart[] = []; let total = 0;
    for (const [index, file] of [...images, ...videos].entries()) {
      const video = file.mime.startsWith('video/');
      if (!(video ? /^(video\/(mp4|webm))$/ : /^image\/(jpeg|png|webp|gif)$/).test(file.mime)) return fail('upload_format', 'Para publicar como invitado usa imágenes JPG, PNG, WebP o GIF y vídeos MP4 o WebM.');
      if (!Number.isSafeInteger(file.size) || file.size <= 0 || file.size > (video ? limits.video_bytes : limits.image_bytes) || typeof file.name !== 'string' || file.name.length > 255 || /[\x00-\x1f\x7f]/.test(file.name)) return fail('upload_limit', 'Un archivo supera el tamaño admitido para publicar como invitado.');
      total += file.size; if (total > limits.total_bytes) return fail('upload_limit', 'Los archivos superan el tamaño total admitido para publicar como invitado.');
      const bytes = this.fileBytes(draft, file);
      files.push({ field: video ? 'videos[]' : index === 0 ? 'featured_image' : 'gallery[]', name: file.name, type: file.mime,
        size: bytes.length, sha256: createHash('sha256').update(bytes).digest('hex'), bytes });
    }
    // Identical canonical shape to Android's bundled guest-offline.js hash().
    const hashInput = { fields, files: files.map(({ bytes: _bytes, ...file }) => file) };
    return { fields, files, bodyHash: createHash('sha256').update(JSON.stringify(hashInput)).digest('hex'),
      manifest: { featured_image: 1, gallery: images.length - 1, videos: videos.length } };
  }
  queue(draftId: string): Draft {
    if (this.epoch() === null) return fail('guest_owner', 'Abre el borrador desde Invitado para preparar el envío.');
    const draft = this.o.store.getDraft('guest', draftId);
    if (!draft || !['draft', 'queued'].includes(draft.state)) return fail('draft_locked', 'Este envío ya está preparado. Conserva su referencia para consultar la respuesta.');
    if (draft.state === 'queued') return draft;
    if (draft.attempts > 0) return fail('draft_locked', 'Este anuncio ya tiene un intento de envío. Conserva su referencia.');
    const payload = this.payload(draft);
    // Persist the opaque identity before the durable queue transition. No request is made here.
    this.write(next => { next.records[draftId] = { key: randomBytes(16).toString('hex'), bodyHash: payload.bodyHash, sessionTag: '', attempted: false }; });
    const queued = this.o.store.queueGuestDraft(draftId); this.o.changed(); return queued;
  }
  activationURL(draftId: string): string {
    if (this.epoch() === null) return fail('guest_owner', 'Abre la confirmación desde Invitado.');
    const draft = this.o.store.getDraft('guest', draftId), row = this.read().records[draftId];
    if (!draft || draft.receipt?.kind !== 'guest' || row?.status !== 'approved' || !row.activationURL) return fail('activation_unavailable', 'La activación todavía no está disponible. Actualiza el estado cuando tengas conexión.');
    return row.activationURL;
  }
  cancel(): void { this.aborter?.abort(); }
  async idle(): Promise<void> { if (this.running) await this.running; }
  run(signal?: AbortSignal, force = false): Promise<void> {
    if (!force && this.o.store.getSettings().autoSync === false) return Promise.resolve();
    if (this.running) return this.running;
    this.aborter = new AbortController();
    const combined = signal ? AbortSignal.any([signal, this.aborter.signal]) : this.aborter.signal;
    this.running = this.perform(combined, force).finally(() => { this.running = null; this.status.syncing = false; this.o.changed(); });
    return this.running;
  }
  private async ajax(action: string, form: FormData, signal: AbortSignal): Promise<{ data: Record<string, any>; cookie?: { value: string; expiresAt: number } }> {
    const state = this.read();
    const headers: Record<string, string> = { Accept: 'application/json', 'X-UMA-Guest': '1', Origin: SITE,
      Referer: new URL('/publicar/sin-conexion/', SITE).href, 'Cache-Control': 'no-store' };
    if (state.cookie) headers.Cookie = `${COOKIE}=${state.cookie}`;
    form.set('action', action); form.set('locale', this.o.store.getSettings().language);
    this.requestCount++;
    const { body, response } = await this.o.client.request(new URL(AJAX, SITE).href, { method: 'POST', headers, body: form, signal, credentials: 'omit', cache: 'no-store' }, 2 * 1024 * 1024);
    if (!(response.headers.get('content-type') || '').includes('json')) return fail('server_unavailable', 'El envío de invitados todavía no está disponible. Tu anuncio sigue guardado.');
    let result: any;
    try { result = JSON.parse(body.toString('utf8')); } catch { return fail('server_unavailable', 'No se pudo confirmar la respuesta. Tu anuncio sigue guardado.'); }
    if (!plain(result) || result.success !== true || !plain(result.data)) {
      const data = plain(result?.data) ? result.data : {};
      return fail(typeof data.code === 'string' ? data.code.slice(0, 100) : 'server_unavailable',
        typeof data.message === 'string' ? data.message.replace(/<[^>]*>/g, '').slice(0, 500) : 'El envío de invitados todavía no está disponible. Tu anuncio sigue guardado.', response.status);
    }
    let cookie: { value: string; expiresAt: number } | undefined;
    const cookies = typeof response.headers.getSetCookie === 'function' ? response.headers.getSetCookie() : [response.headers.get('set-cookie') || ''];
    for (const entry of cookies) {
      if (!entry.startsWith(COOKIE + '=')) continue;
      const value = entry.slice(COOKIE.length + 1).split(';')[0];
      if (!HEX64.test(value) || !/(?:^|;)\s*Secure(?:;|$)/i.test(entry) || !/(?:^|;)\s*HttpOnly(?:;|$)/i.test(entry) || !/(?:^|;)\s*Path=\/(?:;|$)/i.test(entry) || /(?:^|;)\s*Domain=/i.test(entry)) return fail('cookie_invalid', 'No se pudo proteger la confirmación de tu envío. El borrador se conserva.');
      const expires = /(?:^|;)\s*Expires=([^;]+)/i.exec(entry);
      const parsed = expires ? Date.parse(expires[1]) : Date.now() + 30 * 86400_000;
      if (!Number.isFinite(parsed) || parsed <= Date.now()) return fail('session_changed', 'La sesión de invitado ha cambiado. Conserva el borrador para revisar su envío.');
      if (cookie && cookie.value !== value) return fail('cookie_invalid', 'No se pudo proteger la confirmación de tu envío.');
      cookie = { value, expiresAt: Math.min(parsed, Date.now() + 30 * 86400_000) };
    }
    return { data: result.data, cookie };
  }
  private async ensureContext(signal: AbortSignal, purpose: 'submit' | 'status', force = false): Promise<Context> {
    if (!force && this.context && this.context.expiresAt > Date.now() + 60000) return this.context;
    const before = this.read();
    if (before.cookie && before.cookieExpiresAt <= Date.now()) return fail('session_changed', 'La sesión de invitado ha caducado. Conserva tus referencias para consultar el estado con soporte.');
    const form = new FormData(); form.set('purpose', purpose);
    const { data, cookie } = await this.ajax('umagp_context', form, signal);
    const token = typeof data.context_token === 'string' ? data.context_token : '';
    const parts = /^1\.([0-9]{10})\.([0-9]{10})\.[a-f0-9]{32}\.[a-f0-9]{64}$/.exec(token);
    if (data.signed_in !== false || typeof data.enabled !== 'boolean' || !HEX64.test(data.session_tag) || !parts ||
      !Number.isSafeInteger(data.expires_at) || data.expires_at !== Number(parts[2]) || Number(parts[2]) - Number(parts[1]) !== 7200 || Number(parts[1]) * 1000 > Date.now() + 30000 || data.expires_at * 1000 <= Date.now()) return fail('context_invalid', 'No se pudo preparar un envío seguro. Tu anuncio sigue guardado.');
    if ((before.cookie && cookie && before.cookie !== cookie.value) || (before.sessionTag && before.sessionTag !== data.session_tag)) return fail('session_changed', 'La sesión de invitado ha cambiado. Conserva tus referencias para revisar los envíos pendientes.');
    if (!before.cookie && !cookie) return fail('cookie_invalid', 'No se pudo guardar la confirmación privada de tu envío. El borrador se conserva.');
    this.write(next => { if (cookie) { next.cookie = cookie.value; next.cookieExpiresAt = cookie.expiresAt; } next.sessionTag = data.session_tag; });
    this.context = { token, expiresAt: data.expires_at * 1000, sessionTag: data.session_tag, enabled: data.enabled, limits: boundedLimits(data.limits) };
    this.status.available = true; return this.context;
  }
  private async secured(action: string, form: FormData, row: PrivateRecord, signal: AbortSignal, purpose: 'submit' | 'status', current: () => boolean): Promise<Record<string, any>> {
    const perform = async (force: boolean) => {
      const context = await this.ensureContext(signal, purpose, force);
      if (!current()) throw new DOMException('La vista de invitado ha cambiado.', 'AbortError');
      if (row.sessionTag && context.sessionTag !== row.sessionTag) return fail('session_changed', 'La sesión de invitado ha cambiado. Conserva el borrador y la referencia.');
      if (purpose === 'submit' && !context.enabled) return fail('server_disabled', 'Los nuevos envíos están temporalmente pausados. Tu anuncio seguirá guardado hasta que se reanuden.', 503);
      form.set('context_token', context.token);
      const result = await this.ajax(action, form, signal);
      if (result.cookie && result.cookie.value !== this.read().cookie) return fail('session_changed', 'La sesión de invitado ha cambiado. Se comprobará la recepción antes de continuar.');
      return result.data;
    };
    try { return await perform(false); }
    catch (error) {
      if ((error instanceof GuestPublishingError || error instanceof HTTPError) && error.code === 'umagp_context') return perform(true);
      throw error;
    }
  }
  private saveReceipt(draft: Draft, data: Record<string, any>): void {
    const old = this.read().records[draft.id];
    const token = data.receipt_token ?? old?.receiptToken;
    if (!old || !HEX64.test(token) || typeof data.reference !== 'string' || !REFERENCE.test(data.reference) || !STATES.has(data.status) || (old.reference && old.reference !== data.reference)) return fail('receipt_invalid', 'La respuesta no confirmó el envío. Se consultará la misma referencia antes de reintentarlo.');
    const activation = data.status === 'approved' ? publicURL(data.activation_url, true) : undefined;
    const publication = data.status === 'approved' ? publicURL(data.publication_url) : undefined;
    this.write(next => { Object.assign(next.records[draft.id], { receiptToken: token, reference: data.reference, status: data.status, checkedAt: Date.now(), activationURL: activation, publicationURL: publication }); });
    const receipt: Receipt = { state: 'received', kind: 'guest', reference: data.reference, status: data.status,
      activationAvailable: !!activation, ...(publication ? { publication_url: publication } : {}), time: Date.now() };
    const previous = this.o.store.getDraft('guest', draft.id);
    if (!previous || (!PENDING.has(previous.state) && previous.state !== 'received')) return;
    this.o.store.setDraftState('guest', draft.id, 'received', { receipt, lastError: '', nextRetryAt: 0 });
    if (previous.receipt?.status !== data.status) {
      const notice: Notice = { id: `guest:${draft.id}:${data.status}`, title: data.status === 'approved' ? 'Publicación aprobada' : data.status === 'rejected' ? 'Publicación revisada' : 'Publicación recibida',
        body: data.status === 'approved' ? 'Tu publicación ha sido aprobada. Abre la confirmación para ver los detalles.' : data.status === 'rejected' ? 'El equipo ha revisado tu publicación. Abre la confirmación para consultar el resultado.' : 'Tu publicación ha llegado al equipo y está pendiente de revisión.', time: Date.now(), read: false };
      this.o.store.upsertNotices('guest', [notice]);
      if (this.epoch() !== null) this.o.notify?.(notice, 'guest');
    }
    this.o.changed();
  }
  private async perform(signal: AbortSignal, force: boolean): Promise<void> {
    this.status.syncing = true; this.status.lastError = ''; const epoch = this.epoch();
    const stillCurrent = () => !signal.aborted && this.epoch() === epoch;
    try {
      this.read(); this.o.store.recoverInterrupted('guest');
      for (const initial of this.o.store.getDrafts('guest')) {
        if (!stillCurrent()) return;
        const received = initial.state === 'received' && initial.receipt?.kind === 'guest';
        if (!PENDING.has(initial.state) && !received) continue;
        if (!force && initial.nextRetryAt > Date.now()) continue;
        const row = this.read().records[initial.id];
        // Withdrawal and a new explicit authorization can replace the identity
        // while a context request is pending. That replacement belongs to the
        // next run; neither a request nor an error from this run may claim it.
        const sameSubmission = () => {
          const current = this.read().records[initial.id];
          return !!row && current?.key === row.key && current.bodyHash === row.bodyHash;
        };
        const mayRequest = () => stillCurrent() && sameSubmission();
        if (received && (!row || (!force && row.checkedAt && Date.now() - row.checkedAt < 60_000))) continue;
        try {
          if (!row) return fail('identity_missing', 'Falta la referencia privada de un envío. Se conserva el anuncio y no se enviará una segunda copia.');
          // A receipt committed to the encrypted ledger wins after a crash before SQLite's update.
          if (!received && row.receiptToken && row.reference && row.status) {
            this.saveReceipt(initial, { receipt_token: row.receiptToken, reference: row.reference, status: row.status,
              activation_url: row.activationURL, publication_url: row.publicationURL });
            continue;
          }
          const active = this.read();
          if (row.sessionTag && (row.sessionTag !== active.sessionTag || (active.cookie && active.cookieExpiresAt <= Date.now()))) return fail('session_changed', 'La sesión de este envío ha caducado o cambiado. Conserva su referencia para consultar el estado con soporte.');
          // A fresh, never-attempted announcement may start a new browser-bound
          // session after expiry. Old uncertain requests retain their old binding
          // and can never be resubmitted under the replacement cookie.
          if (!row.attempted && !row.sessionTag && initial.attempts === 0 && active.cookie && active.cookieExpiresAt <= Date.now()) {
            this.write(next => { next.cookie = ''; next.cookieExpiresAt = 0; next.sessionTag = ''; }); this.context = null;
          }
          const context = await this.ensureContext(signal, received ? 'status' : 'submit');
          if (!stillCurrent()) return;
          if (!sameSubmission()) continue;
          if (row.sessionTag && row.sessionTag !== context.sessionTag) return fail('session_changed', 'La sesión de invitado ha cambiado. Conserva el anuncio para revisar su recepción.');
          if (received || row.attempted || initial.attempts > 0) {
            const recovery = new FormData();
            if (row.receiptToken) recovery.set('receipt_token', row.receiptToken);
            else { recovery.set('submission_key', row.key); recovery.set('client_body_hash', row.bodyHash); }
            const data = await this.secured('umagp_status', recovery, row, signal, 'status', mayRequest);
            if (!sameSubmission()) continue;
            if (received || data.found === true) { this.saveReceipt(initial, data); if (!stillCurrent()) return; continue; }
            if (data.found !== false) return fail('receipt_invalid', 'No se pudo confirmar si llegó el anuncio. Se conserva para consultar la misma referencia.');
          }
          if (!stillCurrent()) return;
          if (!sameSubmission()) continue;
          const latest = this.o.store.getDraft('guest', initial.id);
          if (!latest || latest.state !== 'queued') continue; // Explicit withdrawal while context/status was in flight.
          const payload = this.payload(latest, context.limits);
          if (payload.bodyHash !== row.bodyHash) return fail('idempotency_conflict', 'El anuncio ha cambiado desde que preparaste el envío. Se conserva para revisar y no se enviará una copia diferente.');
          if (!context.enabled) return fail('server_disabled', 'Los nuevos envíos están temporalmente pausados. Tu anuncio sigue guardado.', 503);
          this.write(next => { Object.assign(next.records[latest.id], { sessionTag: context.sessionTag, attempted: true }); });
          if (force && latest.nextRetryAt > Date.now()) this.o.store.setDraftState('guest', latest.id, 'queued', { nextRetryAt: 0 });
          const claimed = this.o.store.claimDraft('guest', latest.id); this.o.changed();
          const form = new FormData();
          for (const [key, value] of Object.entries(payload.fields)) form.set(key, value);
          for (const file of payload.files) form.append(file.field, new Blob([new Uint8Array(file.bytes)], { type: file.type }), file.name);
          form.set('submission_key', row.key); form.set('client_body_hash', row.bodyHash); form.set('upload_manifest', JSON.stringify(payload.manifest));
          if (!stillCurrent()) return;
          const data = await this.secured('umagp_submit', form, this.read().records[latest.id], signal, 'submit', mayRequest);
          if (!sameSubmission()) continue;
          // A late acknowledgement belongs to the frozen guest submission, regardless of the selected account.
          this.saveReceipt(claimed, data);
        } catch (error) {
          if (row && !sameSubmission()) continue;
          const latest = this.o.store.getDraft('guest', initial.id);
          const status = error instanceof HTTPError || error instanceof GuestPublishingError ? error.status : 0;
          const code = error instanceof GuestPublishingError || error instanceof HTTPError ? error.code : '';
          const message = signal.aborted ? 'El envío se ha interrumpido. Se comprobará su recepción antes de reintentarlo.' : error instanceof Error ? error.message : 'No se pudo confirmar el envío. Tu anuncio sigue guardado.';
          this.status.lastError = message.slice(0, 500);
          if ([404, 405, 503].includes(status) || code === 'server_unavailable') this.status.available = false;
          if (!latest || !PENDING.has(latest.state)) continue;
          if (['session_changed', 'identity_missing', 'idempotency_conflict', 'private_invalid'].includes(code) || status === 409) {
            this.o.store.setDraftState('guest', latest.id, 'conflict', { lastError: this.status.lastError, nextRetryAt: 0 });
          } else if (['required_fields', 'consent_required', 'invalid_phone', 'invalid_email', 'invalid_category', 'invalid_subcategory', 'invalid_condition', 'invalid_currency', 'upload_limit', 'upload_format', 'attachment_missing', 'attachment_invalid'].includes(code) || [400, 413, 415, 422].includes(status)) {
            this.o.store.setDraftState('guest', latest.id, 'rejected', { lastError: this.status.lastError, nextRetryAt: 0 });
          } else {
            const wait = Math.min(30 * 60_000, 15000 * 2 ** Math.min(latest.attempts, 7));
            this.o.store.setDraftState('guest', latest.id, 'queued', { lastError: this.status.lastError, nextRetryAt: Date.now() + wait });
          }
          this.o.changed();
        }
      }
    } catch (error) { this.status.lastError = error instanceof Error ? error.message.slice(0, 500) : 'No se puede abrir el historial de invitado. Sus archivos se conservan.'; }
  }
}
