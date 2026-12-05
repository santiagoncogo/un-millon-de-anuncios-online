const { app, BrowserWindow } = require('electron');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '../..');
const output = process.argv[2];
const timer = setTimeout(() => app.exit(1), 18000);
app.whenReady().then(async () => {
  const win = new BrowserWindow({ show: false, webPreferences: { sandbox: true, contextIsolation: true, nodeIntegration: false } });
  win.webContents.session.webRequest.onBeforeRequest({ urls: ['http://*/*', 'https://*/*'] }, (_details, done) => done({ cancel: true }));
  await win.loadURL('data:text/html;charset=utf-8,' + encodeURIComponent('<!doctype html><html><head><meta http-equiv="Content-Security-Policy" content="default-src \'none\'"></head><body></body></html>'));
  const source = fs.readFileSync(path.join(root, 'renderer/form-ui.js'), 'utf8');
  const labels = JSON.parse(fs.readFileSync(path.join(root, 'renderer/data/form-labels.json'), 'utf8'));
  const countries = JSON.parse(fs.readFileSync(path.join(root, 'renderer/data/uma-countries.json'), 'utf8'));
  const schema = JSON.parse(fs.readFileSync(path.join(root, 'resources/snapshot/form.json'), 'utf8'));
  const result = await win.webContents.executeJavaScript(`(() => {
    ${source}
    const ui = globalThis.UMA_FORM_UI, schema = ${JSON.stringify(schema)};
    ui.configure(${JSON.stringify(labels)}, ${JSON.stringify(countries)});
    const category = document.createElement('select'), subcategory = document.createElement('select');
    document.body.append(category, subcategory);
    for (const item of ui.options(schema.find(field => field.name === 'category_id'), 'en')) category.add(new Option(item.label, item.value));
    let events = 0;
    document.body.addEventListener('change', () => events++); document.body.addEventListener('input', () => events++);
    const missingCategory = ui.preserveChoice(category, '987654', 'en');
    const groups = schema.find(field => field.name === 'subcategory_id').byCategory;
    const result = ui.populateSubcategories(category, subcategory, groups, '876543', 'en');
    const initialCategory = category.value, initialSubcategory = subcategory.value;
    category.value = '19';
    ui.populateSubcategories(category, subcategory, groups, '', 'fr');
    const originalName = Array.from(subcategory.options).find(option => option.value === '21').textContent;
    return { missingCategory, initialCategory, initialSubcategory, missingSubcategory: result.preserved,
      originalName, categoryAfterChange: category.value, subcategoryAfterChange: subcategory.value, events,
      sandboxed: typeof require === 'undefined' && typeof process === 'undefined' };
  })()`);
  fs.writeFileSync(output, JSON.stringify(result));
  win.destroy(); clearTimeout(timer); app.exit(0);
}).catch(error => { console.error(error); clearTimeout(timer); app.exit(1); });
