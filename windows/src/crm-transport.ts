import { SITE } from './security';
import { CrmError, crmOwner } from './crm-store';

export type CrmExchange = (owner: string, path: string, method?: string, data?: unknown, signal?: AbortSignal) => Promise<any>;
const READS = new Set(['auth/status', 'bootstrap', 'contacts', 'products', 'documents', 'ledger', 'tasks', 'stock', 'notifications', 'audit', 'status', 'activity', 'settings', 'users', 'admin-proposals']);
const QUERY = new Set(['page', 'per_page', 'q', 'status', 'type', 'kind', 'source', 'owner_id', 'category', 'date_from', 'date_to', 'product_id', 'unread']);
export function crmRemotePath(path: string, method: string): string {
  if (typeof path !== 'string' || path.length > 4096 || !['GET', 'POST'].includes(method)) throw new CrmError('invalid_request', 'Esta operación del CRM no está disponible.');
  if (path === 'context' && method === 'GET') return path;
  if (path.startsWith('/') || path.includes('#') || path.includes('\\') || /[\x00-\x20]/.test(path)) throw new CrmError('invalid_request', 'La dirección del CRM no es válida.');
  const url = new URL(path, SITE + '/wp-json/uma-msv/v1/');
  if (url.origin !== SITE || !url.pathname.startsWith('/wp-json/uma-msv/v1/')) throw new CrmError('invalid_request', 'La dirección del CRM no es válida.');
  const route = url.pathname.slice('/wp-json/uma-msv/v1/'.length);
  if (method === 'POST') {
    if (url.search || !['auth/unlock', 'auth/lock', 'offline/command'].includes(route) && !/^admin-proposals\/[1-9]\d{0,9}\/review$/.test(route)) throw new CrmError('invalid_request', 'Esta operación requiere una revisión con conexión.');
  } else {
    if (!READS.has(route) && !/^(contacts|products|documents|ledger|tasks|admin-proposals)\/[1-9]\d{0,9}$/.test(route)) throw new CrmError('invalid_request', 'La consulta del CRM no está disponible.');
    const seen = new Set<string>();
    for (const [key, value] of url.searchParams) {
      if (!QUERY.has(key) || seen.has(key) || value.length > 400 || /[\x00-\x1f\x7f]/.test(value)) throw new CrmError('invalid_request', 'Los filtros del CRM no son válidos.');
      seen.add(key);
    }
  }
  return route + url.search;
}

/** Uses a separate real WP session, preserving the CRM nonce, membership and 30-minute unlock. */
export class CrmTransport {
  private nonce = '';
  private nonceOwner = '';
  private epoch = 0;
  constructor(private readonly options: {fetcher: typeof fetch; owner: () => string}) {}
  clear(): void { this.epoch++; this.nonce = ''; this.nonceOwner = ''; }
  private guard(owner: string, epoch: number, signal?: AbortSignal): void {
    signal?.throwIfAborted();
    if (this.epoch !== epoch || this.options.owner() !== owner) throw new CrmError('identity', 'La cuenta ha cambiado. Los cambios anteriores siguen protegidos.');
  }
  private async exchange(url: string, owner: string, method: string, data: unknown, epoch: number, signal?: AbortSignal): Promise<any> {
    this.guard(owner, epoch, signal);
    const headers = new Headers({Accept: 'application/json'});
    if (this.nonce && this.nonceOwner === owner && !url.includes('admin-ajax.php')) headers.set('X-WP-Nonce', this.nonce);
    if (data !== undefined) headers.set('Content-Type', 'application/json');
    const timeout = AbortSignal.timeout(25000), combined = signal ? AbortSignal.any([signal, timeout]) : timeout;
    const response = await this.options.fetcher(url, {method, headers, credentials: 'include', redirect: 'error', cache: 'no-store', signal: combined, ...(data === undefined ? {} : {body: JSON.stringify(data)})});
    this.guard(owner, epoch, signal);
    if (!response.headers.get('content-type')?.includes('json')) { await response.body?.cancel(); throw new CrmError('response', 'Conecta tu cuenta para consultar el CRM.', response.status >= 400 ? response.status : 503); }
    const reader = response.body?.getReader(), chunks: Buffer[] = []; let size = 0;
    if (reader) while (true) { const part = await reader.read(); if (part.done) break; size += part.value.byteLength; if (size > 4_000_000) { await reader.cancel(); throw new CrmError('limit', 'La respuesta del CRM es demasiado grande.'); } chunks.push(Buffer.from(part.value)); }
    this.guard(owner, epoch, signal);
    let result: any;
    try { result = JSON.parse(Buffer.concat(chunks).toString('utf8')); } catch { throw new CrmError('response', 'El CRM no ha devuelto una respuesta válida.', response.ok ? 503 : response.status); }
    if (!response.ok) {
      const code = typeof result?.code === 'string' ? result.code : 'http';
      if (['uma_crm_nonce', 'rest_cookie_invalid_nonce', 'uma_crm_login'].includes(code)) { this.nonce = ''; this.nonceOwner = ''; }
      throw new CrmError(code, typeof result?.message === 'string' ? result.message.replace(/<[^>]*>/g, '').slice(0,1000) : 'No se ha podido actualizar el CRM.', response.status);
    }
    return result;
  }
  async request(owner: string, path: string, method = 'GET', data?: unknown, signal?: AbortSignal): Promise<any> {
    crmOwner(owner); if (owner === 'guest') throw new CrmError('login', 'Conecta tu cuenta para sincronizar el CRM de tu empresa.', 401);
    path = crmRemotePath(path, method);
    if (data !== undefined && Buffer.byteLength(JSON.stringify(data)) > 1_000_000) throw new CrmError('limit', 'La operación del CRM supera el límite permitido.');
    const epoch = this.epoch;
    if (path === 'context' || !this.nonce || this.nonceOwner !== owner) {
      const context = await this.exchange(SITE + '/wp-admin/admin-ajax.php?action=uma_msv_offline_context', owner, 'GET', undefined, epoch, signal);
      if (context?.schema !== 1 || context?.user?.id !== Number(owner) || typeof context?.nonce !== 'string' || !/^[A-Za-z0-9]{8,16}$/.test(context.nonce) || typeof context?.auth?.unlocked !== 'boolean' || context.root !== SITE + '/wp-json/uma-msv/v1/' || context.site !== SITE + '/') throw new CrmError('identity', 'Conecta el CRM con la misma cuenta que utilizas en esta aplicación.');
      this.guard(owner, epoch, signal); this.nonce = context.nonce; this.nonceOwner = owner;
      if (path === 'context') return {schema: 1, user: context.user, auth: context.auth, offline: context.offline};
    }
    return this.exchange(SITE + '/wp-json/uma-msv/v1/' + path, owner, method, data, epoch, signal);
  }
}
