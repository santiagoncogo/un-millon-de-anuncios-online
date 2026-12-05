import type { Profile } from './shared';

export type AccountSectionName = 'profile' | 'listings' | 'requests' | 'bookings';
export type AccountSectionState = 'ready' | 'unavailable' | 'unsupported' | 'never';
export interface OfflineAccountItem {
  id: number; title: string; state: string; url: string; type?: string; modifiedAt?: number;
}
export interface OfflineAccountIdentity { id: number; name: string; slug: string; email: string; roles: string[] }
interface SavedSection {
  state: AccountSectionState; code?: string; receivedAt: number; generatedAt: number; checkedAt: number;
  source: 'v2' | 'legacy' | 'authentication'; complete: boolean | null;
  data?: OfflineAccountIdentity; items?: OfflineAccountItem[];
}
interface SavedAccount {
  schema: 1; ownerId: number; protocolVersion: 1 | 2; attemptedAt: number;
  status: 'ready' | 'partial' | 'unavailable' | 'unsupported' | 'unknown'; code?: string;
  sections: Record<AccountSectionName, SavedSection>;
}
export interface OfflineAccountSection extends SavedSection {
  hasData: boolean; freshness: 'fresh' | 'stale' | 'unknown' | 'never';
}
export interface OfflineAccountView extends Omit<SavedAccount, 'schema' | 'sections'> {
  sections: Record<AccountSectionName, OfflineAccountSection>;
}
export class AccountSnapshotError extends Error {
  constructor(public readonly code: string, message: string) { super(message); this.name = 'AccountSnapshotError'; }
}
const SECTIONS: AccountSectionName[] = ['profile', 'listings', 'requests', 'bookings'];
const STATES = ['publish', 'pending', 'draft', 'private', 'future'];
const TYPES: Record<string, string[]> = { listings: ['mv_listing', 'post'], requests: ['mv_pub_request', 'mv_plan_request'], bookings: ['mv_booking', 'uma_booking'] };
const MAX_SECONDS = 253402300799, FRESH_MS = 900000;
const SITE = 'https://unmillondeanuncios.online';
function fail(code = 'INVALID_ACCOUNT_SNAPSHOT'): never {
  throw new AccountSnapshotError(code, code === 'ACCOUNT_OWNER_MISMATCH' ? 'La respuesta pertenece a otra cuenta.' : 'La copia de la cuenta recibida no tiene un formato válido.');
}
function record(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return fail();
  return value as Record<string, unknown>;
}
function own(raw: Record<string, unknown>, key: string): unknown { return Object.hasOwn(raw, key) ? raw[key] : undefined; }
function number(value: unknown, zero = false): number {
  if (typeof value !== 'number' || !Number.isSafeInteger(value) || value < (zero ? 0 : 1)) return fail();
  return value;
}
function string(value: unknown, limit: number): string {
  if (typeof value !== 'string' || value.includes('\0') || Buffer.byteLength(value, 'utf8') > limit) return fail();
  return value;
}
function code(value: unknown): string {
  return typeof value === 'string' && /^[a-z][a-z0-9_]{0,63}$/.test(value) ? value : 'unavailable';
}
function identity(value: unknown, owner: number, strict: boolean): OfflineAccountIdentity {
  const raw = record(value);
  if (own(raw, 'id') !== owner) return fail('ACCOUNT_OWNER_MISMATCH');
  const roles = own(raw, 'roles') ?? (strict ? undefined : []);
  if (!Array.isArray(roles) || roles.length > 20) return fail();
  return { id: owner, name: string(own(raw, 'name'), 200),
    slug: string(own(raw, 'slug') ?? (strict ? undefined : ''), 200),
    email: string(own(raw, 'email') ?? (strict ? undefined : ''), 320),
    roles: roles.map(value => string(value, 100)) };
}
function safeUrl(value: unknown, state: string): string {
  const text = string(value, 600);
  if (!text) return '';
  if (state !== 'publish' || /[\x00-\x20\x7f\\]/.test(text)) return fail();
  try {
    const url = new URL(text);
    if (url.origin !== SITE || url.username || url.password) return fail();
  } catch { return fail(); }
  return text;
}
function items(value: unknown, section: AccountSectionName, strict: boolean): OfflineAccountItem[] {
  if (!Array.isArray(value) || value.length > 40 || section === 'profile') return fail();
  const ids = new Set<number>();
  return value.map(value => {
    const raw = record(value), id = number(own(raw, 'id')), state = string(own(raw, 'state'), 24);
    if (ids.has(id) || !STATES.includes(state)) return fail();
    ids.add(id);
    const out: OfflineAccountItem = { id, title: string(own(raw, 'title'), 2000), state, url: safeUrl(own(raw, 'url') ?? '', state) };
    if (strict || own(raw, 'type') !== undefined) {
      const type = string(own(raw, 'type'), 32);
      if (!TYPES[section].includes(type)) return fail();
      out.type = type;
    }
    if (strict) {
      const modified = number(own(raw, 'modified_at'), true);
      if (modified > MAX_SECONDS) return fail();
      out.modifiedAt = modified * 1000;
    } else if (own(raw, 'modifiedAt') !== undefined) {
      const modified = number(own(raw, 'modifiedAt'), true);
      if (modified > MAX_SECONDS * 1000) return fail();
      out.modifiedAt = modified;
    }
    return out;
  });
}
function emptySection(): SavedSection { return { state: 'never', receivedAt: 0, generatedAt: 0, checkedAt: 0, source: 'authentication', complete: null }; }
function emptyAccount(owner: number): SavedAccount {
  return { schema: 1, ownerId: owner, protocolVersion: 1, attemptedAt: 0, status: 'unknown',
    sections: { profile: emptySection(), listings: emptySection(), requests: emptySection(), bookings: emptySection() } };
}
/** Re-validate saved values as well: no other owner or arbitrary extra server fields reach the view. */
function saved(profile: Profile | null, owner: number): SavedAccount {
  const result = emptyAccount(owner);
  if (!profile || profile.id !== owner) return result;
  try { result.sections.profile = { ...emptySection(), data: identity(profile, owner, false) }; } catch { /* No usable identity. */ }
  // Pre-0.3 collections have no trustworthy download timestamp.
  for (const section of SECTIONS.filter(value => value !== 'profile')) {
    if (Object.hasOwn(profile, section)) try { result.sections[section] = { ...emptySection(), items: items(profile[section], section, false) }; } catch { /* Keep unavailable. */ }
  }
  try {
    const raw = record(profile.__offlineAccount);
    if (raw.schema !== 1 || raw.ownerId !== owner || (raw.protocolVersion !== 1 && raw.protocolVersion !== 2)) return result;
    const sections = record(own(raw, 'sections'));
    const candidate = emptyAccount(owner);
    candidate.protocolVersion = raw.protocolVersion as 1 | 2;
    candidate.attemptedAt = number(own(raw, 'attemptedAt'), true);
    if (!['ready', 'partial', 'unavailable', 'unsupported', 'unknown'].includes(String(raw.status))) return result;
    candidate.status = raw.status as SavedAccount['status'];
    if (own(raw, 'code') !== undefined) candidate.code = code(raw.code);
    for (const name of SECTIONS) {
      const section = record(own(sections, name));
      if (!['ready', 'unavailable', 'unsupported', 'never'].includes(String(section.state))
        || !['v2', 'legacy', 'authentication'].includes(String(section.source))
        || (section.complete !== null && typeof section.complete !== 'boolean')) return result;
      const row: SavedSection = { state: section.state as AccountSectionState, source: section.source as SavedSection['source'], complete: section.complete as boolean | null,
        receivedAt: number(section.receivedAt, true), generatedAt: number(section.generatedAt, true), checkedAt: number(section.checkedAt, true) };
      if (own(section, 'code') !== undefined) row.code = code(section.code);
      if (name === 'profile' && own(section, 'data') !== undefined) row.data = identity(section.data, owner, true);
      else if (name !== 'profile' && own(section, 'items') !== undefined) row.items = items(section.items, name, false);
      candidate.sections[name] = row;
    }
    return candidate;
  } catch { return result; }
}

