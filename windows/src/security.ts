import path from 'node:path';
export const SITE = 'https://unmillondeanuncios.online';
export const LANGUAGES = ['es', 'fr', 'en', 'pt', 'zh', 'ar'] as const;
export const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
export function siteURL(value: string): URL {
  const url = new URL(value, SITE);
  if (url.origin !== SITE || url.username || url.password) throw new Error('La dirección no pertenece al sitio oficial.');
  return url;
}
export function externalURL(value: unknown): string {
  if (typeof value !== 'string' || value.length > 4096 || /[\r\n\0]/.test(value)) throw new Error('Enlace no válido.');
  const url = new URL(value);
  if (url.protocol === 'https:' && !url.username && !url.password) return url.href;
  if (url.protocol === 'tel:' && /^tel:\+?[\d ()-]{3,32}$/.test(value)) return value;
  if (url.protocol === 'mailto:' && /^mailto:[^\s?<>]+@[^\s?<>]+$/.test(value)) return value;
  throw new Error('Este tipo de enlace no está permitido.');
}
export function inside(root: string, relative: string): string {
  if (relative.includes('\0') || relative.includes('\\')) throw new Error('Ruta no válida.');
  const full = path.resolve(root, relative);
  const check = path.relative(path.resolve(root), full);
  if (!check || check.startsWith('..') || path.isAbsolute(check)) throw new Error('Ruta fuera del almacenamiento de la aplicación.');
  return full;
}
export function cleanRecord(input: unknown, maxBytes=240_000): Record<string, unknown> {
  if (!input || typeof input !== 'object' || Array.isArray(input)) throw new Error('Datos no válidos.');
  if (Buffer.byteLength(JSON.stringify(input)) > maxBytes) throw new Error('Los datos exceden el tamaño permitido.');
  return input as Record<string, unknown>;
}
export function idFrom(input: Record<string, unknown>): string {
  if (typeof input.id !== 'string' || !UUID.test(input.id)) throw new Error('Identificador no válido.');
  return input.id;
}
export function message(error: unknown): string {
  return error instanceof Error ? error.message.slice(0,400) : 'La operación no se pudo completar.';
}
