const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const vm = require('node:vm');
const { spawn } = require('node:child_process');
const schema = require('../resources/snapshot/form.json');
const labels = require('../renderer/data/form-labels.json');
const countries = require('../renderer/data/uma-countries.json');
const root = path.resolve(__dirname, '..');
const sandbox = {};
vm.runInNewContext(fs.readFileSync(path.join(root, 'renderer/form-ui.js'), 'utf8'), sandbox);
const ui = sandbox.UMA_FORM_UI;
ui.configure(labels, countries);

test('all 33 actual fields, 26 categories and common option labels have six offline translations', () => {
  assert.equal(schema.length, 33);
  for (const lang of ['es', 'en', 'fr', 'pt', 'zh', 'ar']) {
    for (const field of schema) {
      assert.ok(labels.fields[field.name][lang]?.trim(), `${field.name}/${lang}`);
      assert.equal(ui.label(field, lang), labels.fields[field.name][lang] + (field.required ? ' *' : ''));
    }
    const category = schema.find(field => field.name === 'category_id');
    for (const option of category.options.filter(row => row.value)) assert.ok(labels.categories[option.value][lang]?.trim(), `${option.value}/${lang}`);
    for (const field of ['mv_condition', 'mv_currency', 'mv_is_offer']) {
      for (const option of schema.find(row => row.name === field).options) assert.ok(labels.options[field][option.value][lang]?.trim(), `${field}/${option.value}/${lang}`);
    }
    assert.ok(ui.message('subcategoryOriginal', lang));
  }
});

test('translation changes labels without changing submitted option IDs or mutating the schema', () => {
  const before = JSON.stringify(schema);
  for (const field of schema.filter(row => row.options)) for (const lang of labels.languages) {
    assert.deepEqual(Array.from(ui.options(field, lang), row => row.value), field.options.map(row => row.value));
  }
  assert.equal(JSON.stringify(schema), before);
  assert.equal(ui.label(schema[0], 'unknown-language'), 'Título del anuncio *');
  assert.equal(ui.label({ name: 'new_server_field', label: 'Original *', required: true }, 'en'), 'Original *');
});

test('country choices keep stable ISO codes and use the recovered Android country labels', () => {
  const french = Array.from(ui.countryOptions('fr'));
  assert.equal(french.length, countries.countries.length + 1);
  assert.equal(french.find(item => item.value === 'GQ').label, countries.countries.find(item => item.code === 'GQ').labels.fr);
  assert.deepEqual(Array.from(ui.countryOptions('ar'), item => item.value), french.map(item => item.value));
});

test('a sandboxed Electron select preserves removed choices on open and clears only on an explicit parent change', { timeout: 30000 }, async t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'uma-form-browser-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const result = path.join(dir, 'result.json');
  const env = { ...process.env }; delete env.ELECTRON_RUN_AS_NODE;
  const args = [path.join(__dirname, 'helpers/form-browser.cjs'), result];
  if (process.platform === 'linux') args.push('--ozone-platform=headless', '--disable-gpu');
  const child = spawn(require('electron'), args, { cwd: root, env, stdio: ['ignore', 'pipe', 'pipe'] });
  let logs = '';
  child.stdout.on('data', chunk => { logs += chunk; }); child.stderr.on('data', chunk => { logs += chunk; });
  const timer = setTimeout(() => child.kill(), 20000);
  const code = await new Promise((resolve, reject) => { child.once('error', reject); child.once('exit', resolve); });
  clearTimeout(timer);
  assert.equal(code, 0, logs.slice(-3000));
  const output = JSON.parse(fs.readFileSync(result, 'utf8'));
  assert.deepEqual(output, { missingCategory: true, initialCategory: '987654', initialSubcategory: '876543',
    missingSubcategory: true, originalName: 'Ordenadores', categoryAfterChange: '19', subcategoryAfterChange: '', events: 0, sandboxed: true });
});
