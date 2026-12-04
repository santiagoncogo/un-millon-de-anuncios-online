import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { load } from 'cheerio';
import { Store } from './store';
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
}
type Page = { html: string; updatedAt: number; language: Language };
const PUBLIC_ROUTES=['home','plans','directories','community','transport','jobs','categories','contact','privacy','terms'];
const text = (value:unknown) => typeof value==='string' ? load(`<span>${value}</span>`).text().slice(0,100000) : '';

export class SyncEngine {
  readonly state: ConnectionState;
  private running: Promise<void> | null = null;
  private aborter: AbortController | null = null;
  constructor(private readonly o: SyncOptions) {
    fs.mkdirSync(path.join(o.root,'cache'),{recursive:true,mode:0o700});
    this.state={online:false,syncing:false,lastSync:o.store.getMeta<number>('lastSync')||0,lastError:'',bridgeAvailable:false};
  }
  cancel():void { this.aborter?.abort(); }
  async idle():Promise<void> { if(this.running)await this.running; }
  run(force=false): Promise<void> {
    if(this.running)return this.running;
    this.aborter=new AbortController();
    this.running=this.perform(force,this.aborter.signal).finally(()=>{this.running=null;this.state.syncing=false;this.o.changed();});
    return this.running;
  }
  private current(owner:string):boolean {
    const auth=this.o.auth();
    return !!auth && String(auth.profile.id)===owner && auth.expiresAt>Date.now();
  }
  private async perform(force:boolean, signal:AbortSignal):Promise<void> {
    this.state.syncing=true; this.state.lastError=''; this.o.changed();
    const errors:string[]=[];
    try {
      const version=await this.o.client.json('/wp-json/uma-offline/v1/version',{signal});
      if(!version || typeof version.revision!=='string')throw new Error('El servidor no devolvió una revisión válida.');
      this.state.online=true;
      this.o.store.setMeta('serverVersion',{theme:String(version.theme||''),revision:String(version.revision),checkedAt:Date.now()});
    } catch(error) {
      this.state.online=false;
      this.state.lastError=signal.aborted?'Sincronización interrumpida; los cambios se conservan.':message(error);
      return;
    }
    const language=this.o.store.getSettings().language;
    const publicAt=this.o.store.getMeta<number>(`publicAt:${language}`)||0;
    if(force || Date.now()-publicAt>5*60_000) {
      try { await this.publicCatalog(language,signal); this.o.store.setMeta(`publicAt:${language}`,Date.now()); }
      catch(error){errors.push(message(error));}
    }
    if(signal.aborted)return;
    const auth=this.o.auth();
    if(auth && auth.expiresAt>Date.now()) {
      const owner=String(auth.profile.id);
      try {
        const profile=await this.o.client.api<Profile>('account',auth.token,{signal});
        if(profile.id!==auth.profile.id)throw new Error('La respuesta pertenece a otra cuenta.');
        if(!this.current(owner)||signal.aborted)return;
        this.o.store.setProfile(profile); this.state.bridgeAvailable=true;
        try{const capabilities=await this.o.client.api<any>('status','',{signal});if(Number(capabilities.max_file_bytes)>0)this.o.store.setMeta('uploadLimits',{max_file_bytes:Number(capabilities.max_file_bytes),max_total_bytes:Number(capabilities.max_total_bytes)||100*1024*1024});}catch{}
        this.o.store.recoverInterrupted(owner);
        await this.sendPending(auth,signal);
        if(!this.current(owner)||signal.aborted)return;
        await this.notices(auth,signal);
      } catch(error) {
        if(error instanceof HTTPError && [401,403].includes(error.status)) {
          for(const draft of this.o.store.getDrafts(owner))if(['queued','sending','auth_required'].includes(draft.state)) {
            this.o.store.setDraftState(owner,draft.id,'auth_required',{lastError:'Vuelve a iniciar sesión para continuar el envío.'});
          }
          errors.push('La sesión necesita renovarse. Tus borradores siguen guardados.');
        } else {
          if(error instanceof HTTPError&&[404,503].includes(error.status))this.state.bridgeAvailable=false;
          errors.push(message(error));
        }
      }
    }
    const pagesAt=this.o.store.getMeta<number>(`pagesAt:${language}`)||0;
    if((force||Date.now()-pagesAt>6*3600_000)&&!signal.aborted) {
      let all=true;
      for(const route of PUBLIC_ROUTES) {
        if(signal.aborted)return;
        try { await this.refreshPage(route,language,signal); }
        catch{all=false;}
      }
      if(all)this.o.store.setMeta(`pagesAt:${language}`,Date.now());
    }
    if(!signal.aborted && errors.length===0) {
      this.state.lastSync=Date.now();this.o.store.setMeta('lastSync',this.state.lastSync);
    }
    this.state.lastError=errors.slice(0,2).join(' ');
  }
  async publicCatalog(language:Language,signal?:AbortSignal):Promise<void> {
    const items:Listing[]=[]; const ids=new Set<string>(); let complete=false;
    for(let page=1;page<=50;page++) {
      const json=await this.o.client.json(`/wp-json/uma/v1/listings?per_page=24&page=${page}&lang=${language}&mv_lang=${language}`,{signal});
      if(json?.success!==true||!Array.isArray(json.data?.items)||typeof json.data?.pagination?.has_next!=='boolean')throw new Error('No se ha podido validar el catálogo del servidor.');
      for(const row of json.data.items) {
        if(!Number.isSafeInteger(Number(row.id))||Number(row.id)<=0||row.status!=='publish')continue;
        let url;try{url=siteURL(row.url).href;}catch{continue;}
        const id=String(row.id);if(ids.has(id))continue;ids.add(id);
        const item:Listing={id,title:text(row.title),url,body:text(row.description),excerpt:text(row.excerpt),price:typeof row.price==='number'||typeof row.price==='string'?row.price:'',currency:text(row.currency),category:(row.categories||[]).map((x:any)=>text(x.name)).join(', '),location:text(row.location?.city),downloadedAt:Date.now(),language};
        const source=row.images?.[0]?.url;
        if(typeof source==='string') {
          try {
            const image=siteURL(source);
            if(image.pathname.startsWith('/wp-content/uploads/')) {
              item.image=image.href;
              if(this.o.store.getSettings().downloadImages)try{item.localImage=await this.cacheImage(image.href,signal);}catch{}
            }
          }catch{}
        }
        items.push(item);
      }
      if(!json.data.pagination.has_next){complete=true;break;}
    }
    // A partial or failed download must never erase the previously complete catalog.
    if(!complete)throw new Error('El catálogo supera el límite de esta descarga. Se conserva la copia anterior.');
    this.o.store.replaceCatalog(items,language);this.o.changed();
  }
  private async cacheImage(url:string,signal?:AbortSignal):Promise<string> {
    const hash=createHash('sha256').update(url).digest('hex');
    const dir=path.join(this.o.root,'cache');
    const target=path.join(dir,hash+'.img');
    if(fs.existsSync(target))return `uma://cache/${hash}.img`;
    const used=fs.readdirSync(dir).reduce((n,f)=>{try{return n+fs.statSync(path.join(dir,f)).size;}catch{return n;}},0);
    if(used>=this.o.store.getSettings().maxCacheMb*1024*1024)throw new Error('Límite de descargas alcanzado.');
    const result=await this.o.client.request(url,{signal},4_000_000);
    if(!/^image\/(jpeg|png|webp|gif|avif)(;|$)/i.test(result.response.headers.get('content-type')||''))throw new Error('Formato de imagen no permitido.');
    if(used+result.body.length>this.o.store.getSettings().maxCacheMb*1024*1024)throw new Error('Límite de descargas alcanzado.');
    atomicWrite(target,result.body);
    return `uma://cache/${hash}.img`;
  }
  getPage(route:string,language:Language):Page|null {
    if(!PUBLIC_ROUTES.includes(route)&&!/^sector-[a-z0-9-]{1,48}$/.test(route))return null;
    return this.o.store.getMeta<Page>(`page:${language}:${route}`);
  }
  private async refreshPage(route:string,language:Language,signal:AbortSignal):Promise<void> {
    const official=this.o.paths[route];if(!official)return;
    const url=siteURL(official);url.searchParams.set('mv_lang',language);
    const {body,response}=await this.o.client.request(url.href,{signal},6_000_000);
    if(!(response.headers.get('content-type')||'').includes('text/html'))throw new Error('Página no válida.');
    const $=load(body.toString('utf8'));
    if($('body.logged-in, #wpadminbar').length)throw new Error('Los documentos privados no pueden guardarse en el catálogo público.');
    const main=$('main#main, main, #primary').first();if(!main.length)throw new Error('Sección no disponible.');
    main.find('script, style, iframe, object, embed, template, meta, link, form, input, textarea, select, .uma519-desktop').remove();
    main.find('*').each((_,el)=>{
      if(!('attribs' in el))return;
      for(const key of Object.keys(el.attribs))if(/^on/i.test(key)||['style','srcset','src','href','action','formaction','srcdoc','data-src'].includes(key)) {
        if(el.tagName==='a'&&key==='href'){
          const original=el.attribs[key];$(el).removeAttr('href');
          try{const link=new URL(original,SITE);if(link.protocol==='https:')$(el).attr('data-link',link.href).attr('href','#');}catch{}
        }
        if(el.tagName==='img'&&(key==='src'||key==='data-src')){
          try{$(el).attr('data-original',siteURL(el.attribs[key]).href);}catch{}
        }
        if(!(el.tagName==='a'&&key==='href'))$(el).removeAttr(key);
      }
    });
    // New snapshots include only local image URLs. The renderer sanitizes this HTML again.
    const pictures=main.find('img[data-original]').toArray().slice(0,60);
    for(const picture of pictures) {
      const url=$(picture).attr('data-original')!;
      if(this.o.store.getSettings().downloadImages&&siteURL(url).pathname.startsWith('/wp-content/uploads/'))try{$(picture).attr('data-local',await this.cacheImage(url,signal));}catch{}
    }
    const html=$.html(main);
    if(html.length>800_000)throw new Error('Sección demasiado grande.');
    this.o.store.setMeta(`page:${language}:${route}`,{html,updatedAt:Date.now(),language});
  }
  async sendPending(auth:Authentication,signal:AbortSignal):Promise<void> {
    const owner=String(auth.profile.id);
    for(const draft of this.o.store.getDrafts(owner)) {
      if(!['queued','sending','auth_required'].includes(draft.state)||draft.nextRetryAt>Date.now())continue;
      if(signal.aborted||!this.current(owner))return;
      try {
        const receipt=await this.o.client.api<Receipt>(`submissions/${draft.id}`,auth.token,{signal});
        if(signal.aborted||!this.current(owner))return;
        if(receipt.state==='received'||receipt.state==='rejected'||receipt.state==='processing') {
          this.receipt(owner,draft,receipt); continue;
        }
        if(receipt.state!=='unseen')throw new Error('El servidor no confirmó el estado del envío.');
        if(draft.state==='auth_required')this.o.store.setDraftState(owner,draft.id,'queued',{nextRetryAt:0});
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
        if(error instanceof HTTPError&&[401,403].includes(error.status))throw error;
        if(error instanceof HTTPError&&error.status===409) {
          this.o.store.setDraftState(owner,draft.id,'conflict',{lastError:message(error),nextRetryAt:0});this.o.changed();continue;
        }
        if(error instanceof HTTPError&&[400,413,415,422].includes(error.status)) {
          this.o.store.setDraftState(owner,draft.id,'rejected',{lastError:message(error),nextRetryAt:0});this.o.changed();continue;
        }
        const now=this.o.store.getDraft(owner,draft.id)!;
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
