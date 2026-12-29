'use strict'
const res = [];
function check(ok, label) {if(!ok)throw Error(label); res.push(label)}
const normal={role:'editor',auth:true,canEdit:true,type:'post',market:true,state:'pending',secret:false,restriction:'',body:true};
const allowed=x=>x.auth && ['editor','administrator'].includes(x.role) && x.canEdit && !x.secret && (x.type==='mv_listing'||x.type==='post'&&x.market);
const valid=(x,state)=>allowed(x) && x.state===state && !x.restriction;
const submit=x=>valid(x,'draft') && x.body && x.fresh && x.lock ? 'pending' : x.state;
const verify=(x,r)=>r.id===x.id && r.saved===true && r.state==='publish' && valid(x,'publish');
const page=(arr,n)=>arr.filter(x=>allowed(x)&&x.state==='pending').slice((n-1)*20,n*20);
for(const role of ['administrator','editor']){
 for (const type of ['mv_listing','post']) {
  const x={...normal,role,type,id:12};
  check(page([x],1).length===1,role+' · '+type+' · pendiente');
  check(!page([{...x,state:'draft'}],1).length,role+' · '+type+' · borrador fuera de la cola');
  const y={...x,state:'draft',fresh:true,lock:true};
  check(submit(y)==='pending',role+' · '+type+' · paso manual a pendientes');
  check(submit({...y,lock:false})==='draft',role+' · '+type+' · bloqueo ocupado');
  check(submit({...y,fresh:false})==='draft',role+' · '+type+' · revisión anterior');
  const z={...x,state:'publish'},r={id:12,state:'publish',saved:true};
  check(verify(z,r),role+' · '+type+' · confirmación');
  check(!verify(x,r),role+' · '+type+' · sigue pendiente');
  check(!verify(z,{...r,id:13}),role+' · '+type+' · ID incorrecto');
  check(!verify(z,{...r,state:'draft'}),role+' · '+type+' · respuesta de borrador');
  check(!verify(z,{...r,saved:false}),role+' · '+type+' · sin guardar');
 }
}
for(const restriction of ['mv_expired','mv_suspended','mv_rejected_at','mv_archived','vencido']){
 check(submit({...normal,restriction,state:'draft',fresh:true,lock:true})==='draft','Conservar restricciones · '+restriction)
}
for (const mod of [{role:'subscriber'},{auth:false},{type:'page'},{market:false},{canEdit:false},{secret:true}]){
 const x={...normal,...mod};
 check(!page([x],1).length,'Sin acceso · '+JSON.stringify(mod))
}
let l=Array.from({length:41},(_,id)=>({...normal,id}));
l.unshift(...Array.from({length:35},(_,id)=>({...normal,id,market:false})));
check(page(l,1).length===20 && page(l,1)[0].id===0,'Primeros veinte anuncios sin entradas comunes');
check(page(l,2).length===20 && page(l,2)[0].id===20,'Segunda página');
check(page(l,3).length===1 && page(l,3)[0].id===40,'Última página');
console.log(res.length+' casos simulados superados.');
