'use strict';
(function(root,factory){if(typeof module==='object'&&module.exports)module.exports=factory(require('./verify-envelope'));else root.UmaUpdate=factory(root.UpdateKit)})(globalThis,function(kit){
 const PLAY='https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app';
 const REPO='https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download';
 const ANDROID='02c951bc19508a76dbb8aedb0828f84ff055906492d1ce63e73f9ad82cd2f918';
 const semver=/^(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})$/;
 const sha=/^[a-f0-9]{64}$/;
 const reject=message=>{throw new Error(message)};
 const config=(platform,keys={})=>{
  if(!['android','windows'].includes(platform))reject('Canal directo incompatible');
  const android=platform==='android';
  return {appId:'uma-public',platform,channel:android?'directa':'windows',methods:[android?'android-direct':'windows-signed'],
   packageId:android?'com.unmillondeanuncios.app':undefined,certificateSHA256:android?ANDROID:null,
   windowsTrustedPublisher:!android&&sha.test(keys.windowsCertificate||''),
   windowsCertificate:keys.windowsCertificate||null,publicKey:keys.publicKey||'',
   manifestUrl:keys.manifests?.[platform]||'',manifestOrigins:['https://unmillondeanuncios.online'],
   manifestPaths:['/wp-json/uma-centro/v1/actualizaciones/'],allowedOrigins:['https://github.com'],
   allowedPaths:['/santiagoncogo/un-millon-de-anuncios-online/releases/download/']};
 };
 function strict(manifest,settings){
  if(!semver.test(manifest.version)||manifest.build>2147483647)reject('Versión UMA inválida');
  if(manifest.state!=='available')return manifest;
  if(manifest.sizeBytes>536870912)reject('Tamaño incompatible');
  if(!sha.test(manifest.sha256))reject('Huella inválida');
  const suffix=manifest.platform==='android'?'Android.apk':'Setup-x64.exe';
  if(manifest.downloadUrl!==REPO+'/v'+manifest.version+'/UMA-'+manifest.version+'-'+suffix)reject('Ruta exacta incompatible');
  if(manifest.platform==='windows'&&(!sha.test(settings.windowsCertificate||'')||manifest.certificateSHA256!==settings.windowsCertificate))reject('Certificado Authenticode incompatible');
  return manifest;
 }
 async function verify(envelope,settings,now){return strict(await kit.verifyEnvelope(envelope,settings,now),settings);}
 async function fetchVerified(settings){return strict(await kit.fetchVerified(settings),settings);}
 function newerVersion(value,installed){const a=value.split('.').map(Number),b=installed.split('.').map(Number);
  if(!semver.test(installed))return false;for(let i=0;i<3;i++){if(a[i]!==b[i])return a[i]>b[i]}return false;
 }
 function decision(manifest,installedBuild,storedSequence=0,installedVersion=null){
  const result=kit.decision(manifest,installedBuild,storedSequence);
  if(result.allowDownload&&installedVersion!==null&&!newerVersion(manifest.version,installedVersion))reject('Versión semántica no superior');
  return result;
 }
 function channel(installer,packageId,platform){
  if(platform==='windows')return 'windows';
  if(platform!=='android'||packageId!=='com.unmillondeanuncios.app')return 'unsupported';
  return installer==='com.android.vending'?'play':installer===null||installer==='com.android.packageinstaller'||installer==='com.google.android.packageinstaller'?'directa':'unsupported';
 }
 return {config,strict,verify,fetchVerified,decision,channel,PLAY,ANDROID};
});
