(() => {
  'use strict';
  const SITE = 'https://unmillondeanuncios.online';
  const languages = ['es', 'en', 'fr', 'pt', 'zh', 'ar'];
  const words = {
    scope: ['La búsqueda utiliza sólo las fichas guardadas y sus datos visibles. Los datos ausentes no se deducen.', 'Search uses saved cards and their visible data only. Missing data is not inferred.', 'La recherche utilise uniquement les fiches enregistrées et leurs données visibles. Les données absentes ne sont pas déduites.', 'A pesquisa utiliza apenas fichas guardadas e dados visíveis. Os dados em falta não são deduzidos.', '搜索仅使用已保存的条目及可见数据，不会推断缺失的信息。', 'يستخدم البحث البطاقات المحفوظة وبياناتها الظاهرة فقط، ولا يستنتج البيانات المفقودة.'],
    count: ['Fichas guardadas', 'Saved cards', 'Fiches enregistrées', 'Fichas guardadas', '已保存条目', 'البطاقات المحفوظة'],
    empty: ['No hay coincidencias en esta copia guardada.', 'No matches in this saved copy.', 'Aucun résultat dans cette copie enregistrée.', 'Sem resultados nesta cópia guardada.', '此保存副本中没有匹配结果。', 'لا توجد نتائج مطابقة في هذه النسخة المحفوظة.'],
    reset: ['Limpiar filtros', 'Clear filters', 'Effacer les filtres', 'Limpar filtros', '清除筛选', 'مسح عوامل التصفية'],
    search: ['Buscar en esta copia', 'Search this copy', 'Rechercher dans cette copie', 'Pesquisar nesta cópia', '搜索此副本', 'البحث في هذه النسخة'],
    today: ['Hoy (fecha guardada)', 'Today (saved date)', 'Aujourd’hui (date enregistrée)', 'Hoje (data guardada)', '今天（保存的日期）', 'اليوم (التاريخ المحفوظ)'],
    transport: ['Los lugares se introducen manualmente. Esta copia no confirma distancias, plazas ni disponibilidad actual.', 'Enter places manually. This copy does not confirm distances, seats or current availability.', 'Saisissez les lieux manuellement. Cette copie ne confirme ni les distances, les places ni la disponibilité actuelle.', 'Introduza os locais manualmente. Esta cópia não confirma distâncias, lugares nem disponibilidade atual.', '请手动输入地点。此副本不能确认距离、座位或当前可用情况。', 'أدخل الأماكن يدوياً. لا تؤكد هذه النسخة المسافات أو المقاعد أو التوفر الحالي.'],
    noTransport: ['Esta copia no contiene fichas de transporte guardadas. Puedes preparar la búsqueda o consultar la web con conexión.', 'This copy contains no saved transport cards. You can prepare a search or check the website online.', 'Cette copie ne contient aucune fiche de transport. Vous pouvez préparer une recherche ou consulter le site avec une connexion.', 'Esta cópia não contém fichas de transporte guardadas. Pode preparar a pesquisa ou consultar o site com ligação.', '此副本没有保存的交通服务条目。您可以准备搜索，或联网后查看网站。', 'لا تحتوي هذه النسخة على بطاقات نقل محفوظة. يمكنك إعداد البحث أو زيارة الموقع عند الاتصال.'],
    manual: ['Escribir ubicación', 'Enter location', 'Saisir un lieu', 'Escrever localização', '输入位置', 'إدخال الموقع'],
    manualHint: ['Escribe el lugar en el campo de ubicación. No se ha solicitado ni obtenido tu GPS.', 'Enter the place in the location field. Your GPS has not been requested or obtained.', 'Saisissez le lieu dans le champ prévu. Votre GPS n’a été ni demandé ni obtenu.', 'Escreva o local no campo de localização. O seu GPS não foi pedido nem obtido.', '请在位置字段中输入地点。应用没有请求或获取您的 GPS 位置。', 'اكتب المكان في حقل الموقع. لم يُطلب موقع GPS الخاص بك ولم يتم الحصول عليه.'],
    live: ['Los datos GPS en directo requieren conexión y no se comprueban en esta copia.', 'Live GPS data requires a connection and is not checked in this copy.', 'Les données GPS en direct nécessitent une connexion et ne sont pas vérifiées dans cette copie.', 'Os dados GPS em direto precisam de ligação e não são verificados nesta cópia.', '实时 GPS 数据需要网络连接，此副本不会检查实时位置。', 'تتطلب بيانات GPS المباشرة اتصالاً ولا يتم التحقق منها في هذه النسخة.'],
    noLive: ['Sin datos en directo', 'No live data', 'Aucune donnée en direct', 'Sem dados em direto', '无实时数据', 'لا توجد بيانات مباشرة'],
    geo: ['Esta selección necesita datos geográficos que no están en la copia. Escribe la ubicación manualmente.', 'This selection needs geographic data absent from the copy. Enter a location manually.', 'Ce choix nécessite des données géographiques absentes de la copie. Saisissez le lieu manuellement.', 'Esta seleção precisa de dados geográficos ausentes da cópia. Escreva o local manualmente.', '此选项需要副本中未保存的地理数据。请手动输入地点。', 'يحتاج هذا الاختيار إلى بيانات جغرافية غير موجودة في النسخة. أدخل المكان يدوياً.'],
    choosePlace: ['Escribe primero un origen, destino o lugar.', 'Enter an origin, destination or place first.', 'Saisissez d’abord un départ, une destination ou un lieu.', 'Escreva primeiro uma origem, destino ou local.', '请先输入起点、终点或地点。', 'أدخل نقطة انطلاق أو وجهة أو مكاناً أولاً.'],
    maps: ['Abrir ubicación en Google Maps', 'Open location in Google Maps', 'Ouvrir le lieu dans Google Maps', 'Abrir localização no Google Maps', '在 Google 地图中打开位置', 'فتح الموقع في خرائط Google'],
    prepare: ['Preparar mensaje', 'Prepare message', 'Préparer le message', 'Preparar mensagem', '准备消息', 'إعداد الرسالة'],
    prepared: ['Texto preparado en esta pantalla; no se ha enviado ni puesto en cola. Cópialo antes de salir.', 'Text prepared on this screen; it has not been sent or queued. Copy it before leaving.', 'Texte préparé sur cet écran ; il n’a été ni envoyé ni mis en attente. Copiez-le avant de quitter.', 'Texto preparado neste ecrã; não foi enviado nem colocado em fila. Copie-o antes de sair.', '文本已在此页面准备好，尚未发送或加入队列。离开前请复制。', 'تم إعداد النص في هذه الشاشة؛ لم يُرسل ولم يُوضع في قائمة الانتظار. انسخه قبل المغادرة.'],
    localMessage: ['Puedes preparar el texto sin Internet. Para enviarlo, abre el formulario web con conexión. Los datos no se transfieren automáticamente.', 'Prepare text offline. To send it, open the website form online. Data is not transferred automatically.', 'Préparez le texte hors ligne. Pour l’envoyer, ouvrez le formulaire du site avec une connexion. Les données ne sont pas transférées automatiquement.', 'Prepare o texto offline. Para enviar, abra o formulário do site com ligação. Os dados não são transferidos automaticamente.', '可离线准备文本。发送时请联网打开网站表单，数据不会自动传输。', 'يمكنك إعداد النص دون اتصال. لإرساله افتح نموذج الموقع مع اتصال. لا تُنقل البيانات تلقائياً.'],
    openWeb: ['Abrir formulario web', 'Open website form', 'Ouvrir le formulaire web', 'Abrir formulário web', '打开网站表单', 'فتح نموذج الموقع'],
    selectText: ['Seleccionar texto para copiar', 'Select text to copy', 'Sélectionner le texte à copier', 'Selecionar texto para copiar', '选择文本以复制', 'تحديد النص لنسخه'],
    reason: ['Motivo', 'Reason', 'Motif', 'Motivo', '事由', 'الموضوع'],
    name: ['Nombre', 'Name', 'Nom', 'Nome', '姓名', 'الاسم'],
    email: ['Email', 'Email', 'E-mail', 'Email', '电子邮箱', 'البريد الإلكتروني'],
    phone: ['Teléfono', 'Phone', 'Téléphone', 'Telefone', '电话', 'الهاتف'],
    message: ['Mensaje', 'Message', 'Message', 'Mensagem', '消息', 'الرسالة'],
    whatsapp: ['Contactar por WhatsApp', 'Contact via WhatsApp', 'Contacter par WhatsApp', 'Contactar por WhatsApp', '通过 WhatsApp 联系', 'التواصل عبر واتساب'],
    international: ['Internacional', 'International', 'International', 'Internacional', '国际', 'دولي'],
    close: ['Cerrar', 'Close', 'Fermer', 'Fechar', '关闭', 'إغلاق'],
    required: ['Completa este campo antes de preparar el texto.', 'Complete this field before preparing the text.', 'Complétez ce champ avant de préparer le texte.', 'Preencha este campo antes de preparar o texto.', '准备文本前请填写此字段。', 'أكمل هذا الحقل قبل إعداد النص.'],
  };
  const mounted = new WeakMap();
  const fold = value => String(value || '').normalize('NFKD').replace(/\p{Diacritic}/gu, '').toLocaleLowerCase().replace(/[^\p{L}\p{N}\s]/gu, ' ').replace(/\s+/g, ' ').trim();
  const terms = value => fold(value).split(' ').filter(Boolean);
  const matches = (text, query) => terms(query).every(term => text.includes(term));
  function attach(container, options = {}) {
    mounted.get(container)?.dispose();
    const langIndex = Math.max(0, languages.indexOf(options.language));
    const word = key => words[key]?.[langIndex] || key;
    const cleanups = [], nodes = [];
    const doc = container.ownerDocument;
    const create = (tag, text, className) => { const node = doc.createElement(tag); if (text != null) node.textContent = text; if (className) node.className = className; return node; };
    const own = node => { nodes.push(node); return node; };
    const on = (node, event, callback, capture = false) => {
      if (!node) return;
      node.addEventListener(event, callback, capture);
      cleanups.push(() => node.removeEventListener(event, callback, capture));
    };
    const prevent = event => { event.preventDefault(); event.stopImmediatePropagation(); };
    const status = (parent, text) => { const node = own(create('p', text, 'uma-page-status')); node.setAttribute('role', 'status'); node.setAttribute('aria-live', 'polite'); parent.append(node); return node; };
    const button = (parent, label, action, className = 'desktop-button secondary uma-page-button') => {
      const node = own(create('button', label, className)); node.type = 'button';
      on(node, 'click', event => { prevent(event); action(); }, true); parent.append(node); return node;
    };
    const external = (url, result) => {
      if (typeof options.call !== 'function') return;
      Promise.resolve().then(() => options.call('open:external', { url })).catch(error => { if (result) result.textContent = String(error?.message || error).slice(0, 500); });
    };
    function filterCards(cards, host, controls, predicate) {
      const records = cards.map(card => ({ card, text: fold(card.textContent), initiallyHidden: card.hidden }));
      const hint = own(create('p', word('scope'), 'uma-page-scope')); host.append(hint);
      const result = status(host, '');
      const empty = own(create('p', word('empty'), 'uma-page-empty')); host.append(empty);
      const run = () => {
        let count = 0;
        for (const record of records) {
          const shown = !record.initiallyHidden && predicate(record);
          record.card.hidden = !shown;
          record.card.classList.add('uma-local-filter-card');
          if (shown) count++;
        }
        result.textContent = `${word('count')}: ${count} / ${records.length}`;
        empty.hidden = count > 0;
      };
      const reset = button(host, word('reset'), () => { for (const control of controls) { if (control.tagName === 'SELECT') control.selectedIndex = 0; else control.value = ''; } run(); });
      reset.dataset.umaPageReset = '1';
      for (const control of controls) { on(control, 'input', run); on(control, 'change', run); }
      cleanups.push(() => { for (const record of records) { record.card.hidden = record.initiallyHidden; record.card.classList.remove('uma-local-filter-card'); } });
      run(); return { run, result };
    }
    const selected = select => select && select.selectedIndex > 0 ? select.options[select.selectedIndex]?.textContent || '' : '';
    function interceptSearch(host, run, buttons) {
      on(host, 'submit', event => { prevent(event); run(); }, true);
      on(host, 'keydown', event => { if (event.key === 'Enter' && event.target.tagName === 'INPUT') { prevent(event); run(); } }, true);
      on(host, 'click', event => { const target = event.target.closest('button'); if (target && buttons.includes(target)) { prevent(event); run(); } }, true);
      for (const target of buttons) { target.type = 'button'; target.textContent = word('search'); }
    }

    const route = options.route || '';
    if (route === 'directories' || route.startsWith('sector-')) {
      const host = container.querySelector('.u532search');
      if (host) {
        const query = host.querySelector('input'), selects = Array.from(host.querySelectorAll('select'));
        const cards = Array.from(container.querySelectorAll('.u532cards > article.mv-v1167-card'));
        const controls = [query, ...selects].filter(Boolean);
        const search = Array.from(host.querySelectorAll('button'));
        const filter = filterCards(cards, host, controls, record => matches(record.text, query?.value) && selects.every(select => matches(record.text, selected(select))));
        interceptSearch(host, filter.run, search);
      }
    } else if (route === 'community') {
      const host = container.querySelector('.uma538-filter');
      if (host) {
        const query = host.querySelector('input'), selects = Array.from(host.querySelectorAll('select')), search = Array.from(host.querySelectorAll('button'));
        const cards = Array.from(container.querySelectorAll('.uma538-grid > article'));
        const filter = filterCards(cards, host, [query, ...selects].filter(Boolean), record => {
          const wanted = selects[1]?.selectedIndex;
          const links = Array.from(record.card.querySelectorAll('a[data-link]'), item => item.dataset.link);
          const kind = links.some(url => /^https:\/\/(www\.)?whatsapp\.com\/channel\//.test(url)) ? 1
            : links.some(url => /^https:\/\/chat\.whatsapp\.com\//.test(url)) ? 2 : 0;
          return matches(record.text, query?.value) && matches(record.text, selected(selects[0])) && (!wanted || wanted === kind);
        });
        interceptSearch(host, filter.run, search);
      }
    } else if (route === 'jobs') {
      const host = container.querySelector('#uma-jobs-search');
      if (host) {
        const inputs = ['keyword', 'location', 'salary', 'experiencia', 'contrato', 'modalidad'].map(id => container.querySelector('#uma-jobs-' + id)).filter(Boolean);
        const category = container.querySelector('#uma-jobs-categoria'), country = container.querySelector('#uma-jobs-country');
        const type = container.querySelector('#uma-jobs-tipo'), date = container.querySelector('#uma-jobs-fecha');
        if (date?.options[1]) date.options[1].textContent = word('today');
        const cards = Array.from(container.querySelectorAll('.uma-jobs-grid > article.uma-job-card'));
        const filter = filterCards(cards, host, [...inputs, category, country, type, date].filter(Boolean), record => {
          if (!inputs.every(input => matches(record.text, input.value)) || !matches(record.text, selected(category)) || !matches(record.text, selected(country))) return false;
          if (type?.selectedIndex > 0) {
            const link = fold(record.card.querySelector('.uma-job-link')?.textContent);
            if (type.selectedIndex === 1 && !link.includes('oferta')) return false;
            if (type.selectedIndex === 2 && !link.includes('demanda')) return false;
          }
          if (date?.selectedIndex > 0) {
            const raw = record.card.querySelector('time')?.textContent?.trim() || '', match = raw.match(/^(\d{2})\/(\d{2})\/(\d{4})$/);
            if (!match) return false;
            const day = new Date(Number(match[3]), Number(match[2]) - 1, Number(match[1]));
            if (day.getFullYear() !== Number(match[3]) || day.getMonth() !== Number(match[2]) - 1 || day.getDate() !== Number(match[1])) return false;
            const now = new Date(typeof options.now === 'function' ? options.now() : Date.now()); now.setHours(0, 0, 0, 0);
            const from = new Date(now); from.setDate(from.getDate() - ([0, 0, 6, 29][date.selectedIndex] || 0));
            if (day < from || day > now) return false;
          }
          return true;
        });
        const buttons = Array.from(container.querySelectorAll('.uma-jobs-search-submit,.uma-jobs-country-apply'));
        interceptSearch(container, filter.run, buttons);
      }
    } else if (route === 'transport') {
      const routeBox = container.querySelector('.uma541-route'), nearby = container.querySelector('.uma2216-nearby-panel');
      if (routeBox && nearby) {
        const routeInputs = Array.from(routeBox.querySelectorAll('input')), origin = routeInputs[0], destination = routeInputs[1];
        const manual = nearby.querySelector('.uma-t-geo-manual input'), query = nearby.querySelector('.uma2216-nearby-search input');
        const kind = nearby.querySelector('.uma2216-category-select select');
        const result = nearby.querySelector('.uma2216-location-status') || status(nearby, '');
        result.textContent = word('transport');
        const cards = Array.from(container.querySelectorAll('.uma2216-available article,.uma-t-results article'));
        const filterHost = container.querySelector('.uma2216-available') || nearby;
        const controls = [origin, destination, manual, query, kind, ...nearby.querySelectorAll('.uma-t-geo-grid select')].filter(Boolean);
        const filter = filterCards(cards, filterHost, controls, record => controls.every(control => matches(record.text, control.tagName === 'SELECT' ? selected(control) : control.value)));
        const searches = Array.from(routeBox.querySelectorAll('button')).filter(item => item.type === 'submit');
        const nearbyButtons = Array.from(nearby.querySelectorAll('.uma2216-nearby-buttons button'));
        if (nearbyButtons[0]) searches.push(nearbyButtons[0]);
        interceptSearch(container, () => { filter.run(); result.textContent = word('transport'); }, searches);
        const swap = routeBox.querySelector('button[aria-label]');
        on(swap, 'click', event => { prevent(event); [origin.value, destination.value] = [destination.value, origin.value]; filter.run(); }, true);
        for (const select of nearby.querySelectorAll('.uma-t-geo-grid select')) if (select.options.length <= 1) { select.disabled = true; select.title = word('geo'); }
        const radius = nearby.querySelector('.uma2216-radius-wrap select'); if (radius) { radius.disabled = true; radius.title = word('live'); }
        for (const target of container.querySelectorAll('.uma2216-location-refresh,.uma2247-map-locate')) {
          target.textContent = word('manual'); target.setAttribute('aria-label', word('manual'));
          on(target, 'click', event => { prevent(event); result.textContent = word('manualHint'); manual?.focus(); }, true);
        }
        for (const target of container.querySelectorAll('.uma2247-live-empty,.uma2247-live-login,.uma2209-gps-note,.uma2247-live-map-tools small')) target.textContent = word('live');
        const liveCount = container.querySelector('.uma2247-live-count'); if (liveCount) liveCount.textContent = word('noLive');
        if (!cards.length) { const blank = container.querySelector('.uma2216-available .uma-t-empty'); if (blank) blank.textContent = word('noTransport'); }
        const map = nearbyButtons[1];
        if (map) {
          map.textContent = word('maps');
          on(map, 'click', event => {
            prevent(event);
            const place = [origin?.value, destination?.value].filter(Boolean).join(' a ') || manual?.value || '';
            if (!place.trim()) { result.textContent = word('choosePlace'); manual?.focus(); return; }
            external('https://www.google.com/maps/search/?api=1&query=' + encodeURIComponent(place.trim().slice(0, 500)), result);
          }, true);
        }
      }
    } else if (route === 'contact') {
      const host = container.querySelector('.mv-form-grid'), reason = container.querySelector('#mv-reason');
      if (host && reason) {
        if (reason.options[0]) reason.options[0].value = '';
        if (reason.options.length < 2) {
          const values = new Set();
          for (const row of container.querySelectorAll('.mv-contact-card li > p.mv-muted')) for (const value of row.textContent.split('·').map(text => text.trim()).filter(Boolean)) {
            if (values.has(value)) continue; values.add(value);
            const option = create('option', value); option.value = value; reason.append(option);
          }
        }
        const fields = { reason, name: container.querySelector('#mv-c-name'), email: container.querySelector('#mv-c-email'), phone: container.querySelector('#mv-c-phone'), message: container.querySelector('#mv-c-message') };
        for (const [key, field] of Object.entries(fields)) if (field) {
          field.required = key !== 'phone'; if (field.tagName !== 'SELECT') field.maxLength = key === 'message' ? 10000 : key === 'email' ? 320 : 200;
          on(field, 'input', () => field.setCustomValidity(''));
        }
        const submit = host.querySelector('button');
        const hint = own(create('p', word('localMessage'), 'uma-page-scope')); host.append(hint);
        const preview = own(create('textarea', '', 'uma-page-message-preview')); preview.readOnly = true; preview.rows = 9; preview.hidden = true; preview.setAttribute('aria-label', word('message')); host.append(preview);
        const result = status(host, '');
        let selectButton;
        const prepare = () => {
          for (const field of Object.values(fields)) if (field) {
            field.setCustomValidity(field.required && !field.value.trim() ? word('required') : '');
            if (!field.reportValidity()) return;
          }
          preview.value = Object.entries(fields).filter(([, field]) => field?.value.trim()).map(([key, field]) => `${word(key)}: ${field.value.trim()}`).join('\n\n');
          preview.hidden = false; result.textContent = word('prepared'); if (selectButton) selectButton.disabled = false;
        };
        if (submit) { submit.type = 'button'; submit.textContent = word('prepare'); on(submit, 'click', event => { prevent(event); prepare(); }, true); }
        on(host, 'submit', event => { prevent(event); prepare(); }, true);
        on(host, 'keydown', event => { if (event.key === 'Enter' && event.target.tagName === 'INPUT') { prevent(event); prepare(); } }, true);
        selectButton = button(host, word('selectText'), () => { if (!preview.hidden) { preview.focus(); preview.select(); } }); selectButton.disabled = true;
        button(host, word('openWeb'), () => external(SITE + '/contacto/', result));
      }
    }

    // The app already animates the mobile company slider. Restore the separate rectangular carousel only.
    for (const carousel of container.querySelectorAll('.mv-hero-rect')) {
      const slides = Array.from(carousel.querySelectorAll('.mv-hero-rect-imglink')), dots = Array.from(carousel.querySelectorAll('.mv-rect-dot'));
      if (!slides.length) continue;
      let index = Math.max(0, slides.findIndex(slide => slide.classList.contains('is-active')));
      const captionIndex = index;
      const firstCaption = ['.mv-rect-cat', '.mv-rect-title', '.mv-rect-desc'].map(selector => carousel.querySelector(selector)?.textContent || '');
      const imagesByLink = new Map();
      for (const anchor of container.querySelectorAll('a[data-link]')) {
        const image = anchor.querySelector('img[src]');
        if (image && !imagesByLink.has(anchor.dataset.link)) imagesByLink.set(anchor.dataset.link, image.getAttribute('src'));
      }
      for (const slide of slides) {
        const image = slide.querySelector('img'); const known = imagesByLink.get(slide.dataset.link);
        if (image && !image.getAttribute('src') && known) image.setAttribute('src', known);
      }
      const show = next => {
        index = (next + slides.length) % slides.length;
        slides.forEach((slide, i) => { slide.classList.toggle('is-active', i === index); slide.setAttribute('aria-hidden', String(i !== index)); slide.tabIndex = i === index ? 0 : -1; });
        dots.forEach((dot, i) => { dot.classList.toggle('is-active', i === index); dot.setAttribute('aria-pressed', String(i === index)); });
        const caption = [index === captionIndex ? firstCaption[0] : '', slides[index].getAttribute('aria-label') || slides[index].querySelector('img')?.alt || '', index === captionIndex ? firstCaption[2] : ''];
        ['.mv-rect-cat', '.mv-rect-title', '.mv-rect-desc'].forEach((selector, i) => { const item = carousel.querySelector(selector); if (item) item.textContent = caption[i]; });
        const cta = carousel.querySelector('.mv-rect-cta-btn'); if (cta && slides[index].dataset.link) cta.dataset.link = slides[index].dataset.link;
      };
      on(carousel.querySelector('.mv-rect-prev'), 'click', event => { prevent(event); show(index - 1); }, true);
      on(carousel.querySelector('.mv-rect-next'), 'click', event => { prevent(event); show(index + 1); }, true);
      dots.forEach((dot, i) => on(dot, 'click', event => { prevent(event); show(i); }, true));
      show(index);
    }
    const contact = container.querySelector('.uma2337-contact-cta');
    if (contact) {
      const dialog = own(create('dialog', null, 'uma-page-contact-dialog')); dialog.id = 'uma2337-contact-dialog';
      const heading = create('h2', word('whatsapp')); heading.id = 'uma-page-contact-title'; dialog.append(heading); dialog.setAttribute('aria-labelledby', heading.id);
      const result = status(dialog, '');
      for (const [title, url] of [['Malabo', 'https://wa.me/240555777442'], ['Bata', 'https://wa.me/240222554541'], [word('international'), 'https://wa.me/34631866473']]) {
        button(dialog, title, () => external(url, result));
      }
      button(dialog, word('close'), () => dialog.close());
      container.append(dialog);
      on(contact, 'click', event => { prevent(event); if (!dialog.open) dialog.showModal(); }, true);
    }
    const mountedValue = { handled: ['directories', 'community', 'transport', 'jobs', 'contact'].includes(route) || route.startsWith('sector-'),
      dispose() { for (const cleanup of cleanups) cleanup(); for (const node of nodes) { if (node.tagName === 'DIALOG' && node.open) node.close(); node.remove(); } mounted.delete(container); } };
    mounted.set(container, mountedValue);
    return mountedValue;
  }
  globalThis.UMA_PAGE_ACTIONS = Object.freeze({ attach });
})();
