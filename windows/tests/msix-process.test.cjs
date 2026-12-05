'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

// Exercise the same C# helper as MSIX acceptance, with real process handles.
// This is a Windows-only contract test, not evidence of installing an MSIX.
test('native MSIX process observer retains PID, timeout and nonzero exit information', {
  skip: process.platform !== 'win32' ? 'Requires Windows kernel process handles.' : false,
  timeout: 30000,
}, () => {
  const source = fs.readFileSync(path.join(__dirname, '../scripts/msix-test.ps1'), 'utf8');
  const match = source.match(/Add-Type -TypeDefinition @'\r?\n([\s\S]*?)\r?\n'@/);
  assert.ok(match, 'The acceptance harness must contain its native process helper.');
  const definition = Buffer.from(match[1], 'utf8').toString('base64');
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'uma-native-observer-'));
  const script = path.join(directory, 'observe.ps1');
  try {
    fs.writeFileSync(script, '\uFEFF' + `
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -TypeDefinition ([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('${definition}')))
$children = New-Object 'Collections.Generic.List[Diagnostics.Process]'
$handles = New-Object 'Collections.Generic.List[Object]'
function Require([bool]$value, [string]$message) { if (-not $value) { throw $message } }
function Start-Fixture([int]$delay, [int]$code) {
  $start = New-Object Diagnostics.ProcessStartInfo
  $start.FileName = Join-Path $PSHOME 'powershell.exe'
  $start.Arguments = '-NoLogo -NoProfile -NonInteractive -Command "[Threading.Thread]::Sleep(' + $delay + '); exit ' + $code + '"'
  $start.UseShellExecute = $false
  $start.CreateNoWindow = $true
  $child = [Diagnostics.Process]::Start($start)
  $script:children.Add($child)
  return $child
}
try {
  $invalidRejected = $false
  try { [UMA.QaActivatedProcess]::new(0) } catch { $invalidRejected = $true }
  Require $invalidRejected 'A zero PID must fail before observation.'
  foreach ($expectedCode in @(0, 37)) {
    $child = Start-Fixture 2000 $expectedCode
    $observed = [UMA.QaActivatedProcess]::new([uint32]$child.Id)
    $handles.Add($observed)
    Require ($observed.ProcessId -eq $child.Id -and $observed.HandleProcessId -eq $child.Id) 'Native handle PID mismatch.'
    Require (-not $observed.WaitForExit(1)) 'The live child must time out instead of looking successful.'
    $prematureRejected = $false
    try { $ignored = $observed.ExitCode } catch { $prematureRejected = $true }
    Require $prematureRejected 'Exit code access before signaled exit must fail.'
    Require ($observed.WaitForExit(10000)) 'Child did not exit within the test limit.'
    Require ($observed.ExitCode -eq $expectedCode) 'Native exit status was lost or converted to success.'
    $observed.Dispose()
    $disposedRejected = $false
    try { $ignored = $observed.WaitForExit(0) } catch { $disposedRejected = $true }
    Require $disposedRejected 'Disposed handle must not remain usable.'
  }
  $child = Start-Fixture 15000 0
  $observed = [UMA.QaActivatedProcess]::new([uint32]$child.Id)
  $handles.Add($observed)
  Require (-not $observed.WaitForExit(1)) 'Timeout fixture ended too soon.'
  $observed.Terminate(23)
  Require ($observed.WaitForExit(0)) 'Terminated child did not signal completion.'
  Require ($observed.ExitCode -eq 23) 'Termination exit code must remain a failure.'
  @{ passed = $true; observedExitCodes = @(0, 37, 23); nativePidChecked = $true; timeoutChecked = $true; prematureExitCodeRejected = $true; disposedHandleRejected = $true } | ConvertTo-Json -Compress
} finally {
  foreach ($handle in $handles) { $handle.Dispose() }
  foreach ($child in $children) {
    try { if (-not $child.HasExited) { $child.Kill(); $child.WaitForExit(5000) | Out-Null } } finally { $child.Dispose() }
  }
}
`, 'utf8');
    const result = spawnSync('powershell.exe', ['-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', script], {
      encoding: 'utf8', timeout: 25000, windowsHide: true,
    });
    assert.ifError(result.error);
    assert.equal(result.status, 0, result.stdout + '\n' + result.stderr);
    const report = JSON.parse(result.stdout.trim());
    assert.equal(report.passed, true);
    assert.deepEqual(report.observedExitCodes, [0, 37, 23]);
    assert.equal(report.nativePidChecked, true);
    assert.equal(report.timeoutChecked, true);
  } finally { fs.rmSync(directory, { recursive: true, force: true }); }
});
