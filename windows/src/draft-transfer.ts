import { createHash, randomUUID } from 'node:crypto';
import { deflateRawSync, inflateRawSync } from 'node:zlib';
import { mkdirSync, realpathSync, statSync, unlinkSync } from 'node:fs';
import { isAbsolute, join, relative, sep } from 'node:path';
import type { Attachment, Draft } from './shared';
import { Store } from './store';
import { Vault } from './vault';

/** Wire format used by Android 1.4.2 DraftArchive.java and AccountStore.java. */
export const DRAFT_ARCHIVE_LIMITS = Object.freeze({ manifest: 262144, files: 12, media: 25000000, total: 100000000, archive: 101000000 });
const UUID = /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/;
const MEDIA_PATH = /^media\/[1-9][0-9]?-[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}\.[A-Za-z0-9]{1,10}$/;
const FORM = ['title','content','excerpt','category_id','subcategory_id','mv_condition','mv_price','mv_currency','mv_is_offer','mv_original_price','mv_offer_price','mv_country','mv_city','mv_address','mv_google_maps_url','mv_phone','mv_whatsapp','mv_email','needs_flyer','flyer_details','mv_tags','_uma_whatsapp','_uma_whatsapp_group','_uma_whatsapp_channel','_uma_facebook','_uma_instagram','_uma_tiktok','_uma_links_public','mv_accept_responsibility'];
const SUMMARY = ['category','subcategory','title','description','price','currency','condition','location','phone','whatsapp','extras','plan'];
const MAPPED: Record<string,string> = { content:'description',category_id:'category',subcategory_id:'subcategory',mv_city:'location',mv_price:'price',mv_currency:'currency',mv_condition:'condition',mv_phone:'phone',mv_whatsapp:'whatsapp' };
const EXTENSIONS: Record<string,string> = { 'image/jpeg':'jpg','image/png':'png','image/gif':'gif','image/webp':'webp','image/avif':'avif','video/mp4':'mp4','video/webm':'webm' };
const ANDROID_ONLY = new Set(['image/heic','image/heif','video/quicktime','video/3gpp']);
const digest = (data: Buffer) => createHash('sha256').update(data).digest('hex');
export class DraftArchiveError extends Error {
  constructor(public readonly code: string, message: string) { super(message); this.name = 'DraftArchiveError'; }
}
function bad(message = 'El archivo no es una copia UMA-Draft válida.'): never { throw new DraftArchiveError('INVALID_DRAFT_ARCHIVE', message); }
function record(value: unknown): Record<string,unknown> { if (!value || typeof value !== 'object' || Array.isArray(value)) bad(); return value as Record<string,unknown>; }
function cleanGroup(input: Record<string,unknown>, keys: string[]): Record<string,string> {
  const result: Record<string,string> = Object.create(null); let total = 0;
  for (const key of keys) {
    if (!Object.hasOwn(input,key) || input[key] === null) continue;
    const value = input[key];
    if (typeof value !== 'string' || value.includes('\0')) bad('Un campo del borrador no es válido.');
    const bytes = Buffer.byteLength(value);
    if (bytes > 48000 || (total += bytes) > 64000) bad('El contenido del borrador supera el límite compatible con Android.');
    result[key] = key === 'mv_accept_responsibility' ? '' : value;
  }
  return result;
}
function contentOnly(source: Record<string,unknown>): { fields: Record<string,string>; summary: Record<string,string>; form: Record<string,string> } {
  const summary = cleanGroup(source,SUMMARY);
  const form = cleanGroup(source.formFields == null ? {} : record(source.formFields),FORM);
  // Match Android's limit on the entire editor payload, including its duplicate summary fields.
  const editor: Record<string,unknown> = { ...summary, id:'00000000-0000-0000-0000-000000000000' };
  const editorFields: Record<string,string> = Object.create(null);
  for (const name of FORM) { const mapped=MAPPED[name]||name; const value=Object.hasOwn(form,name)?form[name]:(summary[mapped]||''); editorFields[name]=value; editor[mapped]=value; }
  editor.formFields=editorFields;
  if (Buffer.byteLength(JSON.stringify(editor)) > 64000) bad('El contenido del borrador supera el límite compatible con Android.');
  const fields: Record<string,string> = { ...editorFields };
  for (const key of ['extras','plan']) if (Object.hasOwn(summary,key)) fields[key]=summary[key];
  fields.mv_accept_responsibility='';
  return { fields,summary,form };
}
function checkDepth(text: string): void {
  let depth=0,inString=false,escape=false;
  for (const c of text) {
    if (inString) { if (escape) escape=false; else if (c==='\\') escape=true; else if (c==='"') inString=false; }
    else if (c==='"') inString=true; else if (c==='{'||c==='[') { if (++depth>16) bad(); } else if (c==='}'||c===']') { if (--depth<0) bad(); }
  }
  if (inString||depth!==0) bad();
}
const crcTable = Array.from({length:256},(_,i)=>{let n=i;for(let k=0;k<8;k++)n=(n&1)?(0xedb88320^(n>>>1)):(n>>>1);return n>>>0;});
function crc32(bytes: Buffer): number { let crc=0xffffffff;for(const b of bytes)crc=crcTable[(crc^b)&255]^(crc>>>8);return (crc^0xffffffff)>>>0; }
interface ZipEntry { name:string; flags:number; method:number; crc:number; packed:number; size:number; offset:number; data:Buffer }
function readZip(data: Buffer): ZipEntry[] {
  if (!Buffer.isBuffer(data)||data.length<22||data.length>DRAFT_ARCHIVE_LIMITS.archive) bad('El ZIP está vacío o supera los 101 MB.');
  const end=data.length-22;
  if (data.readUInt32LE(end)!==0x06054b50||data.readUInt16LE(end+20)!==0||data.readUInt32LE(end+4)!==0) bad();
  const count=data.readUInt16LE(end+10),length=data.readUInt32LE(end+12),offset=data.readUInt32LE(end+16);
  if (count<1||count>DRAFT_ARCHIVE_LIMITS.files+1||data.readUInt16LE(end+8)!==count||length>32768||offset+length!==end) bad();
  const entries: ZipEntry[]=[]; const names=new Set<string>(); let p=offset,total=0;
  for (let i=0;i<count;i++) {
    if (p+46>end||data.readUInt32LE(p)!==0x02014b50) bad();
    const flags=data.readUInt16LE(p+8),method=data.readUInt16LE(p+10),nameLength=data.readUInt16LE(p+28),extra=data.readUInt16LE(p+30),comment=data.readUInt16LE(p+32),next=p+46+nameLength+extra+comment;
    const size=data.readUInt32LE(p+24),packed=data.readUInt32LE(p+20),local=data.readUInt32LE(p+42),attributes=data.readUInt32LE(p+38);
    if (data.readUInt16LE(p+6)>20||(flags&~0x080e)!==0||![0,8].includes(method)||(method===0&&(flags&6)!==0)||nameLength<1||nameLength>160||next>end||data.readUInt16LE(p+34)!==0||((attributes>>>16)&0xf000)===0xa000||(attributes&0x10)!==0||local>=offset) bad();
    let name:string;try{name=new TextDecoder('utf-8',{fatal:true}).decode(data.subarray(p+46,p+46+nameLength));}catch{return bad();}
    if ((name!=='draft.json'&&!MEDIA_PATH.test(name))||names.has(name)) bad();
    names.add(name); const limit=name==='draft.json'?DRAFT_ARCHIVE_LIMITS.manifest:DRAFT_ARCHIVE_LIMITS.media;
    if (size<1||size>limit||packed<1||packed>DRAFT_ARCHIVE_LIMITS.archive||(total+=size)>DRAFT_ARCHIVE_LIMITS.total+DRAFT_ARCHIVE_LIMITS.manifest) bad();
    entries.push({name,flags,method,crc:data.readUInt32LE(p+16),packed,size,offset:local,data:Buffer.alloc(0)});p=next;
  }
  if (p!==end||entries[0].name!=='draft.json') bad();
  entries.sort((a,b)=>a.offset-b.offset);
  if (entries[0].offset!==0||entries[0].name!=='draft.json') bad();
  for (let i=0;i<entries.length;i++) {
    const e=entries[i],p=e.offset,next=entries[i+1]?.offset??offset;
    if (p+30>next||data.readUInt32LE(p)!==0x04034b50||data.readUInt16LE(p+4)>20||data.readUInt16LE(p+6)!==e.flags||data.readUInt16LE(p+8)!==e.method) bad();
    const nameLength=data.readUInt16LE(p+26),extra=data.readUInt16LE(p+28),start=p+30+nameLength+extra,finish=start+e.packed;
    if (nameLength!==Buffer.byteLength(e.name)||start>next||finish>next||!data.subarray(p+30,p+30+nameLength).equals(Buffer.from(e.name))) bad();
    const localCrc=data.readUInt32LE(p+14),localPacked=data.readUInt32LE(p+18),localSize=data.readUInt32LE(p+22);
    if ((e.flags&8)===0) { if (finish!==next||localCrc!==e.crc||localPacked!==e.packed||localSize!==e.size) bad(); }
    else {
      if ((localCrc!==0&&localCrc!==e.crc)||(localPacked!==0&&localPacked!==e.packed)||(localSize!==0&&localSize!==e.size)) bad();
      const remaining=next-finish;let d=finish;
      if (remaining===16&&data.readUInt32LE(d)===0x08074b50)d+=4;else if(remaining!==12)bad();
      if(data.readUInt32LE(d)!==e.crc||data.readUInt32LE(d+4)!==e.packed||data.readUInt32LE(d+8)!==e.size)bad();
    }
    const packed=data.subarray(start,finish);
    try {
      if(e.method===0)e.data=Buffer.from(packed);
      else { const result=inflateRawSync(packed,{maxOutputLength:e.size,info:true}) as unknown as {buffer:Buffer;engine:{bytesWritten:number}};
        if(result.engine.bytesWritten!==packed.length)bad();e.data=result.buffer; }
    } catch { bad('El ZIP contiene datos comprimidos dañados o demasiado grandes.'); }
    if(e.data.length!==e.size||crc32(e.data)!==e.crc)bad('El ZIP está incompleto o ha cambiado.');
  }
  return entries;
}
/** Check the same signatures accepted by Android; unsupported desktop types fail explicitly. */
export function validTransferMedia(mime:string,bytes:Buffer):boolean {
  if(!Buffer.isBuffer(bytes)||bytes.length<12)return false;
  const ascii=(start:number,length:number)=>bytes.subarray(start,start+length).toString('ascii');
  if(mime==='image/jpeg')return bytes[0]===255&&bytes[1]===216&&bytes[2]===255;
  if(mime==='image/png')return bytes.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]));
  if(mime==='image/gif')return ['GIF87a','GIF89a'].includes(ascii(0,6));
  if(mime==='image/webp')return ascii(0,4)==='RIFF'&&ascii(8,4)==='WEBP'&&bytes.readUInt32LE(4)+8===bytes.length;
  if(mime==='video/webm')return bytes.subarray(0,4).equals(Buffer.from([26,69,223,163]));
  if(!['image/avif','video/mp4'].includes(mime)||bytes.length<16||ascii(4,4)!=='ftyp')return false;
  const box=bytes.readUInt32BE(0),brand=ascii(8,4);if(box<16||box>bytes.length||box>4096)return false;
  return mime==='image/avif'?['avif','avis'].includes(brand):['isom','iso2','iso3','iso4','iso5','iso6','mp41','mp42','avc1','M4V ','MSNV','dash'].includes(brand);
}
export interface DraftArchivePreview { title:string; attachmentCount:number; totalBytes:number; archiveHash:string }
interface ImportedMedia { name:string; mime:string; bytes:Buffer }
interface ParsedArchive { preview:DraftArchivePreview; fields:Record<string,string>; media:ImportedMedia[] }
function parseArchive(data:Buffer):ParsedArchive {
  const entries=readZip(data);let doc:Record<string,unknown>;
  try {const text=new TextDecoder('utf-8',{fatal:true}).decode(entries[0].data);checkDepth(text);doc=record(JSON.parse(text));}catch(error){if(error instanceof DraftArchiveError)throw error;return bad();}
  if(doc.format!=='UMA-Draft'||doc.formatVersion!==1)bad('El formato o la versión del borrador no son compatibles.');
  const draft=record(doc.draft);if(typeof draft.id!=='string'||!UUID.test(draft.id))bad();
  const content=contentOnly(draft),files=doc.files;
  if(!Array.isArray(files)||files.length>DRAFT_ARCHIVE_LIMITS.files||entries.length!==files.length+1)bad();
  const lookup=new Map(entries.slice(1).map(e=>[e.name,e]));const seen=new Set<string>();let totalBytes=0;
  const media:ImportedMedia[]=files.map((value,index)=>{
    const file=record(value),id=file.id,name=file.file,mime=file.type,size=file.bytes,hash=file.sha256;
    if(typeof id!=='string'||!UUID.test(id)||seen.has(id)||typeof name!=='string'||!MEDIA_PATH.test(name)||!name.startsWith(`media/${index+1}-${id}.`)||typeof mime!=='string'||typeof hash!=='string'||!/^[a-f0-9]{64}$/.test(hash)||typeof size!=='number'||!Number.isSafeInteger(size)||size<1||size>DRAFT_ARCHIVE_LIMITS.media||(totalBytes+=size)>DRAFT_ARCHIVE_LIMITS.total)bad();
    if(ANDROID_ONLY.has(mime))throw new DraftArchiveError('UNSUPPORTED_DRAFT_MEDIA','Esta copia contiene HEIC, HEIF, MOV o 3GP. Convierte esos archivos a PNG, JPG, MP4 o WebM en Android antes de exportar. El original se conserva.');
    if(!Object.hasOwn(EXTENSIONS,mime))bad();seen.add(id);
    const entry=lookup.get(name);if(!entry||entry.size!==size||digest(entry.data)!==hash||!validTransferMedia(mime,entry.data))bad('Un archivo adjunto está dañado o no coincide con su formato.');
    return {name:`${index+1}-${id}.${EXTENSIONS[mime]}`,mime,bytes:entry.data};
  });
  return {fields:content.fields,media,preview:{title:content.fields.title||'',attachmentCount:media.length,totalBytes,archiveHash:digest(data)}};
}
export function inspectDraftArchive(data:Buffer):DraftArchivePreview { return parseArchive(data).preview; }
function makeZip(files:{name:string;bytes:Buffer}[]):Buffer {
  const local:Buffer[]=[],central:Buffer[]=[];let offset=0;
  for(const file of files){const name=Buffer.from(file.name),compressed=deflateRawSync(file.bytes),crc=crc32(file.bytes),header=Buffer.alloc(30),directory=Buffer.alloc(46);
    header.writeUInt32LE(0x04034b50);header.writeUInt16LE(20,4);header.writeUInt16LE(0x800,6);header.writeUInt16LE(8,8);header.writeUInt16LE(33,12);header.writeUInt32LE(crc,14);header.writeUInt32LE(compressed.length,18);header.writeUInt32LE(file.bytes.length,22);header.writeUInt16LE(name.length,26);
    directory.writeUInt32LE(0x02014b50);directory.writeUInt16LE(20,4);directory.writeUInt16LE(20,6);directory.writeUInt16LE(0x800,8);directory.writeUInt16LE(8,10);directory.writeUInt16LE(33,14);directory.writeUInt32LE(crc,16);directory.writeUInt32LE(compressed.length,20);directory.writeUInt32LE(file.bytes.length,24);directory.writeUInt16LE(name.length,28);directory.writeUInt32LE(offset,42);
    local.push(header,name,compressed);central.push(directory,name);offset+=header.length+name.length+compressed.length;
  }
  const directory=Buffer.concat(central),end=Buffer.alloc(22);end.writeUInt32LE(0x06054b50);end.writeUInt16LE(files.length,8);end.writeUInt16LE(files.length,10);end.writeUInt32LE(directory.length,12);end.writeUInt32LE(offset,16);
  const result=Buffer.concat([...local,directory,end]);if(result.length>DRAFT_ARCHIVE_LIMITS.archive)bad('La copia supera los 101 MB.');return result;
}
/** Export is a plaintext, transferable copy. The caller must obtain informed save confirmation. */
export function exportDraftArchive(draft:Draft,readAttachment:(file:Attachment)=>Buffer):Buffer {
  if(!draft||typeof draft.id!=='string'||!UUID.test(draft.id)||!Array.isArray(draft.attachments)||draft.attachments.length>DRAFT_ARCHIVE_LIMITS.files)bad();
  const raw=record(draft.fields),form=cleanGroup(raw,FORM),summary:Record<string,string>=Object.create(null);
  for(const field of FORM){const mapped=MAPPED[field]||field;if(SUMMARY.includes(mapped)&&Object.hasOwn(form,field))summary[mapped]=form[field];}
  for(const key of ['extras','plan'])if(Object.hasOwn(raw,key))summary[key]=cleanGroup(raw,[key])[key];
  contentOnly({...summary,formFields:form});let total=0;const media:{name:string;bytes:Buffer}[]=[];
  const files=draft.attachments.map((attachment,index)=>{
    if(!Object.hasOwn(EXTENSIONS,attachment.mime)||!Number.isSafeInteger(attachment.size)||attachment.size<1||attachment.size>DRAFT_ARCHIVE_LIMITS.media||(total+=attachment.size)>DRAFT_ARCHIVE_LIMITS.total)bad('Cada copia admite hasta 12 archivos de 25 MB y 100 MB en total.');
    const bytes=readAttachment(attachment);if(!Buffer.isBuffer(bytes)||bytes.length!==attachment.size||!validTransferMedia(attachment.mime,bytes))bad('No se puede verificar un archivo adjunto de este borrador.');
    const id=randomUUID(),name=`media/${index+1}-${id}.${EXTENSIONS[attachment.mime]}`;media.push({name,bytes});
    return {id,type:attachment.mime,bytes:bytes.length,sha256:digest(bytes),file:name};
  });
  const manifest=Buffer.from(JSON.stringify({format:'UMA-Draft',formatVersion:1,exportedAt:Date.now(),draft:{id:randomUUID(),...summary,formFields:form,attachments:files},files}));
  if(manifest.length>DRAFT_ARCHIVE_LIMITS.manifest)bad();return makeZip([{name:'draft.json',bytes:manifest},...media]);
}
/** All validation precedes storage; a single Store transaction commits the draft and encrypted ledger. */
export function importDraftArchive(data:Buffer,owner:string,store:Store,vault:Vault,root:string):{draft:Draft;duplicate:boolean} {
  const parsed=parseArchive(data),previous=store.findImportedDraft(owner,parsed.preview.archiveHash);
  if(previous)return {draft:previous,duplicate:true};
  const folder=join(root,'attachments');mkdirSync(folder,{recursive:true,mode:0o700});
  const resolved=relative(realpathSync(root),realpathSync(folder));
  if(!resolved||resolved==='..'||resolved.startsWith(`..${sep}`)||isAbsolute(resolved))bad('La carpeta protegida de adjuntos no es válida.');
  const staged:string[]=[];
  let committed=false;
  try {
    const attachments=parsed.media.map(item=>{const id=randomUUID(),path=join(folder,id+'.umaw');staged.push(path);vault.write(path,item.bytes);return {id,name:item.name,mime:item.mime,size:item.bytes.length,storedSize:statSync(path).size,path};});
    const result=store.importDraftCopy(owner,parsed.fields,attachments,parsed.preview.archiveHash);committed=!result.duplicate;return result;
  } catch(error) {
    // If a storage error makes the durable outcome uncertain, never delete potentially committed media.
    try {const saved=store.findImportedDraft(owner,parsed.preview.archiveHash);committed=!!saved?.attachments.some(file=>!!file.path&&staged.includes(file.path));}
    catch {committed=true;}
    throw error;
  } finally {if(!committed)for(const file of staged){try{unlinkSync(file);}catch{/* Preserve the original error; an unreferenced encrypted file is safe to clean later. */}}}
}
