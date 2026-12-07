import { randomBytes, createCipheriv, createDecipheriv } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';

/** AES-GCM content key, wrapped once by Windows DPAPI in main.ts. */
export class Vault {
  constructor(private readonly key: Buffer) {
    if (key.length !== 32) throw new Error('Clave local no válida.');
  }
  encrypt(data: Buffer): Buffer {
    const iv = randomBytes(12);
    const cipher = createCipheriv('aes-256-gcm', this.key, iv);
    const encrypted = Buffer.concat([cipher.update(data), cipher.final()]);
    return Buffer.concat([Buffer.from('UMAW1'), iv, cipher.getAuthTag(), encrypted]);
  }
  decrypt(data: Buffer): Buffer {
    if (data.length < 33 || data.subarray(0,5).toString() !== 'UMAW1') throw new Error('Archivo local no válido.');
    const decipher = createDecipheriv('aes-256-gcm', this.key, data.subarray(5,17));
    decipher.setAuthTag(data.subarray(17,33));
    return Buffer.concat([decipher.update(data.subarray(33)), decipher.final()]);
  }
  codec() {
    return {
      encrypt: (value: string) => this.encrypt(Buffer.from(value)).toString('base64'),
      decrypt: (value: string) => this.decrypt(Buffer.from(value,'base64')).toString('utf8'),
    };
  }
  write(file: string, data: Buffer): void { atomicWrite(file, this.encrypt(data)); }
  read(file: string): Buffer { return this.decrypt(fs.readFileSync(file)); }
}
export function atomicWrite(file: string, data: Buffer | string): void {
  fs.mkdirSync(path.dirname(file), { recursive: true, mode: 0o700 });
  const temp = file + '.tmp-' + randomBytes(8).toString('hex');
  // Keep the writable handle open through fsync: Windows cannot flush a read-only handle.
  const fd = fs.openSync(temp, 'wx', 0o600);
  try {
    try { fs.writeFileSync(fd, data); fs.fsyncSync(fd); } finally { fs.closeSync(fd); }
    fs.renameSync(temp,file);
  } finally { if (fs.existsSync(temp)) fs.unlinkSync(temp); }
}
