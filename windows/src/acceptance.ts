import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { createHash, randomUUID } from 'node:crypto';
import { isDeepStrictEqual } from 'node:util';
import { Store } from './store';
import { Vault, atomicWrite } from './vault';
import { WelcomeGuide, type WelcomeProgress } from './onboarding';
import { OfflineReminders, type LocalReminder } from './offline-reminders';
import { mergeAccountSnapshot, accountViewFromProfile, type OfflineAccountItem } from './account-snapshot';
import { exportDraftArchive, importDraftArchive, inspectDraftArchive } from './draft-transfer';
import type { Draft, Listing, Notice, Profile, Settings } from './shared';

type Phase = 'seed' | 'verify' | 'verify-upgrade';
interface Configuration { phase: Phase; profile: string; manifest: string; runId: string }
interface Context { store: Store; vault: Vault; dataRoot: string; version: string }
interface ManifestBase {
  schemaVersion: 1;
  kind: 'restart' | 'upgrade';
  acceptanceRunId: string;
  profile: string;
  keyProtectedSha256: string;
}
interface RestartManifest extends ManifestBase {
  kind: 'restart';
  applicationVersion: string;
  seedProcessId: number;
  owner: string;
  expected: {
    settings: Settings;
    account: Profile;
    guestDraft: Draft;
    queuedDraft: Draft;
    guestFavorites: string[];
    accountFavorites: string[];
    catalog: Listing[];
    notices: Notice[];
    attachmentSha256: string;
    encryptedAttachmentSha256: string;
    probeSha256: string;
    onboarding: WelcomeProgress;
    importedDraft: Draft;
    importArchiveSha256: string;
    importedAttachmentSha256: string;
    importedEncryptedAttachmentSha256: string;
    accountCollections: {
      listings: OfflineAccountItem[];
      requests: OfflineAccountItem[];
      bookings: OfflineAccountItem[];
      receivedAt: number;
      generatedAt: number;
    };
    reminder: LocalReminder;
    encryptedReminderSha256: string;
    reminderPlaintextSha256: string;
  };
}
interface UpgradeManifest extends ManifestBase {
  kind: 'upgrade';
  previousVersion: '0.2.0';
  expectedVersion: string;
  expected: {
    draftId: string;
    draftState: string;
    createdAt: number;
    updatedAt: number;
    fields: Record<string, string>;
    guestFavorites: string[];
    protectedKeyPresentBeforeUpgrade: true;
  };
}
type Manifest = RestartManifest | UpgradeManifest;

function check(condition: unknown, message: string): asserts condition {
  if (!condition) throw new Error(`Aceptación nativa: ${message}`);
}
function sha256(value: Buffer): string { return createHash('sha256').update(value).digest('hex'); }
function sameJSON(actual: unknown, expected: unknown): boolean {
  return isDeepStrictEqual(JSON.parse(JSON.stringify(actual ?? null)), JSON.parse(JSON.stringify(expected ?? null)));
}
function reminderFile(dataRoot: string, owner: string): string {
  return path.join(dataRoot, 'reminders-v1', sha256(Buffer.from(owner)) + '.bin');
}
function verifyPrivateTextAbsent(dataRoot: string, markers: string[]): void {
  for (const file of ['uma.sqlite', 'uma.sqlite-wal']) {
    const target = path.join(dataRoot, file);
    if (!fs.existsSync(target)) continue;
    const bytes = fs.readFileSync(target);
    for (const marker of markers) check(!bytes.includes(Buffer.from(marker)), 'los datos privados aparecen sin cifrar en la base local.');
  }
}
function configuration(): Configuration | null {
  const phase = process.env.UMA_SMOKE_PHASE;
  if (!phase) {
    check(!process.env.UMA_SMOKE_PROFILE, 'un perfil explícito requiere una fase de aceptación.');
    return null;
  }
  check(process.platform === 'win32', 'las fases persistentes deben ejecutarse en Windows con DPAPI real.');
  check(['seed', 'verify', 'verify-upgrade'].includes(phase), 'fase no reconocida.');
  const profile = process.env.UMA_SMOKE_PROFILE || '';
  const manifest = process.env.UMA_SMOKE_MANIFEST || '';
  const runId = process.env.UMA_ACCEPTANCE_RUN_ID || '';
  check(path.isAbsolute(profile) && path.isAbsolute(manifest), 'el perfil y el manifiesto deben tener rutas absolutas.');
  check(/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(runId), 'falta el identificador único del ensayo.');
  return { phase: phase as Phase, profile: path.resolve(profile), manifest: path.resolve(manifest), runId };
}
function readManifest(config: Configuration): Manifest {
  const manifest = JSON.parse(fs.readFileSync(config.manifest, 'utf8')) as Manifest;
  check(manifest.schemaVersion === 1, 'versión de manifiesto no reconocida.');
  check(manifest.acceptanceRunId === config.runId, 'el manifiesto pertenece a otra ejecución.');
  check(path.resolve(manifest.profile) === config.profile, 'el manifiesto no corresponde al perfil solicitado.');
  check(manifest.kind === (config.phase === 'verify-upgrade' ? 'upgrade' : 'restart'), 'el manifiesto corresponde a otra prueba.');
  return manifest;
}

