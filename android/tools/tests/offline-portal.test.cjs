'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {JSDOM,requestInterceptor,VirtualConsole}=require('jsdom');
const root=path.resolve(__dirname,'../..');
const script=fs.readFileSync(path.join(root,'app/src/main/assets/offline/offline.js'),'utf8');
const pause=ms=>new Promise(resolve=>setTimeout(resolve,ms));
async function until(condition,message){
  const limit=Date.now()+2500;
  while(!condition()){if(Date.now()>limit)throw Error(message);await pause(10);}
}

function fixture({style='design/a.css',image=false}={}){
  const sheets=new Map();
  const resources={interceptors:[requestInterceptor(request=>{
    if(request.url.endsWith('.css'))return new Promise((resolve,reject)=>sheets.set(new URL(request.url).pathname.slice(1),{resolve:css=>resolve(new Response(css,{headers:{'content-type':'text/css'}})),reject}));
    return new Response('',{status:404});
  })]};
  const dom=new JSDOM(`<!doctype html><html><head><link id="live-design" rel="stylesheet"></head><body>
    <div id="offline-header"></div><aside id="connection"><strong id="net-title"></strong><p id="net-body"></p><small id="net-date"></small><button id="retry"></button></aside>
    <div id="local-content"></div><div id="offline-nav"></div><dialog id="panel"><button id="close"></button><div id="panel-content"></div></dialog><p id="feedback" hidden></p>
    </body></html>`,{url:'https://uma-offline.invalid/',runScripts:'outside-only',pretendToBeVisual:true,resources,virtualConsole:new VirtualConsole()});
  const w=dom.window;
  let x=0,y=0,url='https://unmillondeanuncios.online/',rendered=0,saveCount=0;
  const state={lang:'es',online:true,syncing:false,confirmed:false,designReady:true,revision:'one',contentUpdated:1,updated:1,bytes:0,recent:[]};
  const personal={identity:'account-a-session-one',profile:{id:101,name:'Test account'},notices:[],drafts:{}};
  const saved=[];let saveResult='';
  const content={'/':'<main><h1>Home one</h1>'+ (image?'<img data-original="https://unmillondeanuncios.online/wp-content/uploads/test.webp">':'')+'</main>','/planes-publicacion/':'<main><h1>Plans one</h1></main>'};
  const styles={'/':style,'/planes-publicacion/':style};
  const info={paths:{home:'/',plans:'/planes-publicacion/',publish:'/publicar/'},pages:{home:true,plans:true},header:'<button id="uma2266-menu-trigger">Menu</button>',nav:'<a data-link="https://unmillondeanuncios.online/">Home</a><a data-link="https://unmillondeanuncios.online/planes-publicacion/">Plans</a>',images:[],imageMap:{},version:'23.51.44',captured:1,bytes:0};
  const form=[{name:'title',type:'text',label:'Title',required:true},{name:'content',type:'textarea',label:'Description'}];
  const images=new Map();
  const imageKey=im=>im.getAttribute('src')||'';
  Object.defineProperty(w.HTMLImageElement.prototype,'complete',{get(){return images.get(imageKey(this))?.complete??true;}});
  Object.defineProperty(w.HTMLImageElement.prototype,'naturalWidth',{get(){return images.get(imageKey(this))?.width??100;}});
  w.HTMLImageElement.prototype.getBoundingClientRect=()=>({width:100,height:100,left:0,top:0,right:100,bottom:100});
  w.HTMLImageElement.prototype.decode=function(){const item=images.get(imageKey(this));return item?.decode||Promise.resolve();};
  w.HTMLDialogElement.prototype.showModal=function(){this.open=true;};
  w.HTMLDialogElement.prototype.close=function(){this.open=false;this.dispatchEvent(new w.Event('close'));};
  Object.defineProperty(w,'scrollX',{get:()=>x});Object.defineProperty(w,'scrollY',{get:()=>y});
  w.scrollTo=(a,b)=>{x=a;y=b;};
  w.fetch=async value=>({json:async()=>value==='bundle.json'?info:form});
  w.Device={
    state:()=>JSON.stringify(state),personal:()=>JSON.stringify(personal),url:()=>url,
    remember:value=>{url=value;},page:p=>content[p]||'',style:p=>styles[p]||styles['/']||'',
    packaged:key=>'<main><h1>Packaged '+key+'</h1></main>',images:()=>JSON.stringify({'https://unmillondeanuncios.online/wp-content/uploads/test.webp':'design/test.webp'}),
    rendered:()=>{rendered++;},saveDraft:(text,identity)=>{
      saveCount++;if(saveResult)return saveResult;
      if(identity!==personal.identity||!identity)return 'login';
      const row=JSON.parse(text);row.id||='00000000-0000-0000-0000-000000000001';row.state='draft';
      saved.push({row:structuredClone(row),identity});personal.drafts[row.id]=row;return row.id;
    },
    sync(){},syncReads(){},language(code){state.lang=code;},night(){},catalog(){},clean(){},wifi(){},guide(){},read(){},notices(){},attach(){},visit(){},enqueue(){throw Error('No draft may be submitted by a refresh');}
  };
  function releaseStyle(name,css='body{color:rgb(1,2,3)}'){
    assert.ok(sheets.has(name),'Stylesheet request exists: '+name);sheets.get(name).resolve(Buffer.from(css));sheets.delete(name);
  }
  function start(){w.eval(script);}
  return {dom,w,state,personal,content,styles,images,sheets,start,releaseStyle,saved,set saveResult(value){saveResult=value;},get rendered(){return rendered;},get saves(){return saveCount;},get url(){return url;},set url(v){url=v;},get scroll(){return [x,y];},close(){dom.window.close();}};
}

