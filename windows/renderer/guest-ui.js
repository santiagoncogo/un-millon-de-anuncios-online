/* Guest publication controls. All wording and controls are included in the installer. */
(() => {
  'use strict';
  const words = {
    es: { name: 'Tu nombre completo', consent: 'Acepto que el equipo revise mi anuncio y cree una cuenta para mí, después de comprobar mis datos de contacto. Acepto las condiciones y la política de privacidad.',
      hint: 'Puedes preparar tu anuncio sin cuenta y sin conexión. Al pulsar Enviar, quedará guardado y se enviará cuando vuelva internet. El equipo lo revisará antes de publicarlo.',
      pending: 'Tu publicación ha sido recibida y está pendiente de revisión.', processing: 'El equipo está revisando tu publicación.', approved: 'Tu publicación ha sido aprobada.', rejected: 'El equipo ha revisado tu publicación y no la ha aprobado.',
      reference: 'Referencia', activate: 'Crear mi contraseña', publication: 'Ver publicación', queue: 'Guardado para enviar cuando haya conexión.', guest: 'Publicación como invitado', contact: 'Añade el prefijo internacional a tu teléfono, por ejemplo +240. El correo es opcional.' },
    en: { name: 'Your full name', consent: 'I agree that the team may review my listing and create an account for me after checking my contact details. I accept the terms and privacy policy.',
      hint: 'Prepare your listing without an account or an internet connection. When you select Send, it will be saved and sent when you reconnect. The team will review it before publication.',
      pending: 'Your listing was received and is awaiting review.', processing: 'The team is reviewing your listing.', approved: 'Your listing has been approved.', rejected: 'The team reviewed your listing and did not approve it.',
      reference: 'Reference', activate: 'Create my password', publication: 'View listing', queue: 'Saved to send when you reconnect.', guest: 'Guest publication', contact: 'Include the international country code in your phone number, for example +240. Email is optional.' },
    fr: { name: 'Votre nom complet', consent: 'J’accepte que l’équipe examine mon annonce et crée un compte pour moi après vérification de mes coordonnées. J’accepte les conditions et la politique de confidentialité.',
      hint: 'Préparez votre annonce sans compte et sans connexion. En choisissant Envoyer, elle sera enregistrée puis envoyée au retour d’internet. L’équipe l’examinera avant sa publication.',
      pending: 'Votre annonce a été reçue et attend son examen.', processing: 'L’équipe examine votre annonce.', approved: 'Votre annonce a été approuvée.', rejected: 'L’équipe a examiné votre annonce et ne l’a pas approuvée.',
      reference: 'Référence', activate: 'Créer mon mot de passe', publication: 'Voir l’annonce', queue: 'Enregistré pour être envoyé au retour de la connexion.', guest: 'Publication en tant qu’invité', contact: 'Ajoutez l’indicatif international à votre numéro, par exemple +240. L’adresse e-mail est facultative.' },
    pt: { name: 'O seu nome completo', consent: 'Aceito que a equipa reveja o meu anúncio e crie uma conta para mim depois de verificar os meus contactos. Aceito os termos e a política de privacidade.',
      hint: 'Prepare o seu anúncio sem conta e sem ligação à internet. Ao escolher Enviar, ficará guardado e será enviado quando a ligação voltar. A equipa irá revê-lo antes de o publicar.',
      pending: 'O seu anúncio foi recebido e aguarda revisão.', processing: 'A equipa está a rever o seu anúncio.', approved: 'O seu anúncio foi aprovado.', rejected: 'A equipa reviu o seu anúncio e não o aprovou.',
      reference: 'Referência', activate: 'Criar a minha palavra-passe', publication: 'Ver anúncio', queue: 'Guardado para enviar quando houver ligação.', guest: 'Publicação como convidado', contact: 'Inclua o indicativo internacional no telefone, por exemplo +240. O e-mail é opcional.' },
    zh: { name: '您的姓名', consent: '我同意团队审核我的广告，并在核实联系方式后为我创建账户。我接受服务条款和隐私政策。',
      hint: '无需账户或网络连接即可准备广告。点击发送后，广告将保存在本机，并在恢复联网时发送。团队审核后才会发布。',
      pending: '您的广告已收到，正在等待审核。', processing: '团队正在审核您的广告。', approved: '您的广告已获批准。', rejected: '团队已审核您的广告，但未批准发布。',
      reference: '参考编号', activate: '设置我的密码', publication: '查看广告', queue: '已保存，将在恢复联网后发送。', guest: '访客发布', contact: '电话号码请包含国际区号，例如 +240。电子邮箱为选填项。' },
    ar: { name: 'اسمك الكامل', consent: 'أوافق على أن يراجع الفريق إعلاني وينشئ حسابًا لي بعد التحقق من بيانات الاتصال. أوافق على الشروط وسياسة الخصوصية.',
      hint: 'يمكنك إعداد إعلانك دون حساب أو اتصال بالإنترنت. عند اختيار إرسال، سيُحفظ ويُرسل عند عودة الاتصال. سيراجعه الفريق قبل نشره.',
      pending: 'تم استلام إعلانك وهو في انتظار المراجعة.', processing: 'يراجع الفريق إعلانك.', approved: 'تمت الموافقة على إعلانك.', rejected: 'راجع الفريق إعلانك ولم يوافق على نشره.',
      reference: 'المرجع', activate: 'إنشاء كلمة المرور', publication: 'عرض الإعلان', queue: 'تم الحفظ للإرسال عند عودة الاتصال.', guest: 'النشر كزائر', contact: 'أضف رمز البلد الدولي إلى رقم هاتفك، مثل ‎+240. البريد الإلكتروني اختياري.' },
  };
  const message = (key, language = 'es') => (words[language] || words.es)[key] || words.es[key] || key;
  function append(form, { fields = {}, locked = false, language = 'es' } = {}) {
    if (!form || form.querySelector('[data-uma-guest-fields]')) return;
    const nameRow = document.createElement('div'); nameRow.className = 'desktop-field'; nameRow.dataset.umaGuestFields = 'name';
    const label = document.createElement('label'); label.htmlFor = 'field-guest-name'; label.textContent = message('name', language);
    const input = document.createElement('input'); input.id = label.htmlFor; input.type = 'text'; input.name = 'guest_name'; input.dataset.field = input.name;
    input.maxLength = 120; input.required = true; input.autocomplete = 'name'; input.disabled = !!locked; input.value = typeof fields.guest_name === 'string' ? fields.guest_name : '';
    nameRow.append(label, input); form.prepend(nameRow);
    const help = document.createElement('p'); help.className = 'desktop-muted'; help.textContent = message('contact', language); form.append(help);
    const row = document.createElement('div'); row.className = 'desktop-field checkbox-field responsibility';
    const consent = document.createElement('input'); consent.type = 'checkbox'; consent.id = 'field-guest-account-consent'; consent.name = 'guest_account_consent'; consent.dataset.field = consent.name; consent.value = '1'; consent.required = true; consent.disabled = !!locked; consent.checked = fields.guest_account_consent === '1';
    const consentLabel = document.createElement('label'); consentLabel.htmlFor = consent.id; consentLabel.textContent = message('consent', language); row.append(consent, consentLabel); form.append(row);
  }
  function receiptText(receipt, language = 'es') {
    if (!receipt || receipt.kind !== 'guest') return '';
    return [message(Object.hasOwn(words.es, receipt.status) ? receipt.status : 'pending', language),
      /^G-[A-F0-9]{12}$/.test(receipt.reference || '') ? `${message('reference', language)}: ${receipt.reference}` : ''].filter(Boolean).join(' ');
  }
  window.UMA_GUEST_UI = Object.freeze({ append, message, receiptText });
})();
