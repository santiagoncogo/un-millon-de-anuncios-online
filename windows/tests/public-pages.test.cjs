'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { PublicPageCache } = require('../dist/main/public-pages');
const { Client } = require('../dist/main/network');
const SITE = 'https://unmillondeanuncios.online';
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a5QAAAABJRU5ErkJggg==','base64');
function html(title='Anterior',extra='') {
  return `<!doctype html><html lang="es"><head><link rel="stylesheet" href="/wp-content/themes/uma/style.css" media="screen"><style>.same{color:blue}</style></head><body class="home uma-header-b custom"><header id="uma-header-b">Cabecera</header><main id="main"><h1>${title}</h1><div class="hero" style="width:50%;background-image:url('/wp-content/images/photo.png')">Contenido</div><img src="/wp-content/images/photo.png" onerror="steal()">${extra}</main><nav class="mv-app-bottombar"><a href="/directorios/">Directorios</a></nav><footer class="mv-footer">Pie</footer></body></html>`;
}
function fixture(t) {
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'uma-public-pages-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  const rows=new Map(), calls=[];
  const state={revision:'a'.repeat(64),probe:0,limit:50*1024*1024,other:0};
  const set=(route,body,type='text/html',headers={},status=200,url='')=>rows.set(SITE+route,{body,type,headers,status,url});
  set('/',html(),'text/html',{'X-UMA-Public-Cache':'1','Cache-Control':'public'});
  set('/wp-content/themes/uma/style.css','@import "./more.css" print;.hero{background:url("../../images/photo.png")}@font-face{font-family:UMA;src:url("../../fonts/local.woff2")} .same{color:red','text/css');
  set('/wp-content/themes/uma/more.css','.imported{display:block}','text/css');
  set('/wp-content/images/photo.png',PNG,'image/png');
  set('/wp-content/fonts/local.woff2',Buffer.concat([Buffer.from('wOF2'),Buffer.alloc(20)]),'font/woff2');
  const client=new Client(async (raw,init)=>{
    const url=String(raw);calls.push({url,headers:new Headers(init.headers)});
    if(url===SITE+'/wp-json/uma-offline/v1/version') {state.probe++;return new Response(JSON.stringify({revision:typeof state.revision==='function'?state.revision(state.probe):state.revision}),{headers:{'Content-Type':'application/json'}});}
    const row=rows.get(url);if(!row)throw new Error('Unexpected request: '+url);
    if(row.failure)throw row.failure;
    if(row.wait)await row.wait;
    const response=new Response(row.body,{status:row.status,headers:{'Content-Type':row.type,...row.headers}});
    if(row.url)Object.defineProperty(response,'url',{value:row.url});return response;
  });
  const cache=new PublicPageCache({root,client,maxBytes:()=>state.limit,otherBytes:()=>state.other});
  return {root,rows,calls,state,set,client,cache,refresh:opts=>cache.refresh('home','es',SITE+'/',opts)};
}
function allResources(root,page) {
  const directory=path.join(root,'public-pages',page.generation), manifest=JSON.parse(fs.readFileSync(path.join(directory,'manifest.json'),'utf8'));
  return Object.entries(manifest.files).map(([name,record])=>({name,...record,file:path.join(directory,name),body:fs.readFileSync(path.join(directory,name))}));
}

test('HTML, stylesheets, CSS imports, fonts and images form one complete offline generation',async t=>{
  const f=fixture(t), page=await f.refresh();
  assert.equal(page.language,'es');assert.equal(page.sourceLanguage,'es');assert.equal(page.revision,'a'.repeat(64));
  assert.match(page.html,/Anterior/);assert.match(page.header,/Cabecera/);assert.match(page.nav,/Directorios/);assert.match(page.footer,/Pie/);
  assert.equal(page.bodyClasses,'home uma-header-b custom');assert.equal(page.styles.length,3);assert.equal(page.styles[0].media,'screen');
  assert.equal(page.html.includes('onerror'),false);assert.equal(page.html.includes('style='),false);
  const assets=allResources(f.root,page),css=assets.filter(x=>x.mime==='text/css').map(x=>x.body.toString());
  assert.ok(css.some(value=>/@import url\("uma:\/\/app\/public\/.+"\) print/.test(value)));
  assert.ok(css.some(value=>value.includes('.same{color:red}')),'unclosed source CSS is repaired within its own stylesheet');
  assert.ok(css.some(value=>value.includes('.same{color:blue}')));
  assert.ok(css.some(value=>value.includes('width:50%')&&value.includes('!important')));
  assert.ok(assets.some(value=>value.mime==='font/woff2'));
  assert.ok(assets.some(value=>value.mime==='image/png'));
  for(const style of page.styles)assert.equal(f.cache.readResource(style.href).mime,'text/css');
  assert.deepEqual(f.cache.get('home','es'),page);
  assert.equal(f.calls.filter(c=>c.url.endsWith('/photo.png')).length,1,'HTML and CSS share the same downloaded image');
  const document=f.calls.find(c=>c.url===SITE+'/');assert.equal(document.headers.get('cookie'),'mv_lang=es');assert.equal(document.headers.get('x-uma-offline-public'),'1');assert.equal(document.headers.get('authorization'),null);
});

