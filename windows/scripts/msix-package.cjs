'use strict';

// Packaging with the Windows SDK. This script never submits to Partner Center.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createHash } = require('node:crypto');
const { spawnSync } = require('node:child_process');

const ROOT = path.resolve(__dirname, '..');
const PACKAGE_VERSION = '1.3.0.0';
const QA_IDENTITY = Object.freeze({
  identityName: 'UMA.UnMillonDeAnuncios.PackagingTest',
  publisher: 'CN=UMA Packaging Test',
  publisherDisplayName: 'UMA Packaging Test',
  displayName: 'Un Millón de Anuncios · Prueba MSIX',
});
const ASSETS = Object.freeze({ 'StoreLogo.png': 50, 'Square44x44Logo.png': 44, 'Square150x150Logo.png': 150 });

function check(value, message) { if (!value) throw new Error(message); }
function xml(value) { return String(value).replace(/[<>&"']/g, char => ({ '<': '&lt;', '>': '&gt;', '&': '&amp;', '"': '&quot;', "'": '&apos;' })[char]); }
function hash(file) { return createHash('sha256').update(fs.readFileSync(file)).digest('hex'); }

function validateVersion(version) {
  check(typeof version === 'string' && /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/.test(version), 'La versión MSIX debe tener cuatro componentes enteros.');
  const parts = version.split('.').map(Number);
  check(parts.every(part => Number.isSafeInteger(part) && part <= 65535) && parts[0] > 0 && parts[3] === 0, 'Microsoft Store exige primer componente mayor que cero, valores UInt16 y revisión final cero.');
  return version;
}

function validateIdentity(input, mode) {
  check(mode === 'qa' || mode === 'store', 'Selecciona explícitamente --mode qa o --mode store.');
  check(input && typeof input === 'object' && !Array.isArray(input), 'Falta la identidad de Product identity de Partner Center.');
  const result = {};
  for (const key of ['identityName', 'publisher', 'publisherDisplayName', 'displayName']) {
    const value = input[key];
    check(typeof value === 'string' && value.length > 0 && value === value.trim() && !/[\x00-\x1f\x7f]/.test(value), 'Identidad incompleta o no válida: ' + key + '. Copia el valor exacto de Partner Center.');
    check(value.length <= (key === 'publisher' ? 8192 : 256), 'Valor demasiado largo en ' + key + '.');
    result[key] = value;
  }
  check(/^[A-Za-z0-9][A-Za-z0-9.-]{1,48}[A-Za-z0-9]$/.test(result.identityName), 'Identity/Name debe contener entre 3 y 50 caracteres ASCII alfanuméricos, puntos o guiones.');
  check(/^CN=\S/.test(result.publisher), 'Identity/Publisher debe ser el nombre distinguido exacto, comenzando por CN=.');
  if (mode === 'qa') {
    check(Object.keys(QA_IDENTITY).every(key => result[key] === QA_IDENTITY[key]), 'El modo QA sólo admite la identidad de prueba fija y separada.');
  } else {
    const placeholder = /packaging[ ._-]*test|placeholder|replace[ _-]*me|change[ _-]*me|your[ _-]*(publisher|identity|name)|\b(todo|example|ejemplo|pendiente|rellenar)\b|[<>\[\]{}]/i;
    check(Object.values(result).every(value => !placeholder.test(value)), 'Se rechazan identidades de ejemplo o de prueba en el modo Store.');
    check(result.identityName !== QA_IDENTITY.identityName && result.publisher !== QA_IDENTITY.publisher, 'La identidad QA no se puede publicar como producto de Store.');
  }
  return result;
}

function manifest(identity, version = PACKAGE_VERSION) {
  validateVersion(version);
  return `<?xml version="1.0" encoding="utf-8"?>
<Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"
  xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10"
  xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities"
  IgnorableNamespaces="uap rescap">
  <Identity Name="${xml(identity.identityName)}" Publisher="${xml(identity.publisher)}" Version="${xml(version)}" ProcessorArchitecture="x64" />
  <Properties>
    <DisplayName>${xml(identity.displayName)}</DisplayName>
    <PublisherDisplayName>${xml(identity.publisherDisplayName)}</PublisherDisplayName>
    <Description>Consulta anuncios guardados y prepara tus publicaciones sin conexión.</Description>
    <Logo>Assets\\StoreLogo.png</Logo>
  </Properties>
  <Resources>
    <Resource Language="es-ES" /><Resource Language="en-US" /><Resource Language="fr-FR" />
    <Resource Language="pt-PT" /><Resource Language="zh-CN" /><Resource Language="ar" />
  </Resources>
  <Dependencies>
    <TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.22000.0" MaxVersionTested="10.0.26100.0" />
  </Dependencies>
  <Applications>
    <Application Id="App" Executable="app\\UnMillonDeAnuncios.exe" EntryPoint="Windows.FullTrustApplication">
      <uap:VisualElements DisplayName="${xml(identity.displayName)}" Description="Consulta anuncios guardados y prepara tus publicaciones sin conexión."
        Square150x150Logo="Assets\\Square150x150Logo.png" Square44x44Logo="Assets\\Square44x44Logo.png" BackgroundColor="transparent" />
    </Application>
  </Applications>
  <Capabilities><rescap:Capability Name="runFullTrust" /></Capabilities>
</Package>
`;
}

function distribution(identity, mode, version = PACKAGE_VERSION) {
  return { channel: 'msix', applicationId: 'App', identityName: identity.identityName, publisher: identity.publisher, packageVersion: validateVersion(version), testingOnly: mode === 'qa' };
}

function parseArgs(args) {
  const result = {};
  for (let index = 0; index < args.length; index++) {
    const key = args[index];
    check(['--mode', '--identity', '--source', '--output', '--sdk'].includes(key), 'Argumento no reconocido: ' + key);
    check(!Object.hasOwn(result, key.slice(2)) && typeof args[index + 1] === 'string' && !args[index + 1].startsWith('--'), 'Falta el valor o se repite ' + key);
    result[key.slice(2)] = args[++index];
  }
  check(result.mode === 'qa' || result.mode === 'store', 'Debes elegir --mode qa o --mode store.');
  check(result.mode !== 'qa' || !result.identity, 'El modo QA no permite sustituir su identidad.');
  return result;
}

function inside(parent, file) {
  const relative = path.relative(parent, file);
  return relative !== '' && relative !== '..' && !relative.startsWith('..' + path.sep) && !path.isAbsolute(relative);
}

function fileMap(root) {
  const records = {};
  function visit(folder) {
    for (const entry of fs.readdirSync(folder, { withFileTypes: true })) {
      const file = path.join(folder, entry.name);
      const relative = path.relative(root, file).split(path.sep).join('/');
      check(!entry.isSymbolicLink(), 'El paquete no admite enlaces o junctions: ' + relative);
      check(!/(^|\/)(\.env(?:\..*)?|[^/]+\.(?:pfx|p12|pem|key))$/i.test(relative), 'El paquete contiene un archivo de credenciales no permitido: ' + relative);
      if (entry.isDirectory()) visit(file);
      else if (entry.isFile()) records[relative] = { sha256: hash(file), bytes: fs.statSync(file).size };
      else throw new Error('Tipo de archivo no permitido en el paquete: ' + relative);
    }
  }
  visit(root);
  return records;
}

function peMachine(file) {
  const fd = fs.openSync(file, 'r');
  try {
    const header = Buffer.alloc(64);
    check(fs.readSync(fd, header, 0, 64, 0) === 64 && header.toString('ascii', 0, 2) === 'MZ', 'El ejecutable no tiene cabecera PE válida.');
    const offset = header.readUInt32LE(0x3c), pe = Buffer.alloc(6);
    check(offset > 0 && offset < 64 * 1024 * 1024 && fs.readSync(fd, pe, 0, 6, offset) === 6 && pe.readUInt32LE(0) === 0x4550, 'El ejecutable no tiene firma PE válida.');
    return pe.readUInt16LE(4);
  } finally { fs.closeSync(fd); }
}

function findSdkTool(name, override) {
  if (override) {
    const file = path.resolve(override, name);
    check(fs.existsSync(file), 'La carpeta SDK indicada no contiene ' + name);
    return file;
  }
  const base = path.join(process.env['ProgramFiles(x86)'] || 'C:\\Program Files (x86)', 'Windows Kits', '10', 'bin');
  check(fs.existsSync(base), 'No se encontró Windows SDK. Instala sus herramientas de empaquetado.');
  const versions = fs.readdirSync(base).filter(value => /^10\.\d+\.\d+\.\d+$/.test(value)).sort((a, b) => b.localeCompare(a, undefined, { numeric: true }));
  for (const version of versions) {
    const file = path.join(base, version, 'x64', name);
    if (fs.existsSync(file)) return file;
  }
  throw new Error('No se encontró ' + name + ' en el Windows SDK instalado.');
}

function run(executable, args, options = {}) {
  const result = spawnSync(executable, args, { encoding: 'utf8', timeout: 180000, maxBuffer: 8 * 1024 * 1024, ...options });
  if (options.log) fs.writeFileSync(options.log, (result.stdout || '') + '\n' + (result.stderr || ''));
  check(!result.error && result.status === 0, path.basename(executable) + ' terminó con error: ' + (result.error?.message || result.stderr || result.stdout || result.status));
  return result;
}

function buildAssets(destination, assets = ASSETS) {
  fs.mkdirSync(destination, { recursive: true });
  const logo = path.resolve(ROOT, '../android/app/src/main/assets/ui/logo.png');
  check(fs.existsSync(logo), 'Falta el logotipo original.');
  const code = [
    'from PIL import Image', 'import pathlib, sys, json',
    'source=Image.open(sys.argv[1]).convert("RGBA")',
    'destination=pathlib.Path(sys.argv[2])',
    'for name, size in json.loads(sys.argv[3]).items():',
    '    icon=source.copy()', '    icon.thumbnail((size,size),Image.Resampling.LANCZOS)',
    '    canvas=Image.new("RGBA",(size,size),(255,255,255,0))',
    '    canvas.alpha_composite(icon,((size-icon.width)//2,(size-icon.height)//2))',
    '    canvas.save(destination/name,format="PNG")',
  ].join('\n');
  run(process.env.CODEX_PRIMARY_RUNTIME_PYTHON || 'python', ['-c', code, logo, destination, JSON.stringify(assets)]);
  for (const [name, size] of Object.entries(assets)) {
    const png = fs.readFileSync(path.join(destination, name));
    check(png.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10])) && png.readUInt32BE(16) === size && png.readUInt32BE(20) === size, 'El recurso PNG no tiene las dimensiones requeridas: ' + name);
  }
}

