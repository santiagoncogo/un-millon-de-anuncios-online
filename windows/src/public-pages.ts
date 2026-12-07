import fs from 'node:fs';
import path from 'node:path';
import { createHash, randomBytes } from 'node:crypto';
import { load } from 'cheerio';
import postcss from 'postcss';
import safeParser from 'postcss-safe-parser';
import valueParser from 'postcss-value-parser';
import { Client, HTTPError } from './network';
import { LANGUAGES, externalURL, siteURL } from './security';
import { atomicWrite } from './vault';
import type { Language } from './shared';

const ROUTES = new Set(['home','plans','directories','community','transport','jobs','categories','contact','privacy','terms','education','shops','imports','videos','properties']);
const PRIVATE = new Set(['wp-admin','wp-login.php','wp-json','login','logout','registro','register','signup','perfil','mi-perfil','mi-cuenta','cuenta','account','publicar','editar-anuncio','mis-publicaciones','mis-anuncios','mis-notificaciones','notificaciones','favoritos','mensajes','solicitudes','mis-solicitudes','reservas','mis-reservas','borradores','checkout','carrito','panel','dashboard','recuperar-contrasena','restablecer-contrasena']);
const GENERATION = /^[a-f0-9]{32}$/, HASH = /^[a-f0-9]{64}$/;
const MAX_GENERATION = 64 * 1024 * 1024, MAX_TRANSFER = 128 * 1024 * 1024, MAX_FILES = 1200;
const EMPTY_IMAGE = 'data:image/gif;base64,R0lGODlhAQABAAD/ACwAAAAAAQABAAACADs=';
const hash = (value: Buffer|string) => createHash('sha256').update(value).digest('hex');
interface FileRecord { bytes: number; mime: string }
interface Reference { generation: string; manifestSha: string }
interface Slot { current?: Reference; previous?: Reference; blocked?: string; blockedAt?: number }
interface Index { schema: 1; slots: Record<string, Slot> }
export interface PublicPage {
  html: string; header: string; nav: string; footer: string; banner?: string; bodyClasses: string;
  styles: { href: string; media: string }[];
  generation: string; updatedAt: number; language: Language; sourceLanguage: Language; revision: string;
}
interface AssetValidator {etag:string;modified:string;name:string}
interface Manifest extends PublicPage { validators?:Record<string,AssetValidator>; schema: 1; route: string; files: Record<string, FileRecord> }
export interface PublicPageOptions {
  root: string; client: Pick<Client,'request'|'json'>;
  maxBytes: () => number; otherBytes?: () => number;
}
export interface PublicRefreshOptions { signal?: AbortSignal; downloadImages?: boolean; revision?: string }
class RetiredDocument extends Error {}
function routeKey(route: string, language: Language): string {
  if (!ROUTES.has(route) && !/^sector-[a-z0-9-]{1,48}$/.test(route) && !/^extra-[a-z0-9-]{1,100}$/.test(route)) throw new Error('Sección pública no válida.');
  if (!LANGUAGES.includes(language)) throw new Error('Idioma no válido.');
  return language + ':' + route;
}
function privatePath(url: URL): boolean {
  let decoded: string;
  try { decoded = decodeURIComponent(url.pathname).toLowerCase(); } catch { return true; }
  return /[\\\x00-\x20]/.test(decoded) || /%(?:2f|5c)/i.test(url.pathname) || decoded.split('/').some(part => PRIVATE.has(part));
}
function pageURL(official: string): URL {
  const url = siteURL(official);
  if (privatePath(url)) throw new Error('La dirección no es una página pública.');
  const seen = new Set<string>();
  for (const [key,value] of url.searchParams) {
    if (seen.has(key)) throw new Error('Parámetros públicos repetidos.'); seen.add(key);
    if (!(key === 'mv_lang' && LANGUAGES.includes(value as Language)) && !(key === 'sector' && /^[a-z0-9-]{1,48}$/.test(value))) throw new Error('Parámetro ajeno a la copia pública.');
  }
  url.searchParams.delete('mv_lang'); url.hash = ''; return url;
}
function unsafeCache(response: Response): boolean {
  return /(?:^|,)\s*(?:private|no-store)(?:\s|,|=|$)/i.test(response.headers.get('cache-control') || '') || /(?:^|,)\s*(?:cookie|authorization|\*)(?:\s|,|$)/i.test(response.headers.get('vary') || '') || !!response.headers.get('set-cookie');
}
function cssUnescape(value: string): string {
  return value.replace(/\\(?:([a-f0-9]{1,6})(?:\r\n|[\t\n\r\f ])?|([^\r\n\f])|\r?\n)/gi, (_all,hex,char) => {
    if (hex) { const code = parseInt(hex,16); return code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : '\ufffd'; }
    return char || '';
  });
}
function regularBytes(file: string, maximum: number): Buffer {
  const stat = fs.lstatSync(file); if (!stat.isFile() || stat.size > maximum) throw new Error('Archivo de caché no válido.'); return fs.readFileSync(file);
}
function safeDirectory(directory: string): boolean {
  try { const stat = fs.lstatSync(directory); return stat.isDirectory() && !stat.isSymbolicLink(); } catch { return false; }
}
function embeddedPng(value:string):boolean {
  const match=/^data:image\/png;base64,([A-Za-z0-9+/]+={0,2})$/.exec(value);
  if(!match||match[1].length>700000||match[1].length%4!==0)return false;
  const png=Buffer.from(match[1],'base64');
  if(png.length<33||png.length>512000||png.toString('base64')!==match[1]||!png.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]))||png.subarray(12,16).toString()!=='IHDR')return false;
  const width=png.readUInt32BE(16),height=png.readUInt32BE(20);return width>0&&height>0&&width<=4096&&height<=4096;
}
function imageOrFont(body: Buffer, claimed: string): {body: Buffer; mime: string} {
  const mime = claimed.split(';')[0].trim().toLowerCase();
  if (mime === 'image/svg+xml') {
    if (body.length > 512_000) throw new Error('SVG demasiado grande.');
    const $ = load(body.toString('utf8'), {xmlMode:true});
    if (!$('svg').length || /<!DOCTYPE|<!ENTITY/i.test(body.toString('utf8'))) throw new Error('SVG no válido.');
    $('script,foreignObject,iframe,object,embed,style,animate,set,animateMotion,animateTransform').remove();
    $('*').each((_,node) => { if (!('attribs' in node)) return; for (const [name,value] of Object.entries(node.attribs)) {
      const safeImage=node.name==='image'&&embeddedPng(value);
      if (/^on/i.test(name) || name === 'style' || ((name === 'href' || name === 'xlink:href') && !value.startsWith('#')&&!safeImage) || /url\s*\(\s*[^#\s]/i.test(value)) $(node).removeAttr(name);
    } });
    return {body:Buffer.from($.xml()),mime};
  }
  if (body.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]))) return {body,mime:'image/png'};
  if (body[0] === 255 && body[1] === 216 && body[2] === 255) return {body,mime:'image/jpeg'};
  if (/^GIF8[79]a$/.test(body.subarray(0,6).toString())) return {body,mime:'image/gif'};
  if (body.subarray(0,4).toString() === 'RIFF' && body.subarray(8,12).toString() === 'WEBP') return {body,mime:'image/webp'};
  if (body.subarray(4,8).toString() === 'ftyp' && /avif|avis/.test(body.subarray(8,32).toString())) return {body,mime:'image/avif'};
  const magic = body.subarray(0,4).toString();
  if (magic === 'wOF2') return {body,mime:'font/woff2'};
  if (magic === 'wOFF') return {body,mime:'font/woff'};
  if (magic === 'OTTO') return {body,mime:'font/otf'};
  if (body.subarray(0,4).equals(Buffer.from([0,1,0,0]))) return {body,mime:'font/ttf'};
  throw new Error('El recurso no tiene un formato público compatible.');
}

