const fs=require('node:fs');
const path=require('node:path');
const crypto=require('node:crypto');
const os=require('node:os');
const assert=require('node:assert/strict');
const {spawnSync}=require('node:child_process');
const {Store}=require('../../dist/main/store.js');
const {Vault}=require('../../dist/main/vault.js');
const transfer=require('../../dist/main/draft-transfer.js');
const out=path.resolve(__dirname,'../../test-results/draft-transfer');fs.mkdirSync(out,{recursive:true});
const classes=path.join(out,'classes');fs.mkdirSync(classes,{recursive:true});
const source=path.join(__dirname,'android');
const provenance=JSON.parse(fs.readFileSync(path.join(source,'PROVENANCE.json'),'utf8'));
const sha=bytes=>crypto.createHash('sha256').update(bytes).digest('hex');
for(const [name,entry]of Object.entries(provenance.files))assert.equal(sha(fs.readFileSync(path.join(source,name))),entry.sha256,`${name}: unchanged Android production source`);
function command(name,args){const result=spawnSync(name,args,{encoding:'utf8',windowsHide:true});if(result.error?.code==='ENOENT'&&name==='javac')return command('java',['com.sun.tools.javac.Main',...args]);if(result.error)throw result.error;assert.equal(result.status,0,`${name}: ${result.stderr}\n${result.stdout}`);return result.stdout.trim();}
command('javac',['-encoding','UTF-8','-d',classes,...['DraftArchive.java','DraftFields.java','DraftTransferInterop.java'].map(name=>path.join(source,name))]);
const name='com.unmillondeanuncios.app.DraftTransferInterop';
const androidZip=path.join(out,'android-generated.zip'),windowsZip=path.join(out,'windows-exported.zip');
command('java',['-cp',classes,name,'write',androidZip]);
const profile=fs.mkdtempSync(path.join(os.tmpdir(),'uma-draft-interop-')),vault=new Vault(crypto.randomBytes(32));
let store=new Store(profile,vault.codec());
try{
  const bytes=fs.readFileSync(androidZip),preview=transfer.inspectDraftArchive(bytes);
  assert.equal(preview.attachmentCount,1);
  const imported=transfer.importDraftArchive(bytes,'guest',store,vault,profile);assert.equal(imported.duplicate,false);
  assert.equal(imported.draft.state,'draft');assert.equal(imported.draft.fields.mv_accept_responsibility,'');
  assert.equal(imported.draft.fields._wpnonce,undefined);assert.equal(imported.draft.receipt,undefined);
  const original=imported.draft.id;store.close();store=new Store(profile,vault.codec());
  const repeat=transfer.importDraftArchive(bytes,'guest',store,vault,profile);assert.equal(repeat.duplicate,true);assert.equal(repeat.draft.id,original);
  const exported=transfer.exportDraftArchive(repeat.draft,file=>vault.read(file.path));fs.writeFileSync(windowsZip,exported);
  const javaRead=command('java',['-cp',classes,name,'read',windowsZip]);
  const result={status:'passed',androidSourceTree:provenance.source_tree,androidArchiveSha256:sha(bytes),windowsArchiveSha256:sha(exported),checks:{realJavaZipWriter:true,windowsImport:true,encryptedMedia:true,restartAndDuplicateLedger:true,windowsExport:true,unchangedAndroidProductionReader:true,unchangedAndroidProductionFields:true},javaRead,androidDeviceExecuted:false};
  fs.writeFileSync(path.join(out,'interop-result.json'),JSON.stringify(result,null,2)+'\n');console.log(JSON.stringify(result));
}finally{store.close();fs.rmSync(profile,{recursive:true,force:true});}
