import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';
import type { DistributionInfo } from './shared';

interface MsixMetadata {
  channel: 'msix';
  identityName: string;
  publisher: string;
  applicationId: string;
  packageVersion: string;
  testingOnly: boolean;
}
export interface RuntimeDistribution extends DistributionInfo { profileNamespace?: string }
interface DistributionInput {
  platform: string;
  packaged: boolean;
  /** Electron's native process.windowsStore property, never an environment flag. */
  windowsStore?: boolean;
  portableExecutableDir?: string;
  metadata?: unknown;
}

function validMetadata(value: unknown): value is MsixMetadata {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return false;
  const item = value as Record<string, unknown>;
  return item.channel === 'msix'
    && typeof item.identityName === 'string' && /^[A-Za-z0-9][A-Za-z0-9.-]{2,49}$/.test(item.identityName)
    && typeof item.publisher === 'string' && item.publisher.length > 3 && item.publisher.length <= 8192 && !/[\r\n\0]/.test(item.publisher)
    && item.applicationId === 'App'
    && typeof item.packageVersion === 'string' && /^[1-9]\d{0,4}\.\d{1,5}\.\d{1,5}\.0$/.test(item.packageVersion)
    && item.packageVersion.split('.').every(component => Number(component) <= 65535)
    && typeof item.testingOnly === 'boolean';
}

/** The resource describes a detected package; it cannot turn an EXE into an MSIX. */
export function readMsixMetadata(resourcesPath: string): unknown {
  try {
    const file = path.join(resourcesPath, 'uma-distribution.json');
    if (fs.statSync(file).size > 64 * 1024) return undefined;
    return JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch { return undefined; }
}

export function detectDistribution(input: DistributionInput): RuntimeDistribution {
  if (input.platform === 'win32' && input.windowsStore === true) {
    const metadata = validMetadata(input.metadata) ? input.metadata : undefined;
    // Version is deliberately excluded: an update keeps the same protected profile.
    const identity = metadata ? createHash('sha256').update(metadata.identityName + '\0' + metadata.publisher).digest('hex').slice(0, 24) : 'native-package';
    return { channel: 'msix', nativeMsix: true, testingOnly: metadata?.testingOnly ?? true,
      supportsAutoLaunch: false, supportsNsisUpdates: false,
      packageVersion: metadata?.packageVersion, profileNamespace: 'Un Millón de Anuncios MSIX/' + identity };
  }
  if (input.platform !== 'win32' || !input.packaged) {
    return { channel: 'development', nativeMsix: false, testingOnly: true, supportsAutoLaunch: false, supportsNsisUpdates: false };
  }
  if (typeof input.portableExecutableDir === 'string' && path.win32.isAbsolute(input.portableExecutableDir) && !input.portableExecutableDir.includes('\0')) {
    return { channel: 'portable', nativeMsix: false, testingOnly: false, supportsAutoLaunch: false,
      supportsNsisUpdates: false, profileNamespace: 'Un Millón de Anuncios Portable' };
  }
  return { channel: 'installer', nativeMsix: false, testingOnly: false, supportsAutoLaunch: true, supportsNsisUpdates: true };
}

/** No file copying or DPAPI migration occurs when changing distribution channels. */
export function distributionUserData(defaultPath: string, appDataPath: string, distribution: RuntimeDistribution): string {
  return distribution.profileNamespace ? path.join(appDataPath, ...distribution.profileNamespace.split('/')) : defaultPath;
}

export function distributionSettings(input: Record<string, unknown>, distribution: DistributionInfo): Record<string, unknown> {
  if (!distribution.supportsAutoLaunch && input.autoLaunch === true) throw new Error('Esta edición no permite activar el inicio automático.');
  return distribution.supportsAutoLaunch ? input : { ...input, autoLaunch: false };
}

/** Only direct installers may ever load NsisUpdater or install an EXE update. */
export function updateRoute(distribution: DistributionInfo): 'nsis' | 'store' | 'msix-test' | 'portable' | 'development' {
  if (distribution.channel === 'msix') return distribution.testingOnly ? 'msix-test' : 'store';
  if (distribution.channel === 'portable') return 'portable';
  return distribution.channel === 'installer' && distribution.supportsNsisUpdates ? 'nsis' : 'development';
}
