'use strict';
const fs=require('node:fs');
const path=require('node:path');
const root=path.resolve(__dirname,'..');
const ownSnapshot=path.join(root,'resources/snapshot');
const source=fs.existsSync(path.join(ownSnapshot,'bundle.json'))?ownSnapshot:path.resolve(root,'../android/app/src/main/assets/offline');
const dest=path.join(root,'dist/renderer');
fs.mkdirSync(dest,{recursive:true});
fs.cpSync(path.join(root,'renderer'),dest,{recursive:true});
fs.rmSync(path.join(dest,'assets'),{recursive:true,force:true});
fs.cpSync(source,path.join(dest,'assets'),{recursive:true,filter:p=>!['offline.js','index.html'].includes(path.basename(p))});
fs.mkdirSync(path.join(dest,'vendor'),{recursive:true});
fs.copyFileSync(path.join(root,'node_modules/dompurify/dist/purify.min.js'),path.join(dest,'vendor/purify.min.js'));
const logo=path.resolve(root,'../android/app/src/main/assets/ui/logo.png');
fs.copyFileSync(logo,path.join(dest,'assets/logo.png'));
const policy=fs.existsSync(path.join(root,'update-policy.json'))?JSON.parse(fs.readFileSync(path.join(root,'update-policy.json'),'utf8')):{url:'',publisherName:''};
if(policy.url||policy.publisherName){if(new URL(policy.url).origin!=='https://unmillondeanuncios.online'||!String(policy.publisherName||'').trim())throw new Error('El canal de actualización necesita URL oficial HTTPS y editor de firma.');}
fs.writeFileSync(path.join(dest,'update-policy.json'),JSON.stringify(policy));
fs.writeFileSync(path.join(root,'dist/main/update-config.yml'),JSON.stringify({provider:'generic',url:policy.url||'https://unmillondeanuncios.online/windows/updates/',publisherName:policy.publisherName?[policy.publisherName]:[]},null,2));
fs.mkdirSync(path.join(root,'build'),{recursive:true});
// PNG images are a valid compressed ICO payload on supported Windows releases.
const png=fs.readFileSync(logo);
const python=process.env.CODEX_PRIMARY_RUNTIME_PYTHON||'python3';
const {spawnSync}=require('node:child_process');
const icon=path.join(root,'build/icon.ico');
if(!fs.existsSync(icon)) {
  const convert=spawnSync(python,['-c','from PIL import Image; import sys; im=Image.open(sys.argv[1]).convert("RGBA"); im.thumbnail((256,256)); canvas=Image.new("RGBA",(256,256)); canvas.alpha_composite(im,((256-im.width)//2,(256-im.height)//2)); canvas.save(sys.argv[2],format="ICO",sizes=[(16,16),(32,32),(48,48),(64,64),(128,128),(256,256)])',logo,icon],{stdio:'ignore'});
  if(convert.status!==0) {
    // electron-builder can generate a full icon from build/icon.png on Windows.
    fs.copyFileSync(logo,path.join(root,'build/icon.png'));
    const w=png.readUInt32BE(16),h=png.readUInt32BE(20);
    if(w<=256&&h<=256){const hdr=Buffer.alloc(22);hdr.writeUInt16LE(1,2);hdr.writeUInt16LE(1,4);hdr[6]=w===256?0:w;hdr[7]=h===256?0:h;hdr.writeUInt16LE(1,10);hdr.writeUInt16LE(32,12);hdr.writeUInt32LE(png.length,14);hdr.writeUInt32LE(22,18);fs.writeFileSync(icon,Buffer.concat([hdr,png]));}
    else throw new Error('Para generar el icono instala Python con Pillow o proporciona build/icon.ico.');
  }
}
const manifest=JSON.parse(fs.readFileSync(path.join(source,'bundle.json'),'utf8'));
if(Array.isArray(manifest.cssFiles)&&manifest.cssFiles.length) {
  const links=manifest.cssFiles.map(file=>{
    if(!/^styles\/[a-zA-Z0-9_.-]+\.css$/.test(file))throw new Error('Ruta de hoja de estilo no válida.');
    return `<link rel="stylesheet" href="assets/${file}">`;
  }).join('\n  ');
  const index=path.join(dest,'index.html');
  fs.writeFileSync(index,fs.readFileSync(index,'utf8').replace('<link rel="stylesheet" href="assets/wordpress.css">',links));
}
console.log(`Recursos locales: tema ${manifest.version}, ${Object.keys(manifest.pages).length} páginas, ${manifest.images.length} imágenes.`);

// Materialize linked public sections at build time, so the installed program never
// needs the website to resolve a link on its first launch.
const linked=JSON.parse(fs.readFileSync(path.join(root,'renderer/data/linked-pages.json'),'utf8'));
const escape=text=>String(text).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
for(const [pathname,page] of Object.entries(linked)){
  const key='extra-'+pathname.split('/').filter(Boolean).join('-');
  if(!/^extra-[a-z0-9-]{1,100}$/.test(key)||manifest.paths[key])throw new Error('Destino público repetido o no válido.');
  const parts=page.parts.map(([tag,text,url])=>{
    if(tag==='link')return '<p><a href="#" data-link="'+escape(url)+'">'+escape(text)+'</a></p>';
    if(tag==='h1'&&text===page.title)return '';
    const element=['h2','h3'].includes(tag)?tag:'p';return '<'+element+'>'+escape(text)+'</'+element+'>';
  });
  fs.writeFileSync(path.join(dest,'assets/pages',key+'.html'),'<main class="desktop-card"><h1>'+escape(page.title)+'</h1>'+parts.join('\n')+'</main>');
  manifest.pages[key]=true;manifest.paths[key]=pathname;
}
fs.writeFileSync(path.join(dest,'assets/bundle.json'),JSON.stringify(manifest));
console.log('Secciones públicas enlazadas incluidas: '+Object.keys(linked).length);
