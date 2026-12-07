import { randomUUID, createHash } from 'node:crypto';
import { ImapFlow } from 'imapflow';
import nodemailer from 'nodemailer';
import { simpleParser } from 'mailparser';
import type { Store } from './store';

export const MAX_ATTACHMENT=5*1024*1024;
const MAX_SOURCE=8*1024*1024;
const providers={gmail:{imap:'imap.gmail.com',smtp:'smtp.gmail.com'},hostinger:{imap:'imap.hostinger.com',smtp:'smtp.hostinger.com'}};
type Connection={provider:keyof typeof providers; address:string; password:string};
type FileRef={id:string;name:string;size:number};
type Fields={to:string;subject:string;body:string};
type FolderCursor={validity:string;newest:number;oldest:number;historyDone:boolean};
type Status='draft'|'queued'|'sending'|'sent'|'inbox'|'review';
type Letter=Fields&{id:string;status:Status;at:number;from:string;files:FileRef[];note?:string;messageId?:string;remoteKey?:string};
const addressPattern=/^[^\s<>,;@\x00-\x1f]+@[^\s<>,;@\x00-\x1f]+\.[^\s<>,;@\x00-\x1f]+$/;
function bounded(value:unknown,max:number) {
  if(typeof value!=='string'||value.includes('\0')||value.length>max)throw new Error('Campo de correo no válido o demasiado largo.');
  return value;
}
function mailboxArea(address:string){return 'letters:'+createHash('sha256').update(address).digest('hex');}
export class Mailbox {
  private busy=new Map<string,Promise<void>>();
  constructor(private store:Store){}
  private config(owner:string){return this.store.workspaceGet<Connection>(owner,'mail','connection');}
  private area(owner:string){return mailboxArea(this.config(owner)?.address||'');}
  private letters(owner:string,area:string){return this.store.workspaceList<Letter>(owner,area);}
  private write(owner:string,area:string,letter:Letter){this.store.workspacePut(owner,area,letter.id,letter);}
  private get(owner:string,id:string) {
    const m=this.store.workspaceGet<Letter>(owner,this.area(owner),id);
    if(!m)throw new Error('Este mensaje ya no está disponible.');
    return m;
  }
  list(owner:string) {
    const c=this.config(owner),area=this.area(owner);
    if(!this.busy.has(owner))this.recover(owner,area);
    return {address:c?.address||'',provider:c?.provider||'gmail',connected:!!c?.password,
      syncing:this.busy.has(owner),error:this.store.workspaceGet<string>(owner,area+':sync','error')||'',
      messages:this.letters(owner,area).sort((a,b)=>b.at-a.at).map(({body,...m})=>({...m,preview:body.slice(0,110)}))};
  }
  read(owner:string,id:string){return this.get(owner,id);}
  configure(owner:string,input:Record<string,unknown>) {
    if(this.busy.has(owner))throw new Error('Espera a que termine la sincronización de correo.');
    if(input.provider!=='gmail'&&input.provider!=='hostinger')throw new Error('Proveedor no disponible.');
    const address=bounded(input.address,254).trim().toLowerCase();
    if(!addressPattern.test(address))throw new Error('Escribe una dirección de correo válida.');
    const password=bounded(input.password,512);
    if(!password.trim())throw new Error('Introduce la credencial de correo.');
    const old=this.config(owner);
    if(old?.address&&old.address!==address&&this.letters(owner,this.area(owner)).some(m=>m.status==='queued'||m.status==='review'))throw new Error('Revisa primero los mensajes pendientes del buzón actual.');
    // Unassigned drafts follow the first configured mailbox; copies are idempotent by UUID.
    if(!old?.address){
      const original=this.area(owner),destination=mailboxArea(address);
      this.store.moveWorkspaceRecords(owner,original,destination);
    }
    this.store.workspacePut(owner,'mail','connection',{address,provider:input.provider,password:input.provider==='gmail'?password.replace(/ /g,''):password});
  }
  disconnect(owner:string){
    if(this.busy.has(owner))throw new Error('Espera a que termine la sincronización.');
    const c=this.config(owner);if(c)this.store.workspacePut(owner,'mail','connection',{...c,password:''});
  }
  save(owner:string,input:Record<string,unknown>,queue:boolean):Letter {
    const prior=input.id?this.get(owner,String(input.id)):null;
    if(prior&&prior.status!=='draft')throw new Error('Sólo se puede editar un borrador.');
    const to=bounded(input.to,3000),subject=bounded(input.subject,500),body=bounded(input.body,100000);
    if(/[\r\n]/.test(to+subject))throw new Error('Dirección o asunto no válido.');
    const address=this.config(owner)?.address||'';
    if(queue){
      const recipients=to.split(/[;,]/).map(s=>s.trim());
      if(!address||recipients.length>25||!recipients.every(x=>addressPattern.test(x))||!body.trim())throw new Error('Configura el buzón, comprueba los destinatarios y escribe un mensaje antes de enviarlo.');
    }
    const m:Letter={id:prior?.id||randomUUID(),from:address,to,subject,body,at:Date.now(),files:prior?.files||[],status:queue?'queued':'draft'};
    this.write(owner,this.area(owner),m);return m;
  }
  cancel(owner:string,id:string){
    const m=this.get(owner,id);
    if(!['queued','review'].includes(m.status))throw new Error('La entrega ya está en curso o ha terminado.');
    this.write(owner,this.area(owner),{...m,status:'draft',note:''});
  }
  remove(owner:string,id:string){
    const m=this.get(owner,id);if(m.status!=='draft')throw new Error('Sólo se pueden eliminar borradores.');
    this.store.workspaceRemove(owner,this.area(owner),id);
    for(const f of m.files)this.store.workspaceRemove(owner,'mail-files',f.id);
  }
  attach(owner:string,id:string,name:string,bytes:Buffer){
    const m=this.get(owner,id);
    if(m.status!=='draft'||bytes.length+m.files.reduce((n,f)=>n+f.size,0)>MAX_ATTACHMENT||m.files.length>=10)throw new Error('Los adjuntos de un borrador pueden sumar hasta 5 MB y 10 archivos.');
    const file={id:randomUUID(),name:name.slice(0,160),size:bytes.length};
    this.store.workspacePut(owner,'mail-files',file.id,bytes.toString('base64'));
    this.write(owner,this.area(owner),{...m,files:[...m.files,file]});
  }
  file(owner:string,id:string,fileId:string){
    const f=this.get(owner,id).files.find(f=>f.id===fileId);
    if(!f)throw new Error('Adjunto no disponible.');
    const data=this.store.workspaceGet<string>(owner,'mail-files',f.id);
    if(data===null)throw new Error('Adjunto no disponible.');
    return {name:f.name,bytes:Buffer.from(data,'base64')};
  }
  sync(owner:string,signal:AbortSignal){
    const existing=this.busy.get(owner);if(existing)return existing;
    const c=this.config(owner);if(!c?.password||signal.aborted)return Promise.resolve();
    const area=this.area(owner);
    const task=this.exchange(owner,area,c,signal).then(()=>this.store.workspacePut(owner,area+':sync','error','')).catch(()=>{
      this.store.workspacePut(owner,area+':sync','error','Correo pendiente de sincronización. Comprueba la conexión y la credencial del buzón.');
    }).finally(()=>this.busy.delete(owner));
    this.busy.set(owner,task);return task;
  }
  private recover(owner:string,area:string){
    for(const m of this.letters(owner,area).filter(m=>m.status==='sending')){
      this.write(owner,area,{...m,status:'review',note:'La entrega se interrumpió. Comprueba Enviados en tu proveedor antes de repetirla.'});
    }
  }
  private async exchange(owner:string,area:string,c:Connection,signal:AbortSignal){
    const server=providers[c.provider],auth={user:c.address,pass:c.password};
    this.recover(owner,area);
    const records=this.letters(owner,area);
    for(const pending of records.filter(m=>m.status==='queued')){
      signal.throwIfAborted();
      const m=this.store.workspaceGet<Letter>(owner,area,pending.id);if(m?.status!=='queued')continue;
      const smtp=nodemailer.createTransport({host:server.smtp,port:465,secure:true,auth,connectionTimeout:12000,greetingTimeout:12000,socketTimeout:20000,disableFileAccess:true,disableUrlAccess:true});
      const close=()=>smtp.close();signal.addEventListener('abort',close,{once:true});
      try{
        const attachments=m.files.map(f=>({filename:f.name,content:this.file(owner,m.id,f.id).bytes}));
        const messageId='<'+m.id+'@'+c.address.split('@')[1]+'>';
        this.write(owner,area,{...m,status:'sending',messageId});
        const info=await smtp.sendMail({from:c.address,to:m.to.split(/[;,]/).map(v=>v.trim()),subject:m.subject,text:m.body,attachments,messageId});
        this.write(owner,area,{...m,status:'sent',at:Date.now(),messageId:info.messageId,note:info.rejected.length?'Algún destinatario fue rechazado: '+info.rejected.join(', '):''});
      }catch(error){
        const e=error as {code?:string;command?:string;responseCode?:number};
        const preData=['CONN','AUTH','MAIL FROM','RCPT TO'].some(k=>e.command?.startsWith(k))||['EAUTH','EDNS','ECONNECTION'].includes(e.code||'');
        const permanent=Number(e.responseCode)>=500;
        const retry=!permanent&&(preData||(Number(e.responseCode)>=400&&Number(e.responseCode)<500));
        this.write(owner,area,{...m,messageId:'<'+m.id+'@'+c.address.split('@')[1]+'>',status:retry?'queued':'review',note:permanent?'El servidor rechazó el mensaje. Revisa la cuenta o los destinatarios.':retry?'Pendiente. Comprueba el buzón y los destinatarios.':'Entrega sin confirmación. Comprueba Enviados en tu proveedor antes de repetirla.'});
        break;
      }finally{signal.removeEventListener('abort',close);smtp.close();}
    }
    const imap=new ImapFlow({host:server.imap,port:993,secure:true,auth,logger:false,disableAutoIdle:true,connectionTimeout:12000,greetingTimeout:12000,socketTimeout:20000});
    imap.on('error',()=>{});const abort=()=>imap.close();signal.addEventListener('abort',abort,{once:true});
    try{
      signal.throwIfAborted();await imap.connect();
      const folders=await imap.list(), sent=folders.find(f=>f.specialUse==='\\Sent');
      const sentIds=new Map(this.letters(owner,area).filter(m=>m.status!=='inbox'&&m.messageId).map(m=>[m.messageId,m]));
      for(const folder of [{path:'INBOX',status:'inbox' as const},...(sent?[{path:sent.path,status:'sent' as const}]:[])]){
        signal.throwIfAborted();const box=await imap.mailboxOpen(folder.path,{readOnly:true});
        if(!box.exists)continue;
        const validity=String(box.uidValidity),key='cursor:'+folder.status;
        const previous=this.store.workspaceGet<FolderCursor>(owner,area+':sync',key);
        const cursor=previous?.validity===validity?previous:null;
        const query={uid:true,envelope:true,size:true};
        let rows,historyDone=cursor?.historyDone||false;
        if(!cursor){
          rows=await imap.fetchAll(Math.max(1,box.exists-49)+':'+box.exists,query);
          historyDone=box.exists<=50;
        }else{
          const last=Number(box.uidNext)-1;
          const newer=last>cursor.newest?await imap.search({uid:(cursor.newest+1)+':'+last},{uid:true}):[];
          const older=!historyDone&&cursor.oldest>1?await imap.search({uid:'1:'+(cursor.oldest-1)},{uid:true}):[];
          if(!Array.isArray(newer)||!Array.isArray(older))throw new Error('Búsqueda de correo incompleta.');
          newer.sort((a,b)=>a-b);older.sort((a,b)=>b-a);
          const ids=[...newer.slice(0,50),...older.slice(0,50)];
          historyDone=older.length<=50;
          rows=ids.length?await imap.fetchAll(ids,query,{uid:true}):[];
        }
        for(const row of rows){
          signal.throwIfAborted();
          const id=folder.status+'-'+validity+'-'+row.uid;
          if(this.store.workspaceGet(owner,area,id))continue;
          const known=folder.status==='sent'&&row.envelope?.messageId?sentIds.get(row.envelope.messageId):null;
          if(known){if(known.status==='review'||known.status==='sending')this.write(owner,area,{...known,status:'sent',note:''});continue;}
          const envelope=row.envelope;
          const m:Letter={id,from:envelope?.from?.map(a=>a.address||'').join(', ')||'',to:envelope?.to?.map(a=>a.address||'').join(', ')||'',subject:envelope?.subject||'',body:'',at:new Date(envelope?.date||0).getTime()||Date.now(),status:folder.status,files:[],messageId:envelope?.messageId};
          if(row.size!=null&&row.size<=MAX_SOURCE){
            const raw=await imap.fetchOne(row.uid,{source:{start:0,maxLength:MAX_SOURCE}},{uid:true});
            if(!raw||!raw.source)continue;
            const parsed=await simpleParser(raw.source,{skipImageLinks:true,skipTextLinks:true});
            m.body=(parsed.text||'').slice(0,100000);
            let size=0;for(const part of parsed.attachments){
              size+=part.size;if(size>MAX_ATTACHMENT||m.files.length>=10){m.note='Hay adjuntos adicionales en el buzón de origen.';break;}
              const f={id:randomUUID(),name:(part.filename||'adjunto').slice(0,160),size:part.size};
              this.store.workspacePut(owner,'mail-files',f.id,part.content.toString('base64'));m.files.push(f);
            }
          }else m.note='Mensaje de más de 8 MB. Se ha guardado la cabecera.';
          this.write(owner,area,m);
        }
        if(cursor||rows.length){
          const uids=rows.map(r=>r.uid);
          const oldest=Math.min(cursor?.oldest??Infinity,...uids);
          const newest=Math.max(cursor?.newest??0,...uids);
          this.store.workspacePut(owner,area+':sync',key,{validity,newest,oldest,historyDone});
        }
      }
    }finally{signal.removeEventListener('abort',abort);imap.close();}
  }
}
