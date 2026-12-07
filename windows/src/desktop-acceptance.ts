import fs from 'node:fs';
import path from 'node:path';
import { createHash, randomUUID } from 'node:crypto';
import type { Store } from './store';
import { atomicWrite, type Vault } from './vault';
import { CrmEncryptedStore } from './crm-store';
import type { CrmService } from './crm-service';
import type { GuestPublishingEngine } from './guest-publishing';

interface Context {
  store: Store;
  vault: Vault;
  crm: CrmService;
  guestPublishing: GuestPublishingEngine;
  dataRoot: string;
  version: string;
}
interface Configuration { phase: 'seed' | 'verify'; profile: string; manifest: string; runId: string }
interface FileDigest { encrypted: string; plaintext: string }
interface Manifest {
  schema: 1;
  kind: 'desktop-restart';
  runId: string;
  profile: string;
  version: string;
  seedProcessId: number;
  guest: { id: string; draftSha256: string; submissionKeySha256: string; bodySha256: string; attachmentId: string; attachment: FileDigest; ledger: FileDigest };
  crm: { owner: 'guest'; contactId: number; contactSha256: string; productId: number; productSha256: string; operations: string[]; queueSha256: string; file: FileDigest };
}
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
function check(condition: unknown, message: string): asserts condition {
  if (!condition) throw new Error('Aceptación de escritorio: ' + message);
}
function hash(value: Buffer | string): string { return createHash('sha256').update(value).digest('hex'); }
function hashJSON(value: unknown): string { return hash(JSON.stringify(value)); }
function configuration(context: Context): Configuration | null {
  const phase = process.env.UMA_SMOKE_PHASE;
  if (!phase || phase === 'verify-upgrade') return null;
  check(phase === 'seed' || phase === 'verify', 'fase desconocida.');
  check(process.platform === 'win32' && process.argv.includes('--uma-smoke-test'), 'requiere el modo de aceptación del ejecutable real de Windows.');
  const profile = process.env.UMA_SMOKE_PROFILE || '', manifest = process.env.UMA_SMOKE_MANIFEST || '', runId = process.env.UMA_ACCEPTANCE_RUN_ID || '';
  check(path.isAbsolute(profile) && path.isAbsolute(manifest) && UUID.test(runId), 'el perfil, el manifiesto o la ejecución no son válidos.');
  check(path.resolve(context.dataRoot) === path.join(path.resolve(profile), 'data'), 'se ha abierto otro perfil.');
  const protectedKey = path.join(context.dataRoot, 'key.protected');
  check(fs.existsSync(protectedKey) && fs.statSync(protectedKey).size > 0, 'falta la clave protegida de Windows.');
  check(context.store.getSettings().autoSync === false, 'la prueba debe mantener la sincronización detenida.');
  check(context.crm.statusSummary('local').owner === 'guest', 'la prueba requiere un perfil sintético sin cuenta conectada.');
  return {phase, profile: path.resolve(profile), manifest: path.resolve(manifest) + '.desktop.json', runId};
}
function noNetwork(context: Context): void {
  check(context.crm.networkRequests === 0 && context.guestPublishing.networkRequests === 0, 'se ha intentado usar la red durante el recorrido offline.');
  check(!context.crm.statusSummary('local').syncing && !context.guestPublishing.status.syncing, 'quedó una sincronización en ejecución.');
}
function fileDigest(vault: Vault, file: string): FileDigest {
  const stat = fs.lstatSync(file);
  check(stat.isFile() && !stat.isSymbolicLink(), 'el archivo privado no es un archivo regular.');
  const bytes = fs.readFileSync(file);
  check(bytes.subarray(0, 5).toString() === 'UMAW1', 'el archivo privado no está cifrado.');
  return {encrypted: hash(bytes), plaintext: hash(vault.read(file))};
}
function verifyFile(vault: Vault, file: string, expected: FileDigest): void {
  const actual = fileDigest(vault, file);
  check(actual.encrypted === expected.encrypted && actual.plaintext === expected.plaintext, 'cambiaron los bytes cifrados o no se recuperó su contenido con la clave guardada.');
}
function crmStore(context: Context): CrmEncryptedStore { return new CrmEncryptedStore(context.dataRoot, context.vault, 'guest', 'local'); }
function ledgerFile(context: Context): string { return path.join(context.dataRoot, 'guest-publishing-v1.umaw'); }
function ledger(context: Context, draftId: string): Record<string, any> {
  const value = JSON.parse(context.vault.read(ledgerFile(context)).toString('utf8'));
  check(value.schema === 1 && value.cookie === '' && value.sessionTag === '', 'el historial no corresponde a un invitado que nunca se ha conectado.');
  const record = value.records?.[draftId];
  check(record && /^[a-f0-9]{32}$/.test(record.key) && /^[a-f0-9]{64}$/.test(record.bodyHash) && record.attempted === false && record.sessionTag === '', 'no se conservó la identidad pendiente del anuncio de invitado.');
  check(record.receiptToken === undefined && record.reference === undefined, 'un anuncio sin conexión recibió una confirmación inesperada.');
  return record;
}
async function invoke(context: Context, path: string, data?: unknown): Promise<any> {
  const response = await context.crm.handle({operation: 'request', scope: 'local', path, method: data === undefined ? 'GET' : 'POST', ...(data === undefined ? {} : {data})});
  check(response.ok, response.ok ? '' : response.error.message);
  return response.value;
}
function privateMarkersAbsent(context: Context, markers: string[]): void {
  for (const relative of ['uma.sqlite', 'uma.sqlite-wal', 'guest-publishing-v1.umaw', path.relative(context.dataRoot, crmStore(context).file)]) {
    const file = path.join(context.dataRoot, relative);
    if (!fs.existsSync(file)) continue;
    const bytes = fs.readFileSync(file);
    for (const marker of markers) check(!bytes.includes(Buffer.from(marker)), 'un campo privado aparece en texto sin cifrar.');
  }
}
async function seed(context: Context, config: Configuration): Promise<Record<string, unknown>> {
  check(!fs.existsSync(config.manifest), 'seed no puede reemplazar otro manifiesto.');
  check(!crmStore(context).exists() && !fs.existsSync(ledgerFile(context)), 'seed requiere que el CRM personal y el historial de invitados sean nuevos.');
  noNetwork(context);
  const title = 'Anuncio sintético de escritorio ' + config.runId;
  const draft = context.store.saveDraft('guest', {fields: {
    guest_name: 'Invitado sintético de aceptación', title,
    content: 'Datos sintéticos para comprobar el reinicio offline; esta prueba nunca envía el anuncio.',
    category_id: '19', mv_country: 'Guinea Ecuatorial', mv_city: 'Malabo', mv_phone: '+240555000000',
    mv_currency: 'XAF', mv_accept_responsibility: '1', guest_account_consent: '1',
  }});
  const attachmentId = randomUUID(), attachmentPath = path.join(context.dataRoot, 'attachments', draft.id, attachmentId + '.uma');
  const image = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a5QAAAABJRU5ErkJggg==', 'base64');
  context.vault.write(attachmentPath, image);
  context.store.addAttachment('guest', draft.id, {id: attachmentId, path: attachmentPath, name: 'aceptacion-escritorio.png', mime: 'image/png', size: image.length, storedSize: fs.statSync(attachmentPath).size});
  const queued = context.guestPublishing.queue(draft.id);
  check(queued.state === 'queued' && queued.attempts === 0 && !queued.receipt, 'el anuncio no quedó pendiente sin intentos de envío.');
  const guestRecord = ledger(context, draft.id);
  const contactName = 'Contacto personal sintético ' + config.runId, productName = 'Producto personal sintético ' + config.runId;
  const contact = await invoke(context, 'contacts', {name: contactName, type: 'person', notes: 'Creado completamente sin internet.'});
  const product = await invoke(context, 'products', {name: productName, type: 'product', unit: 'unidad', unit_price: 12500, notes: 'Creado completamente sin internet.'});
  check(contact.item?.id < 0 && product.item?.id < 0 && UUID.test(contact.operation_id) && UUID.test(product.operation_id), 'faltan las fichas personales y sus UUID persistentes.');
  const personal = crmStore(context), model = personal.readSync();
  check(model.windowsPersonal === true && model.queue.length === 2 && model.queue.every((op: any) => op.phase === 'pending' && op.attempts === 0 && !op.wire), 'las fichas personales no conservaron las intenciones locales.');
  check((await invoke(context, 'contacts')).items.length === 1 && (await invoke(context, 'products')).items.length === 1, 'las fichas creadas no se pueden leer por la API local.');
  noNetwork(context); privateMarkersAbsent(context, [title, contactName, productName]);
  const manifest: Manifest = {
    schema: 1, kind: 'desktop-restart', runId: config.runId, profile: config.profile, version: context.version, seedProcessId: process.pid,
    guest: {id: queued.id, draftSha256: hashJSON(queued), submissionKeySha256: hash(guestRecord.key), bodySha256: guestRecord.bodyHash, attachmentId, attachment: fileDigest(context.vault, attachmentPath), ledger: fileDigest(context.vault, ledgerFile(context))},
    crm: {owner: 'guest', contactId: contact.item.id, contactSha256: hashJSON((await invoke(context, 'contacts/' + contact.item.id)).item), productId: product.item.id,
      productSha256: hashJSON((await invoke(context, 'products/' + product.item.id)).item), operations: model.queue.map((op: any) => op.operation_id), queueSha256: hashJSON(model.queue), file: fileDigest(context.vault, personal.file)},
  };
  atomicWrite(config.manifest, JSON.stringify(manifest, null, 2));
  noNetwork(context);
  return {syntheticDataOnly: true, seedProcessId: process.pid, guestQueuedOffline: true, guestConsent: true, encryptedAttachment: true, guestIdempotencyIdentity: true,
    personalContact: true, personalProduct: true, crmDurableOperationUUIDs: true, privateFieldsEncrypted: true, crmNetworkRequests: context.crm.networkRequests, guestNetworkRequests: context.guestPublishing.networkRequests};
}
async function verify(context: Context, config: Configuration): Promise<Record<string, unknown>> {
  check(fs.existsSync(config.manifest), 'falta el manifiesto creado por el primer proceso.');
  const manifestBytes = fs.readFileSync(config.manifest), manifest = JSON.parse(manifestBytes.toString('utf8')) as Manifest;
  check(manifest.schema === 1 && manifest.kind === 'desktop-restart' && manifest.runId === config.runId && manifest.profile === config.profile && manifest.version === context.version, 'el manifiesto pertenece a otro ensayo, perfil o versión.');
  check(Number.isSafeInteger(manifest.seedProcessId) && manifest.seedProcessId > 0 && manifest.seedProcessId !== process.pid, 'verify debe ejecutarse en otro proceso.');
  check(UUID.test(manifest.guest.id) && UUID.test(manifest.guest.attachmentId) && manifest.crm.owner === 'guest' && manifest.crm.contactId < 0 && manifest.crm.productId < 0 && manifest.crm.operations.length === 2 && manifest.crm.operations.every(id => UUID.test(id)), 'el manifiesto no contiene los identificadores originales.');
  noNetwork(context);
  const personal = crmStore(context); check(personal.exists(), 'falta el CRM cifrado creado por el primer proceso.');
  verifyFile(context.vault, personal.file, manifest.crm.file);
  verifyFile(context.vault, ledgerFile(context), manifest.guest.ledger);
  const draft = context.store.getDraft('guest', manifest.guest.id);
  check(draft && hashJSON(draft) === manifest.guest.draftSha256, 'cambió el anuncio pendiente creado por el primer proceso.');
  check(draft.state === 'queued' && draft.attempts === 0 && !draft.receipt && draft.fields.mv_accept_responsibility === '1' && draft.fields.guest_account_consent === '1', 'se perdió la cola o el consentimiento del invitado.');
  check(context.store.getDraft('900000001', manifest.guest.id) === null, 'el anuncio de invitado aparece en otra cuenta.');
  const attachmentPath = path.join(context.dataRoot, 'attachments', draft.id, manifest.guest.attachmentId + '.uma');
  check(draft.attachments.length === 1 && draft.attachments[0].id === manifest.guest.attachmentId && draft.attachments[0].path === attachmentPath, 'el anuncio perdió su adjunto original.');
  verifyFile(context.vault, attachmentPath, manifest.guest.attachment);
  const guestRecord = ledger(context, draft.id);
  check(hash(guestRecord.key) === manifest.guest.submissionKeySha256 && guestRecord.bodyHash === manifest.guest.bodySha256, 'cambiaron la identidad idempotente o los bytes preparados del anuncio.');
  const model = personal.readSync();
  check(model.windowsPersonal === true && hashJSON(model.queue) === manifest.crm.queueSha256 && hashJSON(model.queue.map((op: any) => op.operation_id)) === hashJSON(manifest.crm.operations), 'cambiaron las operaciones pendientes o sus UUID del CRM.');
  check(model.queue.every((op: any) => op.phase === 'pending' && op.attempts === 0 && !op.wire), 'se intentó transmitir el CRM personal.');
  const contact = await invoke(context, 'contacts/' + manifest.crm.contactId), product = await invoke(context, 'products/' + manifest.crm.productId);
  check(hashJSON(contact.item) === manifest.crm.contactSha256 && hashJSON(product.item) === manifest.crm.productSha256, 'no se recuperaron exactamente las fichas del primer proceso.');
  check((await invoke(context, 'contacts')).items.length === 1 && (await invoke(context, 'products')).items.length === 1, 'el reinicio duplicó o perdió fichas.');
  noNetwork(context); privateMarkersAbsent(context, [draft.fields.title, contact.item.name, product.item.name]);
  // Reads through the real service must not rewrite, regenerate, reseed or acknowledge anything.
  verifyFile(context.vault, personal.file, manifest.crm.file); verifyFile(context.vault, ledgerFile(context), manifest.guest.ledger);
  check(hash(fs.readFileSync(config.manifest)) === hash(manifestBytes), 'verify modificó el manifiesto anterior.');
  return {seedProcessId: manifest.seedProcessId, verificationProcessId: process.pid, sameProfile: true, reopenedProtectedContent: true, guestQueuedOffline: true,
    guestConsent: true, encryptedAttachment: true, guestIdempotencyIdentity: true, personalContact: true, personalProduct: true, crmDurableOperationUUIDs: true,
    encryptedFilesUnchanged: true, privateFieldsEncrypted: true, verificationDidNotSeedData: true, crmNetworkRequests: context.crm.networkRequests, guestNetworkRequests: context.guestPublishing.networkRequests};
}

/** Only native acceptance phases run this fixture; normal users never get synthetic records. */
export async function runDesktopAcceptance(context: Context): Promise<{phase: 'seed' | 'verify'; passed: true; checks: Record<string, unknown>} | null> {
  const config = configuration(context); if (!config) return null;
  const checks = config.phase === 'seed' ? await seed(context, config) : await verify(context, config);
  return {phase: config.phase, passed: true, checks};
}
