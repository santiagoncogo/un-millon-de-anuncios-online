// Isolated regression test for the exact loaded first-paint ticker controller.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const path = require('node:path');
const {test} = require('node:test');
const source=fs.readFileSync(path.join(__dirname,'header-b.js'),'utf8');
const start=source.indexOf('  function initAnnouncementStrip() {');
const end=source.indexOf('  var lastContactFocus',start);
assert(start>=0&&end>start);
const code=source.slice(start,end);
function harness({ready='loading',reduced=false,staticMotion=false}={}){
 const handlers={};const events=(target)=>({addEventListener:(name,fn)=>{handlers[target+':'+name]=fn}});
 const track={style:{}};const span={textContent:''};const control={...events('control'),setAttribute(){},getAttribute(){return 'label'},querySelector(){return span}};
 const loop={getBoundingClientRect:()=>({width:600})};const viewport={};
 const strip={...events('strip'),getAttribute:(n)=>n==='data-motion'&&staticMotion?'static':n==='data-speed'?'42':null,querySelector:(q)=>({'.umahb-announcement-track':track,'.umahb-announcement-loop':loop,'.umahb-announcement-viewport':viewport,'[data-umahb-ticker-pause]':control})[q],classList:{toggle(){}}};
 const frames=new Map();let id=0;const timers=[];const doc={...events('doc'),hidden:false,readyState:ready,getElementById:()=>strip};const motion={matches:reduced,...events('motion')};const win={...events('win'),matchMedia:()=>motion,requestAnimationFrame(fn){frames.set(++id,fn);return id},cancelAnimationFrame(i){frames.delete(i)},setTimeout(fn,delay){timers.push({fn,delay});return timers.length}};
 vm.runInNewContext(code,{window:win,document:doc});return {handlers,frames,timers,track,doc,motion,span};
}
test('no motion before load or during the 1600ms grace period',()=>{const h=harness();assert.equal(h.frames.size,0);assert.equal(h.timers.length,0);h.handlers['win:load']();assert.equal(h.timers[0].delay,1600);assert.equal(h.frames.size,0);h.timers[0].fn();assert.equal(h.frames.size,1)});
test('after loading, movement is preserved; manual pause cancels it',()=>{const h=harness({ready:'complete'});assert.equal(h.frames.size,0);h.timers[0].fn();let [id,cb]=h.frames.entries().next().value;h.frames.delete(id);cb(100);[id,cb]=h.frames.entries().next().value;h.frames.delete(id);cb(116);assert.match(h.track.style.transform,/translate3d\(-0\.672px/);h.handlers['control:click']();assert.equal(h.frames.size,0);assert.equal(h.span.textContent,'▶');h.handlers['control:click']();assert.equal(h.frames.size,1)});
test('reduced motion and explicit static mode never schedule animation',()=>{for(const options of [{reduced:true},{staticMotion:true}]){const h=harness({...options,ready:'complete'});h.timers[0].fn();assert.equal(h.frames.size,0);assert.equal(h.track.style.transform,'none')}});
test('a hidden tab does not consume animation frames',()=>{const h=harness({ready:'complete'});h.doc.hidden=true;h.timers[0].fn();assert.equal(h.frames.size,0);h.doc.hidden=false;h.handlers['doc:visibilitychange']();assert.equal(h.frames.size,1);h.doc.hidden=true;h.handlers['doc:visibilitychange']();assert.equal(h.frames.size,0)});
