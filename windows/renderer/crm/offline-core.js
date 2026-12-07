/* UMA CRM 1.3 — durable commands. No network, credentials or DOM in this module. */
(function (root, factory) {
  'use strict';
  if (typeof module === 'object' && module.exports) module.exports = factory();
  else root.UMAMSVOfflineCore = factory();
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';
  var ENTITIES = ['contacts','products','documents','ledger','tasks','stock','notifications','admin_proposals'];
  var READABLE = ENTITIES.concat(['audit']);
  var FIELDS = {
    contacts: 'name company phone email country address notes type owner_id version',
    products: 'name sku type unit unit_price cost_price stock_tracked low_stock_milli notes owner_id version',
    documents: 'title type contact_id source due_date tax_bps notes lines owner_id version',
    ledger: 'kind amount category entry_date source payment_method contact_id document_id notes owner_id version',
    tasks: 'title due_at due_date priority status assignee_id assigned_to contact_id document_id notes owner_id version',
    stock: 'product_id type quantity_milli reason',
    notifications: 'all ids',
    admin_proposals: 'kind payload base_revision'
  };
  function copy(value) { return value == null ? value : JSON.parse(JSON.stringify(value)); }
  function failure(code, message, status) { var e = new Error(message); e.code = code; e.status = status || 0; return e; }
  function uuid() {
    if (!globalThis.crypto || !globalThis.crypto.getRandomValues) throw failure('crypto','Este dispositivo no dispone de almacenamiento seguro.');
    if (globalThis.crypto.randomUUID) return globalThis.crypto.randomUUID();
    var a = new Uint8Array(16); globalThis.crypto.getRandomValues(a); a[6] = (a[6] & 15) | 64; a[8] = (a[8] & 63) | 128;
    var h = Array.from(a, function (b) { return b.toString(16).padStart(2,'0'); }).join('');
    return h.slice(0,8)+'-'+h.slice(8,12)+'-'+h.slice(12,16)+'-'+h.slice(16,20)+'-'+h.slice(20);
  }
  function bootCopy(boot) {
    if (!boot || !boot.user || !Number.isSafeInteger(Number(boot.user.id)) || Number(boot.user.id) < 1 || !boot.permissions || !boot.offline || boot.offline.schema !== 1 || boot.offline.idempotent !== true) throw failure('unsupported','El servidor debe actualizar el CRM antes de preparar la copia offline.');
    var out = {}; ['user','permissions','summary','counts','currency','company_name','company','default_tax_bps','server_time','timezone','enums','offline'].forEach(function (k) { if (boot[k] !== undefined) out[k] = copy(boot[k]); });
    return out;
  }
  function create(boot) {
    return {schema:1,boot:bootCopy(boot),records:{},queries:{},coverage:{},drafts:{},queue:[],aliases:{},receipts:{},nextTemp:-1,checkedAt:new Date().toISOString(),preparedAt:null};
  }
  function valid(model) { if (!model || model.schema !== 1 || !Array.isArray(model.queue) || !model.records) throw failure('vault_invalid','La copia local no es válida. Se conserva sin sobrescribirla.'); bootCopy(model.boot); return model; }
  function canonical(path) { var url = new URL(path,'https://crm.invalid/'); url.searchParams.delete('language'); url.searchParams.sort(); return url.pathname.replace(/^\//,'') + (url.search ? url.search : ''); }
  function parts(path) { var u = new URL(path,'https://crm.invalid/'); return {path:u.pathname.replace(/^\//,''),query:u.searchParams}; }
  function permitted(m, entity, write) {
    return entity === 'notifications' ? !!m.boot.permissions.tasks : !!m.boot.permissions[entity + (write ? '_write' : '')];
  }
  function permissionKey(boot) {
    return JSON.stringify([boot.user.level,Object.keys(boot.permissions).filter(function(key){return !!boot.permissions[key];}).sort()]);
  }
  function permissionReduced(before,after){
    if(Object.keys(before.permissions).some(function(key){return !!before.permissions[key] && !after.permissions[key];}))return true;
    var ranks={viewer:0,operator:1,commercial:2,manager:3,director:4};
    return before.user.level!==after.user.level && (ranks[before.user.level]==null || ranks[after.user.level]==null || ranks[after.user.level]<ranks[before.user.level]);
  }
  function safeRecord(m, entity, record) {
    if (!record || !permitted(m,entity,false)) return null;
    var row=copy(record), uid=Number(m.boot.user.id);
    if (entity==='notifications' && Number(row.user_id)!==uid) return null;
    if (['contacts','documents','ledger','tasks','admin_proposals'].indexOf(entity)>=0 && !m.boot.permissions.all_records &&
        Number(row.owner_id)!==uid && !(entity==='tasks' && Number(row.assignee_id || row.assigned_to)===uid)) return null;
    if(entity==='admin_proposals' && (row.kind==='settings'?!m.boot.permissions.settings:row.kind==='access_request'?!m.boot.permissions.access_requests:true))return null;
    if (entity==='documents' && row.type==='purchase' && !m.boot.permissions.costs) return null;
    if (entity==='products' && !m.boot.permissions.costs) delete row.cost_price;
    return row;
  }
  function receiptSummary(item) {
    if (!item) return null;
    var out={id:Number(item.id)};
    if(Number.isSafeInteger(Number(item.version)) && Number(item.version)>0) out.version=Number(item.version);
    return out;
  }
  function readTargets(op, id) { return (op.readIds || op.data.ids || []).map(Number).indexOf(Number(id))>=0; }
  function localCounts(m) {
    var counts=copy(m.boot.counts || {});
    if(m.coverage.notifications && m.coverage.notifications.complete && permitted(m,'notifications',false)) counts.unread=Object.values(overlay(m,'notifications')).filter(function(r){return !r.read_at;}).length;
    return counts;
  }
  function cleanData(entity, action, data) {
    if (!data || typeof data !== 'object' || Array.isArray(data)) throw failure('invalid','Revisa los campos de la ficha.');
    var fields = action === 'action' ? 'action reason version' : action === 'archive' ? 'version' : FIELDS[entity], out = {};
    fields.split(' ').forEach(function (k) { if (Object.prototype.hasOwnProperty.call(data,k)) out[k] = copy(data[k]); });
    if(entity==='admin_proposals'){
      if(['settings','access_request'].indexOf(out.kind)<0 || !out.payload || typeof out.payload!=='object' || Array.isArray(out.payload))throw failure('invalid','Revisa el tipo y los campos de la propuesta administrativa.');
      if(Object.keys(data).some(function(key){return ['kind','payload','base_revision','request_key','_uma_local_draft'].indexOf(key)<0;}))throw failure('invalid','La propuesta contiene un campo no permitido.');
      var allowed=(out.kind==='settings'?'company_name address phone email website tax_bps low_stock_notifications due_task_notifications':'first_name last_name email phone reason language consent').split(' '),payload={};
      Object.keys(out.payload).forEach(function(key){
        var value=out.payload[key],booleanField=['low_stock_notifications','due_task_notifications','consent'].indexOf(key)>=0;
        if(allowed.indexOf(key)<0 || (booleanField?typeof value!=='boolean':key==='tax_bps'?!Number.isSafeInteger(value) || value<0 || value>10000:typeof value!=='string'))throw failure('invalid','Revisa el tipo y los campos de la propuesta administrativa.');
        payload[key]=copy(value);
      });out.payload=payload;
      if(out.kind==='settings' && (typeof out.base_revision!=='string' || !/^[a-f0-9]{64}$/.test(out.base_revision)) || out.kind==='access_request' && out.base_revision!==undefined && (typeof out.base_revision!=='string' || out.base_revision!==''))throw failure('settings_revision','Descarga la configuración actual antes de preparar una propuesta.');
      if(!Object.keys(payload).length || out.kind==='settings' && payload.company_name!==undefined && !payload.company_name.trim() || out.kind==='access_request' && (!payload.first_name || !payload.first_name.trim() || !payload.last_name || !payload.last_name.trim() || !payload.email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(payload.email) || payload.language!==undefined && ['es','en','fr','pt','zh','ar'].indexOf(payload.language)<0))throw failure('invalid','Revisa los campos de la ficha.');
      if(out.kind==='access_request' && out.payload.consent!==true)throw failure('consent','Confirma la autorización de la persona antes de registrar la solicitud.');
    }
    if (out.lines) {
      if(!Array.isArray(out.lines)) throw failure('invalid','Revisa las líneas del documento.');
      out.lines = out.lines.map(function (line) { if(!line || typeof line!=='object') throw failure('invalid','Revisa las líneas del documento.'); var l={}; ['product_id','description','quantity_milli','unit_price'].forEach(function (k) { if (line[k] !== undefined) l[k] = copy(line[k]); }); return l; });
    }
    if (JSON.stringify(out).length > 250000) throw failure('limit','Esta ficha supera el tamaño permitido para la cola local.');
    return out;
  }
  function command(path, data) {
    var p = parts(path).path.split('/'), entity = p[0]==='admin-proposals'?'admin_proposals':p[0];
    if (ENTITIES.indexOf(entity) < 0) return null;
    if(entity==='admin_proposals')return p.length===1?{entity:entity,id:0,action:'save',data:cleanData(entity,'save',data)}:null;
    if (entity === 'notifications') return p.length === 2 && p[1] === 'read' ? {entity:entity,id:0,action:'read',data:cleanData(entity,'read',data)} : null;
    if (p.length > 3 || (p[1] && !/^-?[1-9]\d*$/.test(p[1]))) return null;
    var action = p[2] || 'save';
    if (['save','action','archive'].indexOf(action) < 0) return null;
    if (action === 'archive' && ['contacts','products'].indexOf(entity) < 0) return null;
    if (action === 'action' && ['documents','ledger'].indexOf(entity) < 0) return null;
    if (entity === 'stock' && (p.length !== 1 || action !== 'save')) return null;
    return {entity:entity,id:Number(p[1]) || 0,action:action,data:cleanData(entity,action,data)};
  }
  function alias(m, entity, id) { return Number(m.aliases[entity + '/' + id]) || Number(id); }
  function overlay(m, entity) {
    var map = copy(m.records[entity] || {});
    m.queue.forEach(function (op) {
      if (op.entity !== entity || op.phase === 'cancelled' || op.scopeReview) return;
      if (op.action === 'read') { Object.keys(map).forEach(function (id) { if (readTargets(op,id)) { map[id].read_at = op.createdAt; map[id]._offlinePending = true; } }); return; }
      var id = alias(m,entity,op.localId), old = map[id] || {id:id,version:0,owner_id:Number(m.boot.user.id),created_at:op.createdAt,status:entity === 'contacts' || entity === 'products' ? 'active' : entity === 'tasks' ? 'open' : entity==='admin_proposals'?'pending':'draft'};
      if (op.action === 'save') old = Object.assign(old,copy(op.data));
      // Posting, stock changes, approval and archive are proposals until a server receipt.
      old.id=id; old._offlinePending=true; old._offlinePhase=op.phase; old._offlineOperation=op.operation_id;
      if (op.action !== 'save') old._offlineAction=op.data.action || op.action;
      if (entity === 'documents' && op.action === 'save') {
        old.subtotal=(old.lines || []).reduce(function (n,l) { return n + Math.round(Number(l.quantity_milli)*Number(l.unit_price)/1000); },0);
        old.tax=Math.round(old.subtotal*Number(old.tax_bps || 0)/10000); old.total=old.subtotal+old.tax;
      }
      map[id]=old;
    });
    Object.keys(map).forEach(function(id){var safe=safeRecord(m,entity,map[id]);if(safe)map[id]=safe;else delete map[id];});
    return map;
  }
  function localGet(m, path) {
    valid(m); var p=parts(path), route=p.path.split('/'), entity=route[0]==='admin-proposals'?'admin_proposals':route[0], q=p.query;
    if (entity === 'bootstrap') return Object.assign(copy(m.boot),{counts:localCounts(m),_offline:true,_checkedAt:m.checkedAt});
    if (entity === 'status') return {counts:localCounts(m),_offline:true};
    if(entity==='export')return localExport(m,q);
    if (READABLE.indexOf(entity) >= 0) {
      if (!permitted(m,entity,false)) throw failure('forbidden','Tu cuenta no tiene permiso para esta sección.',403);
      var map=overlay(m,entity);
      if (route[1] && /^-?\d+$/.test(route[1])) {
        var item=map[alias(m,entity,route[1])];
        if (!item) throw failure('not_downloaded','Esta ficha todavía no está en la copia local. Conecta para descargarla.');
        return {item:copy(item),_offline:true};
      }
      var search=(q.get('q') || '').toLocaleLowerCase(), rows=Object.values(map).filter(function (r) {
        if (search && [r.name,r.company,r.phone,r.email,r.title,r.sku,r.reference,r.notes,r.reason,r.action,r.kind].join(' ').toLocaleLowerCase().indexOf(search)<0) return false;
        if (['status','type','kind','source','category','owner_id','product_id'].some(function (key) { return q.get(key) && String(r[entity==='audit' && key==='owner_id'?'actor_id':key]) !== q.get(key); })) return false;
        if (q.get('unread') && r.read_at) return false;
        if (entity === 'documents' && !m.boot.permissions.costs && r.type === 'purchase') return false;
        var d=String(entity === 'ledger' ? r.entry_date || '' : r.created_at || '').slice(0,10);
        return !(q.get('date_from') && d < q.get('date_from')) && !(q.get('date_to') && d > q.get('date_to'));
      }).sort(function (a,b) { if (a.id < 0 || b.id < 0) return a.id < 0 && b.id < 0 ? a.id-b.id : a.id < 0 ? -1 : 1; return b.id-a.id; });
      var per=Math.min(100,Math.max(1,Number(q.get('per_page')) || 25)), page=Math.max(1,Number(q.get('page')) || 1), coverage=m.coverage[entity];
      return {items:copy(rows.slice((page-1)*per,page*per)),total:rows.length,page:page,pages:Math.max(1,Math.ceil(rows.length/per)),_offline:true,_complete:!!(coverage && coverage.complete),_checkedAt:coverage && coverage.checkedAt};
    }
    var required={settings:'settings',activity:'website',audit:'audit'}[entity];
    if(required && !m.boot.permissions[required]) throw failure('forbidden','Tu cuenta no tiene permiso para esta sección.',403);
    if (m.queries[canonical(path)]) return Object.assign(copy(m.queries[canonical(path)]),{_offline:true});
    if (entity === 'users') return {items:[],total:0,pages:1,page:1,_offline:true,_complete:false};
    throw failure('not_downloaded','Esta consulta necesita conexión. Tus fichas y borradores locales siguen disponibles.');
  }
  function localExport(m,q){
    var entity=q.get('entity');if(!m.boot.permissions.export || READABLE.indexOf(entity)<0 || !permitted(m,entity,false))throw failure('forbidden','Tu cuenta no puede exportar esta sección.',403);
    var filter=new URLSearchParams(q);filter.delete('entity');filter.set('per_page','100');var rows=[],page=1,result;
    do{filter.set('page',String(page));result=localGet(m,(entity==='admin_proposals'?'admin-proposals':entity)+'?'+filter.toString());rows=rows.concat(result.items);page++;}while(page<=result.pages && rows.length<15000);
    var fields={contacts:'id name type company phone email country address notes status version owner_id',products:'id name sku type unit unit_price stock_milli low_stock_milli notes status version',documents:'id reference title type contact_id source due_date subtotal tax total status version owner_id lines',ledger:'id kind amount category entry_date source payment_method contact_id document_id status reversal_of version owner_id notes',tasks:'id title due_at priority status assignee_id contact_id document_id version owner_id notes',stock:'id product_id type quantity_milli stock_after_milli reason created_at',notifications:'id title message type read_at created_at',audit:'id actor_id action entity entity_id summary created_at',admin_proposals:'id kind status base_revision payload decision_note reviewed_at result version owner_id'}[entity].split(' ');
    fields.push('local_state','copy_complete');function csv(value){if(value==null)return '""';var text=typeof value==='object'?JSON.stringify(value):String(value);if(typeof value!=='number' && (/^[\s\ufeff]*[=+\-@]/.test(text) || /^[\t\r\n]/.test(text)))text="'"+text;return '"'+text.replace(/"/g,'""')+'"';}
    var lines=[fields.map(csv).join(',')];rows.forEach(function(row){var item=copy(row);item.local_state=row._offlinePending?(row._offlinePhase==='review'?'review':'pending'):'confirmed';item.copy_complete=result._complete?'yes':'no';lines.push(fields.map(function(key){return csv(item[key]);}).join(','));});
    return {content:'\ufeff'+lines.join('\r\n')+'\r\n',mime:'text/csv;charset=utf-8',filename:'crm-local-'+entity+'-'+new Date().toISOString().slice(0,10)+'.csv',truncated:page<=result.pages,_offline:true,_complete:result._complete,rows:rows.length};
  }
  function refs(op) {
    var out=[]; ['contact_id','document_id','product_id'].forEach(function (k) { if (Number(op.data[k]) < 0) out.push([k.replace('_id','') + 's',Number(op.data[k])]); });
    (op.data.lines || []).forEach(function (line) { if (Number(line.product_id)<0) out.push(['products',Number(line.product_id)]); });
    return out;
  }
  function resolveData(m, op) {
    var data=copy(op.data);
    ['contact_id','document_id','product_id'].forEach(function (k) { if (Number(data[k])<0) data[k]=alias(m,k.replace('_id','')+'s',data[k]); });
    (data.lines || []).forEach(function (line) { if (Number(line.product_id)<0) line.product_id=alias(m,'products',line.product_id); });
    if (op.after) {
      var receipt=m.receipts[op.after]; if (!receipt) return null;
      if (receipt.item && receipt.item.version) data.version=receipt.item.version;
    }
    if (refs({data:data}).length) return null;
    return data;
  }
  function Engine(vault, onChange) { this.vault=vault; this.onChange=onChange || function () {}; this.syncing=null; }
  Engine.prototype.read=async function () { return valid((await this.vault.read()).value); };
  Engine.prototype.change=async function (fn) {
    var value=await this.vault.change(function (m) { valid(m); return fn(m) || m; });
    // A presentation callback cannot turn an already durable save into a failed save.
    try { this.onChange(value); } catch (_) {}
    return value;
  };
  Engine.prototype.storeBootstrap=async function (boot) {
    var safe=bootCopy(boot);
    return this.change(function (m) {
      if (Number(m.boot.user.id)!==Number(safe.user.id)) throw failure('identity','La cuenta ha cambiado. La cola anterior queda protegida.');
      // A verified permission downgrade must never expose the old wider copy.
      if (permissionKey(m.boot)!==permissionKey(safe)) {
        if(permissionReduced(m.boot,safe)){
          m.records={}; m.queries={}; m.coverage={};
          m.quarantinedDrafts=Object.assign(m.quarantinedDrafts || {},m.drafts); m.drafts={};
          m.queue.forEach(function (op) { op.phase='review'; op.scopeReview=true; op.definitive=false; op.error='Han cambiado tus permisos. La operación anterior queda protegida para revisión.'; });
          Object.keys(m.receipts).forEach(function(k){m.receipts[k].item=receiptSummary(m.receipts[k].item);});
        }else{Object.keys(m.coverage).forEach(function(entity){m.coverage[entity].complete=false;});}
      }
      m.boot=safe; m.checkedAt=new Date().toISOString(); return m;
    });
  };
  Engine.prototype.get=async function (path) { return localGet(await this.read(),path); };
  Engine.prototype.remember=async function (path,result) {
    var route=parts(path).path.split('/'), entity=route[0]==='admin-proposals'?'admin_proposals':route[0];
    if (entity==='bootstrap') return this.storeBootstrap(result);
    return this.change(function (m) {
      if (READABLE.indexOf(entity)>=0 && permitted(m,entity,false)) {
        m.records[entity]=m.records[entity] || {};
        (result.items || (result.item ? [result.item] : [])).forEach(function (r) { var safe=safeRecord(m,entity,r), known=safe && m.records[entity][safe.id]; if (safe && Number.isSafeInteger(Number(safe.id)) && Number(safe.id)>0 && !(known && Number(known.version)>Number(safe.version))) m.records[entity][safe.id]=safe; });
      } else if (['status','settings','activity','audit'].indexOf(entity)>=0) {
        var required={settings:'settings',activity:'website',audit:'audit'}[entity];
        if(required && !m.boot.permissions[required]) throw failure('forbidden','Permiso de consulta no disponible.',403);
        m.queries[canonical(path)]=copy(result);
        var keys=Object.keys(m.queries); while(keys.length>24) delete m.queries[keys.shift()];
      }
      if (entity==='status') m.boot.counts=copy(result.counts || {});
      return m;
    });
  };
  Engine.prototype.entitySnapshot=async function (entity) {
    var m=await this.read();
    if (READABLE.indexOf(entity)<0 || !permitted(m,entity,false)) throw failure('forbidden','Permiso de consulta no disponible.',403);
    // Keep this comparison in memory only. It covers acknowledgements and deletions
    // from another engine without changing the persisted model or command IDs.
    return {entity:entity,owner:Number(m.boot.user.id),permissions:permissionKey(m.boot),records:JSON.stringify(m.records[entity] || {})};
  };
  Engine.prototype.replaceEntity=async function (entity,items,total,snapshot) {
    if (READABLE.indexOf(entity)<0 || items.length!==total) throw failure('incomplete','La descarga está incompleta. Se conserva la copia anterior.');
    return this.change(function (m) {
      if(snapshot && snapshot.owner!==Number(m.boot.user.id)) throw failure('identity','La cuenta cambió durante la sincronización.');
      // Compare inside the vault transaction: an old complete HTTP response must
      // not remove a newly acknowledged record or resurrect a newer deletion.
      if(snapshot && (snapshot.entity!==entity || snapshot.permissions!==permissionKey(m.boot) || snapshot.records!==JSON.stringify(m.records[entity] || {}))) throw failure('snapshot_changed','Los registros cambiaron durante la descarga. Se conserva la copia anterior.');
      if (!permitted(m,entity,false)) throw failure('forbidden','Permiso de consulta no disponible.',403);
      var map={}, seen=new Set(); items.forEach(function (r) { if (Number.isSafeInteger(Number(r.id)) && Number(r.id)>0) { seen.add(Number(r.id)); var safe=safeRecord(m,entity,r), known=safe && m.records[entity] && safeRecord(m,entity,m.records[entity][safe.id]);if(safe)map[safe.id]=known && Number(known.version)>Number(safe.version) ? known : safe; } });
      if (seen.size!==total) throw failure('incomplete','Los registros cambiaron durante la descarga. Se conserva la copia anterior.');
      m.records[entity]=map; m.coverage[entity]={complete:true,total:total,checkedAt:new Date().toISOString()}; return m;
    });
  };
  Engine.prototype.enqueue=async function (path,input,options) {
    var cmd=command(path,input); if (!cmd) throw failure('online_required','Esta operación requiere conexión y verificación del servidor.');
    var draftKey=options && options.draftKey;
    if(draftKey!=null && (typeof draftKey!=='string' || draftKey.length>512 || !/^(contacts|products|documents|ledger|tasks|stock|admin_proposals)$/.test(cmd.entity) || draftKey.indexOf(cmd.entity+'/')!==0 || draftKey.length<=cmd.entity.length+1)) throw failure('draft_key','El borrador no corresponde a la sección que estás guardando.');
    var selected;
    var m=await this.change(function (m) {
      if (!permitted(m,cmd.entity,true)) throw failure('forbidden','Tu cuenta no puede guardar en esta sección.',403);
      if(cmd.entity==='admin_proposals' && (cmd.data.kind==='settings'?!m.boot.permissions.settings:!m.boot.permissions.access_requests))throw failure('forbidden','Tu cuenta no puede preparar este tipo de propuesta.',403);
      if (cmd.entity==='documents' && ((cmd.data.type==='purchase' && !m.boot.permissions.costs) || (m.boot.user.level==='operator' && cmd.data.type && cmd.data.type!=='job'))) throw failure('forbidden','Tu cuenta no puede crear este tipo de documento.',403);
      if (cmd.action==='action' && ['approve','post','reverse'].indexOf(cmd.data.action)>=0 && !m.boot.permissions.post) throw failure('forbidden','Esta confirmación requiere un permiso superior.',403);
      if (cmd.entity==='stock' && cmd.data.type==='adjust' && !m.boot.permissions.post) throw failure('forbidden','Este ajuste requiere un permiso superior.',403);
      var id=cmd.id ? alias(m,cmd.entity,cmd.id) : cmd.action==='read' ? 0 : m.nextTemp;
      var old=cmd.id ? overlay(m,cmd.entity)[id] : null;
      if (cmd.id && !old) throw failure('not_downloaded','Descarga esta ficha antes de modificarla.');
      if (old && old._offlinePhase==='review') throw failure('review','Esta ficha tiene un conflicto pendiente. Ábrelo en Sincronización.');
      var prior=m.queue.filter(function (q) { return !q.scopeReview && q.entity===cmd.entity && alias(m,q.entity,q.localId)===id; }).slice(-1)[0];
      if(prior && cmd.data.version!==undefined && old && Number(cmd.data.version)!==Number(old.version)) throw failure('local_revision','El formulario parte de otra revisión. Conserva su contenido y revisa la ficha pendiente.',409);
      if (prior && !prior.wire && prior.phase==='pending' && prior.action==='save' && cmd.action==='save') {
        // Merge only a command that has never been attempted. Its operation id stays stable.
        var baseVersion=prior.data.version; prior.data=Object.assign(prior.data,cmd.data); if(baseVersion!==undefined) prior.data.version=baseVersion;
        prior.updatedAt=new Date().toISOString(); selected=prior; if(draftKey!=null)delete m.drafts[draftKey]; return m;
      }
      if (m.queue.length>=500) throw failure('queue_limit','La cola tiene 500 operaciones. Sincroniza o revisa las pendientes antes de añadir más.');
      if(!cmd.id && cmd.action!=='read') m.nextTemp--;
      var op={operation_id:uuid(),entity:cmd.entity,id:cmd.id,localId:id,action:cmd.action,data:cmd.data,phase:'pending',createdAt:new Date().toISOString(),attempts:0,after:prior ? prior.operation_id : null};
      if (old && !prior && op.data.version===undefined && Number(old.version)>0) op.data.version=Number(old.version);
      if(op.action==='read') op.readIds=Object.keys(overlay(m,'notifications')).map(Number).filter(function(n){return op.data.all===true || (op.data.ids || []).map(Number).indexOf(n)>=0;});
      // The queued proposal and removal of its form draft are one durable write.
      // A later UI/cleanup error must not offer the already queued creation again.
      m.queue.push(op); selected=op; if(draftKey!=null)delete m.drafts[draftKey]; return m;
    });
    if(cmd.action==='read') return {read:selected.readIds.length,unread:localCounts(m).unread || 0,_queued:true,operation_id:selected.operation_id};
    return {item:copy(overlay(m,cmd.entity)[alias(m,cmd.entity,selected.localId)] || {}),_queued:true,operation_id:selected.operation_id};
  };
  Engine.prototype.draft=async function (key,value) {
    if (!/^(contacts|products|documents|ledger|tasks|stock|admin_proposals)\//.test(key)) return;
    return this.change(function(m) { if (value===null) delete m.drafts[key]; else { var entity=key.split('/')[0];if(!permitted(m,entity,true) || entity==='admin_proposals' && (key.endsWith('/settings')?!m.boot.permissions.settings:!m.boot.permissions.access_requests))throw failure('forbidden','Tu cuenta no puede guardar un borrador en esta sección.',403);if(JSON.stringify(value).length>250000) throw failure('limit','El borrador es demasiado grande.'); m.drafts[key]={value:copy(value),updatedAt:new Date().toISOString()}; } return m; });
  };
  Engine.prototype.review=async function (operationId, mode, serverItem) {
    // Explicit resolution. Never revise an uncertain operation: it must first be replayed.
    return this.change(function (m) {
      var op=m.queue.find(function (q) { return q.operation_id===operationId; });
      if (!op || op.phase!=='review' || !op.definitive || op.scopeReview) throw failure('uncertain','Primero comprueba si el servidor recibió esta operación.');
      var expected=op.id ? alias(m,op.entity,op.id) : 0;
      if(serverItem && (!Number.isSafeInteger(Number(serverItem.id)) || Number(serverItem.id)!==expected || !safeRecord(m,op.entity,serverItem))) throw failure('identity','La revisión recibida no corresponde a esta ficha autorizada.');
      if (mode==='server') {
        if (m.queue.some(function(q) { return q.after===operationId || refs(q).some(function(r) { return r[0]===op.entity && r[1]===op.localId; }); })) throw failure('dependency','Hay otras fichas vinculadas. Resuelve primero esta ficha conservando una versión válida.');
        if(serverItem) {m.records[op.entity]=m.records[op.entity] || {};m.records[op.entity][serverItem.id]=safeRecord(m,op.entity,serverItem);}
        m.queue=m.queue.filter(function(q) { return q.operation_id!==operationId; });
      } else if (mode==='retry' && op.action==='save' && expected>0 && serverItem && Number.isSafeInteger(Number(serverItem.version)) && Number(serverItem.version)>0 && permitted(m,op.entity,true)) {
        var oldId=op.operation_id; op.operation_id=uuid(); op.data.version=Number(serverItem.version); op.wire=null; op.phase='pending'; op.error=''; op.after=null; op.definitive=false;
        m.records[op.entity]=m.records[op.entity] || {}; m.records[op.entity][serverItem.id]=safeRecord(m,op.entity,serverItem);
        m.queue.forEach(function(q) { if(q.after===oldId) q.after=op.operation_id; });
      } else throw failure('review','Esta operación necesita una revisión manual con conexión.');
      return m;
    });
  };
  Engine.prototype.sync=function (transport, identity) {
    var self=this; if(self.syncing) return self.syncing;
    self.syncing=(async function () {
      var sent=0;
      for(var pass=0;pass<500;pass++) {
        await identity(); var selected=null;
        await self.change(function(m) {
          for(var i=0;i<m.queue.length;i++) {
            var op=m.queue[i]; if(['pending','sending'].indexOf(op.phase)<0 || op.scopeReview) continue;
            if(!permitted(m,op.entity,true)) { op.phase='review'; op.scopeReview=true; op.definitive=false; op.error='Permiso retirado. La operación queda conservada para revisión.'; continue; }
            var data=op.wire ? op.wire.data : resolveData(m,op), id=op.wire ? op.wire.id : op.id ? alias(m,op.entity,op.id) : 0;
            if(!data || id<0) continue;
            // Persist the exact request before any network operation, including a timeout or crash.
            if(!op.wire) op.wire={schema:1,user_id:Number(m.boot.user.id),operation_id:op.operation_id,entity:op.entity,id:id,action:op.action,data:data};
            op.phase='sending'; op.attempts++; op.lastAttempt=new Date().toISOString(); selected=copy(op); break;
          }
          return m;
        });
        if(!selected) break;
        var reply;
        try {
          reply=await transport('offline/command','POST',selected.wire);
          await identity();
          if(!reply || reply.operation_id!==selected.operation_id || Number(reply.user_id)!==Number(selected.wire.user_id) || reply.schema!==1 || typeof reply.replayed!=='boolean' || !reply.result || typeof reply.result!=='object' || Array.isArray(reply.result)) throw failure('receipt','La respuesta no confirma esta operación. Se comprobará sin repetirla.');
          await self.change(function(m) {
            var op=m.queue.find(function(q) { return q.operation_id===selected.operation_id; }); if(!op) return m;
            if(Number(m.boot.user.id)!==Number(reply.user_id)) throw failure('identity','La cuenta cambió durante la sincronización.');
            var item=reply.result.item;
            if(op.action!=='read' && (!item || !Number.isSafeInteger(Number(item.id)) || Number(item.id)<1 ||
                (Number(selected.wire.id)>0 && Number(item.id)!==Number(selected.wire.id)) ||
                (op.entity!=='stock' && (!Number.isSafeInteger(Number(item.version)) || Number(item.version)<1)))) throw failure('receipt','La confirmación no incluye la ficha y revisión esperadas.');
            if(op.action==='read' && (item || !Number.isSafeInteger(reply.result.read) || reply.result.read<0 || !Number.isSafeInteger(reply.result.unread) || reply.result.unread<0)) throw failure('receipt','La confirmación de avisos no es válida.');
            if(item) {
              m.records[op.entity]=m.records[op.entity] || {};
              var safe=safeRecord(m,op.entity,item), known=m.records[op.entity][item.id];
              if(!safe && !op.scopeReview) throw failure('receipt','La confirmación incluye una ficha fuera del alcance de esta cuenta.');
              // Replaying an old receipt must not replace a fresher confirmed revision.
              if(safe && !(known && Number(known.version)>Number(item.version))) m.records[op.entity][item.id]=safe;
              if(op.localId<0) { m.aliases[op.entity+'/'+op.localId]=Number(item.id); delete m.records[op.entity][op.localId]; }
            } else if(op.action==='read') {
              var map=m.records.notifications || {}; Object.keys(map).forEach(function(id) { if(readTargets(op,id)) map[id].read_at=new Date().toISOString(); });
              m.boot.counts=m.boot.counts || {}; m.boot.counts.unread=reply.result.unread;
            }
            m.receipts[op.operation_id]={item:receiptSummary(item),at:new Date().toISOString()};
            m.queue=m.queue.filter(function(q) { return q.operation_id!==op.operation_id; });
            var required=new Set(m.queue.map(function(q) { return q.after; }));
            Object.keys(m.receipts).filter(function(k) { return !required.has(k); }).slice(0,-50).forEach(function(k) { delete m.receipts[k]; });
            return m;
          });
          sent++;
        } catch(error) {
          // Identity/storage errors cannot mutate a new account's vault or claim success.
          if(['identity','locked','login','storage','limit','conflict'].indexOf(error.code)>=0 && !error.status) throw error;
          var status=Number(error.status) || 0;
          var retryable=error.code==='uma_native_paused' || !status || status>=500 || [408,425,429].indexOf(status)>=0;
          var authentication=status===401 || ['uma_crm_nonce','rest_cookie_invalid_nonce','uma_crm_login','uma_crm_unlock'].indexOf(error.code)>=0;
          var scope=status===403 && !authentication || status===404;
          var ambiguous=error.code==='uma_crm_offline_idempotency_conflict';
          var definitive=!retryable && !authentication && !scope && !ambiguous && (status===400 || status===409 || status===422);
          await self.change(function(m) {
            var op=m.queue.find(function(q) { return q.operation_id===selected.operation_id; }); if(!op) return m;
            op.phase=retryable || authentication ? 'pending' : 'review';
            if(scope) op.scopeReview=true;
            if(status===404 && Number(selected.wire.id)>0 && m.records[op.entity]) { delete m.records[op.entity][selected.wire.id]; if(m.coverage[op.entity])m.coverage[op.entity].complete=false; }
            op.definitive=definitive; op.error=String(error.message || 'Conexión interrumpida.').slice(0,1000); op.errorCode=error.code || '';
            return m;
          });
          if(!definitive) throw error;
        }
      }
      return {sent:sent,pending:(await self.read()).queue.length};
    })().finally(function () { self.syncing=null; });
    return self.syncing;
  };
  return {Engine:Engine,create:create,valid:valid,command:command,localGet:localGet,overlay:overlay,copy:copy,uuid:uuid,failure:failure,entities:ENTITIES,readableEntities:READABLE,permissionKey:permissionKey,permissionReduced:permissionReduced};
});
