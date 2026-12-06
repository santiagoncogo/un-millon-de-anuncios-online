'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { spawnSync } = require('node:child_process');
const { PACKAGE_VERSION, QA_IDENTITY, validateIdentity, validateVersion, manifest, parseArgs, fileMap } = require('../scripts/msix-package.cjs');

test('Store packaging rejects absent, incomplete, QA and placeholder identity before creating anything', () => {
  assert.throws(() => validateIdentity({}, 'store'), /incompleta/);
  assert.throws(() => validateIdentity(QA_IDENTITY, 'store'), /prueba/);
  assert.throws(() => validateIdentity({ ...QA_IDENTITY, identityName: 'YourPublisher.App' }, 'store'), /ejemplo/);
  const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'uma-msix-test-'));
  try {
    const result = spawnSync(process.execPath, [path.resolve(__dirname, '../scripts/msix-package.cjs'), '--mode', 'store', '--identity', path.join(temp, 'missing.json'), '--output', path.join(temp, 'output')], { encoding: 'utf8' });
    assert.equal(result.status, 1);
    assert.match(result.stderr, /Partner Center/);
    assert.equal(fs.existsSync(path.join(temp, 'output')), false);
  } finally { fs.rmSync(temp, { recursive: true, force: true }); }
});

test('Store versions require a positive first component, a zero revision and valid UInt16 values', () => {
  assert.equal(validateVersion(PACKAGE_VERSION), '1.4.0.0');
  for (const value of ['0.3.0.0', '1.3.0.1', '1.3.0', '1.65536.0.0', '1.03.0.0', '1.3.-1.0']) assert.throws(() => validateVersion(value));
});

test('identity and XML content cannot inject capabilities, paths or XML attributes', () => {
  const identity = validateIdentity({ identityName: '12345.UMA', publisher: 'CN=abc123', publisherDisplayName: 'Manga & Soluciones', displayName: 'Un Millón de Anuncios "Oficial"' }, 'store');
  const result = manifest(identity);
  assert.match(result, /Manga &amp; Soluciones/);
  assert.match(result, /&quot;Oficial&quot;/);
  assert.match(result, /Executable="app\\UnMillonDeAnuncios.exe"/);
  assert.equal((result.match(/Capability Name=/g) || []).length, 1);
  assert.match(result, /Capability Name="runFullTrust"/);
  for (const name of ['../escape', 'abc/def', 'a', 'x'.repeat(51), 'uma\nabc']) assert.throws(() => validateIdentity({ ...identity, identityName: name }, 'store'));
  assert.throws(() => validateIdentity({ ...identity, publisher: 'CN=x\nO=y' }, 'store'));
});

test('QA identity cannot be changed and production mode is never implicit', () => {
  assert.deepEqual(validateIdentity(QA_IDENTITY, 'qa'), QA_IDENTITY);
  assert.throws(() => validateIdentity({ ...QA_IDENTITY, identityName: 'Different.App' }, 'qa'));
  assert.throws(() => parseArgs([]));
  assert.throws(() => parseArgs(['--mode', 'qa', '--identity', 'real.json']));
  assert.throws(() => parseArgs(['--mode', 'qa', '--mode', 'store']));
  assert.throws(() => parseArgs(['--mode', 'qa', '--unknown', 'value']));
});

test('input inspection rejects signing credentials and symbolic links', () => {
  const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'uma-msix-files-'));
  try {
    fs.writeFileSync(path.join(temp, 'production.pfx'), 'not a certificate');
    assert.throws(() => fileMap(temp), /credenciales/);
    fs.unlinkSync(path.join(temp, 'production.pfx'));
    fs.writeFileSync(path.join(temp, 'app.txt'), 'content');
    assert.equal(fileMap(temp)['app.txt'].bytes, 7);
    // Windows runners may not have the symlink privilege; junctions still require rejection.
    fs.mkdirSync(path.join(temp, 'directory'));
    fs.symlinkSync(path.join(temp, 'directory'), path.join(temp, 'linked'), process.platform === 'win32' ? 'junction' : 'dir');
    assert.throws(() => fileMap(temp), /enlaces/);
  } finally { fs.rmSync(temp, { recursive: true, force: true }); }
});