/** Call only inside the --uma-smoke-test branch, before Electron becomes ready. */
export function resolveSmokeProfile(): string {
  const config = configuration();
  if (!config) return fs.mkdtempSync(path.join(os.tmpdir(), 'uma-smoke-'));
  check(fs.existsSync(config.profile) && fs.statSync(config.profile).isDirectory(), 'no existe el perfil sintético preparado por el ejecutor.');
  if (config.phase === 'seed') {
    check(fs.readdirSync(config.profile).length === 0, 'seed requiere un perfil nuevo y vacío.');
    check(!fs.existsSync(config.manifest), 'seed no puede reemplazar un manifiesto anterior.');
  } else readManifest(config);
  return config.profile;
}

/** No network or real account credentials are used by these fixtures. */
function seed(context: Context, config: Configuration, keyProtectedSha256: string): Record<string, unknown> {
  const { store, vault, dataRoot, version } = context;
  const owner = '900000001';
  check(store.getDrafts('guest').length === 0 && store.getDrafts(owner).length === 0, 'el perfil de seed ya contiene borradores.');
  const now = Date.now(), generated = Math.floor(now / 1000);
  const ready = { state: 'ready', checked_at: generated, refresh_after: 900, complete: true };
  // Exact Android V2 schema-1 shape. No live account or endpoint is contacted.
  const account = store.setProfile(mergeAccountSnapshot(null, {
    protocol_version: 2, account_schema: 1, user_id: Number(owner), generated_at: generated,
    sections: {
      profile: { ...ready, data: { id: Number(owner), name: 'Cuenta sintética de aceptación', slug: 'aceptacion-windows', email: 'acceptance@example.test', roles: ['subscriber'] } },
      listings: { ...ready, limit: 40, items: [{ id: 701, type: 'mv_listing', title: `Anuncio privado sintético ${config.runId}`, state: 'pending', url: '', modified_at: generated }] },
      requests: { ...ready, limit: 40, items: [{ id: 702, type: 'mv_pub_request', title: `Solicitud privada sintética ${config.runId}`, state: 'draft', url: '', modified_at: generated }] },
      bookings: { ...ready, limit: 40, items: [{ id: 703, type: 'uma_booking', title: `Reserva privada sintética ${config.runId}`, state: 'future', url: '', modified_at: generated }] },
    },
  }, Number(owner), now));
  const accountView = accountViewFromProfile(account, Number(owner), now);
  check(accountView?.protocolVersion === 2 && accountView.status === 'ready', 'no se preparó la copia V2 de la cuenta.');
  check(accountView.sections.listings.items?.length === 1 && accountView.sections.requests.items?.length === 1 && accountView.sections.bookings.items?.length === 1, 'faltan colecciones privadas en la copia V2.');
  const settings = store.updateSettings({ language: 'es', theme: 'dark', notifications: false, background: false, autoLaunch: false, autoSync: false, downloadImages: false, maxCacheMb: 75 });
  const onboarding = new WelcomeGuide(store, new Set(['GQ'])).update({ step: 3, completed: false, country: 'GQ' });
  const guestDraft = store.saveDraft('guest', { fields: { title: 'Borrador local: reinicio real', content: `Ejecución sintética ${config.runId}` } });
  let queuedDraft = store.saveDraft(owner, { fields: {
    title: 'Anuncio sintético en cola', content: 'Sólo para aceptación automática; nunca se envía.',
    category_id: '1', mv_city: 'Local', mv_phone: '000000000', mv_accept_responsibility: '1',
  } });
  const image = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a5QAAAABJRU5ErkJggg==', 'base64');
  const attachmentId = randomUUID();
  const attachmentPath = path.join(dataRoot, 'attachments', queuedDraft.id, `${attachmentId}.uma`);
  vault.write(attachmentPath, image);
  store.addAttachment(owner, queuedDraft.id, {
    id: attachmentId, name: 'aceptacion.png', mime: 'image/png', size: image.length,
    storedSize: fs.statSync(attachmentPath).size, path: attachmentPath,
  });
  queuedDraft = store.queueDraft(owner, queuedDraft.id);
  // Exercise the actual transfer API, including the encrypted import receipt, before restarting.
  const archive = exportDraftArchive(queuedDraft, attachment => {
    check(attachment.path, 'falta la ruta protegida del adjunto que se exporta.');
    return vault.read(attachment.path);
  });
  const archivePreview = inspectDraftArchive(archive);
  const imported = importDraftArchive(archive, owner, store, vault, dataRoot);
  const importedDraft = imported.draft;
  check(!imported.duplicate && importedDraft.id !== queuedDraft.id && importedDraft.state === 'draft' && importedDraft.attempts === 0 && importedDraft.fields.mv_accept_responsibility === '' && !importedDraft.receipt, 'la importación heredó el envío original.');
  const importedAttachmentPath = importedDraft.attachments[0]?.path;
  check(importedAttachmentPath && importedAttachmentPath !== attachmentPath, 'la importación no creó su propia copia protegida.');
  check(sha256(vault.read(importedAttachmentPath)) === sha256(image), 'la importación cambió los bytes del adjunto.');
  const reminder = new OfflineReminders({ root: dataRoot, store, vault }).set(owner, importedDraft.id, now + 24 * 60 * 60 * 1000);
  const reminderPath = reminderFile(dataRoot, owner);
  const reminderPlaintext = vault.read(reminderPath);
  check(!fs.readFileSync(reminderPath).includes(Buffer.from(reminder.id)), 'el recordatorio no quedó cifrado.');
  store.toggleFavorite('guest', 'acceptance-guest');
  store.toggleFavorite(owner, 'acceptance-account');
  const bundledImage = store.getCatalog('es').find(item => item.localImage)?.localImage;
  check(bundledImage, 'falta una imagen incluida para comprobar el catálogo tras el reinicio.');
  const listing: Listing = { id: 'acceptance-offline', title: 'Catálogo sintético conservado', url: 'https://unmillondeanuncios.online/', language: 'es', downloadedAt: 1, localImage: bundledImage };
  store.replaceCatalog([listing], 'es');
  store.upsertNotices(owner, [{ id: 'acceptance-notice', title: 'Aviso sintético', body: 'Lectura local conservada', time: 1, read: false }]);
  store.markNoticeRead(owner, 'acceptance-notice');
  const probe = Buffer.from(`Prueba de la misma clave de contenido: ${config.runId}`, 'utf8');
  vault.write(path.join(dataRoot, 'acceptance-probe.uma'), probe);
  const manifest: RestartManifest = {
    schemaVersion: 1, kind: 'restart', acceptanceRunId: config.runId, profile: config.profile,
    keyProtectedSha256, applicationVersion: version, seedProcessId: process.pid, owner,
    expected: {
      settings, account, guestDraft, queuedDraft,
      guestFavorites: store.getFavorites('guest'), accountFavorites: store.getFavorites(owner),
      catalog: store.getCatalog('es'), notices: store.getNotices(owner),
      attachmentSha256: sha256(image), encryptedAttachmentSha256: sha256(fs.readFileSync(attachmentPath)),
      probeSha256: sha256(probe),
      onboarding, importedDraft, importArchiveSha256: archivePreview.archiveHash,
      importedAttachmentSha256: sha256(image), importedEncryptedAttachmentSha256: sha256(fs.readFileSync(importedAttachmentPath)),
      accountCollections: { listings: accountView.sections.listings.items!, requests: accountView.sections.requests.items!, bookings: accountView.sections.bookings.items!, receivedAt: now, generatedAt: generated * 1000 },
      reminder, encryptedReminderSha256: sha256(fs.readFileSync(reminderPath)), reminderPlaintextSha256: sha256(reminderPlaintext),
    },
  };
  verifyPrivateTextAbsent(dataRoot, [guestDraft.fields.title, ...manifest.expected.accountCollections.listings.map(item => item.title), ...manifest.expected.accountCollections.requests.map(item => item.title), ...manifest.expected.accountCollections.bookings.map(item => item.title)]);
  atomicWrite(config.manifest, JSON.stringify(manifest, null, 2));
  return { manifestWritten: true, guestDraftId: guestDraft.id, queuedDraftId: queuedDraft.id, importedDraftId: importedDraft.id, fixtureAccountsAreSynthetic: true };
}