/** Immutable page generations: the index changes only after every referenced byte is durable. */
export class PublicPageCache {
  private readonly directory: string;
  private readonly indexPath: string;
  private readonly pending = new Set<string>();
  constructor(private readonly o: PublicPageOptions) {
    this.directory = path.join(o.root,'public-pages'); this.indexPath = path.join(this.directory,'index.json');
    fs.mkdirSync(this.directory,{recursive:true,mode:0o700});
  }
  private index(): Index {
    if (!fs.existsSync(this.indexPath)) return {schema:1,slots:{}};
    const value = JSON.parse(regularBytes(this.indexPath,240_000).toString('utf8'));
    if (value?.schema !== 1 || !value.slots || typeof value.slots !== 'object' || Array.isArray(value.slots)) throw new Error('El índice público está dañado; se conservan sus archivos.');
    return value as Index;
  }
  private saveIndex(value: Index): void { atomicWrite(this.indexPath,JSON.stringify(value)); }
  private refs(index: Index): Reference[] { return Object.values(index.slots).flatMap(slot => slot.blocked ? [] : [slot.current,slot.previous].filter((v):v is Reference => !!v)); }
  private load(ref: Reference, allResources: boolean): Manifest {
    if (!GENERATION.test(ref.generation) || !HASH.test(ref.manifestSha)) throw new Error('Referencia de caché no válida.');
    const directory = path.join(this.directory,ref.generation); if (!safeDirectory(directory)) throw new Error('Generación no disponible.');
    const bytes = regularBytes(path.join(directory,'manifest.json'),2_000_000);
    if (hash(bytes) !== ref.manifestSha) throw new Error('El manifiesto guardado cambió.');
    const manifest = JSON.parse(bytes.toString('utf8')) as Manifest;
    if (manifest.schema !== 1 || manifest.generation !== ref.generation || !manifest.files || typeof manifest.files !== 'object' || Array.isArray(manifest.files) || Object.keys(manifest.files).length > MAX_FILES) throw new Error('Manifiesto público no válido.');
    routeKey(manifest.route,manifest.language);
    if (allResources) for (const [name,record] of Object.entries(manifest.files)) this.readChecked(directory,name,record);
    return manifest;
  }
  private readChecked(directory: string, name: string, record: FileRecord): Buffer {
    if (!HASH.test(name) || !Number.isSafeInteger(record.bytes) || record.bytes < 1 || record.bytes > 8_000_000 || !/^(?:text\/css|image\/(?:png|jpeg|gif|webp|avif|svg\+xml)|font\/(?:woff2?|ttf|otf))$/.test(record.mime)) throw new Error('Recurso público no válido.');
    const bytes = regularBytes(path.join(directory,name),8_000_000);
    if (bytes.length !== record.bytes || hash(bytes) !== name) throw new Error('Un recurso guardado está incompleto.');
    return bytes;
  }
  get(route: string, language: Language): PublicPage|null {
    const key = routeKey(route,language), slot = this.index().slots[key]; if (!slot || slot.blocked) return null;
    for (const ref of [slot.current,slot.previous]) if (ref) try { const {schema:_schema,route:storedRoute,files:_files,validators:_validators,...page} = this.load(ref,true); if (storedRoute === route && page.language === language) return page; } catch {}
    return null;
  }
  isBlocked(route: string, language: Language): boolean { return !!this.index().slots[routeKey(route,language)]?.blocked; }
  readResource(value: string): {body: Buffer; mime: string}|null {
    try {
      const url = new URL(value);
      if (url.protocol !== 'uma:' || url.hostname !== 'app' || url.search || url.hash || url.username || url.password) return null;
      const match = /^\/public\/([a-f0-9]{32})\/([a-f0-9]{64})$/.exec(url.pathname); if (!match) return null;
      const reference = this.refs(this.index()).find(ref => ref.generation === match[1]); if (!reference) return null;
      const manifest = this.load(reference,false); if (!Object.hasOwn(manifest.files,match[2])) return null;
      const record = manifest.files[match[2]];
      return {body:this.readChecked(path.join(this.directory,match[1]),match[2],record),mime:record.mime};
    } catch { return null; }
  }
  clear(): void {
    if (this.pending.size) throw new Error('Espera a que termine la descarga antes de borrar sus páginas.');
    const index = this.index(); index.slots = Object.fromEntries(Object.entries(index.slots).filter(([,slot]) => !!slot.blocked)); this.saveIndex(index); this.prune();
    for (const name of fs.readdirSync(this.directory)) if (/^staging-[a-f0-9]{32}$/.test(name)) fs.rmSync(path.join(this.directory,name),{recursive:true,force:true});
  }
  bytesUsed(): number {
    let bytes = 0;
    for (const name of fs.readdirSync(this.directory)) {
      if (name === 'index.json') { const stat = fs.lstatSync(this.indexPath); if (stat.isFile()) bytes += stat.size; continue; }
      if (!/^(?:staging-)?[a-f0-9]{32}$/.test(name)) continue;
      const directory = path.join(this.directory,name); if (!safeDirectory(directory)) continue;
      for (const file of fs.readdirSync(directory)) if (HASH.test(file) || file === 'manifest.json') { const stat = fs.lstatSync(path.join(directory,file)); if (stat.isFile()) bytes += stat.size; }
    }
    return bytes;
  }
  private prune(): void {
    const used = new Set(this.refs(this.index()).map(ref => ref.generation));
    for (const name of fs.readdirSync(this.directory)) if (GENERATION.test(name) && !used.has(name)) fs.rmSync(path.join(this.directory,name),{recursive:true,force:true});
  }
  async refresh(route: string, language: Language, official: string, options: PublicRefreshOptions = {}): Promise<PublicPage> {
    const key = routeKey(route,language), url = pageURL(official);
    if (this.pending.has(key)) throw new Error('Esta página ya se está descargando.');
    this.pending.add(key);
    const generation = randomBytes(16).toString('hex'), stage = path.join(this.directory,'staging-'+generation); fs.mkdirSync(stage,{mode:0o700});
    let prior:Manifest|undefined;
    const previous=this.index().slots[key]?.current;
    if(previous)try{prior=this.load(previous,false);}catch{}
    const validators:Record<string,AssetValidator>=Object.create(null);
    let transferred = 0, bytesStored = 0;
    const files: Record<string,FileRecord> = Object.create(null), resources = new Map<string,string>(), assetsPending = new Map<string,Promise<string>>(), cssWorking = new Set<string>();
    const request = async (target: string, limit: number, document = false, conditional:Record<string,string> = {}) => {
      options.signal?.throwIfAborted();
      const headers: Record<string,string> = {'X-UMA-Offline-Public':'1','Cache-Control':'no-cache',...conditional};
      // A locale-only cookie avoids the theme creating Set-Cookie for mv_lang queries.
      if (document) headers.Cookie = 'mv_lang=' + language;
      const result = await this.o.client.request(target,{signal:options.signal,headers},limit); transferred += result.body.length;
      if (transferred > MAX_TRANSFER) throw new Error('La descarga supera el límite de transferencia.'); return result;
    };
    const put = (body: Buffer, mime: string): string => {
      if (!body.length) return '';
      const name = hash(body), href = `uma://app/public/${generation}/${name}`;
      if (!Object.hasOwn(files,name)) {
        bytesStored += body.length;
        if (Object.keys(files).length >= MAX_FILES || bytesStored > MAX_GENERATION || this.bytesUsed() + body.length + (this.o.otherBytes?.() || 0) > this.o.maxBytes()) throw new Error('No queda espacio para una copia pública completa.');
        atomicWrite(path.join(stage,name),body); files[name] = {bytes:body.length,mime};
      }
      return href;
    };
    const asset = async (raw: string, base: string): Promise<string> => {
      const value = cssUnescape(raw).trim(); if (!value || value.startsWith('#')) return value;
      if (value.startsWith('data:')) {
        const inline = /^data:(image\/(?:png|jpeg|gif|webp|avif)|font\/(?:woff2?|ttf|otf));base64,([A-Za-z0-9+/=\s]+)$/.exec(value);
        if (!inline || value.length > 2_000_000) return 'data:,';
        if (options.downloadImages === false && inline[1].startsWith('image/')) return EMPTY_IMAGE;
        const validated = imageOrFont(Buffer.from(inline[2],'base64'),inline[1]); return put(validated.body,validated.mime);
      }
      let target: URL; try { target = siteURL(new URL(value,base).href); } catch { return 'data:,'; }
      if (privatePath(target) || !/^\/wp-(?:content|includes)\//.test(target.pathname)) return 'data:,'; target.hash = '';
      if (options.downloadImages === false && !/\.(?:woff2?|ttf|otf|eot)$/i.test(target.pathname)) return EMPTY_IMAGE;
      if (resources.has(target.href)) return resources.get(target.href)!;
      if (assetsPending.has(target.href)) return assetsPending.get(target.href)!;
      const work = (async () => {
        const saved=prior?.validators?.[target.href], conditional:Record<string,string>={};
        if(saved?.etag)conditional['If-None-Match']=saved.etag;
        else if(saved?.modified)conditional['If-Modified-Since']=saved.modified;
        let result=await request(target.href,8_000_000,false,conditional);
        if(result.response.status===304&&saved&&prior&&!unsafeCache(result.response)){
          const info=prior.files[saved.name];
          if(info&&HASH.test(saved.name)){
            let cached:Buffer|undefined;
            try{cached=this.readChecked(path.join(this.directory,prior.generation),saved.name,info);}catch{}
            if(cached){const href=put(cached,info.mime);validators[target.href]=saved;resources.set(target.href,href);return href;}
          }
          result=await request(target.href,8_000_000);
        }
        if (result.response.status !== 200 || unsafeCache(result.response)) throw new Error('El recurso no permite una copia pública completa.');
        if (result.response.url) { const final = siteURL(result.response.url); if (privatePath(final) || !/^\/wp-(?:content|includes)\//.test(final.pathname)) throw new Error('Redirección de recurso no válida.'); }
        const validated = imageOrFont(result.body,result.response.headers.get('content-type') || '');
        const href = options.downloadImages === false && validated.mime.startsWith('image/') ? EMPTY_IMAGE : put(validated.body,validated.mime);
        const etag=result.response.headers.get('etag')||'',modified=result.response.headers.get('last-modified')||'';
        if((etag||modified)&&href!==EMPTY_IMAGE)validators[target.href]={etag:etag.slice(0,500),modified:modified.slice(0,100),name:hash(validated.body)};
        resources.set(target.href,href);return href;
      })(); assetsPending.set(target.href,work); return work;
    };
    const transformCSS = async (input: string, base: string, depth = 0): Promise<string> => {
      if (depth > 8 || Buffer.byteLength(input) > 4_000_000) throw new Error('La hoja de estilos supera los límites de la copia.');
      const tree = safeParser(input,{from:base});
      const imports: postcss.AtRule[] = []; tree.walkAtRules(rule => { const name = cssUnescape(rule.name).toLowerCase(); if (name === 'import') imports.push(rule); if (['charset','namespace','document','-moz-document'].includes(name)) rule.remove(); });
      for (const rule of imports) {
        const parsed = valueParser(rule.params), first = parsed.nodes.find(node => node.type !== 'space' && node.type !== 'comment'); let raw = '';
        if (first?.type === 'string') raw = first.value;
        else if (first?.type === 'function' && cssUnescape(first.value).toLowerCase() === 'url') raw = valueParser.stringify(first.nodes).trim().replace(/^(['"])(.*)\1$/s,'$2');
        if (!raw) { rule.remove(); continue; }
        let target: URL; try { target = siteURL(new URL(cssUnescape(raw),base).href); } catch { rule.remove(); continue; }
        if (privatePath(target) || !/^\/wp-(?:content|includes)\//.test(target.pathname)) { rule.remove(); continue; }
        const href = await stylesheet(target.href,depth+1); rule.params = `url("${href}")` + rule.params.slice(first!.sourceEndIndex);
      }
      const declarations: postcss.Declaration[] = []; tree.walkDecls(declaration => { declarations.push(declaration); });
      for (const declaration of declarations) {
        if (/^(?:behavior|-moz-binding)$/i.test(cssUnescape(declaration.prop))) { declaration.remove(); continue; }
        const parsed = valueParser(declaration.value), urls: valueParser.FunctionNode[] = [], imageStrings: valueParser.StringNode[] = []; let unsafe = false;
        parsed.walk(node => {
          if (node.type !== 'function') return; const name = cssUnescape(node.value).toLowerCase();
          if (name === 'expression') unsafe = true;
          if (name === 'url') { urls.push(node); return false; }
          if (name === 'image-set' || name === '-webkit-image-set') for (const child of node.nodes) if (child.type === 'string') imageStrings.push(child);
        });
        if (unsafe) { declaration.remove(); continue; }
        for (const node of urls) {
          const raw = valueParser.stringify(node.nodes).trim().replace(/^(['"])(.*)\1$/s,'$2'), href = await asset(raw,base);
          node.value = 'url'; node.nodes = [{type:'string',quote:'"',value:href,sourceIndex:0,sourceEndIndex:href.length}];
        }
        for (const node of imageStrings) { node.value = await asset(node.value,base); node.quote = '"'; }
        declaration.value = parsed.toString();
      }
      return tree.toString();
    };
    const stylesheet = async (target: string, depth: number): Promise<string> => {
      if (resources.has(target)) return resources.get(target)!;
      if (cssWorking.has(target)) throw new Error('Una hoja de estilos contiene una importación circular.'); cssWorking.add(target);
      try {
        const result = await request(target,4_000_000);
        if (result.response.status !== 200 || unsafeCache(result.response) || !/^text\/css(?:;|$)/i.test(result.response.headers.get('content-type') || '')) throw new Error('Hoja de estilos no pública o no válida.');
        const final = result.response.url ? siteURL(result.response.url).href : target; if (privatePath(new URL(final))) throw new Error('Redirección privada de estilos.');
        const transformed = await transformCSS(result.body.toString('utf8'),final,depth), href = put(Buffer.from(transformed || '/* empty */'),'text/css'); resources.set(target,href); return href;
      } finally { cssWorking.delete(target); }
    };
    try {
      const initial = await this.o.client.json<{revision:string}>('/wp-json/uma-offline/v1/version',{signal:options.signal});
      if (typeof initial?.revision !== 'string' || !initial.revision || initial.revision.length > 200 || (options.revision && options.revision !== initial.revision)) throw new Error('La revisión pública ha cambiado.');
      let result;
      try { result = await request(url.href,6_000_000,true); }
      catch (error) { if (error instanceof HTTPError && [401,403,404,410].includes(error.status)) throw new RetiredDocument('La página dejó de estar disponible públicamente.'); throw error; }
      if (result.response.status !== 200) throw new Error('La respuesta pública no está completa.');
      if (result.response.url && privatePath(siteURL(result.response.url))) throw new RetiredDocument('La página redirige a una sección privada.');
      if (unsafeCache(result.response)) throw new RetiredDocument('La página ya no permite guardarse como contenido público.');
      if (!/^text\/html(?:;|$)/i.test(result.response.headers.get('content-type') || '')) throw new Error('Respuesta pública no válida.');
      const $ = load(result.body.toString('utf8'));
      if ($('body.logged-in,#wpadminbar,.post-password-form,.post-password-required,.password-protected,input[name="post_password"],[data-uma-private]').length) throw new RetiredDocument('El documento contiene una sección privada.');
      if (result.response.headers.get('x-uma-public-cache') !== '1') throw new Error('Falta la confirmación pública de la página.');
      const main = $('main#main,main,#primary').first(); if (!main.length) throw new Error('No se encontró el contenido de la página.');
      const styles: PublicPage['styles'] = [];
      for (const node of $('link[rel~="stylesheet"],style').toArray()) {
        const item = $(node), media = item.attr('media') || 'all'; if (media.length > 500 || /[{}<>]/.test(media)) throw new Error('Condición de estilos no válida.'); let href = '';
        if (node.type === 'tag' && node.name === 'link') {
          let target: URL; try { target = siteURL(new URL(item.attr('href') || '',url).href); } catch { continue; }
          if (!privatePath(target) && /^\/wp-(?:content|includes)\//.test(target.pathname)) href = await stylesheet(target.href,0);
        } else { const css = await transformCSS(item.text(),url.href); if (css.trim()) href = put(Buffer.from(css),'text/css'); }
        if (href) styles.push({href,media});
      }
      let inline = '', serial = 0;
      for (const node of $('[style]').toArray()) {
        const tree = safeParser(await transformCSS('x{' + ($(node).attr('style') || '') + '}',url.href)), rule = tree.first;
        if (rule?.type === 'rule') {
          const id = generation + '-' + (++serial); $(node).attr('data-uma-inline',id); rule.selector = `[data-uma-inline="${id}"]`;
          rule.walkDecls(declaration => { declaration.important = true; }); inline += rule.toString() + '\n';
        }
        $(node).removeAttr('style');
      }
      if (inline) styles.push({href:put(Buffer.from(inline),'text/css'),media:'all'});
      if (!styles.length) throw new Error('La copia no contiene sus estilos.');
      $('script,style,link,iframe,object,embed,template,base,meta,source,video,audio').remove();
      const pictures: {node: any; source: string}[] = [];
      for (const node of $('*').toArray()) {
        if (!('attribs' in node)) continue; const item = $(node);
        if (node.name === 'input' && ['hidden','password','file'].includes((item.attr('type') || '').toLowerCase())) { item.remove(); continue; }
        if (node.name === 'form') node.name = 'div'; if (node.name === 'input') item.removeAttr('value'); if (node.name === 'textarea') item.empty(); if (node.name === 'button') item.attr('type','button');
        const imageSource = node.name === 'img' ? item.attr('data-src') || item.attr('src') || '' : '', href = node.name === 'a' ? item.attr('href') : undefined;
        for (const name of Object.keys(node.attribs)) if (/^on/i.test(name) || /^(?:style|src|srcset|data-src|data-srcset|href|action|formaction|srcdoc|checked|selected|autofocus|contenteditable|integrity|nonce|crossorigin|ping)$/i.test(name)) item.removeAttr(name);
        const svgLink = item.attr('xlink:href'); if (svgLink && !svgLink.startsWith('#')) item.removeAttr('xlink:href');
        if (href?.startsWith('#')) item.attr('href',href);
        else if (href) try { const link = externalURL(new URL(href,url).href); item.attr('href','#').attr('data-link',link); } catch {}
        if (node.name === 'img') pictures.push({node,source:imageSource});
      }
      let pictureIndex = 0;
      const pictureResults = await Promise.allSettled(Array.from({length:Math.min(4,pictures.length)},async () => { while (pictureIndex < pictures.length) { const picture = pictures[pictureIndex++], local = options.downloadImages === false ? EMPTY_IMAGE : await asset(picture.source,url.href); $(picture.node).attr('src',local || EMPTY_IMAGE).attr('data-local',local || EMPTY_IMAGE); } }));
      for (const result of pictureResults) if (result.status === 'rejected') throw result.reason;
      const header = $('#uma-header-b,.mv-mobile-header-final,[aria-label="Cabecera móvil"],[role="banner"]').first(), nav = $('nav.mv-app-bottombar').first(), footer = $('footer.mv-footer').first(), banner = $('.mv-global-ad-fixed').first();
      if (!header.length || !nav.length) throw new Error('Falta la cabecera o navegación de la copia pública.');
      const source = ($('html').attr('lang') || language).toLowerCase().split(/[-_]/)[0] as Language;
      const manifest: Manifest = {schema:1,route,generation,updatedAt:Date.now(),language,sourceLanguage:LANGUAGES.includes(source) ? source : language,revision:initial.revision,
        html:$.html(main),header:header.length ? $.html(header) : '',nav:nav.length ? $.html(nav) : '',footer:footer.length ? $.html(footer) : '',banner:banner.length ? $.html(banner) : '',
        bodyClasses:($('body').attr('class') || '').split(/\s+/).filter(name => /^[a-zA-Z0-9_-]{1,100}$/.test(name) && name !== 'logged-in').slice(0,100).join(' '),styles,files,validators};
      if (Buffer.byteLength(manifest.html) > 900_000) throw new Error('La página supera el tamaño local permitido.');
      const after = await this.o.client.json<{revision:string}>('/wp-json/uma-offline/v1/version',{signal:options.signal});
      if (after?.revision !== initial.revision) throw new Error('La revisión cambió durante la descarga; se conserva la copia anterior.'); options.signal?.throwIfAborted();
      const manifestBytes = Buffer.from(JSON.stringify(manifest));
      if (this.bytesUsed() + manifestBytes.length + (this.o.otherBytes?.() || 0) > this.o.maxBytes()) throw new Error('No queda espacio para el manifiesto público completo.');
      atomicWrite(path.join(stage,'manifest.json'),manifestBytes);
      const next = this.index(), previous = next.slots[key]?.current, reference: Reference = {generation,manifestSha:hash(manifestBytes)};
      next.slots[key] = {current:reference,...(previous ? {previous} : {})};
      if (this.bytesUsed() + (this.o.otherBytes?.() || 0) > this.o.maxBytes()) throw new Error('No queda espacio para conservar la copia anterior y la nueva.');
      fs.renameSync(stage,path.join(this.directory,generation)); this.saveIndex(next); this.prune();
      const {schema:_schema,route:_route,files:_files,validators:_validators,...page} = manifest; return page;
    } catch (error) {
      if (error instanceof RetiredDocument) {
        const index = this.index();
        // A privacy change belongs to the route, not just the locale used to discover it.
        for (const locale of LANGUAGES) index.slots[routeKey(route,locale)] = {blocked:error.message,blockedAt:Date.now()};
        this.saveIndex(index); this.prune();
      } throw error;
    } finally { this.pending.delete(key); fs.rmSync(stage,{recursive:true,force:true}); }
  }
}
