import fs from 'node:fs';
import path from 'node:path';
import { Store } from './store';
import { LANGUAGES, siteURL } from './security';
import type { Language, Listing } from './shared';

export interface BundledCatalog {
  format: 1; language: Language; captured: number; revision: string;
  source: string; listings: Listing[];
}

/** Public data shipped with the installer. Never replaces a synchronized catalog. */
export function seedBundledCatalog(store: Store, assetsRoot: string): BundledCatalog {
  const raw = fs.readFileSync(path.join(assetsRoot, 'catalog.json'), 'utf8');
  if (Buffer.byteLength(raw) > 8_000_000) throw new Error('El catálogo incluido supera el tamaño permitido.');
  const data = JSON.parse(raw) as BundledCatalog;
  if (data.format !== 1 || !LANGUAGES.includes(data.language)
      || !Number.isSafeInteger(data.captured) || data.captured <= 0
      || typeof data.revision !== 'string' || !Array.isArray(data.listings)
      || data.listings.length > 10000) throw new Error('El catálogo incluido no es válido.');
  siteURL(data.source);
  const ids = new Set<string>();
  for (const item of data.listings) {
    if (!/^[1-9]\d*$/.test(item.id) || ids.has(item.id) || typeof item.title !== 'string'
        || item.language !== data.language || item.downloadedAt !== data.captured
        || item.bundled !== true) throw new Error('Una ficha incluida no es válida.');
    ids.add(item.id);
    siteURL(item.url);
    if (item.image) siteURL(item.image);
    if (item.localImage) {
      const name = /^uma:\/\/app\/assets\/img\/([a-f0-9]{24}\.webp)$/.exec(item.localImage)?.[1];
      if (!name || !fs.statSync(path.join(assetsRoot, 'img', name)).isFile()) {
        throw new Error('Falta una imagen del catálogo incluido.');
      }
    }
  }
  const old=store.getCatalog(data.language);
  if(old.length&&old.every(row=>row.bundled===true&&Number(row.downloadedAt)<data.captured))store.replaceCatalog(data.listings,data.language);
  else store.seedCatalog(data.listings, data.language);
  return data;
}

export function visibleCatalog(store: Store, fallback: Language): {
  catalog: Listing[]; catalogLanguage: Language; catalogCapturedAt: number; catalogBundled: boolean;
} {
  const selected = store.getSettings().language;
  const catalogLanguage = store.hasCatalog(selected) ? selected : fallback;
  const catalog = store.getCatalog(catalogLanguage);
  return {
    catalog, catalogLanguage,
    catalogCapturedAt: catalog.length
      ? Math.min(...catalog.map(item => Number(item.downloadedAt) || 0))
      : store.getMeta<number>(`publicAt:${catalogLanguage}`) || 0,
    catalogBundled: catalog.length > 0 && catalog.every(item => item.bundled === true),
  };
}
