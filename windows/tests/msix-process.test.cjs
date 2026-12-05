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
  timeout: 60000,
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
$definition = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('${definition}'))
# PowerShell's property adapter can turn a throwing getter into $null. Call the
# real getter from compiled C# so this test observes its exception contract.
$testContract = @'
namespace UMA {
  public static class QaObserverTest {
    public static bool RejectsUnobservedExit(QaActivatedProcess process) {
      try { var ignored = process.ExitCode; }
      catch (System.InvalidOperationException) { return true; }
      return false;
    }
    public static uint ReadExitCode(QaActivatedProcess process) { return process.ExitCode; }
  }
}
'@
Add-Type -TypeDefinition ($definition + [Environment]::NewLine + $testContract)
$children = New-Object 'Collections.Generic.List[Diagnostics.Process]'
$handles = New-Object 'Collections.Generic.List[Object]'
$events = New-Object 'Collections.Generic.List[Threading.EventWaitHandle]'
function Require([bool]$value, [string]$message) { if (-not $value) { throw $message } }
function Start-Fixture([int]$code) {
  $prefix = 'UMA-NativeObserver-' + [Guid]::NewGuid().ToString('N')
  $releaseName = $prefix + '-release'
  $readyName = $prefix + '-ready'
  $release = [Threading.EventWaitHandle]::new($false, [Threading.EventResetMode]::ManualReset, $releaseName)
  $events.Add($release)
  $ready = [Threading.EventWaitHandle]::new($false, [Threading.EventResetMode]::ManualReset, $readyName)
  $events.Add($ready)
  # A handshake holds the child until the parent explicitly releases it. No
  # assertion depends on a sleeping child remaining alive for a guessed delay.
  $command = '$ErrorActionPreference = ''Stop''; $release = [Threading.EventWaitHandle]::OpenExisting(''' + $releaseName + '''); $ready = [Threading.EventWaitHandle]::OpenExisting(''' + $readyName + '''); try { [void]$ready.Set(); if (-not $release.WaitOne(30000)) { exit 98 }; exit ' + $code + ' } finally { $ready.Dispose(); $release.Dispose() }'
  $start = New-Object Diagnostics.ProcessStartInfo
  $start.FileName = Join-Path $PSHOME 'powershell.exe'
  $start.Arguments = '-NoLogo -NoProfile -NonInteractive -EncodedCommand ' + [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))
  $start.UseShellExecute = $false
  $start.CreateNoWindow = $true
  $child = [Diagnostics.Process]::Start($start)
  $script:children.Add($child)
  Require ($ready.WaitOne(10000)) 'Child did not complete its startup handshake.'
  return [PSCustomObject]@{ Process = $child; Release = $release }
}
try {
  $invalidRejected = $false
  try { [UMA.QaActivatedProcess]::new(0) } catch { $invalidRejected = $true }
  Require $invalidRejected 'A zero PID must fail before observation.'
  foreach ($expectedCode in @(0, 37)) {
    $fixture = Start-Fixture $expectedCode
    $child = $fixture.Process
    $observed = [UMA.QaActivatedProcess]::new([uint32]$child.Id)
    $handles.Add($observed)
    Require ($observed.ProcessId -eq $child.Id -and $observed.HandleProcessId -eq $child.Id) 'Native handle PID mismatch.'
    Require (-not $observed.WaitForExit(1)) 'The live child must time out instead of looking successful.'
    Require ([UMA.QaObserverTest]::RejectsUnobservedExit($observed)) 'Exit code access before signaled exit must fail.'
    Require ($fixture.Release.Set()) 'Child release event was not signaled.'
    Require ($observed.WaitForExit(10000)) 'Child did not exit within the test limit.'
    Require ([UMA.QaObserverTest]::ReadExitCode($observed) -eq $expectedCode) 'Native exit status was lost or converted to success.'
    $observed.Dispose()
    $disposedRejected = $false
    try { $ignored = $observed.WaitForExit(0) } catch { $disposedRejected = $true }
    Require $disposedRejected 'Disposed handle must not remain usable.'
  }
  $fixture = Start-Fixture 0
  $child = $fixture.Process
  $observed = [UMA.QaActivatedProcess]::new([uint32]$child.Id)
  $handles.Add($observed)
  Require (-not $observed.WaitForExit(1)) 'Timeout fixture ended too soon.'
  $observed.Terminate(23)
  Require ($observed.WaitForExit(0)) 'Terminated child did not signal completion.'
  Require ([UMA.QaObserverTest]::ReadExitCode($observed) -eq 23) 'Termination exit code must remain a failure.'
  @{ passed = $true; observedExitCodes = @(0, 37, 23); nativePidChecked = $true; timeoutChecked = $true; prematureExitCodeRejected = $true; disposedHandleRejected = $true; fixtureHandshake = $true } | ConvertTo-Json -Compress
} finally {
  foreach ($handle in $handles) { $handle.Dispose() }
  foreach ($child in $children) {
    try { if (-not $child.HasExited) { $child.Kill(); $child.WaitForExit(5000) | Out-Null } } finally { $child.Dispose() }
  }
  foreach ($event in $events) { $event.Dispose() }
}
`, 'utf8');
    const result = spawnSync('powershell.exe', ['-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', script], {
      encoding: 'utf8', timeout: 55000, windowsHide: true,
    });
    assert.ifError(result.error);
    assert.equal(result.status, 0, result.stdout + '\n' + result.stderr);
    const report = JSON.parse(result.stdout.trim());
    assert.equal(report.passed, true);
    assert.deepEqual(report.observedExitCodes, [0, 37, 23]);
    assert.equal(report.nativePidChecked, true);
    assert.equal(report.timeoutChecked, true);
    assert.equal(report.prematureExitCodeRejected, true);
    assert.equal(report.disposedHandleRejected, true);
    assert.equal(report.fixtureHandshake, true);
  } finally { fs.rmSync(directory, { recursive: true, force: true }); }
});