function verifyRestart(context: Context, manifest: RestartManifest): Record<string, unknown> {
  const { store, vault, dataRoot, version } = context;
  const expected = manifest.expected;
  check(version === manifest.applicationVersion, 'cambió la versión entre los dos procesos del ensayo de reinicio.');
  check(process.pid !== manifest.seedProcessId, 'la verificación debe ejecutarse en un proceso nuevo.');
  const guestDraft = store.getDraft('guest', expected.guestDraft.id);
  const queuedDraft = store.getDraft(manifest.owner, expected.queuedDraft.id);
  check(sameJSON(guestDraft, expected.guestDraft), 'el borrador invitado no conserva exactamente sus datos.');
  check(sameJSON(queuedDraft, expected.queuedDraft), 'el borrador en cola no conserva exactamente sus datos.');
  check(sameJSON(store.getSettings(), expected.settings), 'cambió la configuración guardada.');
  check(sameJSON(store.getProfile(manifest.owner), expected.account), 'cambió la cuenta sintética guardada.');
  check(sameJSON(store.getFavorites('guest'), expected.guestFavorites), 'cambiaron los favoritos del invitado.');
  check(sameJSON(store.getFavorites(manifest.owner), expected.accountFavorites), 'cambiaron los favoritos de la cuenta.');
  check(sameJSON(store.getCatalog('es'), expected.catalog), 'cambió el catálogo guardado.');
  check(sameJSON(store.getNotices(manifest.owner), expected.notices), 'cambió el aviso o su marca de lectura.');
  const attachmentPath = queuedDraft!.attachments[0]?.path;
  check(attachmentPath, 'falta el adjunto del envío pendiente.');
  check(sha256(fs.readFileSync(attachmentPath)) === expected.encryptedAttachmentSha256, 'cambió la copia cifrada del adjunto.');
  check(sha256(vault.read(attachmentPath)) === expected.attachmentSha256, 'no se recuperó el contenido del adjunto con la clave guardada.');
  check(sha256(vault.read(path.join(dataRoot, 'acceptance-probe.uma'))) === expected.probeSha256, 'no se recuperó la prueba de clave del proceso anterior.');
  check(sameJSON(new WelcomeGuide(store, new Set(['GQ'])).get(), expected.onboarding), 'no se reanudó la bienvenida con el paso y país guardados.');
  check(expected.onboarding.step === 3 && expected.onboarding.country === 'GQ' && !expected.onboarding.completed, 'el manifiesto no contiene una bienvenida incompleta.');
  const imported = store.getDraft(manifest.owner, expected.importedDraft.id);
  check(sameJSON(imported, expected.importedDraft), 'no se conservó exactamente la copia importada.');
  check(imported?.state === 'draft' && imported.attempts === 0 && !imported.receipt && imported.fields.mv_accept_responsibility === '', 'la copia importada cambió de estado o heredó consentimiento.');
  const importedAttachmentPath = imported.attachments[0]?.path;
  check(importedAttachmentPath && importedAttachmentPath !== attachmentPath, 'la copia importada comparte el archivo del original.');
  check(sha256(fs.readFileSync(importedAttachmentPath)) === expected.importedEncryptedAttachmentSha256, 'cambió la copia cifrada del adjunto importado.');
  check(sha256(vault.read(importedAttachmentPath)) === expected.importedAttachmentSha256, 'no se desbloqueó el adjunto importado después del reinicio.');
  check(store.findImportedDraft(manifest.owner, expected.importArchiveSha256)?.id === imported.id, 'se perdió el recibo cifrado de importación.');
  check(store.findImportedDraft('guest', expected.importArchiveSha256) === null, 'el recibo de importación aparece en otra cuenta.');
  const accountView = accountViewFromProfile(store.getProfile(manifest.owner), Number(manifest.owner));
  check(accountView?.protocolVersion === 2 && accountView.status === 'ready' && accountView.sections.profile.data?.id === Number(manifest.owner), 'no se recuperó la copia V2 de la cuenta correcta.');
  for (const section of ['listings', 'requests', 'bookings'] as const) {
    const actual = accountView.sections[section];
    check(actual.hasData && actual.state === 'ready' && actual.source === 'v2' && actual.complete === true, 'una colección privada perdió su estado confirmado.');
    check(sameJSON(actual.items, expected.accountCollections[section]), 'cambió el contenido de una colección privada.');
    check(actual.receivedAt === expected.accountCollections.receivedAt && actual.generatedAt === expected.accountCollections.generatedAt, 'cambiaron las fechas de la copia privada.');
  }
  check(accountViewFromProfile(store.getProfile(manifest.owner), Number(manifest.owner) + 1) === null, 'la copia privada se mostró para otra cuenta.');
  const reminders = new OfflineReminders({ root: dataRoot, store, vault });
  check(sameJSON(reminders.list(manifest.owner), [expected.reminder]), 'no se recuperó el recordatorio de la copia importada.');
  check(reminders.list('guest').length === 0, 'el recordatorio aparece en otra cuenta.');
  const reminderPath = reminderFile(dataRoot, manifest.owner);
  check(sha256(fs.readFileSync(reminderPath)) === expected.encryptedReminderSha256, 'cambió el archivo cifrado del recordatorio.');
  check(sha256(vault.read(reminderPath)) === expected.reminderPlaintextSha256, 'no se desbloqueó el recordatorio con la clave persistida.');
  verifyPrivateTextAbsent(dataRoot, [expected.guestDraft.fields.title, ...expected.accountCollections.listings.map(item => item.title), ...expected.accountCollections.requests.map(item => item.title), ...expected.accountCollections.bookings.map(item => item.title)]);
  return {
    sameProfile: true, persistedContentKey: true, guestDraft: true, queuedDraft: true,
    encryptedAttachment: true, settings: true, account: true, favorites: true, catalog: true,
    readNotice: true, seedProcessId: manifest.seedProcessId, verificationProcessId: process.pid,
    resumedOnboarding: true, importedDraft: true, importedEncryptedAttachment: true,
    importLedger: true, privateAccountCollections: true, encryptedReminder: true,
    verificationDidNotSeedData: true,
  };
}