function main(argv = process.argv.slice(2)) {
  const options = parseArgs(argv);
  // Resolve identity before platform/build checks: a missing Store identity fails closed.
  const identityFile = options.identity ? path.resolve(options.identity) : path.join(ROOT, 'store/store-identity.json');
  const identity = options.mode === 'qa' ? validateIdentity(QA_IDENTITY, 'qa') : (() => {
    check(fs.existsSync(identityFile), 'Falta store-identity.json con los cuatro valores exactos de Product identity de Partner Center. No se generará un paquete Store con identidad ficticia.');
    return validateIdentity(JSON.parse(fs.readFileSync(identityFile, 'utf8')), 'store');
  })();
  check(process.platform === 'win32', 'La generación MSIX requiere Windows con MakeAppx del Windows SDK.');
  const source = fs.realpathSync(path.resolve(options.source || path.join(ROOT, 'release/win-unpacked')));
  const output = path.resolve(options.output || path.join(ROOT, 'release'));
  check(!inside(source, output) && source !== output, 'La salida debe quedar fuera de win-unpacked.');
  check(peMachine(path.join(source, 'UnMillonDeAnuncios.exe')) === 0x8664, 'Esta entrega sólo empaqueta un ejecutable x64 real.');
  check(fs.statSync(path.join(source, 'resources/app.asar')).size > 0, 'Falta resources/app.asar. Compila primero la aplicación.');
  const packagedInfo = JSON.parse(require('@electron/asar').extractFile(path.join(source, 'resources/app.asar'), 'package.json').toString('utf8'));
  check(packagedInfo.version === require('../package.json').version && packagedInfo.main === 'dist/main/main.js', 'La aplicación empaquetada no coincide con la versión o entrada del proyecto actual.');
  const originalFiles = fileMap(source);
  const makeappx = findSdkTool('makeappx.exe', options.sdk);
  fs.mkdirSync(output, { recursive: true });
  const name = options.mode === 'qa' ? `UMA-Windows-PackagingTest-x64-${PACKAGE_VERSION}` : `UMA-Windows-Store-x64-${PACKAGE_VERSION}`;
  const packageFile = path.join(output, name + '.msix');
  check(!fs.existsSync(packageFile), 'El paquete ya existe. Usa una carpeta de salida nueva para evitar sustituir una entrega.');
  const work = fs.mkdtempSync(path.join(process.env.RUNNER_TEMP || os.tmpdir(), 'uma-msix-'));
  const stage = path.join(work, 'stage'), extracted = path.join(work, 'unpacked');
  const reportFile = path.join(output, name + '.json');
  const report = {
    schemaVersion: 1, mode: options.mode, testingOnly: options.mode === 'qa', storeSubmitted: false,
    storeReady: false, packageVersion: PACKAGE_VERSION, appVersion: require('../package.json').version,
    architecture: 'x64', identity, platform: process.platform, makeappx, packageCreated: false,
    packageValidated: false, signature: 'unsigned', wackExecuted: false, installed: false,
    blockers: options.mode === 'qa'
      ? ['Identidad de prueba: este archivo no es un producto publicable.', 'Faltan los datos exactos de Product identity de Partner Center.', 'Faltan certificación, ficha revisada y envío confirmado.']
      : ['La identidad suministrada aún debe contrastarse con Partner Center.', 'Faltan pruebas de aceptación del paquete, WACK, revisión de ficha y certificación.'],
  };
  try {
    fs.mkdirSync(stage);
    fs.cpSync(source, path.join(stage, 'app'), { recursive: true, errorOnExist: true });
    const metadata = distribution(identity, options.mode);
    fs.writeFileSync(path.join(stage, 'app/resources/uma-distribution.json'), JSON.stringify(metadata, null, 2));
    fs.writeFileSync(path.join(stage, 'AppxManifest.xml'), manifest(identity));
    buildAssets(path.join(stage, 'Assets'));
    const expected = fileMap(stage);
    run(makeappx, ['pack', '/h', 'SHA256', '/d', stage, '/p', packageFile], { log: path.join(output, name + '-makeappx.log') });
    report.packageCreated = true;
    run(makeappx, ['unpack', '/p', packageFile, '/d', extracted], { log: path.join(output, name + '-unpack.log') });
    const actual = fileMap(extracted);
    for (const [relative, value] of Object.entries(expected)) {
      check(actual[relative]?.sha256 === value.sha256 && actual[relative]?.bytes === value.bytes, 'La extracción MSIX no conserva un archivo del paquete: ' + relative);
    }
    check(Object.keys(actual).every(relative => Object.hasOwn(expected, relative) || ['AppxBlockMap.xml', '[Content_Types].xml'].includes(relative)), 'El MSIX contiene un archivo inesperado.');
    check(JSON.stringify(fileMap(source)) === JSON.stringify(originalFiles), 'El empaquetado alteró la aplicación original.');
    report.packageValidated = true;
    report.filesVerifiedAfterUnpack = Object.keys(expected).length;
    report.sourceFilesUnchanged = true;
    report.file = path.basename(packageFile);
    report.sha256 = hash(packageFile);
    report.bytes = fs.statSync(packageFile).size;
    report.distribution = metadata;
    report.manifestSha256 = expected['AppxManifest.xml'].sha256;
    const listingLogo = 'StoreListingLogo300x300.png';
    buildAssets(path.join(output, 'store-assets'), { [listingLogo]: 300 });
    report.storeListingLogo = { file: 'store-assets/' + listingLogo, width: 300, height: 300, sha256: hash(path.join(output, 'store-assets', listingLogo)) };
    console.log('UMA_MSIX_PACKAGE ' + JSON.stringify(report));
  } catch (error) {
    report.error = error.message;
    throw error;
  } finally {
    fs.writeFileSync(reportFile, JSON.stringify(report, null, 2));
    fs.rmSync(work, { recursive: true, force: true });
  }
  return report;
}

if (require.main === module) {
  try { main(); } catch (error) { console.error(error.message); process.exitCode = 1; }
}
module.exports = { PACKAGE_VERSION, QA_IDENTITY, ASSETS, validateVersion, validateIdentity, manifest, distribution, parseArgs, fileMap, peMachine, main };