test('initial readiness waits for the selected CSS and visible image decoding',async t=>{
  const f=fixture({image:true});t.after(()=>f.close());
  let finishDecode;
  f.images.set('design/test.webp',{complete:false,width:100,decode:new Promise(resolve=>finishDecode=resolve)});
  f.start();await until(()=>f.sheets.has('design/a.css'),'CSS should start loading');
  assert.equal(f.rendered,0);
  f.releaseStyle('design/a.css');
  await until(()=>f.w.document.querySelector('#local-content img'),'The public page should be staged');
  await pause(60);assert.equal(f.rendered,0,'An unfinished visible image keeps the welcome screen');
  f.images.get('design/test.webp').complete=true;
  f.w.document.querySelector('#local-content img').dispatchEvent(new f.w.Event('load'));
  await pause(30);assert.equal(f.rendered,0,'Decoded pixels are awaited too');
  finishDecode();await until(()=>f.rendered===1,'The completed visual should be revealed');
  assert.equal(f.w.document.querySelector('#live-design').getAttribute('href'),'design/a.css');
});

test('a downloaded revision replaces HTML and CSS together, retaining route and scroll',async t=>{
  const f=fixture();t.after(()=>f.close());f.start();await until(()=>f.sheets.has('design/a.css'),'Initial CSS');f.releaseStyle('design/a.css');await until(()=>f.rendered===1,'Initial render');
  f.url='https://unmillondeanuncios.online/planes-publicacion/';await f.w.routeFromDevice();f.w.scrollTo(0,735);
  const previousUrl=f.url,previousRenders=f.rendered;
  f.state.syncing=true;f.w.connectionChanged();
  f.content['/planes-publicacion/']='<main><h1>Plans two</h1></main>';f.styles['/planes-publicacion/']='design/b.css';
  Object.assign(f.state,{syncing:false,confirmed:true,revision:'two',contentUpdated:2});f.w.connectionChanged();
  await until(()=>f.sheets.has('design/b.css'),'Updated CSS');
  assert.match(f.w.document.querySelector('#local-content').textContent,/Plans one/);
  assert.equal(f.w.document.querySelector('#live-design').getAttribute('href'),'design/a.css');
  f.releaseStyle('design/b.css');await until(()=>f.rendered>previousRenders,'Updated render');
  assert.match(f.w.document.querySelector('#local-content').textContent,/Plans two/);
  assert.equal(f.w.document.querySelector('#live-design').getAttribute('href'),'design/b.css');
  assert.equal(f.url,previousUrl);assert.deepEqual(f.scroll,[0,735]);
});

test('a revision completed while startup CSS loads cannot pair new HTML with old CSS',async t=>{
  const f=fixture();t.after(()=>f.close());f.start();await until(()=>f.sheets.has('design/a.css'),'Delayed initial CSS');
  f.content['/']='<main><h1>Home two</h1></main>';f.styles['/']='design/b.css';Object.assign(f.state,{revision:'two',contentUpdated:2,confirmed:true});
  f.releaseStyle('design/a.css');await until(()=>f.sheets.has('design/b.css'),'The new revision must request its matching stylesheet');
  assert.equal(f.rendered,0);f.releaseStyle('design/b.css');await until(()=>f.rendered===1,'Consistent revision ready');
  assert.match(f.w.document.querySelector('#local-content').textContent,/Home two/);
  assert.equal(f.w.document.querySelector('#live-design').getAttribute('href'),'design/b.css');
  f.w.connectionChanged();await pause(50);assert.equal(f.rendered,1);
});

