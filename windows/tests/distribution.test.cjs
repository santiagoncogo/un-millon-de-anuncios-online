const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const vm=require('node:vm');
const {detectDistribution,distributionUserData,distributionSettings,readMsixMetadata,updateRoute}=require('../dist/main/distribution.js');
const metadata={channel:'msix',identityName:'UMA.UnMillonDeAnuncios.PackagingTest',publisher:'CN=UMA Packaging Test',applicationId:'App',packageVersion:'1.3.0.0',testingOnly:true};
const win={platform:'win32',packaged:true};

test('MSIX metadata never substitutes native package identity or activates Store behavior in an EXE',()=>{
  for(const windowsStore of [undefined,false]) {
    const edition=detectDistribution({...win,windowsStore,metadata});
    assert.equal(edition.channel,'installer');assert.equal(edition.nativeMsix,false);
    assert.equal(updateRoute(edition),'nsis');
    assert.equal(distributionUserData('/roaming/Un Millón de Anuncios','/roaming',edition),'/roaming/Un Millón de Anuncios');
  }
  assert.equal(detectDistribution({platform:'linux',packaged:true,windowsStore:true,metadata}).channel,'development');
});

test('a native MSIX uses a separate stable profile and cannot choose the NSIS updater or autostart',()=>{
  const edition=detectDistribution({...win,windowsStore:true,portableExecutableDir:'C:\\portable',metadata});
  assert.equal(edition.channel,'msix');assert.equal(edition.nativeMsix,true);
  assert.equal(updateRoute(edition),'msix-test');assert.equal(edition.supportsNsisUpdates,false);
  assert.equal(edition.supportsAutoLaunch,false);
  assert.throws(()=>distributionSettings({autoLaunch:true,theme:'dark'},edition),/inicio automático/);
  assert.deepEqual(distributionSettings({theme:'dark'},edition),{theme:'dark',autoLaunch:false});
  const old='/roaming/Un Millón de Anuncios';
  const current=distributionUserData(old,'/roaming',edition);
  assert.notEqual(current,old);
  assert.equal(current,distributionUserData(old,'/roaming',detectDistribution({...win,windowsStore:true,metadata:{...metadata,packageVersion:'1.4.0.0'}})));
  assert.notEqual(current,distributionUserData(old,'/roaming',detectDistribution({...win,windowsStore:true,metadata:{...metadata,publisher:'CN=Different publisher'}})));
  assert.equal(updateRoute(detectDistribution({...win,windowsStore:true,metadata:{...metadata,testingOnly:false}})),'store');
});

test('missing or malformed MSIX metadata fails closed for Store updates and path traversal',()=>{
  for(const bad of [undefined,{...metadata,identityName:'../../original'},{...metadata,applicationId:'other'},{...metadata,packageVersion:'0.3.0.0'},{...metadata,packageVersion:'1.3.0.1'},{...metadata,publisher:'CN=test\0invalid'}]) {
    const edition=detectDistribution({...win,windowsStore:true,metadata:bad});
    assert.equal(edition.nativeMsix,true);assert.equal(updateRoute(edition),'msix-test');
    const folder=distributionUserData('/roaming/original','/roaming',edition);
    assert.match(folder,/Un Millón de Anuncios MSIX/);assert.ok(!folder.includes('..'));
  }
});

test('portable launch disables EXE replacement updates and keeps data in a distinct Windows profile',()=>{
  const edition=detectDistribution({...win,portableExecutableDir:'E:\\USB\\UMA'});
  assert.equal(edition.channel,'portable');assert.equal(updateRoute(edition),'portable');
  assert.equal(edition.supportsAutoLaunch,false);assert.equal(edition.supportsNsisUpdates,false);
  const folder=distributionUserData('/roaming/Un Millón de Anuncios','/roaming',edition);
  assert.equal(folder,path.join('/roaming','Un Millón de Anuncios Portable'));
  assert.ok(!folder.includes('USB'));
  assert.equal(detectDistribution({...win,portableExecutableDir:'relative/path'}).channel,'installer');
  assert.equal(detectDistribution({...win,packaged:false,portableExecutableDir:'E:\\USB'}).channel,'development');
});

test('metadata reader bounds malformed resource data without modifying existing profile files',t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'uma-distribution-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const file=path.join(root,'uma-distribution.json');
  assert.equal(readMsixMetadata(root),undefined);
  fs.writeFileSync(file,'{');assert.equal(readMsixMetadata(root),undefined);
  fs.writeFileSync(file,' '.repeat(70000));assert.equal(readMsixMetadata(root),undefined);
  fs.writeFileSync(file,JSON.stringify(metadata));assert.deepEqual(readMsixMetadata(root),metadata);
});

test('distribution and update instructions are bundled for every supported interface language',()=>{
  const context={window:{}};vm.runInNewContext(fs.readFileSync(path.join(__dirname,'../renderer/i18n.js'),'utf8'),context);
  const {languages,words}=context.window.UMA_I18N;
  for(const lang of Object.keys(languages))for(const key of ['distribution','channel_installer','channel_portable','channel_msix','channel_development','packageVersion','msixTest','msixStorage','portableStorage','autoLaunchUnavailable','openStoreUpdates','updateInstructions','updateStore','updateMsixTest','updatePortable','updateDevelopment']) {
    assert.ok(typeof words[lang][key]==='string'&&words[lang][key].length>0,`${lang}: ${key}`);
  }
});