function verifyUpgrade(context: Context, manifest: UpgradeManifest): Record<string, unknown> {
  const { store, version } = context;
  check(manifest.previousVersion === '0.2.0' && version === manifest.expectedVersion, 'las versiones no corresponden a la actualización solicitada.');
  check(manifest.expected.protectedKeyPresentBeforeUpgrade === true, 'falta evidencia de la clave anterior a la instalación.');
  const draft = store.getDraft('guest', manifest.expected.draftId);
  check(draft, 'no se recuperó el UUID creado por el ejecutable 0.2.0.');
  check(draft.state === manifest.expected.draftState && draft.createdAt === manifest.expected.createdAt && draft.updatedAt === manifest.expected.updatedAt, 'cambiaron los metadatos del borrador 0.2.0.');
  check(sameJSON(draft.fields, manifest.expected.fields), 'no se recuperaron exactamente los campos cifrados por 0.2.0.');
  check(sameJSON(store.getFavorites('guest'), manifest.expected.guestFavorites), 'cambió el estado de favoritos del perfil 0.2.0.');
  return {
    previousVersion: manifest.previousVersion, installedVersion: version, legacyDraftId: draft.id,
    legacyDraft: true, legacyDraftMetadata: true, legacyContentKey: true,
    legacyGuestFavoritesState: true, legacyFixtureContainsSavedFavorites: manifest.expected.guestFavorites.length > 0,
    verificationDidNotSeedData: true,
    fixtureOrigin: 'installed-0.2.0-public-ipc',
  };
}

