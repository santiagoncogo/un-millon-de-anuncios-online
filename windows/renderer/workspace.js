'use strict';
(() => {
  const names={
    es:['Mi perfil local','Correo','Estadísticas','Guardar','Nombre','Correo electrónico','Teléfono','País','Ciudad','Todos','Vistas','Sesiones','Anuncios','Periodo','Desde el inicio','Últimas 24 horas','Últimos 7 días','Últimos 30 días','Desde','Hasta','Aplicar','Sin datos','Redactar','Entrada','Borradores','Salida','Enviados','Pendiente de comprobar','Destinatarios','Asunto','Mensaje','Adjuntar','Poner en cola','Responder','Abrir','Revisar','Buscar','Sincronizar correo','Configurar buzón','Desconectar','Credencial de correo','Proveedor','Quitar borrador','Guardar adjunto','Web UMA','Anuncios de la web','Vistas en este equipo','Anuncio','Personalizado','Volver','Guardado','Última copia'],
    en:['Local profile','Mail','Statistics','Save','Name','Email','Phone','Country','City','All','Views','Sessions','Listings','Period','All time','Last 24 hours','Last 7 days','Last 30 days','From','To','Apply','No data','Compose','Inbox','Drafts','Outbox','Sent','Check delivery','Recipients','Subject','Message','Attach','Queue for sending','Reply','Open','Review','Search','Sync mail','Configure mailbox','Disconnect','Mail credential','Provider','Delete draft','Save attachment','UMA website','Website listings','Views on this device','Listing','Custom','Back','Saved','Last copy'],
    fr:['Mon profil local','Courrier','Statistiques','Enregistrer','Nom','Adresse e-mail','Téléphone','Pays','Ville','Tous','Vues','Sessions','Annonces','Période','Depuis le début','Dernières 24 heures','7 derniers jours','30 derniers jours','Du','Au','Appliquer','Aucune donnée','Rédiger','Boîte de réception','Brouillons','Boîte d’envoi','Envoyés','À vérifier','Destinataires','Objet','Message','Joindre','Mettre en attente','Répondre','Ouvrir','Vérifier','Rechercher','Synchroniser','Configurer la boîte','Déconnecter','Identifiant de messagerie','Fournisseur','Supprimer le brouillon','Enregistrer la pièce jointe','Site UMA','Annonces du site','Vues sur cet appareil','Annonce','Personnalisée','Retour','Enregistré','Dernière copie'],
    pt:['Perfil local','Correio','Estatísticas','Guardar','Nome','E-mail','Telefone','País','Cidade','Todos','Visualizações','Sessões','Anúncios','Período','Desde o início','Últimas 24 horas','Últimos 7 dias','Últimos 30 dias','De','Até','Aplicar','Sem dados','Escrever','Entrada','Rascunhos','Saída','Enviados','Verificar envio','Destinatários','Assunto','Mensagem','Anexar','Colocar na fila','Responder','Abrir','Rever','Pesquisar','Sincronizar','Configurar caixa','Desligar','Credencial de correio','Fornecedor','Eliminar rascunho','Guardar anexo','Site UMA','Anúncios do site','Visualizações neste dispositivo','Anúncio','Personalizado','Voltar','Guardado','Última cópia'],
    zh:['本地资料','邮件','统计','保存','姓名','电子邮件','电话','国家','城市','全部','浏览量','会话','广告','时段','全部时间','过去24小时','过去7天','过去30天','开始','结束','应用','暂无数据','写邮件','收件箱','草稿','发件箱','已发送','核实发送','收件人','主题','正文','添加附件','加入发送队列','回复','打开','检查','搜索','同步邮件','设置邮箱','断开连接','邮箱凭据','服务商','删除草稿','保存附件','UMA 网站','网站广告','本机浏览量','广告','自定义','返回','已保存','上次副本'],
    ar:['ملفي المحلي','البريد','الإحصاءات','حفظ','الاسم','البريد الإلكتروني','الهاتف','البلد','المدينة','الكل','المشاهدات','الجلسات','الإعلانات','الفترة','منذ البداية','آخر 24 ساعة','آخر 7 أيام','آخر 30 يوماً','من','إلى','تطبيق','لا توجد بيانات','إنشاء رسالة','الوارد','المسودات','الصادر','المرسل','تحقق من التسليم','المستلمون','الموضوع','الرسالة','إرفاق','إضافة إلى قائمة الإرسال','رد','فتح','مراجعة','بحث','مزامنة البريد','إعداد البريد','قطع الاتصال','بيانات اعتماد البريد','المزود','حذف المسودة','حفظ المرفق','موقع UMA','إعلانات الموقع','مشاهدات هذا الجهاز','الإعلان','فترة مخصصة','رجوع','تم الحفظ','آخر نسخة']
  };
  const keys=['localProfile','mail','metrics','save','name','email','phone','country','city','all','views','sessions','ads','period','ever','day','week','month','from','until','apply','empty','compose','inbox','draft','queued','sent','review','to','subject','body','attach','enqueue','reply','open','check','search','sync','configure','disconnect','password','provider','delete','saveFile','site','listings','local','listing','custom','back','saved','asOf'];
  const word=(language,key)=>names[language]?.[keys.indexOf(key)]||names.es[keys.indexOf(key)]||key;
  let activeFlush=null,refreshMail=null;
  function mount(host,mode,ctx){
    const {el,button,card,actions,state,tell,language,call,isCurrent,args}=ctx,owner=state.accountId;
    const w=k=>word(language,k);
    const request=(op,data={})=>call('workspace',{...data,op,expectedOwner:owner});
    const c=card(w(mode));host.append(c);
    const alive=()=>c.isConnected&&isCurrent();
    const field=(key,value='',type='text')=>{
      const label=el('label',w(key),'desktop-field');
      const input=el(type==='textarea'?'textarea':type==='select'?'select':'input');
      if(input.tagName==='INPUT')input.type=type;input.value=value;input.name=key;label.append(input);return [label,input];
    };
    const select=(key,choices,selection)=>{
      const [label,node]=field(key,'','select');
      choices.forEach(([value,name])=>node.add(new Option(name,value)));
      node.value=selection;return [label,node];
    };
    const btn=(key,fn,secondary=false)=>button(w(key),fn,'desktop-button'+(secondary?' secondary':''));
    const table=(heads,rows)=>{
      const wrap=el('div',null,'workspace-scroll'),tbl=el('table'),head=tbl.createTHead().insertRow(),body=tbl.createTBody();
      for(const h of heads){const th=el('th',w(h));th.scope='col';head.append(th);}
      for(const row of rows){const tr=body.insertRow();row.forEach(v=>tr.insertCell().textContent=String(v??'—'));}
      wrap.append(tbl);return wrap;
    };
    async function profile(){
      const values=await request('profile');if(!alive())return;
      const form=el('form',null,'workspace-form');const inputs={};
      for(const key of ['name','email','phone','country','city']){
        const [node,input]=field(key,values[key]??state.profile?.[key]??'',key==='email'?'email':key==='phone'?'tel':'text');input.maxLength=250;inputs[key]=input;form.append(node);
      }
      let dirty=false,revision=0;form.addEventListener('input',()=>{dirty=true;revision++;});
      const save=async()=>{if(!dirty)return;if(!form.reportValidity())throw new Error(w('email'));const n=revision;await request('saveProfile',Object.fromEntries(Object.entries(inputs).map(([k,v])=>[k,v.value])));if(n===revision)dirty=false;};
      // Flush through the same navigation and shutdown path as the CRM.
      activeFlush=save;const saveButton=btn('save',async()=>{await save();tell(w('saved'));});form.onsubmit=e=>{e.preventDefault();saveButton.click();};form.append(saveButton);c.append(form);
    }
    async function stats(){
      const data=await request('stats');if(!alive())return;
      const controls=el('div',null,'workspace-filters'),filters=el('div',null,'workspace-filters'),output=el('div');
      const [sourceLabel,source]=select('metrics',[['site',w('site')],['listings',w('listings')],['local',w('local')]],args.source||'site');
      const [periodLabel,period]=field('period','','select'),[startLabel,start]=field('from','','date'),[endLabel,end]=field('until','','date');
      const [countryLabel,country]=field('country','','select'),[cityLabel,city]=field('city','','select');
      controls.append(sourceLabel,periodLabel,startLabel,endLabel);filters.append(countryLabel,cityLabel);
      c.append(controls,filters,output);
      let seq=0;
      function choices(node,rows){const old=node.value;node.replaceChildren(new Option(w('all'),''));for(const v of [...new Set(rows)].filter(Boolean).sort((a,b)=>a.localeCompare(b,language)))node.add(new Option(v,v));node.value=[...node.options].some(v=>v.value===old)?old:'';}
      function periods(){const ids=source.value==='site'?['ever','day']:source.value==='local'?['ever','day','week','month','custom']:['ever'];period.replaceChildren(...ids.map(id=>new Option(w(id),id)));if(args.period==='day'&&ids.includes('day'))period.value='day';}
      async function draw(){
        const ticket=++seq,src=source.value,per=period.value;const custom=src==='local'&&per==='custom';
        startLabel.hidden=endLabel.hidden=!custom;cityLabel.hidden=src==='site';output.replaceChildren();
        let rows=[],stamp,totals;
        if(src==='site'){
          totals=data.site.periods[per==='day'?'24h':'all'];stamp=data.site.captured;
          rows=totals.countries.map(r=>({country:r.name,views:r.views,sessions:r.sessions}));
        }else if(src==='listings'){
          stamp=state.catalogCapturedAt;rows=state.catalog.map(i=>({id:i.id,title:i.title,country:i.country||'',city:i.location||'',views:i.views??null}));
        }else{
          const now=Date.now(),days={day:1,week:7,month:30};
          const since=custom?new Date(start.value+'T00:00:00').getTime():per==='ever'?0:now-days[per]*86400000;
          let until=now+1;if(custom){const day=new Date(end.value+'T00:00:00');day.setDate(day.getDate()+1);until=day.getTime();}
          if(!Number.isFinite(since)||!Number.isFinite(until)||until<=since)return;
          rows=(await request('stats',{since,until})).local;if(!alive()||ticket!==seq)return;
        }
        choices(country,rows.map(r=>r.country));const list=rows.filter(r=>!country.value||r.country===country.value);
        choices(city,list.map(r=>r.city));const filtered=list.filter(r=>src==='site'||!city.value||r.city===city.value);
        if(stamp)output.append(el('p',w('asOf')+' · '+new Date(stamp).toLocaleString(language),'desktop-muted'));
        if(src==='site'){
          const row=country.value?filtered[0]:totals;
          output.append(table(['views','sessions',...(!country.value?['ads']:[])],[[row?.views??0,row?.sessions??0,...(!country.value?[totals.ads]:[])]]),table(['country','views','sessions'],filtered.map(r=>[r.country,r.views,r.sessions])));
        }else{
          output.append(el('p',w('ads')+' · '+new Set(filtered.map(r=>r.id)).size+'   |   '+w('views')+' · '+(filtered.some(r=>r.views===null)?'—':filtered.reduce((n,r)=>n+r.views,0))));
          if(filtered.length)output.append(table(['listing','country','city','views'],filtered.sort((a,b)=>(b.views??-1)-(a.views??-1)).map(r=>[r.title,r.country||'—',r.city||'—',r.views])));else output.append(el('p',w('empty'),'desktop-empty'));
        }
      }
      const redraw=()=>draw().catch(e=>tell(e.message,true));
      for(const n of [country,city,period,start,end])n.onchange=redraw;
      source.onchange=()=>{country.value=city.value='';periods();redraw();};periods();await draw();
    }
    let page=0,folder='inbox',timer;
    const contents=el('div');const title=()=>{c.replaceChildren(el('h1',w('mail')),contents);contents.replaceChildren();};
    function stopEditor(){if(timer)clearTimeout(timer);activeFlush=null;}
    async function listing(){
      const index=++page;refreshMail=null;stopEditor();const model=await request('mailList');if(!alive()||index!==page)return;title();
      const nav=actions(btn('compose',()=>compose()),btn('configure',()=>configure(model),true),btn('sync',async b=>{b.disabled=true;try{await request('mailSync');await listing();}finally{b.disabled=false;}},true));
      contents.append(nav);if(model.address)contents.append(el('p',model.address));if(model.error)contents.append(el('p',model.error,'desktop-error'));
      const tabs=el('div',null,'desktop-actions'),[searchLabel,search]=field('search','','search'),rows=el('div');
      for(const key of ['inbox','draft','queued','sent','review']){const b=btn(key,()=>{folder=key;return listing();},key!==folder);b.setAttribute('aria-pressed',String(key===folder));tabs.append(b);}
      contents.append(tabs,searchLabel,rows);
      function list(){rows.replaceChildren();const q=search.value.toLocaleLowerCase(language);const records=model.messages.filter(m=>(m.status===folder||folder==='queued'&&m.status==='sending')&&[m.from,m.to,m.subject,m.preview].join(' ').toLocaleLowerCase(language).includes(q));if(!records.length)rows.append(el('p',w('empty'),'desktop-empty'));
        for(const m of records){const row=el('article',null,'desktop-row');row.append(el('strong',m.subject||'—'),el('p',(m.status==='inbox'?m.from:m.to)+' · '+new Date(m.at).toLocaleString(language)),el('p',m.preview),btn('open',async()=>{const letter=await request('mailRead',{id:m.id});if(!alive()||index!==page)return;return m.status==='draft'?compose(letter):detail(letter);},true));rows.append(row);}
      }
      search.oninput=list;list();refreshMail=async()=>{const updated=await request('mailList');if(alive()&&index===page){model.messages=updated.messages;list();}};
    }
    function configure(model){
      refreshMail=null;++page;title();const form=el('form',null,'workspace-form');
      const [p,provider]=select('provider',[['gmail','Gmail'],['hostinger','Hostinger']],model.provider);
      const [a,address]=field('email',model.address,'email'),[k,password]=field('password','','password');
      address.required=password.required=true;password.autocomplete='new-password';
      const hint=el('p',null,'desktop-muted');const explain=()=>{hint.textContent=provider.value==='gmail'?(language==='es'?'Gmail requiere una contraseña de aplicación de Google de 16 caracteres.':'Gmail · Google App Password (16)'):'Hostinger · IMAP / SMTP';};provider.onchange=explain;explain();
      const save=btn('save',async()=>{if(!form.reportValidity())return;await request('mailConfig',{provider:provider.value,address:address.value,password:password.value});password.value='';if(alive())await listing();});
      form.onsubmit=e=>{e.preventDefault();save.click();};form.append(p,a,k,hint,actions(save,btn('back',listing,true)));
      if(model.connected)form.append(btn('disconnect',async()=>{await request('mailDisconnect');await listing();},true));contents.append(form);
    }
    function detail(m){refreshMail=null;++page;title();contents.append(el('h2',m.subject||'—'),el('p',m.from+' → '+m.to),el('p',m.body,'workspace-body'));
      if(m.note)contents.append(el('p',m.note,'desktop-muted'));
      for(const f of m.files)contents.append(button(w('saveFile')+' · '+f.name,()=>request('mailFile',{id:m.id,fileId:f.id})));
      const nav=actions(btn('back',listing,true));if(['inbox','sent'].includes(m.status))nav.append(btn('reply',()=>compose({to:m.status==='inbox'?m.from:m.to,subject:/^re:/i.test(m.subject)?m.subject:'Re: '+m.subject})));
      if(['queued','review'].includes(m.status))nav.append(btn('check',async()=>{await request('mailCancel',{id:m.id});if(alive())compose(await request('mailRead',{id:m.id}));}));contents.append(nav);
    }
    function compose(initial={}){
      refreshMail=null;const index=++page;title();
      const form=el('form',null,'workspace-form'),[toLabel,to]=field('to',initial.to||''),[subLabel,subject]=field('subject',initial.subject||''),[bodyLabel,body]=field('body',initial.body||'','textarea'),files=el('div');
      let id=initial.id||'',dirty=!!(!id&&(initial.to||initial.subject)),revision=0,work=Promise.resolve(),sending=false;
      const current=()=>alive()&&index===page;
      const fields=()=>({to:to.value,subject:subject.value,body:body.value});
      function save(force=false){const task=work.catch(()=>{}).then(async()=>{if(!dirty&&!force)return;const n=revision;
        const m=await request('mailSave',{id,...fields()});id=m.id;if(n===revision)dirty=false;});work=task;return task;}
      const flush=()=>{clearTimeout(timer);return save();};activeFlush=flush;
      const showFiles=f=>{files.replaceChildren(...f.map(v=>el('p',v.name+' · '+Math.ceil(v.size/1024)+' KB')));};showFiles(initial.files||[]);
      form.oninput=()=>{dirty=true;revision++;clearTimeout(timer);timer=setTimeout(()=>save().catch(e=>tell(e.message,true)),500);};
      const guard=async(fn)=>{if(sending)return;sending=true;form.inert=true;try{clearTimeout(timer);await fn();}finally{sending=false;form.inert=false;}};
      const enqueue=btn('enqueue',()=>guard(async()=>{await save(true);await request('mailQueue',{id,...fields()});dirty=false;folder='queued';if(current())await listing();}));
      const back=btn('back',()=>guard(async()=>{await flush();if(current())await listing();}),true);
      const buttons=actions(btn('save',()=>guard(async()=>{await save(true);tell(w('saved'));})),btn('attach',()=>guard(async()=>{await save(true);const m=await request('mailAttach',{id});if(current())showFiles(m.files);}),true),enqueue,back);
      if(initial.id)buttons.append(btn('delete',()=>guard(async()=>{if(!window.confirm(w('delete')+'?'))return;await work;await request('mailRemove',{id});dirty=false;if(current())await listing();}),true));
      form.onsubmit=e=>e.preventDefault();form.append(toLabel,subLabel,bodyLabel,files,buttons);contents.append(form);
    }
    return mode==='localProfile'?profile():mode==='metrics'?stats():listing();
  }
  window.UMA_WORKSPACE={word,mount,async flush(){if(activeFlush)await activeFlush();},refresh(){refreshMail?.().catch(()=>{});},dispose(){activeFlush=null;refreshMail=null;}};
})();
