import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { load } from 'cheerio';
import { Store } from './store';
import { mergeAccountSnapshot, markAccountUnavailable } from './account-snapshot';
import { PublicPageCache, type PublicPage } from './public-pages';
import { Client, HTTPError } from './network';
import { SITE, siteURL, message } from './security';
import { Vault, atomicWrite } from './vault';
import type { ConnectionState, Draft, Language, Listing, Notice, Profile, Receipt } from './shared';

export interface Authentication { token: string; profile: Profile; expiresAt: number }
interface SyncOptions {
  store: Store; client: Client; root: string; vault: Vault;
  auth: () => Authentication | null;
  changed: () => void;
  notify: (notice: Notice, accountId: string) => void;
  paths: Record<string,string>;
  /** Return true only when an independent transport received an HTTP response. */
  localWork?: (signal: AbortSignal, force: boolean) => Promise<void | boolean>;
}
type Page = { html: string; updatedAt: number; language: Language };
const PUBLIC_ROUTES=['home','plans','directories','community','transport','jobs','categories','contact','privacy','terms','education','shops','imports','videos','properties'];
const LANGUAGES:Language[]=['es','fr','en','pt','zh','ar'];
const IMAGE_TTL=24*3600_000;
const PUBLIC_BUDGET=45_000, IMAGE_BUDGET=12_000, IMAGE_TIMEOUT=4_000, IMAGE_REQUESTS=24;
const AUTH_MESSAGE='La sesión necesita renovarse. Tus borradores siguen guardados.';
const PENDING_STATES=['queued','sending','auth_required'];
const text = (value:unknown) => typeof value==='string' ? load(`<span>${value}</span>`).text().slice(0,100000) : '';

