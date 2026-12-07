/* Desktop CRM forms from UMA CRM 1.4.1, adapted to the Windows IPC controller and scoped lifecycle. */
window.UMA_CRM_WEB = function initializeCRM(root, config, offline) {
  'use strict';
  if (!root || !config || !offline) throw new Error('No se ha preparado el CRM local.');
  var content = root.querySelector('[data-msv-content]');
  var dialog = root.querySelector('[data-msv-dialog]');
  var dialogBody = root.querySelector('[data-msv-dialog-body]');
  var base = new URL(config.root, window.location.href), disposed = false, cleanup = [];
  function listenNode(node, type, callback) { node.addEventListener(type, callback); cleanup.push(function () { node.removeEventListener(type, callback); }); }
  function listenWindow(type, callback) { listenNode(window, type, callback); }
  function listenRoot(type, callback) { listenNode(root, type, callback); }
  var state = { boot: null, route: 'overview', page: 1, pages: 1, q: '', filter: '', from: '', to: '', source: '', owner: '', category: '', locked: true, resumeDialog: false, report: null, audience: { author_id: '', term_id: '', type: '', date_from: '', date_to: '' }, audienceOptions: { authors: [], categories: [], types: [] }, items: [], contacts: [], products: [], users: [], generation: 0, busy: false, renderedRoute: '' };
  var routes = {
    overview: { title: 'Resumen', desc: 'Tu actividad comercial, existencias y caja en un mismo lugar.' },
    contacts: { title: 'Clientes y proveedores', entity: 'contacts', permission: 'contacts', write: 'contacts_write', create: 'Nuevo contacto', desc: 'Información de contacto y seguimiento de tus relaciones comerciales.' },
    products: { title: 'Productos y servicios', entity: 'products', permission: 'products', write: 'products_write', create: 'Nuevo producto o servicio', desc: 'Catálogo, precios y materiales. Los movimientos de existencias quedan registrados.' },
    review: { title: 'Pendientes de aprobación', entity: 'documents', permission: 'documents', write: 'documents_write', desc: 'Documentos enviados para revisión.' },
    quotes: { title: 'Presupuestos', entity: 'documents', type: 'quote', permission: 'documents', write: 'documents_write', create: 'Nuevo presupuesto', desc: 'Prepara una propuesta con cantidades, precios y condiciones.' },
    sales: { title: 'Ventas', entity: 'documents', type: 'sale', permission: 'documents', write: 'documents_write', create: 'Nueva venta', desc: 'La venta y el cobro se registran por separado. Confirma la venta cuando esté revisada.' },
    purchases: { title: 'Compras', entity: 'documents', type: 'purchase', permission: 'costs', write: 'costs', create: 'Nueva compra', desc: 'Registra compras de materiales, equipos y servicios para la empresa.' },
    jobs: { title: 'Pedidos y trabajos', entity: 'documents', type: 'job', permission: 'documents', write: 'documents_write', create: 'Nuevo pedido o trabajo', desc: 'Organiza encargos de impresión, publicidad, desarrollo y digitalización.' },
    stock: { title: 'Existencias', entity: 'stock', permission: 'stock', write: 'stock_write', create: 'Registrar movimiento', desc: 'Entradas, salidas y ajustes de existencias con motivo y responsable.' },
    ledger: { title: 'Caja e inversiones', entity: 'ledger', permission: 'ledger', write: 'ledger_write', create: 'Registrar ingreso o gasto', desc: 'Cobros, pagos e inversiones en XAF. Solo los movimientos confirmados afectan al saldo.' },
    tasks: { title: 'Tareas y seguimiento', entity: 'tasks', permission: 'tasks', write: 'tasks_write', create: 'Nueva tarea', desc: 'Responsables, fechas y prioridades para dar seguimiento al trabajo.' },
    notifications: { title: 'Avisos', entity: 'notifications', desc: 'Avisos privados del CRM, tareas pendientes y existencias bajas.' },
    activity: { title: 'Actividad de la web', permission: 'website', desc: 'Consulta la actividad registrada en la plataforma. Las publicaciones no se cuentan como ingresos.' },
    audience: { title: 'Visitas por anunciante', permission: 'website', desc: 'Consulta visitas registradas por anunciante, publicación y categoría, sin identificar a los visitantes.' },
    reports: { title: 'Informes', permission: 'export', desc: 'Descarga los registros a los que tienes acceso y revisa los importes confirmados.' },
    audit: { title: 'Registro de cambios', entity: 'audit', permission: 'audit', desc: 'Historial de acciones y responsables. Los movimientos confirmados conservan su trazabilidad.' },
    users: { title: 'Equipo y permisos', entity: 'users', permission: 'users', write: 'users', create: 'Crear cuenta de CRM', desc: 'Cuentas personales con acceso limitado. Solo dirección y gestión pueden conceder acceso.' },
    access_requests: { title: 'Solicitudes de acceso', entity: 'access-requests', permission: 'access_requests', write: 'access_requests', create: 'Registrar solicitud de acceso', desc: 'Verifica la identidad y revisa cada petición. Solicitar acceso no habilita una cuenta automáticamente.' },
    admin_proposals: { title: 'Propuestas administrativas', entity: 'admin-proposals', permission: 'admin_proposals', desc: 'Prepara cambios sin conexión. Una persona autorizada debe revisarlos con conexión antes de aplicarlos.' },
    settings: { title: 'Mi empresa', permission: 'settings', desc: 'Datos comerciales para documentos e información de contacto.' }
  };
  var statusNames = {
    draft: 'Borrador', submitted: 'Pendiente de aprobación', pending: 'Pendiente', approved: 'Aprobado', in_progress: 'En curso', done: 'Completado', posted: 'Confirmado', cancelled: 'Cancelado', reversed: 'Anulado mediante reversión', open: 'Abierta', archived: 'Archivado',
    quote: 'Presupuesto', sale: 'Venta', purchase: 'Compra', job: 'Pedido / trabajo', income: 'Ingreso', expense: 'Gasto', investment: 'Inversión', physical: 'Actividad presencial', website: 'Página web', digital: 'Servicios digitales',
    director: 'Dirección del CRM', manager: 'Gestión', commercial: 'Comercial', operator: 'Operaciones', viewer: 'Solo lectura', product: 'Producto', service: 'Servicio', material: 'Material', person: 'Persona', business: 'Empresa',
    cash: 'Efectivo', mobile_money: 'Pago móvil', bank: 'Transferencia bancaria', other: 'Otro', low: 'Baja', normal: 'Normal', high: 'Alta', in: 'Entrada', out: 'Salida', adjust: 'Ajuste', none: 'Sin acceso', active: 'Activo', publish: 'Publicado', private: 'Publicación privada', future: 'Programado', rejected: 'Rechazado', approve: 'Aprobar solicitud', reject: 'Rechazar solicitud', reopen: 'Reabrir solicitud', reverify: 'Solicitar nueva verificación'
  };
  function t(value) {
    if(window.UMAMSVI18N)return window.UMAMSVI18N.t(value);
    if (window.UMAPlatformI18N && typeof window.UMAPlatformI18N.t === 'function') { var live = window.UMAPlatformI18N.t(value); if (live !== value || window.UMAPlatformI18N.language && window.UMAPlatformI18N.language() === 'es') return live; }
    if (window.UMAMSVLabels && Object.prototype.hasOwnProperty.call(window.UMAMSVLabels, value)) return window.UMAMSVLabels[value];
    return value;
  }
  function esc(value) { return String(value == null ? '' : value).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }
  function txt(value) { return esc(t(value)); }
  function userText(value, tag) { tag = tag || 'span'; return '<' + tag + ' data-user-content="true">' + esc(value) + '</' + tag + '>'; }
  function label(value) { return value === 'local' ? t('Guardado en este dispositivo') : t(statusNames[value] || value || '—'); }
  function money(value) { try { return new Intl.NumberFormat(document.documentElement.lang || 'es', { style: 'currency', currency: 'XAF', maximumFractionDigits: 0, minimumFractionDigits: 0 }).format(Number(value) || 0); } catch (e) { return String(Number(value) || 0) + ' XAF'; } }
  function ledgerAmount(item) { return Number(item.reversal_of) ? -Number(item.amount || 0) : Number(item.amount || 0); }
  function quantity(value) { return (Number(value || 0) / 1000).toLocaleString(document.documentElement.lang || 'es', { maximumFractionDigits: 3 }); }
  function dateObject(value) { var raw = String(value || ''); return new Date(raw.length === 10 ? raw + 'T12:00:00' : raw.replace(' ', 'T') + (/Z$|[+-]\d{2}:?\d{2}$/.test(raw) ? '' : 'Z')); }
  function date(value) { if (!value) return '—'; var d = dateObject(value); return Number.isNaN(d.getTime()) ? String(value) : d.toLocaleDateString(document.documentElement.lang || 'es'); }
  function time(value) { var d = dateObject(value); return Number.isNaN(d.getTime()) ? '' : d.toLocaleTimeString(document.documentElement.lang || 'es', {hour:'2-digit',minute:'2-digit',second:'2-digit'}); }
  function today() { var d = new Date(); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); }
  function allowed(key) { return !key || !!(state.boot && state.boot.permissions && state.boot.permissions[key]); }
  function canWriteRoute(route) { var r = routes[route || state.route]; return !!state.boot && allowed(r.write) && !(state.boot.user.level === 'operator' && r.entity === 'documents' && r.type !== 'job'); }
  function canManageAccess(user) { return allowed('users') && Number(user.id) !== Number(state.boot.user.id) && (user.wp_roles || []).indexOf('administrator') === -1 && ((user.wp_roles || []).indexOf('editor') === -1 || state.boot.user.level === 'director'); }
  function key() { if (window.crypto && window.crypto.randomUUID) return window.crypto.randomUUID(); var a = new Uint32Array(4); if (window.crypto) window.crypto.getRandomValues(a); else a[0] = Math.floor(Math.random() * 0xffffffff); return 'msv-' + Date.now() + '-' + Array.from(a).map(function (n) { return n.toString(16); }).join('-'); }
  function request(path, method, data) {
    function stale() { var error = new Error(t('La vista del CRM ha cambiado.')); error.code = 'identity'; return error; }
    if (disposed) return Promise.reject(stale());
    if (offline) return offline.request(path,method,data).then(function(result) { if(disposed)throw stale();return result; }).catch(function(error) { if (!disposed && error.code === 'uma_crm_unlock' && !offline.engine) renderUnlock(error.message); throw error; });
    var controller = new AbortController(); var timer = setTimeout(function () { controller.abort(); }, 25000);
    var url = new URL(path, base), language = window.UMAPlatformI18N && window.UMAPlatformI18N.language ? window.UMAPlatformI18N.language() : (document.documentElement.lang || 'es').split('-')[0];
    if (['es','en','fr','pt','ar','zh'].indexOf(language) !== -1) url.searchParams.set('mv_lang',language);
    return fetch(url.href, { method: method || 'GET', credentials: 'same-origin', cache: 'no-store', headers: { 'X-WP-Nonce': config.nonce, 'Content-Type': 'application/json', 'Accept': 'application/json' }, body: data === undefined ? undefined : JSON.stringify(data), signal: controller.signal })
      .then(function (response) { return response.json().catch(function () { var malformed = new Error(t('El servidor no ha devuelto una respuesta válida del CRM. Actualiza la página y revisa la conexión.')); malformed.code = 'uma_crm_response'; throw malformed; }).then(function (result) { if (!response.ok) { var error = new Error(result.message || t('No se ha podido completar la operación.')); error.code = result.code; error.status = response.status; throw error; } return result; }); })
      .catch(function (error) { if (error.code === 'uma_crm_unlock') renderUnlock(error.message); if (error.name === 'AbortError') throw new Error(t('La conexión ha tardado demasiado. Revisa tus registros antes de volver a confirmar.')); throw error; })
      .finally(function () { clearTimeout(timer); });
  }
  function notice(message, error) { var box = root.querySelector('[data-msv-notice]'); box.textContent = message; box.classList.toggle('is-error', !!error); box.hidden = !message; }
  function errorBox(message, code) { return '<div class="msv-notice is-error" role="alert">' + esc(message) + '</div><button type="button" class="msv-button msv-button-outline" data-msv-refresh>' + txt('Volver a intentar') + '</button>' + (code === 'uma_crm_schema' && config.canRepair ? button('Preparar almacenamiento del CRM','data-msv-repair') : '') + (code === 'uma_crm_nonce' || code === 'rest_cookie_invalid_nonce' ? button('Actualizar página y sesión','data-msv-reload',' msv-button-outline') : ''); }
  function renderUnlock(message) {
    state.locked = true; state.boot = null; state.report = null; state.generation++; dialogGeneration++; state.items = []; state.contacts = []; state.products = []; state.users = [];
    if (dialog.open) { state.resumeDialog = true; if (dialog.close) dialog.close(); else dialog.removeAttribute('open'); }
    var oldSheet = root.querySelector('[data-msv-print]'); if (oldSheet) { oldSheet.innerHTML = ''; oldSheet.hidden = true; }
    root.classList.add('is-locked'); root.querySelectorAll('[data-msv-lock]').forEach(function (el) { el.hidden = true; });
    root.querySelector('#msv-page-title').textContent = t('CRM MSV · Acceso privado');
    root.querySelector('[data-msv-subtitle]').textContent = t('Confirma tu identidad para gestionar la información de la empresa.');
    content.innerHTML = '<section class="msv-panel msv-auth-panel"><form data-msv-auth><div class="msv-form-grid">' + field('username','Usuario o correo electrónico',config.username || '','text','required autocomplete="username" maxlength="190"',true) + field('password','Contraseña','','password','required autocomplete="current-password" maxlength="4096"',true) + '<p class="msv-note msv-field-full">' + txt('Usa tu cuenta autorizada. El acceso al CRM se bloquea de nuevo a los treinta minutos. Tu sesión de la página web se mantiene.') + '</p><div class="msv-form-error" data-msv-form-error role="alert"' + (message ? '' : ' hidden') + '>' + esc(message || '') + '</div></div><div class="msv-form-actions"><button class="msv-button" type="submit">' + txt('Entrar al CRM') + '</button></div></form><p class="msv-note">' + txt('Tu cuenta ya tiene acceso al CRM. Puedes enviar una solicitud y conservarás tus permisos actuales.') + '</p></section>';
    content.setAttribute('aria-busy','false');
  }
  function enterCRM() { return loadBootstrap().then(function () { state.locked = false; root.classList.remove('is-locked'); root.querySelectorAll('[data-msv-lock]').forEach(function (el) { el.hidden = false; }); return navigate(routeFromHash()); }).then(function () { if (state.resumeDialog) { state.resumeDialog = false; if (dialog.showModal) dialog.showModal(); else dialog.setAttribute('open',''); } }); }
  function startCRM() { return enterCRM(); }
  function startupError(error) { if (offline && (offline.locked || error.code === 'uma_local_locked')) { offline.showGate(error.message); return; } if (state.locked && error.code === 'uma_crm_unlock') return; content.innerHTML = errorBox(error.message,error.code); content.setAttribute('aria-busy','false'); }
  function submitUnlock(form) {
    if (form.dataset.msvSaving || !form.reportValidity()) return;
    form.dataset.msvSaving = '1'; var submit = form.querySelector('button[type="submit"]'); if (submit) submit.disabled = true;
    var password = form.elements.password.value;
    request('auth/unlock','POST',{ username: form.elements.username.value, password: password }).then(function () { form.elements.password.value = ''; return enterCRM().catch(startupError); }).catch(function (e) { form.elements.password.value = ''; showFormError(form,e.message); }).finally(function () { form.removeAttribute('data-msv-saving'); if (submit) submit.disabled = false; });
    password = '';
  }
  function empty(title, description, button) { return '<div class="msv-empty"><h2>' + txt(title) + '</h2><p>' + txt(description) + '</p>' + (button || '') + '</div>'; }
  function button(text, attrs, style) { return '<button type="button" class="msv-button' + (style || '') + '" ' + (attrs || '') + '>' + txt(text) + '</button>'; }
  function badge(value) { return '<span class="msv-status is-' + esc(String(value || '').replace(/[^a-z_]/g, '')) + '">' + esc(label(value)) + '</span>'; }
  function metric(title, value, green) { return '<div class="msv-metric' + (green ? ' is-green' : '') + '"><small>' + txt(title) + '</small><strong data-user-content="true">' + esc(value) + '</strong></div>'; }
  function table(headers, rows) { return '<div class="msv-table-wrap" tabindex="0" role="region" aria-label="' + txt('Tabla de registros') + '"><table><thead><tr>' + headers.map(function (h) { return '<th scope="col">' + txt(h) + '</th>'; }).join('') + '</tr></thead><tbody>' + rows.join('') + '</tbody></table></div>'; }
  function cell(value) { return '<td>' + value + '</td>'; }
  function pagination(result) { state.pages = Number(result.pages) || 1; return '<div class="msv-pagination"><span>' + esc((state.page - 1) * 20 + ((result.items || []).length ? 1 : 0)) + '–' + esc((state.page - 1) * 20 + (result.items || []).length) + ' / ' + esc(result.total || 0) + '</span><div class="msv-actions">' + button('Anterior', 'data-msv-page="' + (state.page - 1) + '"' + (state.page <= 1 ? ' disabled' : ''), ' msv-button-outline msv-button-small') + button('Siguiente', 'data-msv-page="' + (state.page + 1) + '"' + (state.page >= state.pages ? ' disabled' : ''), ' msv-button-outline msv-button-small') + '</div></div>'; }
  function selectOptions(values, selected, blank) { var html = blank === undefined ? '' : '<option value="">' + txt(blank) + '</option>'; values.forEach(function (v) { html += '<option value="' + esc(v) + '"' + (String(selected) === String(v) ? ' selected' : '') + '>' + esc(label(v)) + '</option>'; }); return html; }
  function field(name, title, value, type, attrs, full) { return '<label class="msv-field' + (full ? ' msv-field-full' : '') + '"><span>' + txt(title) + '</span><input name="' + esc(name) + '" type="' + esc(type || 'text') + '" value="' + esc(value || value === 0 ? value : '') + '" ' + (attrs || '') + '></label>'; }
  function select(name, title, values, value, blank, full) { return '<label class="msv-field' + (full ? ' msv-field-full' : '') + '"><span>' + txt(title) + '</span><select name="' + esc(name) + '">' + selectOptions(values, value, blank) + '</select></label>'; }
  function textarea(name, title, value) { return '<label class="msv-field msv-field-full"><span>' + txt(title) + '</span><textarea name="' + esc(name) + '" rows="3" maxlength="10000">' + esc(value || '') + '</textarea></label>'; }
  function checkbox(name, title, checked) { return '<label class="msv-checkbox msv-field-full"><input type="checkbox" name="' + esc(name) + '"' + (checked ? ' checked' : '') + '><span>' + txt(title) + '</span></label>'; }
  function lookupOptions(entity, selected) { var data = state[entity] || []; var html = '<option value="">' + txt(entity === 'contacts' ? 'Sin contacto asociado' : 'Concepto libre') + '</option>'; data.forEach(function (item) { html += '<option data-user-content="true" value="' + esc(item.id) + '"' + (String(selected) === String(item.id) ? ' selected' : '') + '>' + esc(item.name + (item.sku ? ' · ' + item.sku : '')) + '</option>'; }); if (selected && !data.some(function (i) { return String(i.id) === String(selected); })) html += '<option value="' + esc(selected) + '" selected>#' + esc(selected) + '</option>'; return html; }
  function contactSelect(selected) { return '<label class="msv-field msv-field-full"><span>' + txt('Cliente o proveedor') + '</span><input type="search" data-msv-lookup="contacts" placeholder="' + txt('Buscar contacto por nombre') + '" aria-label="' + txt('Buscar contacto por nombre') + '"><select name="contact_id" data-msv-select="contacts">' + lookupOptions('contacts', selected) + '</select></label>'; }
  function getLookups(entities) { return Promise.all(entities.map(function (entity) { return request(entity + '?per_page=100' + (entity === 'contacts' || entity === 'products' ? '&status=active' : '')).then(function (data) { state[entity] = data.items || []; }).catch(function(error){if(entity==='users' && offline && offline.engine)return;throw error;}); })); }
  function renderToolbar() {
    var r = routes[state.route], values = [];
    if (r.entity === 'contacts' || r.entity === 'products') values = ['active','archived'];
    if (r.entity === 'documents') values = ['draft', 'submitted', 'approved', 'in_progress', 'done', 'cancelled', 'reversed'];
    if (r.entity === 'ledger') values = ['draft', 'pending', 'posted', 'reversed'];
    if (r.entity === 'tasks') values = ['open', 'in_progress', 'done', 'cancelled'];
    if (r.entity === 'access-requests' || r.entity === 'admin-proposals') values = ['pending','approved','rejected'];
    var html = '<div class="msv-toolbar"><input class="msv-search" type="search" data-msv-search value="' + esc(state.q) + '" placeholder="' + txt('Buscar en esta sección') + '" aria-label="' + txt('Buscar en esta sección') + '">';
    if (values.length) html += '<select data-msv-filter aria-label="' + txt('Estado') + '">' + selectOptions(values, state.filter, 'Todos los estados') + '</select>';
    if (['ledger','documents'].indexOf(r.entity) !== -1) html += '<select data-msv-source aria-label="' + txt('Origen de la actividad') + '">' + selectOptions(['physical','website','digital'],state.source,'Todos los orígenes') + '</select>';
    if (['contacts','products','ledger','documents','stock','tasks','audit'].indexOf(r.entity) !== -1) html += '<label class="msv-date-filter">' + txt('Desde') + '<input type="date" data-msv-date="from" value="' + esc(state.from) + '"></label><label class="msv-date-filter">' + txt('Hasta') + '<input type="date" data-msv-date="to" value="' + esc(state.to) + '"></label>';
    if (allowed('all_records') && ['contacts','products','documents','ledger','stock','tasks','audit'].indexOf(r.entity) !== -1) html += '<label class="msv-date-filter">' + txt('Responsable') + '<select data-msv-owner><option value="">' + txt('Todo el equipo') + '</option>' + state.users.map(function (u) { return '<option data-user-content="true" value="' + esc(u.id) + '"' + (String(u.id) === state.owner ? ' selected' : '') + '>' + esc(u.display_name || u.username) + '</option>'; }).join('') + '</select></label>';
    if (r.entity === 'ledger') html += '<label class="msv-date-filter">' + txt('Concepto / categoría') + '<input type="text" data-msv-category value="' + esc(state.category) + '" maxlength="100" placeholder="' + txt('Categoría exacta (opcional)') + '"></label>';
    if (r.create && canWriteRoute()) html += button(r.create, 'data-msv-create');
    if (allowed('export') && (!offline || !offline.native || typeof offline.downloadReport==='function') && ['contacts','products','documents','ledger','stock','tasks','audit','admin-proposals'].indexOf(r.entity) !== -1) html += button('Exportar CSV', 'data-msv-export="' + (r.entity==='admin-proposals'?'admin_proposals':r.entity) + '"', ' msv-button-outline');
    if (allowed('export') && !(offline && offline.native)) html += button('Imprimir esta vista','data-msv-print-view',' msv-button-outline');
    return html + '</div>';
  }
  function renderOverview() {
    var s = state.boot.summary || {}, summary = '<div class="msv-summary">' + metric('Ingresos confirmados', money(s.income), true) + metric('Gastos confirmados', money(s.expenses)) + metric('Inversiones confirmadas', money(s.investments)) + metric('Saldo de caja registrado', money(s.balance), true) + '</div>';
    if (!allowed('ledger')) summary = '<div class="msv-summary">' + metric('Contactos', s.contacts || 0) + metric('Documentos pendientes', s.pending_documents || 0) + metric('Tareas abiertas', s.open_tasks || 0) + metric('Avisos sin leer', (state.boot.counts || {}).unread || 0) + '</div>';
    var alerts = '<ul class="msv-row-list">' + [['Solicitudes de acceso pendientes',(state.boot.counts || {}).access_requests || 0,'access_requests'],['Documentos por revisar',s.pending_documents || 0,'review'],['Movimientos de caja pendientes',s.pending_ledger || 0,'ledger'],['Productos con pocas existencias',s.low_stock || 0,'stock'],['Tareas abiertas',s.open_tasks || 0,'tasks']].filter(function (a) { return allowed(routes[a[2]].permission); }).map(function (a) { return '<li><a href="#msv-' + a[2] + '">' + txt(a[0]) + '</a><strong data-user-content="true">' + esc(a[1]) + '</strong></li>'; }).join('') + '</ul>';
    var links = [['contacts','Añadir cliente'],['quotes','Preparar presupuesto'],['jobs','Registrar pedido o trabajo'],['ledger','Registrar movimiento de caja']].filter(function (a) { return allowed(routes[a[0]].write); }).map(function (a) { return '<a class="msv-button msv-button-outline" data-msv-quick-create="' + a[0] + '" href="#msv-' + a[0] + '">' + txt(a[1]) + '</a>'; }).join('');
    content.innerHTML = summary + '<div class="msv-dashboard-grid"><section class="msv-panel"><h2>' + txt('Pendiente de atención') + '</h2>' + alerts + '</section><section class="msv-panel"><h2>' + txt('Empezar a trabajar') + '</h2><p class="msv-note">' + txt('Crea un contacto, registra su encargo y añade el cobro o pago cuando se produzca. Las operaciones confirmadas conservan su historial.') + '</p><div class="msv-quicklinks">' + links + '</div></section></div><div class="msv-panel"><h2>' + txt('Ventas y compras') + '</h2><div class="msv-summary" style="margin-top:14px;margin-bottom:0">' + metric('Ventas confirmadas', money(s.sales)) + metric('Compras confirmadas', money(s.purchases)) + metric('Contactos registrados', s.contacts || 0) + metric('Productos y servicios', s.products || 0) + '</div><p class="msv-note">' + txt('Una venta no equivale a un cobro. El saldo muestra solo ingresos, gastos e inversiones confirmados en este CRM.') + '</p></div>';
  }
  function rowActions(item, entity) {
    var attrs = ' data-msv-id="' + esc(item.id) + '"', html = button('Ver', 'data-msv-view' + attrs, ' msv-button-outline msv-button-small');
    var write = canWriteRoute();
    var editable = (entity === 'contacts' || entity === 'products') ? item.status !== 'archived' : entity === 'tasks' ? true : item.status === 'draft' || (allowed('post') && ['pending','submitted'].indexOf(item.status) !== -1);
    if (write && !item.archived_at && editable) html += button('Editar', 'data-msv-edit' + attrs, ' msv-button-outline msv-button-small');
    if (entity === 'documents' && write) {
      if (item.status === 'draft') html += actionButton(item, 'submit', 'Enviar a revisión');
      if (allowed('post') && item.status === 'submitted') html += actionButton(item, 'approve', 'Aprobar');
      if (allowed('post') && item.status === 'approved' && ['sale','purchase'].indexOf(item.type) !== -1) html += actionButton(item, 'post', 'Confirmar');
      if (item.status === 'approved' && item.type === 'job') html += actionButton(item, 'start', 'Iniciar trabajo');
      if ((item.status === 'in_progress' && item.type === 'job') || (item.status === 'approved' && item.type === 'quote')) html += actionButton(item, 'complete', 'Completar');
      if (allowed('post') && item.posted_at && item.status !== 'reversed') html += actionButton(item, 'reverse', 'Revertir');
      else if (['draft','submitted','approved','in_progress'].indexOf(item.status) !== -1) html += actionButton(item, 'cancel', 'Cancelar documento');
    }
    if (entity === 'ledger' && write) {
      if (item.status === 'draft') html += actionButton(item, 'submit', 'Enviar a revisión');
      if (allowed('post') && ['draft','pending'].indexOf(item.status) !== -1) html += actionButton(item, 'post', 'Confirmar movimiento');
      if (allowed('post') && item.status === 'posted' && !Number(item.reversal_of)) html += actionButton(item, 'reverse', 'Revertir');
      if (['draft','pending'].indexOf(item.status) !== -1) html += actionButton(item, 'cancel', 'Cancelar movimiento');
    }
    if (write && (entity === 'contacts' || entity === 'products') && !item.archived_at && item.status !== 'archived') html += button('Archivar', 'data-msv-archive' + attrs, ' msv-button-outline msv-button-small');
    return (item._offlinePending ? '<small class="msv-pending-label">' + txt(item._offlinePhase === 'review' ? 'Pendiente de revisión' : 'Guardado aquí · pendiente de envío') + '</small>' : '') + '<div class="msv-actions">' + html + '</div>';
  }
  function actionButton(item, action, title) { return button(title, 'data-msv-action="' + esc(action) + '" data-msv-id="' + esc(item.id) + '"', ' msv-button-small' + (action === 'reverse' || action === 'cancel' ? ' msv-button-danger' : '')); }
  function accessMailLabel(item) {
    return t(item.mail_status === 'sent' ? 'Aceptado por el servidor de correo' : item.mail_status === 'failed' ? 'Correo pendiente: revisa el envío' : item.mail_status === 'sending' ? 'Enviando correo' : 'Sin envío registrado');
  }
  function accessRequestActions(item) {
    var attrs = ' data-msv-id="' + esc(item.id) + '"', html = button('Revisar solicitud','data-msv-request-review' + attrs,' msv-button-outline msv-button-small');
    if (item.status !== 'rejected' || item.identity_verified) html += button('Reenviar correo','data-msv-request-resend' + attrs,' msv-button-outline msv-button-small');
    return '<div class="msv-actions">' + html + '</div>';
  }
  function copyNotice(result) {
    if(!result || !result._offline)return '';
    var message=result._complete===false?'Esta sección está parcial. Sólo se muestran los registros guardados en este dispositivo. Conecta y sincroniza para completar la copia.':'Vista guardada en este dispositivo. Los cambios pendientes se indican por separado.';
    return '<p class="msv-note msv-copy-notice">'+txt(message)+(result._checkedAt || result._snapshotAt?' · '+esc(date(result._checkedAt || result._snapshotAt)):'')+'</p>';
  }
  function proposalFields(item) {
    var labels={company_name:'Nombre comercial',address:'Dirección',phone:'Teléfono',email:'Correo electrónico',website:'Página web',tax_bps:'Impuesto predeterminado (%)',low_stock_notifications:'Avisar cuando queden pocas existencias',due_task_notifications:'Avisar de tareas vencidas',first_name:'Nombre',last_name:'Apellidos',reason:'Motivo',language:'Idioma',consent:'Autorización de la persona'};
    return definition(Object.keys(item.payload || {}).map(function(key){var value=item.payload[key];if(key==='tax_bps')value=Number(value)/100;if(typeof value==='boolean')value=t(value?'Sí':'No');return [labels[key] || key,value];}));
  }
  function reviewProposal(item) {
    if(Number(item.id)<1){notice(t('Sincroniza esta propuesta antes de revisarla.'),true);return;}
    var generation=openDialog('Revisar propuesta','<div class="msv-loading">'+txt('Comprobando la versión del servidor…')+'</div>');
    var call=offline?offline.online.bind(offline):request;
    call('admin-proposals/'+Number(item.id)).then(function(data){
      if(generation!==dialogGeneration || !dialog.open)return;var fresh=data.item;
      var facts='<p class="msv-note">'+txt(fresh.kind==='settings'?'La aprobación aplicará estos datos sólo si la configuración original sigue vigente.':'La aprobación registrará una solicitud pendiente y su verificación de correo. No concede acceso ni crea una cuenta habilitada.')+'</p>'+proposalFields(fresh);
      if(fresh.status!=='pending'){openDialog('Estado de la propuesta',facts+definition([['Estado',label(fresh.status)],['Motivo de la decisión',fresh.decision_note],['Fecha',date(fresh.reviewed_at)]]));return;}
      var fields=facts+select('action','Decisión',['approve','reject'],'approve')+textarea('decision_note','Motivo de la decisión','');
      openDialog('Revisar propuesta',formWrap('admin-proposal-review',fields,fresh,'Guardar decisión con conexión'));
    }).catch(function(error){if(generation===dialogGeneration && dialog.open)dialogBody.innerHTML=errorBox(error.message,error.code);});
  }
  async function saveInlineDrafts() {
    if(!offline)return true;
    var forms=Array.from(content.querySelectorAll('form[data-msv-form]'));
    try{for(var form of forms){if(form.dataset.msvSaving || form.dataset.msvWaitingSave)return false;await offline.capture(form);}return true;}
    catch(error){var form=forms[0];if(form)showFormError(form,error.message);return false;}
  }
  function renderList(result) {
    var entity = routes[state.route].entity, rows = [], headers = [];
    state.items = result.items || []; state.report = result;
    if (entity === 'notifications') { renderNotifications(result); return; }
    if (entity === 'contacts') { headers = ['Nombre', 'Contacto', 'Tipo', 'Acciones']; rows = state.items.map(function (v) { return '<tr>' + cell(userText(v.name,'strong') + userText(v.company || '', 'small') + (v.status === 'archived' ? badge('archived') : '')) + cell(userText(v.phone || '—') + userText(v.email || '', 'small')) + cell(esc(label(v.type))) + cell(rowActions(v,entity)) + '</tr>'; }); }
    if (entity === 'products') { headers = ['Producto o servicio', 'Precio de venta', 'Existencias', 'Acciones']; rows = state.items.map(function (v) { return '<tr>' + cell(userText(v.name,'strong') + userText(v.sku || '', 'small') + (v.status === 'archived' ? badge('archived') : '')) + cell('<span class="msv-money">' + esc(money(v.unit_price)) + '</span>') + cell(Number(v.stock_tracked) ? userText(quantity(v.stock_milli) + ' ' + (v.unit || '')) : txt('Sin control de existencias')) + cell(rowActions(v,entity)) + '</tr>'; }); }
    if (entity === 'documents') { headers = ['Documento', 'Contacto', 'Importe', 'Estado', 'Acciones']; rows = state.items.map(function (v) { return '<tr>' + cell(userText(v.number || v.reference || '#' + v.id, 'strong') + userText(v.title || '', 'small') + '<small>' + esc(date(v.created_at)) + '</small>') + cell(userText(v.contact_name || (v.contact_id ? '#' + v.contact_id : '—'))) + cell('<span class="msv-money">' + esc(money(v.total || v.total_amount)) + '</span>') + cell(badge(v.status)) + cell(rowActions(v,entity)) + '</tr>'; }); }
    if (entity === 'ledger') { headers = ['Fecha y concepto', 'Tipo', 'Importe', 'Estado', 'Acciones']; rows = state.items.map(function (v) { return '<tr>' + cell('<strong>' + esc(date(v.entry_date)) + '</strong>' + userText(v.category || v.notes || '#' + v.id,'small')) + cell(esc(label(v.kind)) + (Number(v.reversal_of) ? '<small>' + txt('Reversión') + ' #' + esc(v.reversal_of) + '</small>' : '')) + cell('<span class="msv-money">' + esc(money(ledgerAmount(v))) + '</span>') + cell(badge(v.status)) + cell(rowActions(v,entity)) + '</tr>'; }); }
    if (entity === 'stock') { headers = ['Fecha', 'Producto', 'Movimiento', 'Cantidad', 'Motivo']; rows = state.items.map(function (v) { return '<tr>' + cell(esc(date(v.created_at))) + cell(userText(v.product_name || '#' + v.product_id)) + cell(esc(label(v.type))) + cell(userText(quantity(v.quantity_milli == null ? v.delta_milli : v.quantity_milli))) + cell(userText(v.reason || '—')) + '</tr>'; }); }
    if (entity === 'tasks') { headers = ['Tarea', 'Fecha límite', 'Prioridad', 'Estado', 'Acciones']; rows = state.items.map(function (v) { return '<tr>' + cell(userText(v.title,'strong') + userText(v.assignee_name || '', 'small')) + cell(esc(date(v.due_at || v.due_date))) + cell(esc(label(v.priority))) + cell(badge(v.status)) + cell(rowActions(v,entity)) + '</tr>'; }); }
    if (entity === 'audit') { headers = ['Fecha', 'Responsable', 'Acción', 'Registro']; rows = state.items.map(function (v) { return '<tr>' + cell(esc(date(v.created_at)) + '<small>' + esc(time(v.created_at)) + '</small>') + cell(userText(v.actor_name || v.user_name || '#' + (v.actor_id || v.user_id))) + cell(userText(v.action)) + cell(userText((v.entity || v.entity_type || '') + ' #' + (v.entity_id || ''))) + '</tr>'; }); }
    if (entity === 'users') { headers = ['Persona', 'Nivel de acceso', 'Estado', 'Acciones']; rows = state.items.map(function (v) { return '<tr>' + cell(userText(v.display_name || v.username,'strong') + userText(v.email,'small')) + cell(esc(label(v.level || 'none'))) + cell(txt(v.enabled ? 'Habilitado' : 'Sin acceso')) + cell(canManageAccess(v) ? button('Gestionar acceso', 'data-msv-access data-msv-id="' + esc(v.id) + '"', ' msv-button-outline msv-button-small') : '<span class="msv-muted">' + txt('Acceso protegido') + '</span>') + '</tr>'; }); }
    if (entity === 'access-requests') { headers = ['Persona solicitante','Estado','Verificación de identidad','Correo de acceso','Acciones']; rows = state.items.map(function (v) { return '<tr>' + cell(userText(v.first_name + ' ' + v.last_name,'strong') + userText(v.email,'small') + '<small>' + esc(date(v.created_at)) + '</small>') + cell(badge(v.status)) + cell(txt(v.identity_verified ? 'Identidad verificada' : 'Pendiente de verificación')) + cell(esc(accessMailLabel(v))) + cell(accessRequestActions(v)) + '</tr>'; }); }
    if(entity==='admin-proposals'){headers=['Tipo','Estado','Fecha','Acciones'];rows=state.items.map(function(v){return '<tr>'+cell(txt(v.kind==='settings'?'Datos de empresa':'Solicitud de acceso'))+cell(badge(v.status)+(v._offlinePending?'<small class="msv-pending-label">'+txt(v._offlinePhase==='review'?'Pendiente de revisión':'Guardado aquí · pendiente de envío')+'</small>':''))+cell(esc(date(v.created_at)))+cell(Number(v.id)>0?button('Revisar propuesta','data-msv-proposal-review data-msv-id="'+esc(v.id)+'"',' msv-button-outline msv-button-small'):'<span class="msv-muted">'+txt('Sincroniza para revisar')+'</span>')+'</tr>';});}
    var searchBox = root.querySelector('[data-msv-search]'), wasFocused = document.activeElement === searchBox, caret = searchBox ? searchBox.selectionStart : 0;
    content.innerHTML = copyNotice(result) + renderToolbar() + (rows.length ? table(headers, rows) + pagination(result) : empty('Todavía no hay registros', state.q || state.filter || state.from || state.to ? 'No hay resultados con estos filtros.' : 'Añade el primer registro para empezar. Este espacio no contiene datos de ejemplo.', rCreateButton()));
    if (wasFocused) { var newSearch = root.querySelector('[data-msv-search]'); if (newSearch) { newSearch.focus(); newSearch.setSelectionRange(caret,caret); } }
  }
  function rCreateButton() { var route = routes[state.route]; return route.create && canWriteRoute() ? button(route.create,'data-msv-create') : ''; }
  function renderNotifications(result) {
    var items = result.items || [];
    content.innerHTML = copyNotice(result) + '<div class="msv-toolbar">' + button('Marcar todos como leídos','data-msv-read-all',' msv-button-outline') + '</div>' + (items.length ? items.map(function (n) { var accessNotice = n.entity === 'access_requests'; return '<article class="msv-notification' + (!n.read_at ? ' is-unread' : '') + '"><div><h3>' + esc(t(n.title || 'Aviso')) + '</h3><p' + (accessNotice ? '' : ' data-user-content="true"') + '>' + esc(accessNotice ? t(n.message || n.body || '') : n.message || n.body || '') + '</p><small>' + esc(date(n.created_at)) + '</small>' + (accessNotice && allowed('access_requests') ? '<a class="msv-button msv-button-outline msv-button-small" href="#msv-access_requests">' + txt('Revisar solicitud') + '</a>' : '') + '</div>' + (!n.read_at ? button('Marcar como leído','data-msv-read="' + esc(n.id) + '"',' msv-button-outline msv-button-small') : '') + '</article>'; }).join('') + pagination(result) : empty('No tienes avisos pendientes','Aquí aparecerán los avisos relacionados con tu trabajo y tus permisos.'));
  }
  function renderReports() {
    var s = state.boot.summary || {};
    var entities = [['contacts','Clientes y proveedores'],['products','Productos y servicios'],['documents','Documentos comerciales'],['ledger','Caja e inversiones'],['stock','Movimientos de existencias'],['tasks','Tareas y seguimiento'],['audit','Registro de cambios']].filter(function (e) { return allowed(e[0]); });
    content.innerHTML = '<div class="msv-summary">' + metric('Ingresos confirmados', money(s.income), true) + metric('Gastos confirmados', money(s.expenses)) + metric('Inversiones confirmadas',money(s.investments)) + metric('Saldo de caja registrado',money(s.balance),true) + '</div><section class="msv-panel"><h2>' + txt('Exportar registros') + '</h2><p class="msv-note">' + txt('Los archivos CSV incluyen únicamente los registros permitidos para tu cuenta. Para exportar un periodo, utiliza los filtros de la sección correspondiente.') + '</p><div class="msv-export-grid">' + entities.map(function (e) { return button(e[1],'data-msv-export="' + e[0] + '"',' msv-button-outline'); }).join('') + '</div></section>';
  }
  function renderActivity(data) {
    var items = data.items || data.posts || [], counts = data.summary || data.counts || {};
    var html = '<div class="msv-panel"><h2>' + txt('Actividad registrada en la plataforma') + '</h2><p class="msv-note">' + txt('Esta vista consulta la actividad de la página. Para registrar un cobro, gasto o inversión utiliza Caja e inversiones.') + '</p>';
    if (Object.keys(counts).length) html += '<ul class="msv-row-list">' + Object.keys(counts).filter(function (k) { return typeof counts[k] !== 'object'; }).map(function (k) { return '<li><span>' + esc(t(k)) + '</span><strong>' + esc(counts[k]) + '</strong></li>'; }).join('') + '</ul>';
    html += '</div>';
    if (items.length) html += table(['Registro','Tipo','Estado','Fecha'],items.map(function (v) { return '<tr>' + cell(userText(v.title || v.post_title || '#' + v.id,'strong')) + cell(esc(t(v.type_label || v.type || v.post_type))) + cell(esc(label(v.status || v.post_status))) + cell(esc(date(v.date || v.created_at || v.post_date))) + '</tr>'; }));
    else html += empty('Sin actividad para mostrar','Los nuevos registros de la web aparecerán aquí según tus permisos.');
    content.innerHTML = copyNotice(data) + html;
  }
  function audienceParams() {
    var p = new URLSearchParams({page: state.page, per_page: 20});
    Object.keys(state.audience).forEach(function (k) { if (state.audience[k]) p.set(k,state.audience[k]); });
    return p;
  }
  function audienceOptions(items, selected, blank, isInterface) { return '<option value="">' + txt(blank) + '</option>' + items.map(function (item) { return '<option ' + (isInterface ? 'data-uma-i18n="' + esc(item.name) + '"' : 'data-user-content="true"') + ' value="' + esc(item.id) + '"' + (String(item.id) === String(selected) ? ' selected' : '') + '>' + esc(isInterface ? t(item.name) : item.name) + '</option>'; }).join(''); }
  function audienceToolbar() {
    var a = state.audience, o = state.audienceOptions;
    return '<div class="msv-audience-filters"><label class="msv-field"><span>' + txt('Anunciante') + '</span><input type="search" data-msv-audience-search="authors" placeholder="' + txt('Buscar anunciante') + '"><select data-msv-audience-filter="author_id">' + audienceOptions(o.authors,a.author_id,'Todos los anunciantes') + '</select></label><label class="msv-field"><span>' + txt('Categoría') + '</span><input type="search" data-msv-audience-search="categories" placeholder="' + txt('Buscar categoría') + '"><select data-msv-audience-filter="term_id">' + audienceOptions(o.categories,a.term_id,'Todas las categorías',true) + '</select></label><label class="msv-field"><span>' + txt('Tipo de publicación') + '</span><select data-msv-audience-filter="type">' + audienceOptions(o.types,a.type,'Todos los tipos',true) + '</select></label><label class="msv-field"><span>' + txt('Desde') + '</span><input type="date" data-msv-audience-filter="date_from" value="' + esc(a.date_from) + '"></label><label class="msv-field"><span>' + txt('Hasta') + '</span><input type="date" data-msv-audience-filter="date_to" value="' + esc(a.date_to) + '"></label></div><div class="msv-toolbar">' + button('Exportar CSV','data-msv-audience-export') + button('Imprimir esta vista','data-msv-print-view',' msv-button-outline') + '</div>';
  }
  function renderAudience(data) {
    state.report = data;
    Object.keys(data.filters || {}).forEach(function (k) { state.audience[k] = data.filters[k]; });
    var html = audienceToolbar();
    if (!data.available) { content.innerHTML = html + empty('Visitas todavía no disponibles',data.message || 'El registro de visitas de la página todavía no está disponible. No se han inventado cifras.'); return; }
    var s = data.summary || {};
    html += '<div class="msv-summary">' + metric('Visitas',s.views || 0,true) + metric('Sesiones',s.sessions || 0) + metric('Clics',s.clicks || 0) + metric('Me gusta',s.likes || 0) + '</div><p class="msv-note">' + txt('Las sesiones son identificadores anónimos del navegador; no equivalen a personas únicas. Solo se muestran eventos registrados, sin nombres de visitantes. Las fechas usan la zona horaria de la plataforma.') + '</p>';
    var rows = (data.items || []).map(function (row) { return '<tr>' + cell('<a class="msv-report-link" href="' + esc(row.url || '#') + '" target="_blank" rel="noopener">' + userText(row.title,'strong') + '</a><small>' + esc(t(row.type_label || row.type)) + '</small>') + cell(userText(row.author_name || '—')) + cell(esc(row.views)) + cell(esc(row.sessions)) + cell(esc(row.clicks)) + cell(esc(row.likes)) + '</tr>'; });
    content.innerHTML = html + (rows.length ? table(['Publicación','Anunciante','Visitas','Sesiones','Clics','Me gusta'],rows) + pagination(data) : empty('Sin publicaciones para estos filtros','Cambia el anunciante, la categoría o las fechas para consultar la actividad disponible.'));
  }
  function loadAudience(gen) {
    var options = state.audienceOptions.types.length ? Promise.resolve() : request('audience/options').then(function (data) { if (!state.locked) state.audienceOptions = data; });
    var report = request('audience?' + audienceParams().toString());
    return Promise.all([options,report]).then(function (data) { if (gen === state.generation) renderAudience(data[1]); }).catch(function (e) { if (gen === state.generation && !state.locked) content.innerHTML = errorBox(e.message,e.code); }).finally(function () { finishSection(gen); });
  }
  var audienceSearchTimer, audienceSearchGeneration = 0;
  function searchAudienceOptions(input) {
    clearTimeout(audienceSearchTimer); var gen = ++audienceSearchGeneration, entity = input.dataset.msvAudienceSearch, value = input.value;
    audienceSearchTimer = setTimeout(function () { request('audience/options?' + (entity === 'authors' ? 'q=' : 'category_q=') + encodeURIComponent(value)).then(function (data) {
      if (gen !== audienceSearchGeneration || !input.isConnected) return;
      var idKey = entity === 'authors' ? 'author_id' : 'term_id', selected = state.audience[idKey], previous = state.audienceOptions[entity].find(function (row) { return String(row.id) === String(selected); });
      state.audienceOptions[entity] = data[entity] || [];
      if (previous && !state.audienceOptions[entity].some(function (row) { return String(row.id) === String(selected); })) state.audienceOptions[entity].push(previous);
      var selectEl = root.querySelector('[data-msv-audience-filter="' + idKey + '"]');
      if (selectEl) selectEl.innerHTML = audienceOptions(state.audienceOptions[entity],selected,entity === 'authors' ? 'Todos los anunciantes' : 'Todas las categorías',entity !== 'authors');
    }).catch(function (e) { notice(e.message,true); }); },350);
  }
  function downloadReport(data) {
    if (typeof data.content !== 'string') throw new Error(t('No se ha podido preparar el archivo.'));
    var blob = new Blob([data.content],{type:data.mime || 'text/csv;charset=utf-8'}), url = URL.createObjectURL(blob), link = document.createElement('a');
    link.href = url; link.download = (data.filename || 'MSV-informe.csv').replace(/[\/\\]/g,'-'); document.body.appendChild(link); link.click(); link.remove(); setTimeout(function () { URL.revokeObjectURL(url); },1000);
    notice(t(data.truncated ? 'El archivo contiene los primeros 5.000 registros. Reduce el periodo para descargar todos los resultados.' : 'Archivo preparado para descargar.'));
  }
  function exportAudience(el) { el.disabled = true; var p = audienceParams(); p.delete('per_page'); p.delete('page'); request('audience/export?' + p.toString()).then(downloadReport).catch(function (e) { notice(e.message,true); }).finally(function () { el.disabled = false; }); }
  function printCurrentView() {
    if (!state.boot || state.locked || state.busy || !state.report) { notice(t('Consulta una lista o un informe antes de imprimir.'),true); return; }
    var sheet = root.querySelector('[data-msv-print]'), body = content.cloneNode(true);
    body.querySelectorAll('button, input, select, .msv-toolbar, .msv-audience-filters, .msv-pagination, .msv-actions').forEach(function (node) { node.remove(); });
    var filters = state.route === 'audience' ? state.audience : { date_from: state.from, date_to: state.to, owner_id: state.owner, category: state.category, source: state.source, status: state.filter, q: state.q };
    var labels = {date_from:'Desde',date_to:'Hasta',owner_id:'Responsable',category:'Categoría',source:'Origen de la actividad',status:'Estado',q:'Buscar en esta sección',author_id:'Anunciante',term_id:'Categoría',type:'Tipo de publicación'};
    var values = Object.keys(filters).filter(function (k) { return filters[k]; }).map(function (k) {
      var value = filters[k], rows = k === 'owner_id' ? state.users : k === 'author_id' ? state.audienceOptions.authors : k === 'term_id' ? state.audienceOptions.categories : k === 'type' ? state.audienceOptions.types : [];
      var found = rows.find(function (row) { return String(row.id) === String(value); });
      if (found) { value = found.name || found.display_name || found.username; if (k === 'term_id' || k === 'type') value = t(value); }
      else if (k === 'source' || k === 'status') value = label(value);
      return [labels[k] || k,value];
    });
    sheet.innerHTML = '<h1 data-user-content="true">' + esc(state.boot.company_name || 'MSV') + '</h1><h2>' + txt(routes[state.route].title) + '</h2>' + definition(values) + '<p>' + txt('Registros en la vista actual') + ': ' + esc((state.report.items || []).length) + ' / ' + esc(state.report.total || 0) + ' · ' + txt('Página') + ' ' + esc(state.page) + '</p>' + body.innerHTML + (state.route === 'access_requests' ? '' : '<p>' + txt('Para obtener todos los registros de estos filtros, descarga el CSV.') + '</p>');
    sheet.hidden = false; window.print();
  }
  function renderSettings(data) {
    var v = data.settings || data.item || data, proposal=!!(offline && offline.engine);
    content.innerHTML = copyNotice(data) + '<section class="msv-panel">'+(proposal?'<p class="msv-note">'+txt('Guardar prepara una propuesta. Los datos actuales sólo cambian después de revisarla y aprobarla con conexión.')+' <a href="#msv-admin_proposals">'+txt('Ver propuestas')+'</a></p>':'')+'<form data-msv-form="settings"><input type="hidden" name="base_revision" value="'+esc(data.revision || '')+'"><div class="msv-form-grid">' + field('company_name','Nombre comercial',v.company_name,'text','maxlength="160" required',true) + field('phone','Teléfono',v.phone,'tel','maxlength="50"') + field('email','Correo electrónico',v.email,'email','maxlength="190"') + field('website','Página web',v.website,'url','maxlength="255"') + field('currency','Moneda','XAF','text','readonly') + textarea('address','Dirección',v.address) + field('tax_bps','Impuesto predeterminado (%)',Number(v.tax_bps || 0)/100,'number','min="0" max="100" step="0.01"') + '<p class="msv-note">' + txt('El impuesto se introduce manualmente según tu actividad. El CRM no calcula obligaciones fiscales automáticamente.') + '</p>' + checkbox('low_stock_notifications','Avisar cuando queden pocas existencias',!!v.low_stock_notifications) + checkbox('due_task_notifications','Avisar de tareas vencidas',!!v.due_task_notifications) + '<div class="msv-form-error" data-msv-form-error hidden role="alert"></div></div><div class="msv-actions" style="margin-top:18px"><button type="submit" class="msv-button">' + txt(proposal?'Guardar propuesta':'Guardar configuración') + '</button></div></form></section>';
    var form=content.querySelector('form');if(offline)offline.restore(form).catch(function(error){showFormError(form,error.message);});
  }
  function updateUnread(n) { root.querySelectorAll('[data-msv-unread]').forEach(function (el) { el.textContent = Number(n) > 99 ? '99+' : String(Number(n) || 0); el.hidden = !(Number(n) > 0); }); }
  function updateAccessPending(n) { root.querySelectorAll('[data-msv-access-pending]').forEach(function (el) { el.textContent = Number(n) > 99 ? '99+' : String(Number(n) || 0); el.hidden = !(Number(n) > 0); }); }
  function loadBootstrap() { return request('bootstrap').then(function (data) { if (!data || !data.user || !data.permissions || !data.summary) { var invalid = new Error(t('La configuración recibida del CRM está incompleta. Vuelve a cargar la página.')); invalid.code = 'uma_crm_response'; throw invalid; } state.boot = data; root.querySelector('[data-msv-user]').textContent = (data.user.name || '') + ' · ' + label(data.user.level); root.querySelectorAll('[data-msv-nav]').forEach(function(el) { var route=routes[el.dataset.msvNav]; el.hidden=!!(route && route.permission && !data.permissions[route.permission]); }); updateUnread((data.counts || {}).unread || 0); updateAccessPending((data.counts || {}).access_requests || 0); return data; }); }
  function routeFromHash() { var name = window.location.hash.replace(/^#msv-/, ''); return Object.prototype.hasOwnProperty.call(routes, name) ? name : Object.prototype.hasOwnProperty.call(routes, config.initialRoute) ? config.initialRoute : 'overview'; }
  function navigate(name) {
    if (disposed || state.locked) return Promise.resolve();
    if (state.route !== name) { state.page = 1; state.q = ''; state.filter = name === 'contacts' || name === 'products' ? 'active' : name === 'review' ? 'submitted' : ''; state.from = ''; state.to = ''; state.source = ''; state.owner = ''; state.category = ''; }
    state.route = routes[name] ? name : 'overview';
    var r = routes[state.route];
    if (r.permission && !allowed(r.permission)) { state.route = 'overview'; r = routes.overview; }
    root.querySelectorAll('[data-msv-nav]').forEach(function (el) { var active = el.dataset.msvNav === state.route; el.classList.toggle('is-active',active); if (active) el.setAttribute('aria-current','page'); else el.removeAttribute('aria-current'); });
    root.querySelector('#msv-page-title').textContent = t(r.title); root.querySelector('[data-msv-subtitle]').textContent = t(r.desc);
    return loadSection();
  }
  function query() { var p = new URLSearchParams({ page: state.page, per_page: 20 }); var r = routes[state.route]; if (r.type) p.set('type',r.type); if (state.q) p.set('q',state.q); if (state.filter) p.set('status',state.filter); if (state.from) p.set('date_from',state.from); if (state.to) p.set('date_to',state.to); if (state.source) p.set('source',state.source); if (state.owner) p.set('owner_id',state.owner); if (state.category) p.set('category',state.category); return p; }
  function setSectionBusy(busy) {
    state.busy = busy; content.setAttribute('aria-busy',busy ? 'true' : 'false');
    content.querySelectorAll('button').forEach(function (el) {
      if (busy) { if (el.dataset.msvLoadingDisabled === undefined) el.dataset.msvLoadingDisabled = el.disabled ? '1' : '0'; el.disabled = true; }
      else if (el.dataset.msvLoadingDisabled !== undefined) { el.disabled = el.dataset.msvLoadingDisabled === '1'; delete el.dataset.msvLoadingDisabled; }
    });
  }
  function finishSection(gen) { if (gen === state.generation) { state.renderedRoute = state.route; setSectionBusy(false); } }
  function loadSection() {
    if (disposed || !state.boot || state.locked) return Promise.resolve();
    var gen = ++state.generation, r = routes[state.route];
    setSectionBusy(true); state.items = []; state.report = null;
    // Never show buttons/rows from another module under the new section's title.
    // Same-section filtering retains its inputs; dialog forms are outside this region.
    if (state.renderedRoute !== state.route) content.innerHTML = '<div class="msv-loading" role="status">' + txt('Cargando…') + '</div>';
    if(offline && (offline.native || offline.engine && navigator.onLine===false) && ['users','audience'].indexOf(state.route)>=0){content.innerHTML='<section class="msv-panel"><h2>'+txt(r.title)+'</h2><p class="msv-note">'+txt('La gestión de cuentas, permisos, configuración y exportaciones se realiza en el CRM web con conexión. Tus fichas comerciales y borradores siguen disponibles aquí.')+'</p><a class="msv-button" href="'+esc(config.crm+'#msv-'+state.route)+'">'+txt('Abrir esta sección en la web')+'</a></section>';finishSection(gen);return Promise.resolve();}
    if(state.route==='access_requests' && offline && offline.engine && new URLSearchParams(location.search).get('uma_online_admin')!=='1'){content.innerHTML='<section class="msv-panel"><p class="msv-note">'+txt('Puedes preparar una solicitud de acceso sin conexión. La propuesta requiere revisión online y no concede permisos automáticamente.')+'</p><div class="msv-actions">'+rCreateButton()+'<a class="msv-button msv-button-outline" href="#msv-admin_proposals">'+txt('Ver propuestas')+'</a><a class="msv-button msv-button-outline" href="'+esc(config.crm+'?uma_online_admin=1#msv-access_requests')+'" data-msv-online-admin>'+txt('Administrar solicitudes en la web')+'</a></div></section>';finishSection(gen);return Promise.resolve();}
    if (state.route === 'overview') { renderOverview(); finishSection(gen); return Promise.resolve(); }
    if (state.route === 'reports') { renderReports(); finishSection(gen); return Promise.resolve(); }
    if (state.route === 'audience') return loadAudience(gen);
    var path = state.route === 'settings' ? 'settings' : state.route === 'activity' ? 'activity' : r.entity + '?' + query().toString();
    return request(path).then(function (data) { if (gen !== state.generation) return; if (state.route === 'settings') renderSettings(data); else if (state.route === 'activity') renderActivity(data); else { renderList(data); loadTeamFilter(); } }).catch(function (e) { if (gen === state.generation && !state.locked) content.innerHTML = errorBox(e.message,e.code); }).finally(function () { finishSection(gen); });
  }
  var teamLookup = null;
  function loadTeamFilter() {
    if (!allowed('all_records') || state.users.length || !root.querySelector('[data-msv-owner]')) return;
    if (!teamLookup) teamLookup = request('users?per_page=100').then(function (data) {
      if (state.locked || !allowed('all_records')) return;
      state.users = data.items || [];
      var selectEl = root.querySelector('[data-msv-owner]');
      if (selectEl) selectEl.innerHTML = '<option value="">' + txt('Todo el equipo') + '</option>' + state.users.map(function (u) { return '<option data-user-content="true" value="' + esc(u.id) + '"' + (String(u.id) === state.owner ? ' selected' : '') + '>' + esc(u.display_name || u.username) + '</option>'; }).join('');
    }).catch(function () {}).finally(function () { teamLookup = null; });
  }
  var lastFocus = null, dialogGeneration = 0, dialogClosing = null, hashGeneration = 0;
  function openDialog(title, html) { dialogGeneration++; if (!dialog.open) lastFocus = document.activeElement; root.querySelector('#msv-dialog-title').textContent = t(title); dialogBody.innerHTML = html; if (!dialog.open) { if (dialog.showModal) dialog.showModal(); else { dialog.setAttribute('open',''); dialog.setAttribute('role','dialog'); dialog.setAttribute('aria-modal','true'); } } var form=dialogBody.querySelector('form[data-msv-form]'); if(offline && form) offline.restore(form,lineMarkup,updateTotal).catch(function(e){showFormError(form,e.message);}); var first = dialogBody.querySelector('input:not([type=hidden]),select,textarea,button'); if (first) first.focus(); return dialogGeneration; }
  function finishDialogClose() { dialogGeneration++; if (dialog.close) dialog.close(); else dialog.removeAttribute('open'); dialogBody.innerHTML = ''; if (lastFocus && lastFocus.isConnected) lastFocus.focus(); }
  function closeDialog(force) {
    if(force){dialogClosing=null;finishDialogClose();return Promise.resolve(true);}
    if(dialogClosing)return dialogClosing;
    if(dialogBody.querySelector('[data-msv-saving],[data-msv-waiting-save]'))return Promise.resolve(false);
    var form=dialogBody.querySelector('form[data-msv-form]');
    if(!offline || !form){finishDialogClose();return Promise.resolve(true);}
    var generation=dialogGeneration,wasInert=form.inert,controls=Array.from(form.querySelectorAll('input,select,textarea,button')).map(function(el){return [el,el.disabled];}),headerClose=dialog.querySelector('.msv-dialog-head [data-msv-close]'),headerDisabled=headerClose && headerClose.disabled;
    form.dataset.msvClosing='1';form.inert=true;form.setAttribute('aria-busy','true');controls.forEach(function(pair){pair[0].disabled=true;});if(headerClose)headerClose.disabled=true;
    var closing=Promise.resolve().then(function(){return offline.capture(form);}).then(function(){
      if(generation!==dialogGeneration || !form.isConnected || !dialog.open)return false;
      finishDialogClose();return true;
    }).catch(function(error){
      if(generation===dialogGeneration && form.isConnected && dialog.open)showFormError(form,error.message+' '+t('El formulario sigue abierto para conservar lo que has escrito. Vuelve a intentar cerrar cuando puedas guardar el borrador.'));
      return false;
    }).finally(function(){
      form.removeAttribute('data-msv-closing');form.removeAttribute('aria-busy');form.inert=wasInert;controls.forEach(function(pair){pair[0].disabled=pair[1];});
      if(headerClose && (generation===dialogGeneration || !dialog.open))headerClose.disabled=headerDisabled;
      if(dialogClosing===closing)dialogClosing=null;
    });
    dialogClosing=closing;return closing;
  }
  function formWrap(entity, fields, item, submitLabel) { return '<form data-msv-form="' + esc(entity) + '" data-msv-origin="' + esc(routes[state.route].entity || entity) + '" data-msv-id="' + esc(item.id || '') + '" data-msv-version="' + esc(item.version || '') + '" data-msv-key="' + esc(key()) + '"><div class="msv-form-grid">' + fields + '<div class="msv-form-error" data-msv-form-error role="alert" hidden></div></div><div class="msv-form-actions">' + button('Cerrar','data-msv-close',' msv-button-outline') + '<button type="submit" class="msv-button">' + txt(submitLabel || 'Guardar') + '</button></div></form>'; }
  function lineMarkup(v) { v = v || {}; return '<div class="msv-line"><label class="msv-field msv-line-product"><span>' + txt('Producto del catálogo (opcional)') + '</span><select data-msv-line-product data-msv-select="products">' + lookupOptions('products',v.product_id) + '</select></label><label class="msv-field msv-line-description"><span>' + txt('Descripción') + '</span><input data-msv-line-description maxlength="500" required value="' + esc(v.description || '') + '"></label><label class="msv-field"><span>' + txt('Cantidad') + '</span><input type="number" data-msv-line-quantity min="0.001" max="1000000" step="0.001" required value="' + esc(v.quantity_milli ? Number(v.quantity_milli)/1000 : 1) + '"></label><label class="msv-field"><span>' + txt('Precio (XAF)') + '</span><input type="number" data-msv-line-price min="0" max="1000000000" step="1" required value="' + esc(v.unit_price || 0) + '"></label><button type="button" class="msv-close" data-msv-remove-line aria-label="' + txt('Quitar línea') + '">×</button></div>'; }
  function renderDocumentForm(v) {
    var type = v.type || routes[state.route].type || 'quote';
    var html = '<input type="hidden" name="type" value="' + esc(type) + '">' + field('title','Título del documento',v.title,'text','required maxlength="190"',true) + contactSelect(v.contact_id) + select('source','Origen de la actividad',['physical','website','digital'],v.source || 'physical') + field('due_date','Fecha prevista',String(v.due_date || '').slice(0,10),'date') + '<div class="msv-field-full"><label class="msv-field"><span>' + txt('Buscar en el catálogo') + '</span><input type="search" data-msv-lookup="products" placeholder="' + txt('Nombre o referencia del producto') + '"></label><div data-msv-lines style="margin-top:12px">' + ((v.lines && v.lines.length) ? v.lines : [{}]).map(lineMarkup).join('') + '</div>' + button('Añadir línea','data-msv-add-line',' msv-button-outline msv-button-small') + '<div class="msv-lines-total" data-msv-total></div></div>' + field('tax_bps','Impuesto (%)',Number(v.tax_bps == null ? state.boot.default_tax_bps || 0 : v.tax_bps)/100,'number','min="0" max="100" step="0.01"') + '<p class="msv-note">' + txt('Importes en XAF sin decimales. El total se verifica en el servidor al guardar.') + '</p>' + textarea('notes','Notas y condiciones',v.notes);
    openDialog(v.id ? 'Editar documento' : routes[state.route].create,formWrap('documents',html,v,'Guardar borrador')); updateTotal();
  }
  function renderEdit(entity, v) {
    v = v || {}; var html = '', title = v.id ? 'Editar registro' : routes[state.route].create;
    if (entity === 'tasks' && (v.assignee_id || v.assigned_to) && !state.users.some(function (u) { return Number(u.id) === Number(v.assignee_id || v.assigned_to); })) state.users.push({id:Number(v.assignee_id || v.assigned_to),display_name:v.assignee_name || '#' + (v.assignee_id || v.assigned_to),enabled:true});
    if (entity === 'contacts') html = field('name','Nombre',v.name,'text','required maxlength="190"') + select('type','Tipo',['person','business'],v.type || 'person') + field('company','Empresa',v.company,'text','maxlength="190"') + field('phone','Teléfono',v.phone,'tel','maxlength="50"') + field('email','Correo electrónico',v.email,'email','maxlength="190"') + field('country','País',v.country,'text','maxlength="100"') + textarea('address','Dirección',v.address) + textarea('notes','Notas',v.notes);
    if (entity === 'products') html = field('name','Nombre',v.name,'text','required maxlength="190"') + field('sku','Referencia / SKU',v.sku,'text','maxlength="80"') + select('type','Tipo',['product','service','material'],v.type || 'product') + field('unit','Unidad',v.unit || 'ud.','text','required maxlength="40"') + field('unit_price','Precio de venta (XAF)',v.unit_price || 0,'number','required min="0" max="1000000000" step="1"') + (allowed('post') ? field('cost_price','Precio de compra (XAF)',v.cost_price || 0,'number','min="0" max="1000000000" step="1"') : '') + checkbox('stock_tracked','Controlar existencias',!!Number(v.stock_tracked)) + field('low_stock_milli','Avisar al bajar de esta cantidad',Number(v.low_stock_milli || 0)/1000,'number','min="0" max="1000000" step="0.001"') + '<p class="msv-note">' + txt('Las existencias iniciales se registran como una entrada en Existencias. No se sustituyen al editar el producto.') + '</p>' + textarea('notes','Notas',v.notes);
    if (entity === 'documents') { renderDocumentForm(v); return; }
    if (entity === 'ledger') html = select('kind','Tipo de movimiento',['income','expense','investment'],v.kind || 'income') + field('amount','Importe (XAF)',v.amount || '','number','required min="1" max="1000000000000" step="1"') + field('category','Concepto / categoría',v.category,'text','required maxlength="100"') + field('entry_date','Fecha',v.entry_date || today(),'date','required') + select('source','Origen de la actividad',['physical','website','digital'],v.source || 'physical') + select('payment_method','Medio de pago',['cash','mobile_money','bank','other'],v.payment_method || 'cash') + contactSelect(v.contact_id) + field('document_id','Número interno del documento (opcional)',v.document_id || '','number','min="1" step="1"') + textarea('notes','Notas y referencia del pago',v.notes) + '<p class="msv-note msv-field-full">' + txt('Guardar crea un borrador. Envíalo a revisión para que una persona autorizada confirme el movimiento y actualice el saldo.') + '</p>';
    if (entity === 'stock') html = '<label class="msv-field msv-field-full"><span>' + txt('Producto') + '</span><input type="search" data-msv-lookup="products" placeholder="' + txt('Nombre o referencia del producto') + '"><select name="product_id" data-msv-select="products" required>' + lookupOptions('products','') + '</select></label>' + select('type','Tipo de movimiento',allowed('post') ? ['in','out','adjust'] : ['in','out'],'in') + field('quantity_milli','Cantidad (hasta tres decimales)',1,'number','required step="0.001" min="0.001" max="1000000"') + textarea('reason','Motivo del movimiento','') + '<p class="msv-note msv-field-full">' + txt('En un ajuste escribe la variación: positiva para añadir y negativa para retirar. No se permite dejar existencias negativas.') + '</p>';
    if (entity === 'tasks') { html = field('title','Título de la tarea',v.title,'text','required maxlength="190"',true) + field('due_date','Fecha límite',String(v.due_at || v.due_date || '').slice(0,10),'date') + select('priority','Prioridad',['low','normal','high'],v.priority || 'normal') + select('status','Estado',['open','in_progress','done','cancelled'],v.status || 'open'); if (allowed('users')) html += '<label class="msv-field"><span>' + txt('Responsable') + '</span><select name="assignee_id"><option value="">' + txt('Mi cuenta') + '</option>' + state.users.filter(function (u) { return u.enabled; }).map(function (u) { return '<option data-user-content="true" value="' + esc(u.id) + '"' + (String(v.assignee_id || v.assigned_to) === String(u.id) ? ' selected' : '') + '>' + esc(u.display_name || u.username) + '</option>'; }).join('') + '</select></label>'; html += textarea('notes','Descripción y seguimiento',v.notes); }
    if (entity === 'users') html = field('username','Nombre de usuario','','text','required maxlength="60" autocomplete="off"') + field('display_name','Nombre de la persona','','text','required maxlength="100"') + field('email','Correo electrónico','','email','required maxlength="190" autocomplete="off"') + field('password','Contraseña inicial','','password','required minlength="12" maxlength="200" autocomplete="new-password"') + select('level','Nivel de acceso',['commercial','operator','viewer'],'commercial') + '<p class="msv-note msv-field-full">' + txt('Crea una cuenta personal de CRM. No concede acceso a la administración de la plataforma y no envía correos automáticamente. Comunica las credenciales por un canal privado.') + '</p>';
    if (entity === 'access-requests') html = field('first_name','Nombre','','text','required maxlength="100" autocomplete="given-name"') + field('last_name','Apellidos','','text','required maxlength="100" autocomplete="family-name"') + field('email','Correo electrónico','','email','required maxlength="190" autocomplete="email"') + field('phone','Teléfono (opcional)','','tel','maxlength="80" autocomplete="tel"') + '<label class="msv-field msv-field-full"><span>' + txt('Motivo de la solicitud (opcional)') + '</span><textarea name="reason" rows="3" maxlength="2000"></textarea></label>' + '<p class="msv-note msv-field-full">' + txt('Se registrará una solicitud pendiente y se enviará la verificación al correo indicado. No se creará una cuenta ni se concederá acceso al guardar.') + '</p>';
    if(entity==='access-requests' && offline && offline.engine)html+=checkbox('consent','La persona autoriza registrar esta solicitud y recibir la verificación por correo.',false).replace('name="consent"','name="consent" required');
    openDialog(title,formWrap(entity,html,v,entity === 'stock' ? 'Registrar movimiento' : entity === 'users' ? 'Crear cuenta' : entity === 'access-requests' ? 'Registrar solicitud de acceso' : 'Guardar'));
  }
  function edit(item) {
    var entity = routes[state.route].entity, lookups = [];
    if (entity === 'documents') lookups = ['contacts','products'];
    if (entity === 'ledger') lookups = ['contacts'];
    if (entity === 'stock') lookups = ['products'];
    if (entity === 'tasks' && allowed('users')) lookups = ['users'];
    var generation = openDialog('Cargando…','<div class="msv-loading">' + txt('Preparando formulario…') + '</div>');
    var detail = item && item.id && entity === 'documents' ? request('documents/' + Number(item.id)).then(function (data) { return data.item || data; }) : Promise.resolve(item || {});
    Promise.all([getLookups(lookups),detail]).then(function (data) { if (generation === dialogGeneration && dialog.open) renderEdit(entity,data[1]); }).catch(function (e) { if (generation === dialogGeneration && dialog.open) dialogBody.innerHTML = errorBox(e.message); });
  }
  function readLines(form) { return Array.from(form.querySelectorAll('.msv-line')).map(function (el) { var q = Number(el.querySelector('[data-msv-line-quantity]').value); return { product_id: Number(el.querySelector('[data-msv-line-product]').value) || 0, description: el.querySelector('[data-msv-line-description]').value.trim(), quantity_milli: Math.round(q * 1000), unit_price: Number(el.querySelector('[data-msv-line-price]').value) }; }); }
  function updateTotal() { var form = dialogBody.querySelector('form'); if (!form || form.dataset.msvForm !== 'documents') return; var lines = readLines(form); var subtotal = lines.reduce(function (total,l) { return total + Math.round(l.quantity_milli*l.unit_price/1000); },0); var taxInput = form.elements.tax_bps; var total = subtotal + Math.round(subtotal*Number(taxInput ? taxInput.value : 0)/100); var target = form.querySelector('[data-msv-total]'); if (target) target.textContent = t('Total previsto') + ': ' + money(total); }
  function formData(form) {
    var obj = {}, fd = new FormData(form); fd.forEach(function (v,k) { obj[k] = v; }); var entity = form.dataset.msvForm;
    ['contact_id','document_id','product_id','assignee_id','amount','unit_price','cost_price'].forEach(function (k) { if (obj[k] !== undefined) obj[k] = Number(obj[k]) || 0; });
    if (entity === 'tasks' && obj.assignee_id === 0) obj.assignee_id = Number(state.boot.user.id);
    if (obj.tax_bps !== undefined) obj.tax_bps = Math.round(Number(obj.tax_bps)*100);
    if (obj.quantity_milli !== undefined) obj.quantity_milli = Math.round(Number(obj.quantity_milli)*1000);
    if (obj.low_stock_milli !== undefined) obj.low_stock_milli = Math.round(Number(obj.low_stock_milli)*1000);
    if (entity === 'products') obj.stock_tracked = !!form.elements.stock_tracked.checked;
    if (entity === 'settings') { obj.low_stock_notifications = !!form.elements.low_stock_notifications.checked; obj.due_task_notifications = !!form.elements.due_task_notifications.checked; }
    if (entity === 'documents') obj.lines = readLines(form);
    if (entity === 'access-requests') obj.language = window.UMAMSVI18N ? window.UMAMSVI18N.language() : window.UMAPlatformI18N && window.UMAPlatformI18N.language ? window.UMAPlatformI18N.language() : (document.documentElement.lang || 'es').split('-')[0];
    if(entity==='access-requests' && form.elements.consent)obj.consent=!!form.elements.consent.checked;
    if (form.dataset.msvVersion) obj.version = Number(form.dataset.msvVersion);
    obj.request_key = form.dataset.msvKey || key();
    if(offline && offline.engine) obj._uma_local_draft=offline.formKey(form);
    return obj;
  }
  function showFormError(form,message) { var el = form.querySelector('[data-msv-form-error]'); if (el) { el.textContent = message; el.hidden = false; el.scrollIntoView({ block: 'nearest' }); } else notice(message,true); }
  function saveForm(form,ready) {
    if (form.dataset.msvSaving || form.dataset.msvCommitted || form.dataset.msvClosing || form.dataset.msvWaitingSave) return;
    if(!ready && offline && offline.formReady) {
      var generation=dialogGeneration,inDialog=dialog.contains(form);form.dataset.msvWaitingSave='1';
      offline.formReady(form).then(function(){
        form.removeAttribute('data-msv-waiting-save');
        if(form.isConnected && (!inDialog || generation===dialogGeneration && dialog.open))saveForm(form,true);
      }).catch(function(error){if(form.isConnected && (!inDialog || generation===dialogGeneration))showFormError(form,error.message);}).finally(function(){form.removeAttribute('data-msv-waiting-save');});
      return;
    }
    if (!form.reportValidity()) return;
    var entity = form.dataset.msvForm, data = formData(form), id = form.dataset.msvId, path = entity + (id ? '/' + Number(id) : '');
    if (entity === 'stock' && (!data.quantity_milli || (data.type !== 'adjust' && data.quantity_milli < 0))) { showFormError(form,t('La cantidad de entrada o salida debe ser mayor que cero.')); return; }
    if (entity === 'stock' && !String(data.reason || '').trim()) { showFormError(form,t('Indica el motivo del movimiento.')); return; }
    if (entity === 'access') { path = 'users/' + Number(id) + '/access'; data.enabled = !!form.elements.enabled.checked; }
    if (entity === 'action') { path = form.dataset.msvOrigin + '/' + Number(id) + '/action'; data.action = form.dataset.msvAction; }
    if (entity === 'archive') path = form.dataset.msvOrigin + '/' + Number(id) + '/archive';
    if (entity === 'access-request-review') { path = 'access-requests/' + Number(id) + '/review'; if (!['approve','reject','reopen','reverify'].includes(data.action)) { showFormError(form,t('Elige una acción para revisar la solicitud.')); return; } if (data.action === 'reject' && String(data.decision_note || '').trim().length < 3) { showFormError(form,t('Indica el motivo del rechazo para la persona solicitante.')); return; } }
    var administrative=!!(offline && offline.engine && ['settings','access-requests'].indexOf(entity)>=0);
    if(administrative){var payload={},fields=(entity==='settings'?'company_name address phone email website tax_bps low_stock_notifications due_task_notifications':'first_name last_name email phone reason language consent').split(' ');fields.forEach(function(field){if(data[field]!==undefined)payload[field]=data[field];});data={kind:entity==='settings'?'settings':'access_request',payload:payload,_uma_local_draft:offline.formKey(form)};if(entity==='settings')data.base_revision=form.elements.base_revision.value;path='admin-proposals';}
    if(entity==='admin-proposal-review'){path='admin-proposals/'+Number(id)+'/review';data={action:data.action,version:Number(form.dataset.msvVersion),decision_note:data.decision_note || ''};}
    var submits = form.querySelectorAll('button'); submits.forEach(function (el) { el.disabled = true; }); form.dataset.msvSaving = '1';
    var inputs=Array.from(form.querySelectorAll('input,select,textarea')).map(function(el){var prior=el.disabled;el.disabled=true;return [el,prior];});
    var headerClose = dialog.querySelector('.msv-dialog-head [data-msv-close]'); if (dialog.contains(form) && headerClose) headerClose.disabled = true;
    (entity==='admin-proposal-review' && offline?offline.online(path,'POST',data):request(path,'POST',data)).then(async function (result) { form.dataset.msvCommitted='1';var draftCleanupFailed=false;if(offline)try{await offline.saved(form);}catch(e){draftCleanupFailed=true;} var outside = !dialog.contains(form); if (!outside) closeDialog(true); if(entity==='admin-proposal-review' && offline && offline.engine && result.item)await offline.localOperation(offline.engine,offline.engine.remember.bind(offline.engine,'admin-proposals/'+result.item.id,result));var text = administrative ? 'Propuesta guardada. Se enviará al sincronizar y quedará pendiente de revisión con conexión antes de aplicarse.' : result._queued ? 'Guardado en este dispositivo. Se enviará al recuperar la conexión y confirmar tu acceso al servidor.' : entity === 'users' ? 'Cuenta de CRM creada. El acceso ya está disponible con sus permisos.' : entity === 'access-requests' ? 'Solicitud registrada. Su estado y la verificación se pueden consultar en la lista.' : 'Cambios guardados correctamente.'; if ((entity === 'access-requests' || entity === 'access-request-review') && result.item && result.item.mail_status === 'failed') text = 'La solicitud se ha guardado, pero el correo no se ha enviado. Revisa el servicio de correo y usa Reenviar correo.'; if(draftCleanupFailed)text+=' No se ha podido completar la limpieza del borrador; la ficha ya está guardada y no debe enviarse otra vez.'; notice(t(text)); return loadBootstrap().then(loadSection).catch(function(e){notice(t(text)+' '+e.message,true);}); }).catch(function (e) { showFormError(form,e.message); }).finally(function () { form.removeAttribute('data-msv-saving'); inputs.forEach(function(pair){pair[0].disabled=pair[1];}); submits.forEach(function (el) { el.disabled = !!form.dataset.msvCommitted; }); if (headerClose) headerClose.disabled = false; });
  }
  function confirmAction(item, action) {
    var descriptions = { submit: 'Se enviará el documento para su revisión.', approve: 'Se aprobará el documento. Los cobros y pagos se registran en Caja e inversiones.', start: 'El trabajo pasará a estar en curso.', complete: 'El documento quedará completado.', post: routes[state.route].entity === 'ledger' ? 'El movimiento afectará al saldo registrado y quedará protegido frente a cambios directos.' : 'Se confirmará el documento y se registrarán sus movimientos de existencias una sola vez. El cobro o pago se registra por separado.', reverse: 'Se conservará el registro original y se generará una reversión con tu motivo.', cancel: 'El documento quedará cancelado y conservará su historial.' };
    var fields = '<p class="msv-note msv-field-full">' + txt(descriptions[action] || 'Confirma esta operación.') + '</p>' + ((action === 'reverse' || action === 'cancel') ? '<label class="msv-field msv-field-full"><span>' + txt('Motivo') + '</span><textarea name="reason" required minlength="3" maxlength="1000" rows="3"></textarea></label>' : '');
    openDialog('Confirmar operación',formWrap('action',fields,item,'Confirmar'));
    dialogBody.querySelector('form').dataset.msvAction = action;
  }
  function showAccess(item) {
    if (!canManageAccess(item)) return;
    var levels = ['commercial','operator','viewer'];
    if ((item.wp_roles || []).indexOf('editor') !== -1 && state.boot.user.level === 'director') levels = ['manager'];
    var html = '<p class="msv-note msv-field-full" data-user-content="true">' + esc(item.display_name || item.username) + ' · ' + esc(item.email) + '</p>' + select('level','Nivel de acceso',levels,item.level) + checkbox('enabled','Permitir acceso al CRM',!!item.enabled) + '<p class="msv-note msv-field-full">' + txt('Comercial: sus contactos, documentos y tareas. Operaciones: catálogo, trabajos y existencias. Solo lectura: consulta sin modificaciones. Dirección y gestión conservan los permisos de su cuenta autorizada.') + '</p>';
    openDialog('Gestionar acceso',formWrap('access',html,item,'Guardar permisos'));
  }
  function showAccessRequestReview(item) {
    if (!allowed('access_requests')) return;
    var facts = definition([['Nombre',item.first_name + ' ' + item.last_name],['Correo electrónico',item.email],['Teléfono',item.phone],['Motivo de la solicitud',item.reason],['Estado',label(item.status)],['Verificación de identidad',t(item.identity_verified ? 'Identidad verificada' : 'Pendiente de verificación')],['Fecha',date(item.created_at)],['Correo de acceso',accessMailLabel(item)],['Nota de la decisión',item.decision_note],['Nivel concedido',item.granted_level ? label(item.granted_level) : '']]);
    var actions = item.status === 'pending' ? (item.identity_verified ? ['approve','reject','reverify'] : ['reverify','reject']) : item.status === 'rejected' ? ['reopen'] : [];
    if (!actions.length) { openDialog('Revisar solicitud',facts + '<p class="msv-note">' + txt('Esta solicitud está aprobada. Para cambiar o retirar permisos utiliza Equipo y permisos.') + '</p>'); return; }
    var fields = '<div class="msv-field-full">' + facts + '</div>' + select('action','Decisión',actions,'','Elige una acción') + (item.status === 'pending' && item.identity_verified ? select('level','Nivel de acceso',['commercial','operator','viewer'],'commercial') : '') + '<label class="msv-field msv-field-full"><span>' + txt('Nota de la decisión') + '</span><textarea name="decision_note" rows="3" maxlength="2000"></textarea></label><p class="msv-note msv-field-full">' + txt('Para aprobar se exige identidad verificada. Las cuentas existentes mantienen sus permisos; las nuevas reciben solo el nivel limitado elegido y un enlace para crear su contraseña. Rechazar exige un motivo.') + '</p>';
    openDialog('Revisar solicitud',formWrap('access-request-review',fields,item,'Guardar decisión'));
  }
  function resendAccessRequest(item,el) {
    if (!allowed('access_requests') || el.disabled) return;
    el.disabled = true;
    request('access-requests/' + Number(item.id) + '/resend','POST',{}).then(function (result) {
      notice(t(result.item && result.item.mail_status === 'sent' ? 'El servidor de correo ha aceptado el mensaje. Esto no confirma su entrega en la bandeja de entrada.' : 'El correo no se ha enviado todavía. Revisa el estado del envío antes de reintentarlo.'));
      return loadBootstrap().then(loadSection);
    }).catch(function (e) { notice(e.message,true); }).finally(function () { el.disabled = false; });
  }
  function definition(values) { return '<dl class="msv-definition">' + values.filter(function (v) { return v[1] !== undefined && v[1] !== null && v[1] !== ''; }).map(function (v) { return '<dt>' + txt(v[0]) + '</dt><dd data-user-content="true">' + esc(v[1]) + '</dd>'; }).join('') + '</dl>'; }
  function viewItem(item) {
    var entity = routes[state.route].entity;
    var promise = entity === 'documents' ? request('documents/' + Number(item.id)).then(function (d) { return d.item || d; }) : Promise.resolve(item);
    var generation = openDialog('Detalle del registro','<div class="msv-loading">' + txt('Cargando…') + '</div>');
    promise.then(function (v) {
      if (generation !== dialogGeneration || !dialog.open) return;
      var html = '<h3 data-user-content="true">' + esc(v.name || v.title || v.category || '#' + v.id) + '</h3>';
      html += definition([['Referencia',v.number || v.reference || '#' + v.id],['Estado',v.status ? label(v.status) : null],['Nombre',v.name],['Empresa',v.company],['Teléfono',v.phone],['Correo electrónico',v.email],['Dirección',v.address],['País',v.country],['Tipo',v.kind ? label(v.kind) : v.type ? label(v.type) : null],['Contacto',v.contact_name],['Origen de la actividad',v.source ? label(v.source) : null],['Fecha',v.entry_date ? date(v.entry_date) : date(v.created_at)],['Fecha límite',v.due_at || v.due_date ? date(v.due_at || v.due_date) : null],['Prioridad',v.priority ? label(v.priority) : null],['Precio de venta (XAF)',v.unit_price != null ? money(v.unit_price) : null],['Existencias',v.stock_milli != null && Number(v.stock_tracked) ? quantity(v.stock_milli) + ' ' + (v.unit || '') : null]]);
      if (v.lines && v.lines.length) html += table(['Descripción','Cantidad','Precio','Importe'],v.lines.map(function (l) { return '<tr>' + cell(userText(l.description)) + cell(userText(quantity(l.quantity_milli))) + cell(userText(money(l.unit_price))) + cell(userText(money(l.line_total == null ? Math.round(Number(l.quantity_milli)*Number(l.unit_price)/1000) : l.line_total))) + '</tr>'; }));
      if (entity === 'documents') html += definition([['Subtotal',money(v.subtotal)],['Impuesto (%)',Number(v.tax_bps || 0)/100],['Impuesto',money(v.tax)]]);
      if (v.total != null || v.total_amount != null || v.amount != null) html += '<p class="msv-lines-total">' + txt('Total') + ': <span data-user-content="true">' + esc(money(entity === 'ledger' ? ledgerAmount(v) : v.total == null ? v.total_amount == null ? v.amount : v.total_amount : v.total)) + '</span></p>';
      html += definition([['Notas',v.notes],['Versión',v.version],['Confirmado',v.posted_at ? date(v.posted_at) : null]]);
      if (entity === 'documents' && !(offline && offline.native)) html += '<div class="msv-actions">' + button('Imprimir documento','data-msv-print-document') + '</div>';
      dialogBody.innerHTML = html;
      var company = state.boot.company || {}; var companyDetails = [company.address, company.phone, company.email, company.website].filter(Boolean).map(esc).join(' · '); var contact = v.contact || {}; var customerDetails = [contact.company,contact.address,contact.phone,contact.email].filter(Boolean).map(esc).join(' · ');
      var sheet = root.querySelector('[data-msv-print]'); sheet.innerHTML = '<h1>' + esc(state.boot.company_name || 'MSV') + ' · ' + esc(label(v.type || entity)) + '</h1><p data-user-content="true">' + companyDetails + '</p>' + (customerDetails ? '<p data-user-content="true">' + esc(v.contact_name || '') + ' · ' + customerDetails + '</p>' : '') + html + '<p style="margin-top:24px">' + txt('Documento de gestión comercial · CRM MSV') + '</p>';
    }).catch(function (e) { if (generation === dialogGeneration && dialog.open) dialogBody.innerHTML = errorBox(e.message); });
  }
  function exportEntity(entity, el) {
    el.disabled=true;var p=state.route==='reports'?new URLSearchParams():query();p.set('entity',entity);p.delete('per_page');p.delete('page');
    request('export?'+p.toString()).then(async function(data){
      if(typeof data.content!=='string')throw new Error(t('No se ha podido preparar el archivo.'));
      var outcome;if(offline && offline.engine)outcome=await offline.downloadReport(data);else {downloadReport(data);outcome={ok:true,browser:true};}
      if(outcome && outcome.cancelled){notice(t('Se ha cancelado la exportación. Los registros se conservan.'));return;}
      notice(t(data._offline && !data._complete?'Informe de copia parcial preparado. Incluye sólo los registros descargados y marca los cambios pendientes.':data._offline?'Informe local preparado. Revisa las columnas de estado local y los cambios pendientes.':data.truncated?'El archivo contiene los primeros 5.000 registros. Reduce el periodo para descargar todos los resultados.':'Archivo preparado para descargar.'));
    }).catch(function(error){notice(error.message,true);}).finally(function(){el.disabled=false;});
  }
  var searchTimer, lookupTimer, lookupGeneration = 0;
  listenRoot('click',function (event) {
    var el = event.target.closest('button,a'); if (!el || !root.contains(el)) return;
    if(el.hasAttribute('data-msv-online-admin')){if(!offline || !offline.native){event.preventDefault();window.open(config.crm+'?uma_online_admin=1#msv-access_requests','_blank','noopener');}return;}
    if (el.hasAttribute('data-msv-quick-create')) { event.preventDefault(); var destination = el.dataset.msvQuickCreate; if (routes[destination] && !state.locked) { if (!disposed && window.history) window.history.replaceState(null,'','#msv-' + destination); navigate(destination).then(function () { if (!state.locked && state.route === destination && canWriteRoute()) edit({}); }); } return; }
    if (el.hasAttribute('data-msv-close')) { event.preventDefault(); closeDialog(); return; }
    if (el.hasAttribute('data-msv-reload')) { event.preventDefault(); window.location.reload(); return; }
    if (el.hasAttribute('data-msv-lock')) { event.preventDefault(); el.disabled = true;
      var ready = offline && typeof offline.flush === 'function' ? offline.flush() : saveInlineDrafts();
      ready.then(function (saved) { if(!saved)return false;return request('auth/lock','POST',{}).then(function(){return true;}); }).then(function (locked) { if(!locked)return;closeDialog(true); state.resumeDialog = false; if(offline)offline.showGate();else renderUnlock(); }).catch(function (e) { notice(e.message,true); }).finally(function () { el.disabled = false; }); return;
    }
    if (el.hasAttribute('data-msv-repair')) { event.preventDefault(); el.disabled = true; request('system/repair','POST',{}).then(enterCRM).catch(startupError).finally(function () { el.disabled = false; }); return; }
    if (el.hasAttribute('data-msv-refresh')) { event.preventDefault(); el.disabled = true; (offline && offline.engine ? saveInlineDrafts().then(function(saved){if(!saved)return;return offline.refresh().then(function(){return loadBootstrap().then(loadSection);});}) : state.locked ? startCRM() : loadBootstrap().then(loadSection)).catch(function(e){if(offline && offline.engine)notice(e.message,true);else startupError(e);}).finally(function () { el.disabled = false; }); }
    if (state.busy && (el.hasAttribute('data-msv-create') || el.hasAttribute('data-msv-id') || el.hasAttribute('data-msv-export') || el.hasAttribute('data-msv-audience-export') || el.hasAttribute('data-msv-print-view') || el.hasAttribute('data-msv-page') || el.hasAttribute('data-msv-read') || el.hasAttribute('data-msv-read-all'))) { event.preventDefault(); return; }
    if (el.hasAttribute('data-msv-print-view')) printCurrentView();
    if (el.hasAttribute('data-msv-audience-export')) exportAudience(el);
    if (el.hasAttribute('data-msv-page')) { state.page = Math.max(1,Number(el.dataset.msvPage)||1); loadSection(); }
    if (el.hasAttribute('data-msv-create') && canWriteRoute()) edit({});
    if (el.hasAttribute('data-msv-id')) { var item = state.items.find(function (v) { return Number(v.id) === Number(el.dataset.msvId); }); if (!item) return;
      if(el.hasAttribute('data-msv-proposal-review'))reviewProposal(item);
      if (el.hasAttribute('data-msv-edit')) edit(item);
      if (el.hasAttribute('data-msv-view')) viewItem(item);
      if (el.hasAttribute('data-msv-action')) confirmAction(item,el.dataset.msvAction);
      if (el.hasAttribute('data-msv-access')) showAccess(item);
      if (el.hasAttribute('data-msv-request-review')) showAccessRequestReview(item);
      if (el.hasAttribute('data-msv-request-resend')) resendAccessRequest(item,el);
      if (el.hasAttribute('data-msv-archive')) openDialog('Archivar registro',formWrap('archive','<p class="msv-note msv-field-full">' + txt('El registro se retirará de la lista activa. Sus documentos y movimientos permanecerán en el historial.') + '</p>',item,'Archivar'));
    }
    if (el.hasAttribute('data-msv-add-line')) { var target = dialogBody.querySelector('[data-msv-lines]'); if (target.children.length < 100) { target.insertAdjacentHTML('beforeend',lineMarkup()); updateTotal(); if(offline)offline.capture(target.closest('form')); } }
    if (el.hasAttribute('data-msv-remove-line')) { var lines = dialogBody.querySelectorAll('.msv-line'); if (lines.length > 1) { var form=el.closest('form'); el.closest('.msv-line').remove(); updateTotal(); if(offline)offline.capture(form); } }
    if (el.hasAttribute('data-msv-read') || el.hasAttribute('data-msv-read-all')) { el.disabled = true; request('notifications/read','POST',el.hasAttribute('data-msv-read-all') ? { all: true } : { ids: [Number(el.dataset.msvRead)] }).then(function () { return loadBootstrap().then(loadSection); }).catch(function (e) { notice(e.message,true); }).finally(function () { el.disabled = false; }); }
    if (el.hasAttribute('data-msv-export')) exportEntity(el.dataset.msvExport,el);
    if (el.hasAttribute('data-msv-print-document')) { root.querySelector('[data-msv-print]').hidden = false; window.print(); }
  });
  listenRoot('submit',function (event) { var auth = event.target.closest('form[data-msv-auth]'); if (auth) { event.preventDefault(); submitUnlock(auth); return; } var form = event.target.closest('form[data-msv-form]'); if (!form) return; event.preventDefault(); saveForm(form); });
  listenRoot('input',function (event) {
    var el = event.target;
    if (el.hasAttribute('data-msv-category')) { clearTimeout(searchTimer); state.category = el.value; state.page = 1; searchTimer = setTimeout(loadSection,500); }
    if (el.hasAttribute('data-msv-audience-search')) searchAudienceOptions(el);
    if (el.hasAttribute('data-msv-search')) { clearTimeout(searchTimer); state.q = el.value; state.page = 1; searchTimer = setTimeout(loadSection,350); }
    if (el.hasAttribute('data-msv-line-quantity') || el.hasAttribute('data-msv-line-price') || el.name === 'tax_bps') updateTotal();
    if (el.hasAttribute('data-msv-lookup')) { clearTimeout(lookupTimer); var entity = el.dataset.msvLookup, search = el.value, gen = ++lookupGeneration; lookupTimer = setTimeout(function () { request(entity + '?per_page=100&status=active&q=' + encodeURIComponent(search)).then(function (data) { if (gen !== lookupGeneration || !el.isConnected) return; var previous = state[entity] || []; state[entity] = data.items || []; dialogBody.querySelectorAll('[data-msv-select="' + entity + '"]').forEach(function (selectEl) { var value = selectEl.value, selected = previous.find(function (v) { return String(v.id) === String(value); }); if (selected && !state[entity].some(function (v) { return String(v.id) === String(value); })) state[entity].push(selected); selectEl.innerHTML = lookupOptions(entity,value); }); }).catch(function (e) { var form = el.closest('form'); if (form) showFormError(form,e.message); }); },300); }
  });
  listenRoot('change',function (event) { var el = event.target;
    if (el.hasAttribute('data-msv-owner')) { state.owner = el.value; state.page = 1; loadSection(); }
    if (el.hasAttribute('data-msv-audience-filter')) { state.audience[el.dataset.msvAudienceFilter] = el.value; state.page = 1; loadSection(); }
    if (el.hasAttribute('data-msv-filter')) { state.filter = el.value; state.page = 1; loadSection(); }
    if (el.hasAttribute('data-msv-source')) { state.source = el.value; state.page = 1; loadSection(); }
    if (el.name === 'type' && el.closest('form[data-msv-form="stock"]')) { var qty = el.form.elements.quantity_milli; qty.min = el.value === 'adjust' ? '-1000000' : '0.001'; }
    if (el.hasAttribute('data-msv-date')) { state[el.dataset.msvDate] = el.value; state.page = 1; loadSection(); }
    if (el.hasAttribute('data-msv-line-product')) { var product = state.products.find(function (p) { return Number(p.id) === Number(el.value); }); if (product) { var line = el.closest('.msv-line'); line.querySelector('[data-msv-line-description]').value = product.name; line.querySelector('[data-msv-line-price]').value = routes[state.route].type === 'purchase' && product.cost_price != null ? product.cost_price : product.unit_price; updateTotal(); if(offline)offline.capture(el.closest('form'),true); } }
  });
  listenNode(dialog,'cancel',function (event) { event.preventDefault(); closeDialog(); });
  listenWindow('afterprint',function () { root.querySelector('[data-msv-print]').hidden = true; });
  listenWindow('hashchange',function () {
    var generation=++hashGeneration;
    (dialog.open?closeDialog():saveInlineDrafts()).then(function(closed){
      if(generation!==hashGeneration)return;
      if(!closed){if(window.history)window.history.replaceState(null,'','#msv-'+state.route);return;}
      if(state.boot)navigate(routeFromHash());
    });
  });
  if (!offline) { listenWindow('online',function () { notice(t('Conexión recuperada. Puedes actualizar tus registros.')); }); listenWindow('offline',function () { notice(t('Sin conexión. No se enviarán cambios hasta recuperar la conexión. Mantén este formulario abierto para conservar lo que has escrito.'),true); }); }
  listenRoot('uma:crm:unlocked',function(){startCRM().catch(startupError);});
  listenRoot('uma:crm:updated',function(){if(!dialog.open && !content.querySelector('form[data-msv-form]') && state.boot && !state.locked)loadBootstrap().then(loadSection).catch(function(e){notice(e.message,true);});});
  listenRoot('uma:crm:locked',function(){state.boot=null;state.items=[];state.contacts=[];state.products=[];state.users=[];state.report=null;state.locked=true;state.resumeDialog=false;state.generation++;closeDialog(true);root.querySelector('[data-msv-print]').innerHTML='';root.querySelector('[data-msv-user]').textContent='';root.classList.add('is-locked');root.querySelectorAll('[data-msv-lock]').forEach(function(el){el.hidden=true;});offline.showGate();});
  listenRoot('uma:crm:permissions',function(){
    state.items=[];state.contacts=[];state.products=[];state.users=[];state.report=null;state.generation++;closeDialog(true);content.replaceChildren();root.querySelector('[data-msv-print]').replaceChildren();
    loadBootstrap().then(function(){return navigate(state.route);}).then(function(){notice(t('Tus permisos han cambiado. Las operaciones anteriores se conservan protegidas para revisión.'),true);}).catch(function(error){notice(error.message,true);});
  });
  listenRoot('uma:crm:restored',function(){state.items=[];state.contacts=[];state.products=[];state.users=[];state.report=null;state.generation++;closeDialog(true);content.replaceChildren();loadBootstrap().then(function(){return navigate(state.route);}).catch(function(error){notice(error.message,true);});});
  listenRoot('uma:crm:draft-open',async function(event){
    try{var parts=String(event.detail && event.detail.key || '').split('/'),entity=parts[0],id=parts[1],destination=entity==='documents'?({quote:'quotes',sale:'sales',purchase:'purchases',job:'jobs'})[parts[2]]:entity==='admin_proposals'?({settings:'settings',access_request:'access_requests'})[parts[2]]:entity;
      if(!routes[destination] || !canWriteRoute(destination) && destination!=='settings')throw new Error(t('Tu cuenta no puede abrir este borrador.'));
      if(window.history)window.history.replaceState(null,'','#msv-'+destination);await navigate(destination);if(destination==='settings')return;
      if(id==='new')edit({});else if(/^-?[1-9]\d*$/.test(id)){var result=await request(routes[destination].entity+'/'+Number(id));edit(result.item);}else throw new Error(t('El borrador no corresponde a una ficha válida.'));
    }catch(error){notice(error.message,true);}
  });
  if(!root.querySelector('[data-msv-nav="admin_proposals"]')){var nav=root.querySelector('.msv-sidebar nav');if(nav){var link=document.createElement('a');link.href='#msv-admin_proposals';link.dataset.msvNav='admin_proposals';link.textContent=t('Propuestas administrativas');nav.appendChild(link);}}
  if(window.UMAMSVI18N)window.UMAMSVI18N.translateRoot(root);
  startCRM().catch(startupError);
  var refreshTimer = setInterval(function () { if (!disposed && !document.hidden && !dialog.open && state.boot) request('status').then(function (data) { if (state.boot) state.boot.counts = data.counts || {}; updateUnread((data.counts || {}).unread || 0); updateAccessPending((data.counts || {}).access_requests || 0); }).catch(function () {}); },60000);
  return {dispose:function () {
    disposed = true; state.locked = true; state.boot = null; state.items = []; state.contacts = []; state.products = []; state.users = []; state.report = null;
    state.generation++; dialogGeneration++; hashGeneration++; lookupGeneration++;
    clearInterval(refreshTimer); clearTimeout(searchTimer); clearTimeout(lookupTimer); clearTimeout(audienceSearchTimer);
    cleanup.forEach(function (fn) { fn(); }); if (dialog.open) dialog.close(); dialogBody.replaceChildren(); root.querySelector('[data-msv-print]').replaceChildren();
  }};
};