/** V2 follows Android AccountSnapshot schema 1; V1 retains compatibility with the deployed bridge. */
export function mergeAccountSnapshot(previous: Profile | null, rawValue: unknown, expectedOwner: number, now = Date.now()): Profile {
  number(expectedOwner); number(now);
  const raw = record(rawValue), next = saved(previous, expectedOwner);
  const incoming: Partial<Record<AccountSectionName, SavedSection>> = {};
  let currentIdentity: OfflineAccountIdentity | undefined;
  let protocolVersion: 1 | 2 = 1;
  if (own(raw, 'protocol_version') !== undefined) {
    if (raw.protocol_version !== 2 || raw.account_schema !== 1) return fail();
    if (raw.user_id !== expectedOwner) return fail('ACCOUNT_OWNER_MISMATCH');
    protocolVersion = 2;
    const generated = number(own(raw, 'generated_at'));
    if (generated > MAX_SECONDS) return fail();
    const sections = record(own(raw, 'sections'));
    for (const name of SECTIONS) {
      const source = record(own(sections, name)), state = string(own(source, 'state'), 24);
      if (state === 'ready') {
        if (source.checked_at !== generated || source.refresh_after !== 900 || typeof source.complete !== 'boolean') return fail();
        const row: SavedSection = { state, source: 'v2', receivedAt: now, generatedAt: generated * 1000, checkedAt: generated * 1000, complete: source.complete };
        if (name === 'profile') {
          if (source.complete !== true) return fail();
          row.data = identity(own(source, 'data'), expectedOwner, true); currentIdentity = row.data;
        } else {
          if (source.limit !== 40) return fail();
          row.items = items(own(source, 'items'), name, true);
          if (!source.complete && row.items.length !== 40) return fail();
        }
        incoming[name] = row;
      } else if (state === 'unavailable' || state === 'unsupported') {
        const reason = string(own(source, 'code'), 64);
        if (!/^[a-z][a-z0-9_]{0,63}$/.test(reason)) return fail();
        incoming[name] = { ...next.sections[name], state, code: reason };
      } else return fail();
    }
  } else {
    currentIdentity = identity(raw, expectedOwner, false);
    incoming.profile = { state: 'ready', source: 'legacy', receivedAt: now, generatedAt: 0, checkedAt: 0, complete: true, data: currentIdentity };
    for (const name of SECTIONS.filter(value => value !== 'profile')) {
      incoming[name] = Object.hasOwn(raw, name)
        ? { state: 'ready', source: 'legacy', receivedAt: now, generatedAt: 0, checkedAt: 0, complete: null, items: items(raw[name], name, false) }
        : { ...next.sections[name], state: 'unsupported', code: 'legacy_section_missing' };
    }
  }
  // Validation finishes before mutating any previous data.
  next.sections = incoming as Record<AccountSectionName, SavedSection>;
  next.protocolVersion = protocolVersion; next.attemptedAt = now;
  next.status = SECTIONS.every(name => next.sections[name].state === 'ready') ? 'ready' : 'partial';
  delete next.code;
  currentIdentity ??= next.sections.profile.data;
  if (!currentIdentity) return fail();
  return { ...currentIdentity, __offlineAccount: next };
}

