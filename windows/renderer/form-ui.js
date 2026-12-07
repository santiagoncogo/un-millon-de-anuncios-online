(() => {
  'use strict';
  const languages = new Set(['es', 'en', 'fr', 'pt', 'zh', 'ar']);
  let words = {}, countries = [];
  const own = (object, key) => object && Object.hasOwn(object, key) ? object[key] : undefined;
  const language = value => languages.has(value) ? value : 'es';
  function localized(row, lang, fallback = '') {
    return typeof own(row, language(lang)) === 'string' ? row[language(lang)]
      : typeof own(row, 'es') === 'string' ? row.es : fallback;
  }
  function message(key, lang) { return localized(own(words.messages, key), lang, key); }
  function configure(labels, catalog) {
    if (!labels || labels.schema_version !== 1 || !labels.fields || !labels.categories || !labels.messages) {
      throw new Error('El catálogo de etiquetas del formulario no es válido.');
    }
    words = labels;
    countries = catalog?.schema_version === 1 && Array.isArray(catalog.countries)
      ? catalog.countries.filter(row => row && /^[A-Z]{2}$/.test(row.code) && row.labels) : [];
  }
  function label(field, lang) {
    const data = typeof field === 'string' ? { name: field } : field || {};
    const result = localized(own(words.fields, data.name), lang, data.label || data.name || '').replace(/\s*\*\s*$/, '');
    return result + (data.required ? ' *' : '');
  }
  function options(field, lang) {
    if (!field || !Array.isArray(field.options)) return [];
    return field.options.map(option => {
      const value = String(option.value ?? '');
      let text = option.label || value;
      if (field.name === 'category_id') text = value ? localized(own(words.categories, value), lang, text) : message('chooseCategory', lang);
      else if (field.name === 'subcategory_id' && !value) text = message('chooseCategoryFirst', lang);
      else text = localized(own(own(words.options, field.name), value), lang, text);
      return { value, label: text };
    });
  }
  function optionElement(select, text, value) {
    const item = (select.ownerDocument || document).createElement('option');
    item.value = value; item.textContent = text;
    return item;
  }
  function preserveChoice(select, prior, lang) {
    const value = prior == null ? '' : String(prior);
    let option = Array.from(select.options).find(item => item.value === value);
    const missing = !!value && !option;
    if (missing) {
      option = optionElement(select, message('savedChoice', lang) + ' (#' + value.slice(0, 80) + ')', value);
      option.dataset.umaUnavailable = '1';
      select.append(option);
    }
    select.value = value;
    if (missing || option?.dataset?.umaUnavailable === '1') {
      select.dataset.umaUnavailable = '1'; select.setAttribute('aria-invalid', 'true');
      return true;
    }
    if (select.dataset.umaUnavailable === '1') {
      delete select.dataset.umaUnavailable; select.removeAttribute('aria-invalid');
    }
    return false;
  }
  function populateSubcategories(category, subcategory, byCategory, prior, lang) {
    const rows = own(byCategory, category.value);
    subcategory.replaceChildren(optionElement(subcategory, message(category.value ? 'chooseSubcategory' : 'chooseCategoryFirst', lang), ''));
    if (Array.isArray(rows)) for (const row of rows) {
      if (!row || typeof row.value !== 'string' || typeof row.label !== 'string') continue;
      // These are original catalogue names, deliberately not generated translations.
      subcategory.append(optionElement(subcategory, row.label, row.value));
    }
    const preserved = preserveChoice(subcategory, prior, lang);
    return { preserved, value: subcategory.value, available: Array.isArray(rows) ? rows.length : 0 };
  }
  function countryOptions(lang) {
    return [{ value: '', label: message('chooseCountry', lang) }, ...countries.map(row => ({ value: row.code, label: localized(row.labels, lang, row.code) }))];
  }
  globalThis.UMA_FORM_UI = Object.freeze({ configure, label, options, preserveChoice, populateSubcategories, countryOptions, message });
})();
