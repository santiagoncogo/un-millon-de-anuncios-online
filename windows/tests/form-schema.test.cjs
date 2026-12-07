const test = require('node:test');
const assert = require('node:assert/strict');
const schema = require('../resources/snapshot/form.json');
const { validatePublicationFields } = require('../dist/main/form-schema.js');
const copy = value => JSON.parse(JSON.stringify(value));
const valid = () => ({ title: 'Portátil en Malabo', content: 'Descripción preparada sin conexión.', category_id: '19',
  subcategory_id: '21', mv_city: 'Malabo', mv_phone: '555000000', mv_accept_responsibility: '1',
  mv_condition: 'usado', mv_currency: 'XAF', mv_is_offer: '0' });
const hasCode = code => error => error && error.code === code;

test('the bundled form accepts valid taxonomy and keeps optional subcategories optional', () => {
  assert.doesNotThrow(() => validatePublicationFields(schema, valid()));
  const without = valid(); delete without.subcategory_id;
  assert.doesNotThrow(() => validatePublicationFields(schema, without));
  assert.doesNotThrow(() => validatePublicationFields(schema, { ...valid(), category_id: '724', subcategory_id: '' }));
});

test('wrong, removed and cross-category choices cannot be enqueued and fields remain untouched', () => {
  for (const value of ['', '0', '0019', '9999999', '__proto__']) {
    const fields = { ...valid(), category_id: value }, before = copy(fields);
    assert.throws(() => validatePublicationFields(schema, fields), hasCode(value ? 'INVALID_CATEGORY' : 'CATEGORY_REQUIRED'));
    assert.deepEqual(fields, before);
  }
  for (const value of ['51', '9999999', '__proto__', '021']) {
    const fields = { ...valid(), subcategory_id: value }, before = copy(fields);
    assert.throws(() => validatePublicationFields(schema, fields), hasCode('INVALID_SUBCATEGORY'));
    assert.deepEqual(fields, before);
  }
});

test('a schema-required subcategory is required, without assuming that every parent requires one', () => {
  const changed = copy(schema); changed.find(field => field.name === 'subcategory_id').required = true;
  assert.throws(() => validatePublicationFields(changed, { ...valid(), subcategory_id: '' }), hasCode('SUBCATEGORY_REQUIRED'));
  assert.doesNotThrow(() => validatePublicationFields(changed, valid()));
});

test('required text and explicit consent are checked before queueing', () => {
  for (const name of ['title', 'content', 'mv_city', 'mv_phone']) {
    assert.throws(() => validatePublicationFields(schema, { ...valid(), [name]: '  \n\t' }), error => error.code === 'REQUIRED_FIELDS' && error.field === name);
  }
  for (const value of ['', '0', 'true', 'on']) {
    assert.throws(() => validatePublicationFields(schema, { ...valid(), mv_accept_responsibility: value }), hasCode('CONSENT_REQUIRED'));
  }
  const changed = copy(schema); changed.find(field => field.name === 'mv_accept_responsibility').required = false;
  assert.throws(() => validatePublicationFields(changed, { ...valid(), mv_accept_responsibility: '' }), hasCode('CONSENT_REQUIRED'));
});

test('select values remain server identifiers rather than translated labels', () => {
  for (const [name, value] of [['mv_condition', 'Used'], ['mv_currency', 'franc CFA'], ['mv_is_offer', 'Sí'], ['_uma_links_public', 'yes']]) {
    assert.throws(() => validatePublicationFields(schema, { ...valid(), [name]: value }), error => error.code === 'INVALID_OPTION' && error.field === name);
  }
  assert.doesNotThrow(() => validatePublicationFields(schema, { ...valid(), mv_country: 'Guinea Ecuatorial', mv_condition: 'como-nuevo', _uma_links_public: '1' }));
});

test('damaged or missing taxonomy stops enqueue without silently accepting arbitrary IDs', () => {
  const missingMap = copy(schema); delete missingMap.find(field => field.name === 'subcategory_id').byCategory;
  const missingGroup = copy(schema); delete missingGroup.find(field => field.name === 'subcategory_id').byCategory['19'];
  const duplicated = copy(schema); const category = duplicated.find(field => field.name === 'category_id'); category.options.push(category.options[1]);
  const duplicatedField = [...schema, schema[0]];
  const missingConsent = schema.filter(field => field.name !== 'mv_accept_responsibility');
  for (const broken of [null, [], missingMap, missingGroup, duplicated, duplicatedField, missingConsent]) {
    assert.throws(() => validatePublicationFields(broken, valid()), hasCode('FORM_SCHEMA_UNAVAILABLE'));
  }
});

test('field validation rejects nonstrings, NUL and oversized input, while file attachments remain a separate Store gate', () => {
  for (const value of [42, null, ['a'], 'bad\0text', 'x'.repeat(100001)]) {
    assert.throws(() => validatePublicationFields(schema, { ...valid(), content: value }), hasCode('INVALID_FIELD'));
  }
  // The required featured image is checked against encrypted attachments by Store.queueDraft, not a fake string field.
  assert.doesNotThrow(() => validatePublicationFields(schema, valid()));
});