test('saved forms keep local structure but remove private values, hidden fields and submission behavior',async t=>{
  const f=fixture(t);f.set('/',html('Formulario','<form action="/private" onsubmit="steal()"><input name="name" value="private person"><input type="hidden" value="secret"><input type="password" value="password"><textarea>private text</textarea><select><option value="7" selected>Malabo</option></select><button type="submit">Buscar</button></form><script>steal()</script>'),'text/html',{'X-UMA-Public-Cache':'1'});
  const page=await f.refresh();
  assert.doesNotMatch(page.html,/private person|private text|password|secret|<form|<script|onsubmit|action=/);
  assert.match(page.html,/<input name="name">/);assert.match(page.html,/<option value="7">Malabo<\/option>/);assert.match(page.html,/type="button"/);
});

test('the official SVG logo retains a bounded embedded PNG while active and external SVG content is removed',async t=>{
  const f=fixture(t),embedded='data:image/png;base64,'+PNG.toString('base64');
  f.set('/',html('Marca','<img src="/wp-content/images/logo.svg">')+'','text/html',{'X-UMA-Public-Cache':'1'});
  f.set('/wp-content/images/logo.svg',`<svg xmlns="http://www.w3.org/2000/svg"><image id="official" href="${embedded}"/><image id="external" href="https://evil.invalid/tracker.png"/><image id="active" href="data:image/svg+xml;base64,PHN2Zy8+"/><script>alert(1)</script></svg>`,'image/svg+xml');
  const page=await f.refresh(),svg=allResources(f.root,page).find(asset=>asset.mime==='image/svg+xml').body.toString();
  assert.ok(svg.includes(embedded));assert.doesNotMatch(svg,/evil\.invalid|data:image\/svg|<script/);
  assert.equal(f.calls.some(call=>call.url.includes('evil.invalid')),false);
});

test('failed or incomplete resource downloads retain the last complete page without staging leftovers',async t=>{
  const f=fixture(t),before=await f.refresh();
  f.set('/',html('Nueva'),'text/html',{'X-UMA-Public-Cache':'1'});f.rows.get(SITE+'/wp-content/themes/uma/more.css').failure=new Error('Connection interrupted');
  await assert.rejects(f.refresh(),/Connection interrupted/);assert.deepEqual(f.cache.get('home','es'),before);assert.equal(f.cache.isBlocked('home','es'),false);
  assert.equal(fs.readdirSync(path.join(f.root,'public-pages')).some(name=>name.startsWith('staging-')),false);
});

test('missing proof is transient and never replaces or retires a confirmed public copy',async t=>{
  const f=fixture(t),before=await f.refresh();f.set('/',html('No confirmada'),'text/html');
  await assert.rejects(f.refresh(),/confirmación pública/);assert.deepEqual(f.cache.get('home','es'),before);assert.equal(f.cache.isBlocked('home','es'),false);
});

