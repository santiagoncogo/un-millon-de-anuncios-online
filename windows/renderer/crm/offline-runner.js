/* Shared foreground/background CRM runner. No DOM, credentials, timers or platform APIs. */
(function(root,factory){
  'use strict';
  if(typeof module==='object' && module.exports)module.exports=factory(require('./offline-core.js'));
  else root.UMAMSVOfflineRunner=factory(root.UMAMSVOfflineCore);
})(typeof globalThis!=='undefined'?globalThis:this,function(Core){
  'use strict';
  function fail(code,message,status){return Core.failure(code,message,status);}
  function progress(options,value){try{if(options.onProgress)options.onProgress(value);}catch(_){}}
  function route(entity){return entity==='admin_proposals'?'admin-proposals':entity;}
  function privateFailure(error){return error && (error.status===401 || error.status===403 || ['identity','locked','login','suspended','permission_changed','uma_local_locked','uma_crm_offline_identity','uma_crm_offline_permissions_changed','uma_native_identity_changed','uma_native_locked','uma_native_permission_changed'].indexOf(error.code)>=0);}
  function transient(error){return !error.status || error.status>=500 || [408,425,429].indexOf(error.status)>=0;}
  function details(error){return {code:String(error.code || 'download'),message:String(error.message || 'No se ha podido actualizar esta sección.').slice(0,1000),status:Number(error.status)||0};}
  async function prepare(options){
    var engine=options.engine,transport=options.transport,guard=options.guard || async function(){},model=await engine.read();
    var entities=(Core.readableEntities || Core.entities).filter(function(entity){return entity==='notifications'?!!model.boot.permissions.tasks:!!model.boot.permissions[entity];});
    var maximum=Math.min(10000,Math.max(100,Number(options.maxRecords)||10000)),maxPages=Math.ceil(maximum/100),concurrency=Math.min(4,Math.max(1,Number(options.concurrency)||2));
    var report={attemptedAt:new Date().toISOString(),completedAt:null,complete:false,sections:{},errors:[]};
    for(var index=0;index<entities.length;index++){
      var entity=entities[index];await guard();progress(options,{phase:'downloading',entity:entity,index:index+1,sections:entities.length,page:0,pages:0,loaded:0,total:0});
      try{
        var snapshot=await engine.entitySnapshot(entity);await guard();
        var first=await transport(route(entity)+'?per_page=100&page=1','GET'),total=Number(first && first.total),pages=Number(first && first.pages);
        if(!first || !Array.isArray(first.items) || !Number.isSafeInteger(total) || total<0 || !Number.isSafeInteger(pages) || pages<1 || pages!==Math.max(1,Math.ceil(total/100)))throw fail('incomplete','La respuesta de descarga está incompleta. Se conserva la copia anterior.');
        if(total>maximum || pages>maxPages)throw fail('download_limit','La sección supera el límite de registros de esta copia. Los datos anteriores y la cola se conservan.');
        var items=first.items.slice(),loaded=items.length;progress(options,{phase:'downloading',entity:entity,index:index+1,sections:entities.length,page:1,pages:pages,loaded:loaded,total:total});
        for(var page=2;page<=pages;page+=concurrency){
          var batch=[];for(var offset=0;offset<concurrency && page+offset<=pages;offset++)batch.push(page+offset);
          var results=await Promise.all(batch.map(async function(number){
            await guard();var next=await transport(route(entity)+'?per_page=100&page='+number,'GET');await guard();
            if(!next || !Array.isArray(next.items) || Number(next.total)!==total || Number(next.pages)!==pages || (next.page!=null && Number(next.page)!==number))throw fail('incomplete','Los registros cambiaron durante la descarga. Se conserva la copia anterior.');
            return next.items;
          }));
          results.forEach(function(rows){items=items.concat(rows);loaded+=rows.length;});progress(options,{phase:'downloading',entity:entity,index:index+1,sections:entities.length,page:Math.min(pages,page+batch.length-1),pages:pages,loaded:loaded,total:total});
        }
        await guard();await engine.replaceEntity(entity,items,total,snapshot);report.sections[entity]={complete:true,total:total,checkedAt:new Date().toISOString()};
      }catch(error){
        if(privateFailure(error) || error.code==='uma_native_paused')throw error;
        var issue=details(error);issue.entity=entity;report.sections[entity]={complete:false,error:issue};report.errors.push(issue);
        // An unavailable connection cannot be repaired by downloading every remaining module.
        if(transient(error) && error.code!=='download_limit' && error.code!=='incomplete')break;
      }
    }
    var extras=[['settings','settings'],['activity','website']].filter(function(item){return !!model.boot.permissions[item[1]];});
    if(!report.errors.length)for(var extra of extras){
      try{await guard();var snapshot=await transport(extra[0],'GET');await guard();snapshot=Core.copy(snapshot);snapshot._snapshotAt=new Date().toISOString();await engine.remember(extra[0],snapshot);report.sections[extra[0]]={complete:true,checkedAt:snapshot._snapshotAt,snapshot:true};}
      catch(error){if(privateFailure(error) || error.code==='uma_native_paused')throw error;var issue=details(error);issue.entity=extra[0];report.sections[extra[0]]={complete:false,error:issue};report.errors.push(issue);if(transient(error))break;}
    }
    report.complete=entities.concat(extras.map(function(item){return item[0];})).every(function(entity){return !!(report.sections[entity] && report.sections[entity].complete);});
    if(report.complete)report.completedAt=new Date().toISOString();
    await guard();await engine.change(function(current){current.preparation=Core.copy(report);if(report.complete)current.preparedAt=report.completedAt;return current;});
    progress(options,{phase:report.complete?'ready':'partial',preparation:Core.copy(report)});return report;
  }
  async function run(options){
    if(!options || !options.engine || typeof options.transport!=='function')throw fail('runner','No se ha preparado el motor de sincronización.');
    var engine=options.engine,guard=options.guard || async function(){},initial=await engine.read(),owner=Number(initial.boot.user.id);
    async function identity(){await guard();var current=await engine.read();if(Number(current.boot.user.id)!==owner)throw fail('identity','La cuenta cambió durante la sincronización.');}
    async function transport(path,method,data){await guard();var result=await options.transport(path,method || 'GET',data);await guard();return result;}
    async function bootstrap(){var value=await transport('bootstrap','GET');if(!value || !value.user || Number(value.user.id)!==owner)throw fail('identity','La respuesta del servidor pertenece a otra cuenta.');await engine.storeBootstrap(value);try{if(options.onBootstrap)options.onBootstrap(value);}catch(_){}return value;}
    progress(options,{phase:'checking'});await identity();var context=options.context || await transport('context','GET');
    if(!context || context.schema!==1 || !context.user || Number(context.user.id)!==owner)throw fail('identity','La cuenta del servidor no coincide con la copia local.');
    if(!context.auth || context.auth.unlocked!==true)throw fail('uma_crm_unlock','Confirma tu acceso al servidor para sincronizar el CRM.',401);
    await bootstrap();progress(options,{phase:'syncing'});var result=await engine.sync(transport,identity);
    // A snapshot failure after acknowledged commands must not misreport those writes as failed.
    var preparation=null,refreshError=null;
    if(options.prepare!==false)try{preparation=await prepare(Object.assign({},options,{transport:transport,guard:guard}));}catch(error){if(privateFailure(error) || error.code==='uma_native_paused')throw error;preparation={complete:false,sections:{},errors:[details(error)]};}
    try{await bootstrap();}catch(error){if(privateFailure(error) || error.code==='uma_native_paused')throw error;refreshError=details(error);}
    await identity();var final=await engine.read();
    return {sent:result.sent,pending:final.queue.length,review:final.queue.filter(function(op){return op.phase==='review';}).length,preparation:preparation,refreshError:refreshError,complete:(!preparation || preparation.complete) && !refreshError};
  }
  return {run:run,prepare:prepare,route:route};
});