test('a changed stylesheet is revalidated even before the global revision marker changes',async t=>{
  const f=fixture();t.after(()=>f.close());f.start();await until(()=>f.sheets.has('design/a.css'),'Delayed initial CSS');
  f.content['/']='<main><h1>Matching new design</h1></main>';f.styles['/']='design/b.css';
  f.releaseStyle('design/a.css');await until(()=>f.sheets.has('design/b.css'),'Changed style mapping');f.releaseStyle('design/b.css');await until(()=>f.rendered===1,'Matching design ready');
  assert.match(f.w.document.querySelector('#local-content').textContent,/Matching new design/);
  assert.equal(f.w.document.querySelector('#live-design').getAttribute('href'),'design/b.css');
});

test('synchronization preserves an unsaved draft, selection and focused control',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.url='https://unmillondeanuncios.online/publicar/';await f.w.routeFromDevice();
  const title=f.w.document.querySelector('#field-title');title.value='Texto todavía sin guardar';title.focus();title.setSelectionRange(5,12);
  const count=f.rendered;Object.assign(f.state,{revision:'two',contentUpdated:2,confirmed:true});f.w.connectionChanged();await pause(80);
  assert.equal(f.w.document.querySelector('#field-title'),title);assert.equal(title.value,'Texto todavía sin guardar');
  assert.equal(f.w.document.activeElement,title);assert.equal(title.selectionStart,5);assert.equal(title.selectionEnd,12);
  assert.equal(f.rendered,count);assert.equal(f.saves,0);
});

test('a pending public refresh cannot replace a draft opened in the meantime',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.styles['/']='design/b.css';Object.assign(f.state,{revision:'two',contentUpdated:2,confirmed:true});f.w.connectionChanged();await until(()=>f.sheets.has('design/b.css'),'Delayed revision CSS');
  f.styles['/']='';f.url='https://unmillondeanuncios.online/publicar/';await f.w.routeFromDevice();
  const title=f.w.document.querySelector('#field-title');title.value='Borrador intacto';
  f.releaseStyle('design/b.css');await pause(80);
  assert.equal(f.w.document.querySelector('#field-title'),title);assert.equal(title.value,'Borrador intacto');assert.equal(f.saves,0);
});

test('a control focused while replacement CSS is loading keeps its new input',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.styles['/']='design/b.css';Object.assign(f.state,{revision:'two',contentUpdated:2,confirmed:true});f.w.connectionChanged();await until(()=>f.sheets.has('design/b.css'),'Delayed revision CSS');
  const input=f.w.document.createElement('input');f.w.document.querySelector('#local-content').append(input);input.value='Búsqueda en curso';input.focus();input.setSelectionRange(2,7);
  f.releaseStyle('design/b.css');await pause(80);
  assert.equal(f.w.document.activeElement,input);assert.equal(input.value,'Búsqueda en curso');assert.equal(input.selectionStart,2);assert.equal(input.selectionEnd,7);
  assert.equal(f.rendered,1);assert.equal(f.w.document.querySelector('#live-design').getAttribute('href'),null);
});

test('an open menu defers a revision until it closes',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.w.document.querySelector('#uma2266-menu-trigger').click();assert.equal(f.w.document.querySelector('#panel').open,true);
  f.content['/']='<main><h1>Home two</h1></main>';Object.assign(f.state,{revision:'two',contentUpdated:2,confirmed:true});f.w.connectionChanged();await pause(50);
  assert.match(f.w.document.querySelector('#local-content').textContent,/Home one/);
  f.w.document.querySelector('#panel').close();await until(()=>/Home two/.test(f.w.document.querySelector('#local-content').textContent),'Refresh after closing menu');
});

test('incomplete downloads and failed replacement CSS retain the existing page',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.content['/']='<main><h1>Incomplete</h1></main>';Object.assign(f.state,{revision:'two',contentUpdated:2,designReady:false});f.w.connectionChanged();await pause(50);
  assert.match(f.w.document.querySelector('#local-content').textContent,/Home one/);
  f.styles['/']='design/b.css';f.state.designReady=true;f.w.connectionChanged();await until(()=>f.sheets.has('design/b.css'),'Replacement CSS');
  f.sheets.get('design/b.css').reject(Error('Fixture: unavailable'));await pause(80);
  assert.match(f.w.document.querySelector('#local-content').textContent,/Home one/);assert.equal(f.rendered,1);
});

