import { createHash, randomUUID } from 'node:crypto';
import { existsSync, statSync } from 'node:fs';
import { join } from 'node:path';
import type { Notice } from './shared';
import type { Store } from './store';
import type { Vault } from './vault';

export interface LocalReminder {
  id: string;
  draftId: string;
  dueAt: number;
  createdAt: number;
  deliveredAt?: number;
}
interface ReminderFile { version: 1; owner: string; reminders: LocalReminder[] }
interface Options { root: string; vault: Vault; store: Store; now?: () => number }
const UUID = /^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/;
const LIMIT = 100, MAX_AHEAD = 730 * 24 * 60 * 60 * 1000, MAX_FILE = 128 * 1024;
export class ReminderError extends Error {
  constructor(public readonly code: string, message: string) { super(message); this.name = 'ReminderError'; }
}
function fail(code: string, message: string): never { throw new ReminderError(code, message); }
function ownerId(owner: string): string {
  if (typeof owner !== 'string' || (owner !== 'guest' && !/^[1-9]\d{0,19}$/.test(owner))) {
    fail('INVALID_ACCOUNT', 'La cuenta del recordatorio no es válida.');
  }
  return owner;
}
function draftId(value: string): string {
  if (typeof value !== 'string' || !UUID.test(value)) fail('INVALID_REMINDER', 'El borrador del recordatorio no es válido.');
  return value;
}
function validTime(value: unknown): value is number { return typeof value === 'number' && Number.isSafeInteger(value) && value >= 0; }
function digest(value: string): string { return createHash('sha256').update(value).digest('hex'); }

/** Runs only while the application is open. The main process supplies the active owner. */
export class OfflineReminders {
  private readonly now: () => number;
  constructor(private readonly options: Options) { this.now = options.now ?? Date.now; }
  private file(owner: string): string { return join(this.options.root, 'reminders-v1', digest(ownerId(owner)) + '.bin'); }
  private read(owner: string): LocalReminder[] {
    const file = this.file(owner);
    if (!existsSync(file)) return [];
    try {
      const stat = statSync(file);
      if (!stat.isFile() || stat.size > MAX_FILE) throw new Error('size');
      const data: ReminderFile = JSON.parse(this.options.vault.read(file).toString('utf8'));
      if (data.version !== 1 || data.owner !== owner || !Array.isArray(data.reminders) || data.reminders.length > LIMIT) throw new Error('schema');
      const ids = new Set<string>(), drafts = new Set<string>();
      return data.reminders.map(item => {
        if (!item || typeof item !== 'object' || !UUID.test(item.id) || !UUID.test(item.draftId)
          || !validTime(item.dueAt) || !validTime(item.createdAt) || item.dueAt <= item.createdAt
          || item.dueAt - item.createdAt > MAX_AHEAD || (item.deliveredAt !== undefined && !validTime(item.deliveredAt))
          || ids.has(item.id) || drafts.has(item.draftId)) throw new Error('record');
        ids.add(item.id); drafts.add(item.draftId);
        return { id: item.id, draftId: item.draftId, dueAt: item.dueAt, createdAt: item.createdAt,
          ...(item.deliveredAt === undefined ? {} : { deliveredAt: item.deliveredAt }) };
      });
    } catch {
      // Do not reset or overwrite a file that cannot be decrypted/validated.
      return fail('REMINDERS_LOCKED', 'No se pueden abrir los recordatorios guardados. Se conserva el archivo original.');
    }
  }
  private write(owner: string, reminders: LocalReminder[]): void {
    this.options.vault.write(this.file(owner), Buffer.from(JSON.stringify({ version: 1, owner, reminders } satisfies ReminderFile)));
  }
  private usable(owner: string, reminder: LocalReminder): boolean {
    const draft = this.options.store.getDraft(owner, reminder.draftId);
    return !!draft && draft.state !== 'received';
  }
  list(owner: string): LocalReminder[] {
    return this.read(ownerId(owner)).filter(item => this.usable(owner, item))
      .sort((a, b) => a.dueAt - b.dueAt || a.id.localeCompare(b.id));
  }
  set(owner: string, draft: string, dueAt: number): LocalReminder {
    ownerId(owner); draftId(draft);
    const now = this.now();
    if (!validTime(now) || !validTime(dueAt) || dueAt <= now || dueAt - now > MAX_AHEAD) {
      fail('INVALID_REMINDER_TIME', 'Elige una fecha futura dentro de los próximos 730 días.');
    }
    const storedDraft = this.options.store.getDraft(owner, draft);
    if (!storedDraft || storedDraft.state === 'received') fail('DRAFT_NOT_FOUND', 'Elige un borrador de esta cuenta que todavía no se haya recibido.');
    const all = this.read(owner).filter(item => this.usable(owner, item));
    const existing = all.find(item => item.draftId === draft);
    if (existing && existing.dueAt === dueAt && existing.deliveredAt === undefined) return existing;
    if (!existing && all.length >= LIMIT) fail('REMINDER_LIMIT', 'Cada cuenta admite hasta 100 recordatorios. Elimina uno para añadir otro.');
    const item: LocalReminder = { id: randomUUID(), draftId: draft, dueAt, createdAt: now };
    this.write(owner, [...all.filter(value => value.draftId !== draft), item]);
    return item;
  }
  remove(owner: string, draft: string): boolean {
    ownerId(owner); draftId(draft);
    const all = this.read(owner), next = all.filter(item => item.draftId !== draft);
    if (next.length === all.length) return false;
    this.write(owner, next);
    return true;
  }
  poll(owner: string): Notice[] {
    ownerId(owner);
    const now = this.now();
    if (!validTime(now)) fail('INVALID_REMINDER_TIME', 'La fecha del dispositivo no es válida.');
    const all = this.read(owner), delivered: Notice[] = [];
    const due = all.filter(item => item.deliveredAt === undefined && item.dueAt <= now && this.usable(owner, item))
      .sort((a, b) => a.dueAt - b.dueAt || a.id.localeCompare(b.id)).slice(0, 10);
    for (const item of due) {
      const id = 'local:reminder:' + digest(owner + '\0' + item.id);
      const existing = this.options.store.getNotice(owner, id);
      const notice: Notice = { id, title: 'Recordatorio de borrador', body: 'Tienes un borrador pendiente. Abre la aplicación para revisarlo.',
        time: now, read: false, kind: 'local-reminder', draftId: item.draftId };
      // Persist the app notice before the delivery marker. A recovered notice suppresses an OS duplicate.
      if (!existing) this.options.store.upsertNotices(owner, [notice]);
      item.deliveredAt = now;
      this.write(owner, all);
      // The caller can notify only after both durable writes succeed. Private titles never leave the app.
      if (!existing) delivered.push(notice);
    }
    return delivered;
  }
}