test('explicit privacy and withdrawn responses persist tombstones across restart and cache clearing',async t=>{
  for(const variant of ['private','no-store','set-cookie','vary-cookie','vary-all','401','403','404','410','logged-in','password','redirect-private'])await t.test(variant,async t=>{
    const f=fixture(t),before=await f.refresh(),headers={'X-UMA-Public-Cache':'1'};
    let body=html('Retirada'),status=200,url='';
    if(variant==='private'||variant==='no-store')headers['Cache-Control']=variant;
    if(variant==='set-cookie')headers['Set-Cookie']='session=private';
    if(variant==='vary-cookie')headers.Vary='Accept, Cookie';if(variant==='vary-all')headers.Vary='*';
    if(/^\d+$/.test(variant))status=Number(variant);
    if(variant==='logged-in')body=body.replace('home uma-header-b','logged-in uma-header-b');
    if(variant==='password')body=body.replace('<main id="main">','<main id="main"><form class="post-password-form"></form>');
    if(variant==='redirect-private')url=SITE+'/mi-cuenta/';
    f.set('/',body,'text/html',headers,status,url);
    await assert.rejects(f.refresh());assert.equal(f.cache.get('home','es'),null);assert.equal(f.cache.isBlocked('home','es'),true);assert.equal(f.cache.isBlocked('home','fr'),true,'a route privacy change must not be bypassed by switching locale');assert.equal(f.cache.readResource(before.styles[0].href),null);
    const reopened=new PublicPageCache({root:f.root,client:f.client,maxBytes:()=>f.state.limit});assert.equal(reopened.isBlocked('home','es'),true);reopened.clear();assert.equal(reopened.isBlocked('home','es'),true);
    f.set('/',html('Pública otra vez'),'text/html',{'X-UMA-Public-Cache':'1'});await f.refresh();assert.equal(f.cache.isBlocked('home','es'),false);
  });
});

test('server revision changes prevent committing mixed downloads and preserve the prior copy',async t=>{
  const f=fixture(t),before=await f.refresh();f.state.probe=0;f.state.revision=count=>count===1?'b'.repeat(64):'c'.repeat(64);
  await assert.rejects(f.refresh(),/revisión cambió/);assert.deepEqual(f.cache.get('home','es'),before);
  await assert.rejects(f.refresh({revision:'other'}),/revisión pública ha cambiado/);
});

test('resource and manifest integrity are checked before displaying a downloaded page',async t=>{
  const f=fixture(t),before=await f.refresh();f.set('/',html('Nueva'),'text/html',{'X-UMA-Public-Cache':'1'});const latest=await f.refresh();
  const picture=allResources(f.root,latest).find(item=>item.mime==='image/png');fs.writeFileSync(picture.file,Buffer.from('tampered'));
  assert.deepEqual(f.cache.get('home','es'),before,'one missing image invalidates the complete generation');
  assert.equal(f.cache.readResource('uma://app/public/'+latest.generation+'/'+picture.name),null);
  fs.writeFileSync(path.join(f.root,'public-pages',before.generation,'manifest.json'),'{}');assert.equal(f.cache.get('home','es'),null);
});

test('external URLs, private resources, escaped attacks and scriptable SVG are never fetched as public content',async t=>{
  const f=fixture(t);
  f.set('/wp-content/themes/uma/style.css','@import "https://outside.example/theme.css";.hero{background:u\\72l("https://outside.example/p.png");cursor:url("/wp-json/private");behavior:url(x);color:expression(alert(1))} .icon{background:url("../../images/icon.svg")}','text/css');
  f.set('/wp-content/images/icon.svg','<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script><foreignObject>private</foreignObject><use href="https://outside.example/"></use><path onload="bad()" d="M1 1"/></svg>','image/svg+xml');
  const page=await f.refresh(),assets=allResources(f.root,page),svg=assets.find(item=>item.mime==='image/svg+xml').body.toString();
  assert.doesNotMatch(svg,/script|foreignObject|https:\/\/outside|onload/);
  assert.equal(f.calls.some(call=>call.url.includes('outside.example')||call.url.endsWith('/wp-json/private')),false);
  const css=assets.filter(item=>item.mime==='text/css').map(item=>item.body.toString()).join('\n');assert.doesNotMatch(css,/outside\.example|expression|behavior|\/wp-json\/private/);
});

test('circular CSS imports and a private stylesheet retain the previous complete generation',async t=>{
  const f=fixture(t),before=await f.refresh();
  f.set('/wp-content/themes/uma/more.css','@import "./style.css";','text/css');await assert.rejects(f.refresh(),/circular/);assert.deepEqual(f.cache.get('home','es'),before);
  f.set('/wp-content/themes/uma/more.css','.x{color:red}','text/css',{'Cache-Control':'private'});await assert.rejects(f.refresh(),/pública/);assert.equal(f.cache.isBlocked('home','es'),false);assert.deepEqual(f.cache.get('home','es'),before);
});