test('an unavailable startup stylesheet reveals the packaged fallback',async t=>{
  const f=fixture();t.after(()=>f.close());f.start();await until(()=>f.sheets.has('design/a.css'),'Initial CSS');
  f.sheets.get('design/a.css').reject(Error('Fixture: unavailable'));await until(()=>f.rendered===1,'Packaged fallback');
  assert.match(f.w.document.querySelector('#local-content').textContent,/Packaged home/);
  assert.equal(f.w.document.querySelector('#live-design').getAttribute('href'),null);
});

test('the actual native readiness probe rejects loading documents and unfinished visible images',()=>{
  const java=fs.readFileSync(path.join(root,'app/src/main/java/com/unmillondeanuncios/app/MobilePages.java'),'utf8');
  const probe=java.match(/VISIBLE_DOCUMENT\s*=\s*"""([\s\S]*?)"""/)[1];
  const dom=new JSDOM('<body><img></body>',{runScripts:'outside-only'});const w=dom.window;
  try{
    let ready='loading',complete=false,fontStatus='loaded';
    Object.defineProperty(w.document,'readyState',{get:()=>ready});Object.defineProperty(w.document,'fonts',{value:{get status(){return fontStatus;}}});
    const image=w.document.querySelector('img');image.getBoundingClientRect=()=>({width:100,height:100,left:0,top:0,right:100,bottom:100});
    Object.defineProperty(image,'complete',{get:()=>complete});
    assert.equal(w.eval(probe),false);ready='complete';assert.equal(w.eval(probe),false);
    complete=true;fontStatus='loading';assert.equal(w.eval(probe),false);fontStatus='loaded';assert.equal(w.eval(probe),true);
  }finally{dom.window.close();}
});


test('typing saves the current text and identity before blur, without submitting',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.url='https://unmillondeanuncios.online/publicar/';await f.w.routeFromDevice();
  const title=f.w.document.querySelector('#field-title');title.focus();title.value='Primer texto';
  title.dispatchEvent(new f.w.Event('input',{bubbles:true}));
  assert.equal(f.saved.length,1);assert.equal(f.saved[0].row.title,'Primer texto');
  assert.equal(f.saved[0].identity,'account-a-session-one');
  title.value='Primer texto y una corrección';title.dispatchEvent(new f.w.Event('input',{bubbles:true}));
  assert.equal(f.saved.length,2);assert.equal(f.saved[1].row.id,f.saved[0].row.id);
  assert.equal(f.saved[1].row.title,'Primer texto y una corrección');
  assert.equal(f.w.document.activeElement,title,'Saving does not rebuild or blur the editor');
  title.dispatchEvent(new f.w.Event('change',{bubbles:true}));f.w.flushDraft();
  assert.equal(f.saved.length,2,'An unchanged successful snapshot is not written again');
});

test('visibility, pagehide and the native pause hook flush a changed draft without publishing',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.url='https://unmillondeanuncios.online/publicar/';await f.w.routeFromDevice();
  const title=f.w.document.querySelector('#field-title');
  title.value='Texto al ocultar';Object.defineProperty(f.w.document,'hidden',{configurable:true,get:()=>true});
  f.w.document.dispatchEvent(new f.w.Event('visibilitychange'));
  assert.equal(f.saved.at(-1).row.title,'Texto al ocultar');
  title.value='Texto al salir';f.w.dispatchEvent(new f.w.Event('pagehide'));
  assert.equal(f.saved.at(-1).row.title,'Texto al salir');
  title.value='Texto al pausar';assert.equal(f.w.flushDraft(),true);
  assert.equal(f.saved.at(-1).row.title,'Texto al pausar');
});

test('a connection refresh never submits or replaces an actively autosaved draft',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.url='https://unmillondeanuncios.online/publicar/';await f.w.routeFromDevice();
  const title=f.w.document.querySelector('#field-title');title.value='Guardado mientras escribo';title.focus();
  title.dispatchEvent(new f.w.Event('input',{bubbles:true}));const writes=f.saved.length;
  Object.assign(f.state,{revision:'new',contentUpdated:12,confirmed:true});f.w.connectionChanged();await pause(60);
  assert.equal(f.w.document.querySelector('#field-title'),title);assert.equal(title.value,'Guardado mientras escribo');
  assert.equal(f.saved.length,writes);assert.equal(f.personal.drafts[f.saved[0].row.id].state,'draft');
});

