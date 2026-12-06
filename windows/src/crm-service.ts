import { createHash } from 'node:crypto';
import type { Vault } from './vault';
import { CrmCore, CrmRunner, CrmEncryptedStore, CrmError, createPersonalCrm, crmOwner, safeCrmValue, type CrmScope, type CrmModel } from './crm-store';
import { crmRemotePath, type CrmExchange } from './crm-transport';

interface Options { root: string; vault: Vault; owner: () => string; transport: CrmExchange; autoSync?: () => boolean; changed?: () => void }
type Summary = { available: boolean; scope: CrmScope; owner: string; pending: number; review: number; preparedAt?: string; local: boolean; syncing: boolean; lastError: string; locked: boolean; revoked?: boolean; permissionsRevision?: string };
const EDITABLE = ['contacts', 'products', 'documents', 'ledger', 'tasks', 'stock'];

export class CrmService {
  private epoch = 0;
  private observed = '';
  private running: Promise<unknown> | null = null;
  private aborter: AbortController | null = null;
  private timer: ReturnType<typeof setTimeout> | undefined;
  private lastError = '';
  private locked = new Set<string>();
  private requests = 0;
  constructor(private readonly options: Options) { this.observed = crmOwner(options.owner()); }
  /** Counts transport attempts, including rejected offline attempts, without retaining URLs or data. */
  get networkRequests(): number { return this.requests; }
  private exchange: CrmExchange = (owner, path, method, data, signal) => { this.requests++; return this.options.transport(owner, path, method, data, signal); };
  accountChanged(): void { this.epoch++; this.observed = crmOwner(this.options.owner()); this.cancel(); this.lastError = ''; }
  private owner(): string { const owner = crmOwner(this.options.owner()); if (owner !== this.observed) this.accountChanged(); return owner; }
  private guard(owner: string, epoch: number, signal?: AbortSignal): void { signal?.throwIfAborted(); if (this.owner() !== owner || this.epoch !== epoch) throw new CrmError('identity', 'La cuenta ha cambiado. Tus cambios anteriores siguen protegidos.'); }
  private store(scope: CrmScope, owner = this.owner()): CrmEncryptedStore { return new CrmEncryptedStore(this.options.root, this.options.vault, owner, scope); }
  private changed(): void { try { this.options.changed?.(); } catch {} }
  private scope(value: unknown): CrmScope { if (value !== 'local' && value !== 'account') throw new CrmError('invalid', 'Elige el espacio del CRM.'); return value; }
  private async engine(scope: CrmScope, owner = this.owner()): Promise<any> {
    if (this.locked.has(owner + ':' + scope)) throw new CrmError('locked', 'Tu CRM está bloqueado. Ábrelo para continuar.');
    const store = this.store(scope, owner);
    if (scope === 'local') await store.initialize(createPersonalCrm());
    if (scope === 'account' && store.exists() && store.readSync().windowsRevoked) throw new CrmError('uma_crm_forbidden', 'Confirma de nuevo tu acceso a esta cuenta para abrir su CRM.', 403);
    return new CrmCore.Engine(store, () => this.changed());
  }
  statusSummary(scope: CrmScope = 'account'): Summary {
    const owner = this.owner(), summary: Summary = {available: false, scope, owner, pending: 0, review: 0, local: scope === 'local', syncing: !!this.running, lastError: this.lastError, locked: this.locked.has(owner + ':' + scope)};
    if (scope === 'account' && owner === 'guest') return summary;
    try { const store = this.store(scope, owner); if (!store.exists()) return summary; const model = store.readSync(); return {...summary, available: true, pending: model.queue.length, review: model.queue.filter((op: any) => op.phase === 'review').length, preparedAt: model.preparedAt, revoked: !!model.windowsRevoked, locked: summary.locked || !!model.windowsRevoked, permissionsRevision: createHash('sha256').update(CrmCore.permissionKey(model.boot)).digest('hex')}; }
    catch (error) { return {...summary, lastError: error instanceof Error ? error.message : 'No se puede abrir el CRM.'}; }
  }
  private schedule(): void {
    if (this.options.autoSync?.() === false || this.timer) return;
    this.timer = setTimeout(() => { this.timer = undefined; void this.sync().catch(() => undefined); }, 1500);
    this.timer.unref?.();
  }
  cancel(): void { if (this.timer) clearTimeout(this.timer); this.timer = undefined; this.aborter?.abort(); }
  async idle(): Promise<void> { if (this.running) await this.running.catch(() => undefined); }
  async prepareAccount(): Promise<unknown> {
    const owner = this.owner(), epoch = this.epoch;
    if (owner === 'guest') throw new CrmError('login', 'Conecta tu cuenta para preparar el CRM de tu empresa.', 401);
    const context = await this.exchange(owner, 'context'); this.guard(owner, epoch);
    if (context?.schema !== 1 || context?.user?.id !== Number(owner)) throw new CrmError('identity', 'El CRM conectado pertenece a otra cuenta.');
    if (context?.auth?.unlocked !== true) throw new CrmError('uma_crm_unlock', 'Confirma tu acceso para descargar y sincronizar el CRM de tu empresa.', 401);
    const boot = await this.exchange(owner, 'bootstrap'); this.guard(owner, epoch);
    if (boot?.user?.id !== Number(owner)) throw new CrmError('identity', 'El CRM conectado pertenece a otra cuenta.');
    const model = CrmCore.create(boot); safeCrmValue(model);
    const store = this.store('account', owner); await store.initialize(model); this.guard(owner, epoch);
    const engine = new CrmCore.Engine(store); await engine.storeBootstrap(boot); this.guard(owner, epoch);
    await store.change(current => { delete current.windowsRevoked; return current; });
    this.locked.delete(owner + ':account'); this.changed();
    return this.sync(true);
  }
  sync(force = false): Promise<unknown> {
    if (!force && this.options.autoSync?.() === false) return Promise.resolve({paused: true});
    if (this.running) return this.running;
    const owner = this.owner(), epoch = this.epoch;
    if (owner === 'guest' || this.locked.has(owner + ':account') || !this.store('account', owner).exists()) return Promise.resolve({available: false});
    this.aborter = new AbortController(); const signal = this.aborter.signal;
    const perform = async () => {
      const engine = await this.engine('account', owner);
      const transport = async (path: string, method = 'GET', data?: unknown) => { this.guard(owner, epoch, signal); const value = await this.exchange(owner, path, method, data, signal); this.guard(owner, epoch, signal); return value; };
      const result = await CrmRunner.run({engine, transport, guard: async () => this.guard(owner, epoch, signal), maxRecords: 10000, concurrency: 2});
      this.lastError = result.complete ? '' : 'Algunas secciones no se han actualizado. Conservas tus fichas guardadas.';
      return result;
    };
    this.running = perform().catch(async error => { if (this.owner() === owner && this.epoch === epoch) {
      this.lastError = signal.aborted ? 'La sincronización está en pausa. Tus cambios están guardados.' : error instanceof Error ? error.message.slice(0,1000) : 'No se ha podido actualizar el CRM.';
      if (error?.code === 'uma_crm_forbidden') await this.store('account', owner).change(current => { current.windowsRevoked = true; return current; });
    } throw error; }).finally(() => { this.running = null; this.aborter = null; this.changed(); });
    this.changed(); return this.running;
  }
  private localPath(path: unknown, method: string): string {
    if (typeof path !== 'string' || path.length > 4096 || path.startsWith('/') || path.includes('\\') || path.includes('#') || /[\x00-\x20]/.test(path)) throw new CrmError('invalid_request', 'La consulta del CRM no es válida.');
    const url = new URL(path, 'https://local.invalid/');
    if (url.origin !== 'https://local.invalid' || !/^(bootstrap|status|contacts|products|documents|ledger|tasks|stock|notifications|audit|settings|activity|users|admin-proposals|export)(?:\/-?[1-9]\d*(?:\/(?:archive|action))?|\/read)?$/.test(url.pathname.slice(1))) throw new CrmError('invalid_request', 'La consulta del CRM no está disponible.');
    if (method !== 'GET' && method !== 'POST') throw new CrmError('invalid_request', 'La operación del CRM no está disponible.');
    return url.pathname.slice(1) + url.search;
  }
  private async request(scope: CrmScope, path: unknown, method: string, data: any): Promise<unknown> {
    const owner = this.owner(), epoch = this.epoch, route = this.localPath(path, method), engine = await this.engine(scope, owner); this.guard(owner, epoch);
    if (method === 'GET') return engine.get(route);
    safeCrmValue(data);
    const draftKey = typeof data?._uma_local_draft === 'string' ? data._uma_local_draft : undefined;
    const result = await engine.enqueue(route, data, draftKey ? {draftKey} : undefined); this.guard(owner, epoch);
    if (scope === 'account') this.schedule();
    return result;
  }
  /** Copies local drafts only after an explicit click, retaining originals and per-record import receipts. */
  async copyLocal(sourceOwner: string): Promise<{copied: number; unchanged: number}> {
    const owner = this.owner(), epoch = this.epoch;
    if (owner === 'guest' || ![owner, 'guest'].includes(sourceOwner)) throw new CrmError('identity', 'Conecta la cuenta que recibirá esta copia.');
    const sourceStore = this.store('local', sourceOwner);
    if (!sourceStore.exists()) return {copied: 0, unchanged: 0};
    const source = sourceStore.readSync(), target = await this.engine('account', owner), original = await target.read(), before = JSON.stringify(original);
    let staged = CrmCore.copy(original), copied = 0, unchanged = 0;
    staged.windowsImports ||= {};
    const tempVault = {read: async () => ({value: staged}), change: async (fn: (m: CrmModel) => CrmModel) => { staged = fn(CrmCore.copy(staged)); return staged; }};
    const temp = new CrmCore.Engine(tempVault), mapping = new Map<string, number>();
    const rows: {entity: string; row: any; sourceKey: string; fingerprint: string}[] = [];
    for (const entity of EDITABLE) for (const row of Object.values(CrmCore.overlay(source, entity)) as any[]) {
      const sourceKey = sourceOwner + '/' + entity + '/' + row.id;
      const clean: any = {}; for (const [key, value] of Object.entries(row)) if (!key.startsWith('_') && !['id', 'version', 'owner_id', 'created_at', 'status'].includes(key)) clean[key] = value;
      // Task status is draft content; financial/posting state is never promoted locally.
      if (entity === 'tasks' && row.status) clean.status = row.status;
      const command = CrmCore.command(entity, clean);
      const fingerprint = createHash('sha256').update(JSON.stringify(command.data)).digest('hex');
      rows.push({entity, row: {...command.data, id: row.id}, sourceKey, fingerprint});
      const saved = staged.windowsImports[sourceKey]; if (saved) mapping.set(entity + '/' + row.id, Number(staged.aliases[entity + '/' + saved.targetId]) || saved.targetId);
    }
    for (const item of rows) {
      const previous = staged.windowsImports[item.sourceKey], known = mapping.get(item.entity + '/' + item.row.id);
      if (previous?.fingerprint === item.fingerprint && known && CrmCore.overlay(staged, item.entity)[known]) { unchanged++; continue; }
      if (!staged.boot.permissions[item.entity + '_write']) throw new CrmError('forbidden', 'Tu cuenta no puede recibir todas las fichas de esta copia. Los originales se conservan.', 403);
      const data = {...item.row}; delete data.id;
      for (const field of ['contact_id', 'document_id', 'product_id']) if (Number(data[field]) < 0) { const mapped = mapping.get(field.replace('_id', '') + 's/' + data[field]); if (!mapped) throw new CrmError('dependency', 'Copia primero la ficha relacionada. Se conserva todo el trabajo original.'); data[field] = mapped; }
      if (Array.isArray(data.lines)) data.lines = data.lines.map((line: any) => { const next = {...line}; if (Number(next.product_id) < 0) { const id = mapping.get('products/' + next.product_id); if (!id) throw new CrmError('dependency', 'Falta un producto relacionado.'); next.product_id = id; } return next; });
      const existing = known && CrmCore.overlay(staged, item.entity)[known]; if (existing) data.version = existing.version;
      const result = await temp.enqueue(item.entity + (existing && item.entity !== 'stock' ? '/' + known : ''), data);
      mapping.set(item.entity + '/' + item.row.id, result.item.id); staged.windowsImports[item.sourceKey] = {targetId: result.item.id, fingerprint: item.fingerprint}; copied++;
    }
    this.guard(owner, epoch);
    await target.change((current: CrmModel) => { if (JSON.stringify(current) !== before) throw new CrmError('conflict', 'El CRM cambió mientras preparabas la copia. Vuelve a copiar para conservar ambos cambios.'); return staged; });
    // Copy is preparation only. The user chooses when to synchronize these personal records.
    return {copied, unchanged};
  }
  async handle(input: Record<string, unknown>): Promise<{ok: true; value: any} | {ok: false; error: {code: string; message: string; status: number}}> {
    try {
      const owner = this.owner(), epoch = this.epoch, scope = this.scope(input.scope ?? 'local'); let value: any;
      if (input.expectedOwner !== undefined && input.expectedOwner !== owner) throw new CrmError('identity', 'La cuenta ha cambiado. El trabajo anterior permanece en su cuenta original.');
      switch (input.operation) {
        case 'status': {
          if (scope === 'local') await this.engine(scope, owner);
          const summary = this.statusSummary(scope);
          const model = summary.available && !summary.locked ? this.store(scope, owner).readSync() : null;
          value = {...summary, queue: model ? model.queue.map((op: any) => ({operationId: op.operation_id, entity: op.entity, localId: op.localId, action: op.action, phase: op.phase, error: op.error || '', definitive: !!op.definitive, scopeReview: !!op.scopeReview})) : [], guestAvailable: owner !== 'guest' && this.store('local', 'guest').exists(), drafts: model ? Object.keys(model.drafts) : []}; break;
        }
        case 'request': value = await this.request(scope, input.path, String(input.method || 'GET'), input.data); break;
        case 'prepare': value = await this.prepareAccount(); break;
        case 'sync': value = await this.sync(true); break;
        case 'unlock': {
          if (typeof input.username !== 'string' || typeof input.password !== 'string' || input.username.length > 190 || input.password.length > 4096 || !input.password) throw new CrmError('invalid', 'Introduce el usuario y la contraseña de tu cuenta.');
          await this.exchange(owner, 'auth/unlock', 'POST', {username: input.username, password: input.password}); this.guard(owner, epoch); value = await this.prepareAccount(); break;
        }
        case 'local-unlock': this.locked.delete(owner + ':' + scope); value = {unlocked: true}; this.changed(); break;
        case 'lock': this.locked.add(owner + ':' + scope); this.cancel(); if (scope === 'account' && owner !== 'guest') void this.exchange(owner, 'auth/lock', 'POST', {}).catch(() => undefined); value = {locked: true}; this.changed(); break;
        case 'draft': {
          if (typeof input.key !== 'string' || input.key.length > 512) throw new CrmError('invalid', 'El borrador del CRM no es válido.');
          const engine = await this.engine(scope, owner); this.guard(owner, epoch);
          if (input.read === true) { const model = await engine.read(); value = model.drafts[input.key] || null; }
          else { safeCrmValue(input.value); await engine.draft(input.key, input.value); value = {saved: true}; }
          break;
        }
        case 'copy-local': value = await this.copyLocal(input.source === 'guest' ? 'guest' : owner); break;
        case 'review': {
          if (scope !== 'account' || typeof input.operationId !== 'string' || !['server', 'retry'].includes(String(input.mode))) throw new CrmError('invalid', 'Elige cómo revisar esta operación.');
          const engine = await this.engine(scope, owner), model = await engine.read(), op = model.queue.find((row: any) => row.operation_id === input.operationId);
          if (!op || op.phase !== 'review' || !op.definitive || op.scopeReview) throw new CrmError('uncertain', 'Primero comprueba si el servidor recibió esta operación.');
          const id = op.id ? Number(model.aliases[op.entity + '/' + op.id]) || op.id : 0;
          const fresh = id > 0 ? await this.exchange(owner, (op.entity === 'admin_proposals' ? 'admin-proposals' : op.entity) + '/' + id) : null; this.guard(owner, epoch);
          await engine.review(input.operationId, input.mode, fresh?.item); value = {reviewed: true}; break;
        }
        case 'online': {
          if (scope !== 'account') throw new CrmError('online_required', 'Conecta tu CRM para esta revisión.');
          const method = String(input.method || 'GET'), path = crmRemotePath(String(input.path || ''), method);
          if (method === 'POST' && !/^admin-proposals\/[1-9]\d*\/review$/.test(path)) throw new CrmError('invalid_request', 'Guarda los cambios como operación pendiente antes de enviarlos.');
          value = await this.exchange(owner, path, method, input.data); this.guard(owner, epoch);
          if (method === 'POST' && value?.item) { const engine = await this.engine(scope, owner); await engine.remember(path.replace(/\/review$/, ''), value); }
          break;
        }
        default: throw new CrmError('invalid_request', 'Esta operación del CRM no está disponible.');
      }
      this.guard(owner, epoch); return {ok: true, value};
    } catch (error: any) { return {ok: false, error: {code: typeof error?.code === 'string' ? error.code : 'crm', message: error instanceof Error ? error.message.slice(0,1000) : 'No se ha podido completar la operación. Tus fichas guardadas se conservan.', status: Number(error?.status) || 0}}; }
  }
}