test('downloadImages=false retains styles and fonts without fetching photographs or CSS image resources',async t=>{
  const f=fixture(t),page=await f.refresh({downloadImages:false});assert.equal(f.calls.some(call=>call.url.endsWith('/photo.png')),false);
  const assets=allResources(f.root,page);assert.ok(assets.some(item=>item.mime==='font/woff2'));assert.equal(assets.some(item=>item.mime.startsWith('image/')),false);assert.match(page.html,/data:image\/gif/);
});

test('the shared public byte budget preserves old pages and never evicts private attachments',async t=>{
  const f=fixture(t),before=await f.refresh();const privateFile=path.join(f.root,'attachments','private.uma');fs.mkdirSync(path.dirname(privateFile));fs.writeFileSync(privateFile,'private sentinel');
  f.state.limit=200;await assert.rejects(f.refresh(),/espacio/);assert.deepEqual(f.cache.get('home','es'),before);
  f.state.limit=50*1024*1024;f.state.other=f.state.limit;await assert.rejects(f.refresh(),/espacio/);assert.deepEqual(f.cache.get('home','es'),before);
  f.cache.clear();assert.equal(f.cache.get('home','es'),null);assert.equal(f.cache.readResource(before.styles[0].href),null);assert.equal(fs.readFileSync(privateFile,'utf8'),'private sentinel');
});

test('incomplete page structure, wrong routes and resource traversal cannot replace cached content',async t=>{
  const f=fixture(t),before=await f.refresh();
  for(const bad of [html('No nav').replace(/<nav.*?<\/nav>/,''),html('No styles').replace(/<link.*?>|<style>.*?<\/style>/g,'').replace(/ style="[^"]*"/g,'')]){f.set('/',bad,'text/html',{'X-UMA-Public-Cache':'1'});await assert.rejects(f.refresh());assert.deepEqual(f.cache.get('home','es'),before);}
  assert.throws(()=>f.cache.get('__proto__','es'),/Sección/);assert.throws(()=>f.cache.get('home','xx'),/Idioma/);
  await assert.rejects(f.cache.refresh('home','es',SITE+'/mi-cuenta/'),/pública/);
  await assert.rejects(f.cache.refresh('home','es',SITE+'/?token=private'),/Parámetro/);
  for(const bad of ['uma://app/public/../../attachments/private.uma',before.styles[0].href+'?x=1',before.styles[0].href+'#x','https://public/'+before.generation+'/a','uma://app/public/'+before.generation+'/__proto__'])assert.equal(f.cache.readResource(bad),null);
  assert.deepEqual(f.cache.get('home','es'),before);
});

test('a failed parallel image does not leave later workers writing to a retired staging directory',async t=>{
  const f=fixture(t),before=await f.refresh();
  f.set('/',html('Partial','<img src="/wp-content/images/bad.png"><img src="/wp-content/images/slow.png">'),'text/html',{'X-UMA-Public-Cache':'1'});
  f.set('/wp-content/images/bad.png',Buffer.from('bad'),'image/png');f.set('/wp-content/images/slow.png',PNG,'image/png');f.rows.get(SITE+'/wp-content/images/slow.png').wait=new Promise(resolve=>setTimeout(resolve,30));
  await assert.rejects(f.refresh(),/formato/);assert.equal(fs.readdirSync(path.join(f.root,'public-pages')).some(name=>name.startsWith('staging-')),false);assert.deepEqual(f.cache.get('home','es'),before);
});


test('partial HTTP responses cannot become an offline page or asset generation',async t=>{
  const f=fixture(t),before=await f.refresh();
  f.set('/',html('Partial'),'text/html',{'X-UMA-Public-Cache':'1'},206);
  await assert.rejects(f.refresh(),/completa/);assert.deepEqual(f.cache.get('home','es'),before);
  f.set('/',html('Asset partial'),'text/html',{'X-UMA-Public-Cache':'1'});
  f.set('/wp-content/images/photo.png',PNG,'image/png',{},206);
  await assert.rejects(f.refresh(),/completa/);assert.deepEqual(f.cache.get('home','es'),before);
});