export class SyncEngine {
  readonly state: ConnectionState;
  private running: Promise<void> | null = null;
  private aborter: AbortController | null = null;
  private imageCursor=0;
  readonly pages:PublicPageCache;
  constructor(private readonly o: SyncOptions) {
    fs.mkdirSync(path.join(o.root,'cache'),{recursive:true,mode:0o700});
    this.pages=new PublicPageCache({root:o.root,client:o.client,maxBytes:()=>o.store.getSettings().maxCacheMb*1024*1024,otherBytes:()=>this.cacheFiles().reduce((sum,file)=>sum+file.size,0)});
    this.state={online:false,syncing:false,lastSync:o.store.getMeta<number>('lastSync')||0,lastError:'',bridgeAvailable:null,authRequired:false};
  }
  cancel():void { this.aborter?.abort(); }
  async idle():Promise<void> { if(this.running)await this.running; }
  run(force=false): Promise<void> {
    if(!force&&this.o.store.getSettings().autoSync===false){this.expireLocalSession();return Promise.resolve();}
    if(this.running)return this.running;
    this.aborter=new AbortController();
    this.running=this.perform(force,this.aborter.signal).finally(()=>{
      this.expireLocalSession();
      this.running=null;this.state.syncing=false;this.o.changed();
    });
    return this.running;
  }
  private current(owner:string):boolean {
    const auth=this.o.auth();
    return !!auth && String(auth.profile.id)===owner && auth.expiresAt>Date.now();
  }
  private requireLogin(owner:string):void {
    this.state.authRequired=true;
    for(const draft of this.o.store.getDrafts(owner))if(PENDING_STATES.includes(draft.state)&&draft.state!=='auth_required') {
      this.o.store.setDraftState(owner,draft.id,'auth_required',{lastError:'Vuelve a iniciar sesión para continuar el envío.',nextRetryAt:0});
    }
  }
  private expireLocalSession():boolean {
    const auth=this.o.auth();
    if(!auth){this.state.authRequired=false;return false;}
    if(Number.isFinite(auth.expiresAt)&&auth.expiresAt>Date.now())return false;
    this.requireLogin(String(auth.profile.id));
    if(!this.state.lastError.includes(AUTH_MESSAGE))this.state.lastError=[this.state.lastError,AUTH_MESSAGE].filter(Boolean).join(' ');
    return true;
  }
  private publicRoutes():string[] {
    return [...new Set([...PUBLIC_ROUTES,...Object.keys(this.o.paths).filter(route=>/^(?:sector|extra)-[a-z0-9-]{1,100}$/.test(route))])];
  }
  private async capabilities(signal:AbortSignal):Promise<void> {
    try {
      const caps=await this.o.client.api<any>('status','',{signal});
      signal.throwIfAborted();
      if(caps?.authentication!=='device-authorization'||Number(caps.submission_protocol)!==2)throw new Error('Puente no reconocido.');
      this.state.bridgeAvailable=true;
      const perFile=Number(caps.max_file_bytes),total=Number(caps.max_total_bytes);
      if(Number.isSafeInteger(perFile)&&perFile>0&&Number.isSafeInteger(total)&&total>0)this.o.store.setMeta('uploadLimits',{max_file_bytes:perFile,max_total_bytes:total});
    }catch(error){
      if(signal.aborted)return;
      this.state.bridgeAvailable=error instanceof HTTPError&&error.status===404?false:null;
    }
  }
  private async runLocalWork(signal:AbortSignal,force:boolean,errors:string[]):Promise<boolean> {
    if(signal.aborted||(!force&&this.o.store.getSettings().autoSync===false)||!this.o.localWork)return false;
    try { return await this.o.localWork(signal,force)===true; }
    catch(error) {
      if(!signal.aborted)errors.push(message(error));
      return error instanceof HTTPError&&error.status>0;
    }
  }
  private async perform(force:boolean, signal:AbortSignal):Promise<void> {
    this.state.syncing=true; this.state.lastError=''; this.o.changed();
    const errors:string[]=[];
    // Local expiry must be visible even when the first network request fails.
    if(this.expireLocalSession())errors.push(AUTH_MESSAGE);
    let versionResponded=false;
    try {
      const version=await this.o.client.json('/wp-json/uma-offline/v1/version',{signal});
      versionResponded=true;
      if(!version || typeof version.revision!=='string')throw new Error('El servidor no devolvió una revisión válida.');
      this.state.online=true;
      this.o.store.setMeta('serverVersion',{theme:String(version.theme||''),revision:String(version.revision),checkedAt:Date.now()});
    } catch(error) {
      this.state.online=versionResponded||(error instanceof HTTPError&&error.status>0);
      this.state.bridgeAvailable=null;
      const interrupted='Sincronización interrumpida; los cambios se conservan.';
      errors.push(signal.aborted?interrupted:message(error));
      this.state.lastError=errors.join(' ');
      // Guest publishing and CRM have their own endpoints. A missing or failed
      // public version route must not prevent their authorized durable queues.
      // Resolving a local callback alone is not evidence of network reachability.
      if(await this.runLocalWork(signal,force,errors))this.state.online=true;
      if(signal.aborted&&!errors.includes(interrupted))errors.push(interrupted);
      this.state.lastError=errors.join(' ');
      return;
    }
    const language=this.o.store.getSettings().language;
    if(signal.aborted)return;
    // A slow optional picture must never hold up the durable submission receipt.
    const auth=this.o.auth();
    if(auth && auth.expiresAt>Date.now()) {
      const owner=String(auth.profile.id);
      try {
        const raw=await this.o.client.api<unknown>('account',auth.token,{signal});
        const profile=mergeAccountSnapshot(this.o.store.getProfile(owner),raw,auth.profile.id);
        if(!this.current(owner)||signal.aborted)return;
        this.o.store.setProfile(profile); this.state.bridgeAvailable=true;this.state.authRequired=false;
        this.o.store.recoverInterrupted(owner);
        await this.sendPending(auth,signal);
        if(!this.current(owner)||signal.aborted)return;
        await this.notices(auth,signal);
      } catch(error) {
        if(this.o.auth()?.token===auth.token&&!signal.aborted){const previous=markAccountUnavailable(this.o.store.getProfile(owner),error instanceof HTTPError?'http_'+error.status:'network');if(previous)this.o.store.setProfile(previous);}
        if(error instanceof HTTPError && [401,403].includes(error.status)) {
          if(this.o.auth()?.token===auth.token)this.requireLogin(owner);
          errors.push(AUTH_MESSAGE);
        } else {
          if(error instanceof HTTPError&&[404,503].includes(error.status))this.state.bridgeAvailable=false;
          errors.push(message(error));
        }
      }
    }
    if(signal.aborted)return;
    // Status is public, including for first-time visitors without an account.
    await this.capabilities(signal);
    if(signal.aborted)return;
    // Durable guest submissions and CRM work take precedence over public pictures.
    // Both transports retain their own identity, receipts and server permissions.
    await this.runLocalWork(signal,force,errors);
    if(signal.aborted)return;
    const publicSignal=AbortSignal.any([signal,AbortSignal.timeout(PUBLIC_BUDGET)]);
    const publicAt=this.o.store.getMeta<number>(`publicAt:${language}`)||0;
    if(force || Date.now()-publicAt>5*60_000) {
      try { await this.publicCatalog(language,publicSignal); this.o.store.setMeta(`publicAt:${language}`,Date.now()); }
      catch(error){if(!publicSignal.aborted)errors.push(message(error));}
    }
    const pagesAt=this.o.store.getMeta<number>(`pagesAt:${language}`)||0;
    if((force||Date.now()-pagesAt>6*3600_000)&&!publicSignal.aborted) {
      let all=true;
      for(const route of this.publicRoutes()) {
        if(publicSignal.aborted){all=false;break;}
        const page=this.pages.get(route,language);
        if(!force&&page&&Date.now()-page.updatedAt<6*3600_000&&page.revision===this.o.store.getMeta<{revision:string}>('serverVersion')?.revision)continue;
        try { await this.refreshPage(route,language,publicSignal); }
        catch{all=false;}
      }
      if(all)this.o.store.setMeta(`pagesAt:${language}`,Date.now());
      else if(!publicSignal.aborted)errors.push('Algunas páginas no se han actualizado. Se conserva su copia anterior.');
    }
    if(!publicSignal.aborted){this.pruneCache();await this.refreshImages(language,publicSignal);}
    if(signal.aborted)return;
    if(publicSignal.aborted)errors.push('La descarga pública continuará en la próxima sincronización. Se conserva la copia anterior.');
    if(!signal.aborted && errors.length===0) {
      this.state.lastSync=Date.now();this.o.store.setMeta('lastSync',this.state.lastSync);
    }
    this.state.lastError=errors.slice(0,2).join(' ');
  }
  async publicCatalog(language:Language,signal?:AbortSignal):Promise<void> {
    const items:Listing[]=[]; const ids=new Set<string>(); let complete=false;
    for(let page=1;page<=50;page++) {
      signal?.throwIfAborted();
      const json=await this.o.client.json(`/wp-json/uma/v1/listings?per_page=24&page=${page}&lang=${language}&mv_lang=${language}`,{signal});
      if(json?.success!==true||!Array.isArray(json.data?.items)||typeof json.data?.pagination?.has_next!=='boolean')throw new Error('No se ha podido validar el catálogo del servidor.');
      for(const row of json.data.items) {
        if(!Number.isSafeInteger(Number(row.id))||Number(row.id)<=0||row.status!=='publish')continue;
        let url;try{url=siteURL(row.url).href;}catch{continue;}
        const id=String(row.id);if(ids.has(id))continue;ids.add(id);
        const item:Listing={id,title:text(row.title),url,body:text(row.description),excerpt:text(row.excerpt),price:typeof row.price==='number'||typeof row.price==='string'?row.price:'',currency:text(row.currency),category:(Array.isArray(row.categories)?row.categories:[]).map((x:any)=>text(x.name)).join(', '),location:text(row.location?.city),country:text(row.location?.country),views:Number.isSafeInteger(row.views)&&row.views>=0?row.views:null,downloadedAt:Date.now(),language};
        const source=row.images?.[0]?.url;
        if(typeof source==='string') {
          try {
            const image=siteURL(source);
            if(image.pathname.startsWith('/wp-content/uploads/')) {
              item.image=image.href;
              item.localImage=this.cachedImage(image.href);
            }
          }catch{}
        }
        items.push(item);
      }
      if(!json.data.pagination.has_next){complete=true;break;}
    }
    // A partial or failed download must never erase the previously complete catalog.
    if(!complete)throw new Error('El catálogo supera el límite de esta descarga. Se conserva la copia anterior.');
    signal?.throwIfAborted();
    this.o.store.replaceCatalog(items,language);this.o.changed();
  }
  private imageFile(url:string):string {
    const parsed=siteURL(url);
    if(!parsed.pathname.startsWith('/wp-content/uploads/'))throw new Error('Imagen fuera del catálogo público.');
    return createHash('sha256').update(parsed.href).digest('hex')+'.img';
  }
  private cachedImage(url:string):string|undefined {
    try{const file=this.imageFile(url);if(fs.lstatSync(path.join(this.o.root,'cache',file)).isFile())return `uma://cache/${file}`;}catch{}
    return undefined;
  }
  private cacheFiles():{file:string;size:number;mtime:number}[] {
    const entries:{file:string;size:number;mtime:number}[]=[];
    for(const file of fs.readdirSync(path.join(this.o.root,'cache')))if(/^[a-f0-9]{64}\.img$/.test(file)) {
      try{const stat=fs.lstatSync(path.join(this.o.root,'cache',file));if(stat.isFile())entries.push({file,size:stat.size,mtime:stat.mtimeMs});}catch{}
    }
    return entries;
  }
  private imageURLs(language:Language):string[] {
    const urls=new Set<string>();
    const add=(url:unknown)=>{if(typeof url==='string')try{this.imageFile(url);urls.add(siteURL(url).href);}catch{}};
    for(const item of this.o.store.getCatalog(language))add(item.image);
    for(const route of this.publicRoutes()) {
      const page=this.o.store.getMeta<Page>(`page:${language}:${route}`);
      if(page?.html){const $=load(page.html);$('img[data-original]').slice(0,60).each((_,image)=>{add($(image).attr('data-original'));});}
    }
    return [...urls];
  }
  private pruneCache():void {
    const referenced=new Set<string>();
    const addLocal=(value:unknown)=>{if(typeof value==='string'&&/^uma:\/\/cache\/[a-f0-9]{64}\.img$/.test(value))referenced.add(value.slice('uma://cache/'.length));};
    for(const language of LANGUAGES) {
      for(const url of this.imageURLs(language))referenced.add(this.imageFile(url));
      for(const item of this.o.store.getCatalog(language))addLocal(item.localImage);
      for(const route of this.publicRoutes()) {
        const page=this.o.store.getMeta<Page>(`page:${language}:${route}`);
        if(page?.html){
          const $=load(page.html);
          $('img').each((_,image)=>{
            addLocal($(image).attr('data-local'));
            const source=$(image).attr('data-original');
            if(source)try{referenced.add(this.imageFile(source));}catch{}
          });
        }
      }
    }
    // Only our own regular cache files may be removed; never follow symlinks or
    // traverse an attachment directory. Other languages/pages retain their copy.
    for(const {file} of this.cacheFiles())if(!referenced.has(file))fs.rmSync(path.join(this.o.root,'cache',file),{force:true});
  }
  private async cacheImage(url:string,signal?:AbortSignal):Promise<string> {
    const file=this.imageFile(url);
    const dir=path.join(this.o.root,'cache');
    const target=path.join(dir,file),local=`uma://cache/${file}`;
    const entries=this.cacheFiles(),previous=entries.find(entry=>entry.file===file);
    if(previous&&Date.now()-previous.mtime<IMAGE_TTL)return local;
    try {
      signal?.throwIfAborted();
      const used=entries.reduce((sum,entry)=>sum+entry.size,0)+this.pages.bytesUsed(),limit=this.o.store.getSettings().maxCacheMb*1024*1024;
      if(used-(previous?.size||0)>=limit)throw new Error('Límite de descargas alcanzado.');
      const requestSignal=signal?AbortSignal.any([signal,AbortSignal.timeout(IMAGE_TIMEOUT)]):AbortSignal.timeout(IMAGE_TIMEOUT);
      const metaKey='imageValidator:'+file;
      const saved=previous?this.o.store.getMeta<{etag:string;modified:string}>(metaKey):null;
      const headers:Record<string,string>={};
      if(saved?.etag)headers['If-None-Match']=saved.etag;else if(saved?.modified)headers['If-Modified-Since']=saved.modified;
      const result=await this.o.client.request(url,{signal:requestSignal,headers},4_000_000);
      if(result.response.status===304&&previous){requestSignal.throwIfAborted();const now=new Date();fs.utimesSync(target,now,now);return local;}
      requestSignal.throwIfAborted();
      if(!/^image\/(jpeg|png|webp|gif|avif)(;|$)/i.test(result.response.headers.get('content-type')||''))throw new Error('Formato de imagen no permitido.');
      if(used-(previous?.size||0)+result.body.length>limit)throw new Error('Límite de descargas alcanzado.');
      atomicWrite(target,result.body);
      this.o.store.setMeta(metaKey,{etag:(result.response.headers.get('etag')||'').slice(0,500),modified:(result.response.headers.get('last-modified')||'').slice(0,100)});
      return local;
    }catch(error){if(previous&&!signal?.aborted)return local;throw error;}
  }
  private async refreshImages(language:Language,signal:AbortSignal):Promise<void> {
    if(!this.o.store.getSettings().downloadImages)return;
    const urls=this.imageURLs(language);if(!urls.length)return;
    const imagesSignal=AbortSignal.any([signal,AbortSignal.timeout(IMAGE_BUDGET)]);
    const start=this.imageCursor%urls.length;let requests=0;
    for(let offset=0;offset<urls.length;offset++) {
      if(imagesSignal.aborted||requests>=IMAGE_REQUESTS)break;
      const index=(start+offset)%urls.length,url=urls[index];this.imageCursor=(index+1)%urls.length;
      const file=path.join(this.o.root,'cache',this.imageFile(url));
      try{const stat=fs.lstatSync(file);if(stat.isFile()&&Date.now()-stat.mtimeMs<IMAGE_TTL)continue;}catch{}
      requests++;
      try{await this.cacheImage(url,imagesSignal);}catch{}
    }
    if(signal.aborted)return;
    const catalog=this.o.store.getCatalog(language);let changed=false;
    for(const item of catalog) {
      const local=typeof item.image==='string'?this.cachedImage(item.image):undefined;
      if(item.localImage!==local){if(local)item.localImage=local;else delete item.localImage;changed=true;}
    }
    // Retain source flags, content timestamps and all other listing data.
    if(changed){this.o.store.replaceCatalog(catalog,language);this.o.changed();}
  }
  getPage(route:string,language:Language):PublicPage|null {
    if(!Object.hasOwn(this.o.paths,route))return null;
    return this.pages.get(route,language);
  }
  private async refreshPage(route:string,language:Language,signal:AbortSignal):Promise<void> {
    if(!Object.hasOwn(this.o.paths,route))return;
    await this.pages.refresh(route,language,this.o.paths[route],{signal,downloadImages:this.o.store.getSettings().downloadImages,revision:this.o.store.getMeta<{revision:string}>('serverVersion')?.revision});
    this.o.changed();
  }
  async sendPending(auth:Authentication,signal:AbortSignal):Promise<void> {
    const owner=String(auth.profile.id);
    for(const draft of this.o.store.getDrafts(owner)) {
      if(!PENDING_STATES.includes(draft.state)||draft.nextRetryAt>Date.now())continue;
      if(signal.aborted||!this.current(owner))return;
      try {
        const receipt=await this.o.client.api<Receipt>(`submissions/${draft.id}`,auth.token,{signal});
        if(signal.aborted||!this.current(owner))return;
        // The user may withdraw an unattempted queue item while GET is in flight.
        const latest=this.o.store.getDraft(owner,draft.id);
        if(!latest||!PENDING_STATES.includes(latest.state))continue;
        if(receipt.state==='received'||receipt.state==='rejected'||receipt.state==='processing') {
          this.receipt(owner,latest,receipt); continue;
        }
        if(receipt.state!=='unseen')throw new Error('El servidor no confirmó el estado del envío.');
        if(latest.state==='auth_required')this.o.store.setDraftState(owner,draft.id,'queued',{nextRetryAt:0});
        const claimed=this.o.store.claimDraft(owner,draft.id); this.o.changed();
        const form=new FormData();
        for(const [key,value] of Object.entries(claimed.fields))form.append(key,value);
        let featured=false;
        for(const file of claimed.attachments) {
          if(!file.path)throw new Error('No se encuentra un archivo adjunto.');
          const bytes=this.o.vault.read(file.path);
          const field=file.mime.startsWith('video/')?'videos[]':!featured?'featured_image':'gallery[]';
          if(file.mime.startsWith('image/'))featured=true;
          form.append(field,new Blob([new Uint8Array(bytes)],{type:file.mime}),file.name);
        }
        if(signal.aborted||!this.current(owner))return;
        const result=await this.o.client.api<Receipt>(`submissions/${draft.id}`,auth.token,{method:'POST',body:form,signal});
        this.receipt(owner,claimed,result);
      }catch(error) {
        const now=this.o.store.getDraft(owner,draft.id);
        if(!now||!PENDING_STATES.includes(now.state))continue;
        if(error instanceof HTTPError&&[401,403].includes(error.status))throw error;
        if(error instanceof HTTPError&&error.status===409) {
          this.o.store.setDraftState(owner,draft.id,'conflict',{lastError:message(error),nextRetryAt:0});this.o.changed();continue;
        }
        if(error instanceof HTTPError&&[400,413,415,422].includes(error.status)) {
          this.o.store.setDraftState(owner,draft.id,'rejected',{lastError:message(error),nextRetryAt:0});this.o.changed();continue;
        }
        const wait=Math.min(30*60_000,15_000*2**Math.min(now.attempts,7));
        this.o.store.setDraftState(owner,draft.id,'queued',{lastError:signal.aborted?'Envío interrumpido. Se consultará el recibo antes de reintentarlo.':message(error),nextRetryAt:Date.now()+wait});
      }
      this.o.changed();
    }
  }
  private receipt(owner:string,draft:Draft,receipt:Receipt):void {
    if(receipt.state==='received'&&Number(receipt.post_id)>0) {
      this.o.store.setDraftState(owner,draft.id,'received',{receipt,lastError:'',nextRetryAt:0});
      const notice:Notice={id:`local:${draft.id}`,title:'Anuncio recibido por WordPress',body:receipt.post_status==='publish'?'El servidor confirma que el anuncio está publicado.':'El anuncio se ha recibido. Consulta su estado de revisión en tu cuenta.',time:Date.now(),read:false};
      this.o.store.upsertNotices(owner,[notice]);if(this.current(owner))this.o.notify(notice,owner);
    } else if(receipt.state==='rejected') {
      this.o.store.setDraftState(owner,draft.id,'rejected',{receipt,lastError:receipt.message||'El servidor necesita que revises este anuncio.'});
    } else if(receipt.state==='processing') {
      this.o.store.setDraftState(owner,draft.id,'queued',{receipt,lastError:'WordPress está procesando este envío. Se consultará su confirmación.',nextRetryAt:Date.now()+60_000});
    } else throw new Error('Respuesta de envío incompleta; se consultará el recibo al reintentar.');
    this.o.changed();
  }
  private async notices(auth:Authentication,signal:AbortSignal):Promise<void> {
    const owner=String(auth.profile.id);let after=this.o.store.getMeta<string>(`noticeCursor:${owner}`)||'0';
    for(let page=0;page<10;page++) {
      const feed=await this.o.client.api<any>(`notices?after=${encodeURIComponent(after)}&limit=50`,auth.token,{signal});
      if(!Array.isArray(feed.items))throw new Error('El historial de notificaciones no es válido.');
      const known=new Set(this.o.store.getNotices(owner).map(n=>n.id));
      const notices:Notice[]=feed.items.map((n:any)=>({id:String(n.id),title:text(n.title),body:text(n.body),url:typeof n.url==='string'?n.url:undefined,time:Number(n.time)>10_000_000_000?Number(n.time):Number(n.time)*1000,read:!!n.read}));
      this.o.store.upsertNotices(owner,notices);
      if(this.current(owner))for(const notice of notices)if(!notice.read&&!known.has(notice.id))this.o.notify(notice,owner);
      const next=String(feed.next_cursor??feed.next??after);this.o.store.setMeta(`noticeCursor:${owner}`,next);
      if(!feed.has_more||next===after)break;after=next;
    }
    const remote=this.o.store.getNotices(owner).filter(n=>!n.id.startsWith('local:'));
    const acknowledged=new Set(this.o.store.getMeta<string[]>(`noticeAck:${owner}`)||[]);
    for(let i=0;i<remote.length;i+=160) {
      if(signal.aborted||!this.current(owner))return;
      const batch=remote.slice(i,i+160);
      const pending=batch.filter(n=>n.read&&!acknowledged.has(n.id)).map(n=>n.id);
      const result=await this.o.client.api<any>('notice-reads',auth.token,{method:'POST',body:{ids:pending,query:batch.map(n=>n.id)},signal});
      if(Number(result.user_id)!==auth.profile.id||!Array.isArray(result.read))throw new Error('La confirmación de lecturas no corresponde a esta cuenta.');
      for(const id of result.read.map(String))if(batch.some(n=>n.id===id)){acknowledged.add(id);this.o.store.markNoticeRead(owner,id);}
      this.o.store.setMeta(`noticeAck:${owner}`,[...acknowledged].slice(-10000));
    }
  }
}
