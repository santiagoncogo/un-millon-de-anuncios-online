import { createHash } from 'node:crypto';
import { existsSync, lstatSync } from 'node:fs';
import { join } from 'node:path';
import type { Vault } from './vault';

// The executable ships these exact, provenance-pinned Android/web engines.
export const CrmCore: any = require('../renderer/crm/offline-core.js');
export const CrmRunner: any = require('../renderer/crm/offline-runner.js');
export type CrmScope = 'local' | 'account';
export type CrmModel = Record<string, any>;
const MAX_BYTES = 32 * 1024 * 1024;
const writes = new Map<string, Promise<unknown>>();
const SECRET = new Set(['password', 'nonce', 'cookie', 'authorization', 'secret', 'session_token', 'wp_nonce', 'x-wp-nonce', 'credentials', 'installation_secret']);

export class CrmError extends Error {
  constructor(public readonly code: string, message: string, public readonly status = 0) { super(message); this.name = 'CrmError'; }
}
export function crmOwner(value: string): string {
  if (typeof value !== 'string' || (value !== 'guest' && !/^[1-9]\d{0,15}$/.test(value)) || (value !== 'guest' && !Number.isSafeInteger(Number(value)))) throw new CrmError('identity', 'La cuenta del CRM no es válida.');
  return value;
}
export function safeCrmValue(value: unknown): void {
  let nodes = 0;
  function visit(item: any, depth: number): void {
    if (++nodes > 300000 || depth > 40) throw new CrmError('limit', 'La copia del CRM supera el tamaño permitido.');
    if (item === null || typeof item === 'string' || typeof item === 'boolean') return;
    if (typeof item === 'number' && Number.isFinite(item)) return;
    if (!item || typeof item !== 'object') throw new CrmError('invalid', 'La copia contiene un valor no válido.');
    if (Array.isArray(item)) { for (const child of item) visit(child, depth + 1); return; }
    for (const [key, child] of Object.entries(item)) {
      if (SECRET.has(key.toLowerCase()) || ['__proto__', 'prototype', 'constructor'].includes(key)) throw new CrmError('secret', 'Las contraseñas y los datos de acceso no se guardan en el CRM.');
      visit(child, depth + 1);
    }
  }
  visit(value, 0);
}

interface Envelope { schema: 1; owner: string; scope: CrmScope; revision: number; value: CrmModel }
/** Main-process-only storage. Every change is serialized, encrypted and fsynced before acknowledgement. */
export class CrmEncryptedStore {
  readonly file: string;
  constructor(private readonly root: string, private readonly vault: Vault, readonly owner: string, readonly scope: CrmScope) {
    crmOwner(owner);
    if (scope !== 'local' && scope !== 'account' || scope === 'account' && owner === 'guest') throw new CrmError('login', 'Conecta tu cuenta para abrir el CRM de la empresa.');
    this.file = join(root, 'crm-v1', createHash('sha256').update(scope + '\0' + owner).digest('hex') + '.bin');
  }
  exists(): boolean { return existsSync(this.file); }
  private readEnvelope(): Envelope {
    if (!this.exists()) throw new CrmError('prepare', 'Conecta tu CRM una primera vez para guardar las fichas de tu cuenta. Tu espacio personal ya está disponible.');
    try {
      const stat = lstatSync(this.file);
      if (!stat.isFile() || stat.isSymbolicLink() || stat.size > MAX_BYTES + 33) throw new Error('size');
      const envelope = JSON.parse(this.vault.read(this.file).toString('utf8')) as Envelope;
      if (envelope.schema !== 1 || envelope.owner !== this.owner || envelope.scope !== this.scope || !Number.isSafeInteger(envelope.revision) || envelope.revision < 1) throw new Error('envelope');
      CrmCore.valid(envelope.value);
      if (Number(envelope.value.boot.user.id) !== (this.scope === 'local' ? 1 : Number(this.owner))) throw new Error('owner');
      safeCrmValue(envelope.value);
      return envelope;
    } catch (error) {
      if (error instanceof CrmError && error.code === 'prepare') throw error;
      throw new CrmError('locked', 'No se puede abrir esta copia del CRM. El archivo original se conserva.');
    }
  }
  readSync(): CrmModel { return CrmCore.copy(this.readEnvelope().value); }
  async read(): Promise<{revision: string; value: CrmModel}> { const envelope = this.readEnvelope(); return {revision: String(envelope.revision), value: CrmCore.copy(envelope.value)}; }
  private write(value: CrmModel, revision: number): void {
    CrmCore.valid(value); safeCrmValue(value);
    if (Number(value.boot.user.id) !== (this.scope === 'local' ? 1 : Number(this.owner))) throw new CrmError('identity', 'La copia pertenece a otra cuenta.');
    const bytes = Buffer.from(JSON.stringify({schema: 1, owner: this.owner, scope: this.scope, revision, value} satisfies Envelope));
    if (bytes.length > MAX_BYTES) throw new CrmError('limit', 'La copia del CRM supera 32 MB. Se conserva la versión anterior.');
    this.vault.write(this.file, bytes);
  }
  initialize(value: CrmModel): Promise<CrmModel> {
    return this.serial(() => { if (this.exists()) return this.readSync(); this.write(value, 1); return CrmCore.copy(value); });
  }
  change(fn: (value: CrmModel) => CrmModel | void): Promise<CrmModel> {
    return this.serial(() => { const old = this.readEnvelope(), value = fn(CrmCore.copy(old.value)) || old.value; this.write(value, old.revision + 1); return CrmCore.copy(value); });
  }
  private serial<T>(fn: () => T): Promise<T> {
    const previous = writes.get(this.file) || Promise.resolve();
    const result = previous.catch(() => undefined).then(fn);
    writes.set(this.file, result);
    void result.finally(() => { if (writes.get(this.file) === result) writes.delete(this.file); }).catch(() => undefined);
    return result;
  }
}

/** Personal drafts are local capabilities, never a grant or identity on the server. */
export function createPersonalCrm(): CrmModel {
  const permissions: Record<string, boolean> = {};
  for (const name of ['contacts', 'products', 'documents', 'ledger', 'tasks', 'stock']) { permissions[name] = true; permissions[name + '_write'] = true; }
  Object.assign(permissions, {costs: true, export: true, all_records: true, post: false, users: false, settings: false, access_requests: false, admin_proposals: false, admin_proposals_write: false, website: false, audit: false});
  const model = CrmCore.create({user: {id: 1, name: 'Mi espacio personal', level: 'local'}, permissions, summary: {}, counts: {unread: 0}, currency: 'XAF', company_name: 'Mi empresa', company: {}, default_tax_bps: 0,
    enums: {contact_types: ['person', 'business'], product_types: ['product', 'service', 'material'], document_types: ['quote', 'sale', 'purchase', 'job'], document_statuses: ['draft', 'submitted', 'approved', 'in_progress', 'done', 'cancelled', 'reversed'], ledger_kinds: ['income', 'expense', 'investment'], sources: ['physical', 'website', 'digital'], payment_methods: ['cash', 'mobile_money', 'bank', 'other'], task_statuses: ['open', 'in_progress', 'done', 'cancelled'], priorities: ['low', 'normal', 'high']}, offline: {schema: 1, idempotent: true, entities: CrmCore.entities}});
  model.windowsPersonal = true;
  for (const entity of ['contacts', 'products', 'documents', 'ledger', 'tasks', 'stock', 'notifications']) { model.records[entity] = {}; model.coverage[entity] = {complete: true, total: 0, checkedAt: model.checkedAt}; }
  model.preparedAt = model.checkedAt;
  return model;
}
