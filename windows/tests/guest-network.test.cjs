const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { spawn } = require('node:child_process');

test('native Electron keeps the isolated guest cookie and multipart while omitting account cookies', { timeout: 35000 }, async t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'uma-guest-network-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const output = path.join(dir, 'result.json'), env = { ...process.env }; delete env.ELECTRON_RUN_AS_NODE;
  const args = [path.join(__dirname, 'helpers/guest-network-browser.cjs'), output];
  if (process.platform === 'linux') args.push('--ozone-platform=headless', '--disable-gpu');
  const child = spawn(require('electron'), args, { cwd: path.resolve(__dirname, '..'), env, stdio: ['ignore', 'pipe', 'pipe'] });
  let logs = ''; child.stdout.on('data', data => logs += data); child.stderr.on('data', data => logs += data);
  const timer = setTimeout(() => child.kill(), 28000);
  const code = await new Promise((resolve, reject) => { child.once('error', reject); child.once('exit', resolve); });
  clearTimeout(timer); assert.equal(code, 0, logs.slice(-6000));
  const result = JSON.parse(fs.readFileSync(output, 'utf8'));
  for (const [key, value] of Object.entries(result)) assert.equal(value,
    key === 'publicSiteMutations' ? 0 : key === 'transport' ? 'native-node-http' : true, key);
});
