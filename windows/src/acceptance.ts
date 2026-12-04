import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { createHash, randomUUID } from 'node:crypto';
import { isDeepStrictEqual } from 'node:util';
import { Store } from './store';
import { Vault, atomicWrite } from './vault';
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
  };
}
interface UpgradeManifest extends ManifestBase {
  kind: 'upgrade';
  previousVersion: '0.1.0';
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
  const account = store.setProfile({ id: Number(owner), name: 'Cuenta sintética de aceptación' });
  const settings = store.updateSettings({ language: 'es', theme: 'dark', notifications: false, background: false, autoLaunch: false, downloadImages: false, maxCacheMb: 75 });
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
  store.toggleFavorite('guest', 'acceptance-guest');
  store.toggleFavorite(owner, 'acceptance-account');
  const listing: Listing = { id: 'acceptance-offline', title: 'Catálogo sintético conservado', url: 'https://unmillondeanuncios.online/', language: 'es', downloadedAt: 1 };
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
    },
  };
  atomicWrite(config.manifest, JSON.stringify(manifest, null, 2));
  return { manifestWritten: true, guestDraftId: guestDraft.id, queuedDraftId: queuedDraft.id, fixtureAccountsAreSynthetic: true };
}

function verifyRestart(context: Context, manifest: RestartManifest): Record<string, unknown> {
  const { store, vault, dataRoot, version } = context;
  const expected = manifest.expected;
  check(version === manifest.applicationVersion, 'cambió la versión entre los dos procesos del ensayo de reinicio.');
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
  return {
    sameProfile: true, persistedContentKey: true, guestDraft: true, queuedDraft: true,
    encryptedAttachment: true, settings: true, account: true, favorites: true, catalog: true,
    readNotice: true, seedProcessId: manifest.seedProcessId, verificationProcessId: process.pid,
    verificationDidNotSeedData: true,
  };
}

function verifyUpgrade(context: Context, manifest: UpgradeManifest): Record<string, unknown> {
  const { store, version } = context;
  check(manifest.previousVersion === '0.1.0' && version === manifest.expectedVersion, 'las versiones no corresponden a la actualización solicitada.');
  check(manifest.expected.protectedKeyPresentBeforeUpgrade === true, 'falta evidencia de la clave anterior a la instalación.');
  const draft = store.getDraft('guest', manifest.expected.draftId);
  check(draft, 'no se recuperó el UUID creado por el ejecutable 0.1.0.');
  check(draft.state === manifest.expected.draftState && draft.createdAt === manifest.expected.createdAt && draft.updatedAt === manifest.expected.updatedAt, 'cambiaron los metadatos del borrador 0.1.0.');
  check(sameJSON(draft.fields, manifest.expected.fields), 'no se recuperaron exactamente los campos cifrados por 0.1.0.');
  check(sameJSON(store.getFavorites('guest'), manifest.expected.guestFavorites), 'cambió el estado de favoritos del perfil 0.1.0.');
  return {
    previousVersion: manifest.previousVersion, installedVersion: version, legacyDraftId: draft.id,
    legacyDraft: true, legacyDraftMetadata: true, legacyContentKey: true,
    legacyGuestFavoritesState: true, legacyFixtureContainsSavedFavorites: manifest.expected.guestFavorites.length > 0,
    verificationDidNotSeedData: true,
    fixtureOrigin: 'installed-0.1.0-executable-smoke',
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
