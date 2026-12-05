import fs from 'node:fs';
import path from 'node:path';
import { setTimeout } from 'node:timers/promises';

/**
 * Electron's Windows OSCrypt key is wrapped by DPAPI in sessionData/Local State.
 * On a new profile its preference write is deferred. Do not acknowledge durable
 * private data until the key that can reopen it has reached that file.
 */
export async function waitForPersistedWindowsKey(sessionRoot: string, timeoutMs = 20_000): Promise<void> {
  const deadline = performance.now() + timeoutMs;
  const file = path.join(sessionRoot, 'Local State');
  do {
    try {
      const value = JSON.parse(fs.readFileSync(file, 'utf8'));
      if (typeof value?.os_crypt?.encrypted_key === 'string' && value.os_crypt.encrypted_key.length > 0) return;
    } catch { /* The first atomic preferences write may still be pending. */ }
    await setTimeout(Math.min(100, Math.max(1, deadline - performance.now())));
  } while (performance.now() < deadline);
  throw new Error('Windows todavía no ha terminado de guardar la protección local. Cierra y vuelve a abrir la aplicación. Los datos existentes se conservan.');
}