export function markAccountUnavailable(profile: Profile | null, reason: string, now = Date.now()): Profile | null {
  if (!profile || !Number.isSafeInteger(profile.id) || profile.id <= 0) return null;
  const next = saved(profile, profile.id);
  next.status = 'unavailable'; next.code = code(reason); next.attemptedAt = number(now);
  const known = next.sections.profile.data;
  if (!known) return null;
  return { ...known, __offlineAccount: next };
}
function freshness(section: SavedSection, now: number, hasData: boolean): OfflineAccountSection['freshness'] {
  if (!hasData) return 'never';
  if (!Number.isSafeInteger(now) || section.receivedAt <= 0 || now < section.receivedAt || section.source === 'authentication') return 'unknown';
  if (section.source === 'v2' && (section.generatedAt <= 0 || section.checkedAt <= 0 || section.checkedAt > section.generatedAt
    || Math.abs(section.generatedAt - section.receivedAt) > 300000)) return 'unknown';
  const age = now - section.receivedAt + (section.source === 'v2' ? section.generatedAt - section.checkedAt : 0);
  return age >= FRESH_MS ? 'stale' : 'fresh';
}
export function accountViewFromProfile(profile: Profile | null, expectedOwner: number, now = Date.now()): OfflineAccountView | null {
  if (!profile || profile.id !== expectedOwner || !Number.isSafeInteger(expectedOwner) || expectedOwner <= 0) return null;
  const data = saved(profile, expectedOwner), sections = {} as Record<AccountSectionName, OfflineAccountSection>;
  for (const name of SECTIONS) {
    const section = data.sections[name], hasData = name === 'profile' ? !!section.data : !!section.items;
    sections[name] = { ...section, hasData, freshness: freshness(section, now, hasData),
      state: data.status === 'unavailable' || data.status === 'unsupported' ? data.status : section.state };
  }
  return { ownerId: expectedOwner, protocolVersion: data.protocolVersion, status: data.status,
    attemptedAt: data.attemptedAt, ...(data.code ? { code: data.code } : {}), sections };
}
