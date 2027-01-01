'use strict';
(function(root,factory){ if(typeof module==='object'&&module.exports) module.exports=factory(); else root.UpdateKit=factory(); })(globalThis,function(){
 const fail=(message)=>{throw new Error(message)};
 const text=(v,n,max=300)=>{if(typeof v!=='string'||!v.length||v.length>max||/[\x00-\x1f\x7f]/.test(v))fail('Campo inválido: '+n);return v};
 const int=(v,n,min=0)=>{if(!Number.isSafeInteger(v)||v<min)fail('Entero inválido: '+n);return v};
 const hex=(v,n)=>{if(typeof v!=='string'||!(/^[a-f0-9]{64}$/i.test(v)))fail('Huella inválida: '+n);return v.toLowerCase()};
 const date=(v,n)=>{if(typeof v!=='string'||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{3})?Z$/.test(v)||!Number.isFinite(Date.parse(v)))fail('Fecha inválida: '+n);return Date.parse(v)};
 const b64=(v,n,max=131072)=>{if(typeof v!=='string'||v.length>max||!/^([A-Za-z0-9+/]{4})*([A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(v))fail('Base64 inválido: '+n);return Uint8Array.from(atob(v),c=>c.charCodeAt(0))};
 const allowedUrl=(value,origins,paths)=>{
   const url=new URL(text(value,'URL',2048));
   if(url.protocol!=='https:'||url.username||url.password||url.hash||!Array.isArray(origins)||!origins.includes(url.origin))fail('Origen de descarga no autorizado');
   if(!Array.isArray(paths)||!paths.some(p=>typeof p==='string'&&p.startsWith('/')&&url.pathname.startsWith(p)))fail('Ruta de descarga no autorizada');
   return url.href;
 };
 async function verifyEnvelope(envelope,config,now=Date.now()){
   if(!envelope||envelope.schema!==1)fail('Formato de firma desconocido');
   const key=b64(config.publicKey,'clave pública',100);if(key.length!==32)fail('Clave Ed25519 no configurada');
   const sig=b64(envelope.signature,'firma',100);if(sig.length!==64)fail('Firma inválida');
   const bytes=b64(envelope.payload,'manifiesto');if(bytes.length===0||bytes.length>65536)fail('Manifiesto demasiado grande');
   const pub=await crypto.subtle.importKey('raw',key,{name:'Ed25519'},false,['verify']);
   if(!await crypto.subtle.verify('Ed25519',pub,sig,bytes))fail('Firma de manifiesto no válida');
   const m=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(bytes));
   if(m.schema!==1||m.appId!==config.appId||m.platform!==config.platform||m.channel!==config.channel)fail('La actualización corresponde a otra aplicación, plataforma o canal');
   text(m.version,'versión',64);int(m.build,'compilación',1);int(m.minSupportedBuild,'mínimo',1);int(m.sequence,'secuencia',1);
   if(m.minSupportedBuild>m.build)fail('Versión mínima superior a la última');
   const issued=date(m.issuedAt,'emisión'),expires=date(m.expiresAt,'caducidad');
   if(issued>now+300000||expires<=now||expires<=issued||expires-issued>90*86400000)fail('Manifiesto caducado/no vigente');
   if(!['available','withdrawn','unavailable'].includes(m.state))fail('Estado inválido');
   if(!['recommended','critical'].includes(m.policy))fail('Política inválida');
   if(m.policy==='critical'&&m.state==='available')text(m.criticalReason,'motivo crítico');
   if(!Array.isArray(m.notes)||m.notes.length>30)fail('Notas inválidas');m.notes.forEach((n)=>text(n,'nota',500));
   if(m.state==='available'){
     int(m.sizeBytes,'tamaño',1);hex(m.sha256,'SHA-256');
     if(!['android-direct','play','windows-signed','windows-manual','web','ios-testflight','ios-appstore','tv-direct'].includes(m.method))fail('Método inválido');
     const methods=(config.methods||[]);if(!methods.includes(m.method))fail('Método no autorizado');
     m.downloadUrl=allowedUrl(m.downloadUrl,config.allowedOrigins,config.allowedPaths);
     if(['android-direct','tv-direct','play'].includes(m.method)){
       if(m.packageId!==config.packageId||hex(m.certificateSHA256,'certificado')!==hex(config.certificateSHA256,'certificado esperado'))fail('Paquete o certificado incompatible');
     }
     if(m.method==='windows-signed'&&!config.windowsTrustedPublisher)fail('Editor Windows no configurado');
   }
   return m;
 }
 function decision(manifest,installedBuild,storedSequence=0){
   if(manifest.sequence<storedSequence)fail('Manifiesto anterior a la referencia guardada');
   if(manifest.state!=='available')return {status:manifest.state,allowDownload:false};
   if(installedBuild===null||installedBuild===undefined)return {status:'unknown-installed',allowDownload:true};
   int(installedBuild,'compilación instalada',1);
   if(manifest.build<=installedBuild)return {status:'current',allowDownload:false};
   return {status:manifest.policy==='critical'&&installedBuild<manifest.minSupportedBuild?'critical':'update',allowDownload:true};
 }
 async function digestMatches(fileBytes,sha256,size){if(fileBytes.byteLength!==size)return false;const hash=new Uint8Array(await crypto.subtle.digest('SHA-256',fileBytes));return Array.from(hash,x=>x.toString(16).padStart(2,'0')).join('')===hex(sha256,'SHA-256')}
 // A failed request never overrides last validated status or permits a download from stale data.
 async function fetchVerified(config,opts={}){
   if(!config.manifestUrl||!config.publicKey)fail('Canal todavía no configurado');
   const manifestUrl=allowedUrl(config.manifestUrl,config.manifestOrigins,config.manifestPaths);
   const controller=new AbortController(),timeout=setTimeout(()=>controller.abort(),opts.timeoutMs||7000);
   try{const resp=await fetch(manifestUrl,{cache:'no-store',redirect:'error',credentials:config.privateChannel?'same-origin':'omit',signal:controller.signal});
    if(!resp.ok)fail('Respuesta de actualización no disponible');
    const limit=131072;if(Number(resp.headers.get('content-length'))>limit)fail('Respuesta demasiado grande');
    const reader=resp.body.getReader();let count=0,chunks=[];
    while(true){const {done,value}=await reader.read();if(done)break;count+=value.byteLength;if(count>limit){await reader.cancel();fail('Respuesta demasiado grande')}chunks.push(value)}
    const bytes=new Uint8Array(count);let pos=0;for(const chunk of chunks){bytes.set(chunk,pos);pos+=chunk.length}
    return await verifyEnvelope(JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(bytes)),config);
   }finally{clearTimeout(timeout)}
 }
 return {verifyEnvelope,decision,digestMatches,fetchVerified,allowedUrl};
});