/** Call before the legacy smoke writes its own draft. Null keeps the original smoke behavior. */
export function runAcceptancePhase(context: Context): Record<string, unknown> | null {
  const config = configuration();
  if (!config) return null;
  check(path.resolve(context.dataRoot) === path.join(config.profile, 'data'), 'se abrió un directorio de datos distinto del perfil solicitado.');
  const keyFile = path.join(context.dataRoot, 'key.protected');
  check(fs.existsSync(keyFile) && fs.statSync(keyFile).size > 0, 'falta la clave protegida real de Windows.');
  const keyProtectedSha256 = sha256(fs.readFileSync(keyFile));
  let checks: Record<string, unknown>;
  let protectedKeyBlobUnchanged: boolean | null = null;
  if (config.phase === 'seed') checks = seed(context, config, keyProtectedSha256);
  else {
    const manifest = readManifest(config);
    protectedKeyBlobUnchanged = keyProtectedSha256 === manifest.keyProtectedSha256;
    // DPAPI may rewrap an existing content key. Recovering previously encrypted bytes is authoritative.
    checks = manifest.kind === 'restart' ? verifyRestart(context, manifest) : verifyUpgrade(context, manifest);
  }
  return { phase: config.phase, acceptanceRunId: config.runId, profile: config.profile, checks, protectedKeyBlobUnchanged, keyProtection: 'windows-dpapi' };
}