test('a stale account editor cannot save or expose its text after another account signs in',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.url='https://unmillondeanuncios.online/publicar/';await f.w.routeFromDevice();
  const title=f.w.document.querySelector('#field-title');title.value='Texto privado de A';title.dispatchEvent(new f.w.Event('input',{bubbles:true}));
  const aDraft=structuredClone(f.saved[0].row);
  Object.assign(f.personal,{identity:'account-b-session',profile:{id:202,name:'B'},drafts:{}});
  title.value='Evento tardío de A';title.dispatchEvent(new f.w.Event('input',{bubbles:true}));await pause(70);
  assert.equal(f.saved.length,1,'The old identity was rejected instead of saving into B');
  assert.equal(aDraft.title,'Texto privado de A','Already saved work belongs to A');
  assert.equal(Object.keys(f.personal.drafts).length,0);assert.doesNotMatch(f.w.document.body.textContent,/Texto privado de A|Evento tardío de A/);
  const bTitle=f.w.document.querySelector('#field-title');assert.notEqual(bTitle,title);assert.equal(bTitle.value,'');
  bTitle.value='Borrador de B';bTitle.dispatchEvent(new f.w.Event('input',{bubbles:true}));
  assert.equal(f.saved.at(-1).identity,'account-b-session');assert.equal(f.saved.at(-1).row.title,'Borrador de B');
});

test('pending reauthentication clears private pixels before a delayed stylesheet can load',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.url='https://unmillondeanuncios.online/publicar/';await f.w.routeFromDevice();
  const title=f.w.document.querySelector('#field-title');title.value='Borrador cifrado';title.dispatchEvent(new f.w.Event('input',{bubbles:true}));
  const savedDraft=structuredClone(f.saved[0].row);
  Object.assign(f.personal,{identity:'',profile:null,drafts:{},sessionPending:true});f.styles['/']='design/auth.css';
  const pending=f.w.accountChanged();
  assert.equal(f.w.document.querySelector('#field-title'),null,'Private controls disappear synchronously');
  await until(()=>f.sheets.has('design/auth.css'),'Delayed design');f.releaseStyle('design/auth.css');await pending;
  assert.equal(f.w.document.querySelector('#field-title'),null);
  Object.assign(f.personal,{identity:'account-a-session-two',profile:{id:101,name:'A'},drafts:{[savedDraft.id]:savedDraft},sessionPending:false});
  await f.w.accountChanged();
  const draftButton=[...f.w.document.querySelectorAll('#local-content button')].find(b=>b.textContent.includes('Borrador cifrado'));
  assert.ok(draftButton,'The restored identity exposes its saved draft');draftButton.click();await pause(70);
  assert.equal(f.w.document.querySelector('#field-title').value,'Borrador cifrado');
});

test('failed persistence is not acknowledged or treated as an unchanged saved snapshot',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.url='https://unmillondeanuncios.online/publicar/';await f.w.routeFromDevice();
  const title=f.w.document.querySelector('#field-title');title.value='Debe reintentarse';f.saveResult='error';
  title.dispatchEvent(new f.w.Event('input',{bubbles:true}));assert.equal(f.saved.length,0);
  assert.equal(f.w.flushDraft(),false);f.saveResult='';assert.equal(f.w.flushDraft(),true);
  assert.equal(f.saved[0].row.title,'Debe reintentarse');
});


test('a failed save keeps the edited text open when navigation is requested',async t=>{
  const f=fixture({style:''});t.after(()=>f.close());f.start();await until(()=>f.rendered===1,'Initial render');
  f.url='https://unmillondeanuncios.online/publicar/';await f.w.routeFromDevice();
  const title=f.w.document.querySelector('#field-title');title.value='Todavía pendiente de guardar';f.saveResult='error';
  title.dispatchEvent(new f.w.Event('input',{bubbles:true}));
  f.url='https://unmillondeanuncios.online/planes-publicacion/';await f.w.routeFromDevice();
  assert.equal(f.w.document.querySelector('#field-title'),title);assert.equal(title.value,'Todavía pendiente de guardar');
  assert.equal(f.url,'https://unmillondeanuncios.online/publicar/');assert.equal(f.saved.length,0);
  f.saveResult='';f.url='https://unmillondeanuncios.online/planes-publicacion/';await f.w.routeFromDevice();
  assert.equal(f.saved[0].row.title,'Todavía pendiente de guardar');assert.match(f.w.document.querySelector('#local-content').textContent,/Plans one/);
});
