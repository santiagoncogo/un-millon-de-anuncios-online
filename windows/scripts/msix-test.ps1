[CmdletBinding()]
param(
  [string]$PackagePath = '',
  [string]$OutputPath = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# Appx is a Windows PowerShell module. Use its native host, not a compatibility remoting session.
if ($PSVersionTable.PSEdition -eq 'Core') {
  $forward = @('-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath)
  foreach ($name in $PSBoundParameters.Keys) { $forward += @('-' + $name, $PSBoundParameters[$name]) }
  & (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') @forward
  exit $LASTEXITCODE
}

if ($env:GITHUB_ACTIONS -ne 'true' -or -not $env:RUNNER_TEMP -or -not $env:RUNNER_OS -or $env:RUNNER_OS -ne 'Windows') {
  throw 'La instalación QA y su certificado temporal sólo se permiten en un runner Windows efímero de GitHub Actions.'
}

$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (-not $PackagePath) {
  $qaPackages = @(Get-ChildItem -LiteralPath (Join-Path $root 'release') -Filter 'UMA-Windows-PackagingTest-x64-*.msix' -File)
  if ($qaPackages.Count -ne 1) { throw 'Indica -PackagePath cuando la carpeta de salida no contenga exactamente un paquete QA x64.' }
  $PackagePath = $qaPackages[0].FullName
}
if (-not $OutputPath) { $OutputPath = Join-Path $root 'test-results\msix' }
$PackagePath = (Resolve-Path -LiteralPath $PackagePath).Path
$OutputPath = [IO.Path]::GetFullPath($OutputPath)
[IO.Directory]::CreateDirectory($OutputPath) | Out-Null
$packageReportPath = [IO.Path]::ChangeExtension($PackagePath, '.json')
$metadata = Get-Content -Raw -Encoding UTF8 -LiteralPath $packageReportPath | ConvertFrom-Json
$expectedIdentity = 'UMA.UnMillonDeAnuncios.PackagingTest'
$expectedPublisher = 'CN=UMA Packaging Test'
if ($metadata.mode -ne 'qa' -or $metadata.testingOnly -ne $true -or $metadata.packageValidated -ne $true -or $metadata.identity.identityName -ne $expectedIdentity -or $metadata.identity.publisher -ne $expectedPublisher) {
  throw 'Este ensayo no admite una identidad Store ni un paquete no verificado de QA.'
}
if ((Get-FileHash -LiteralPath $PackagePath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $metadata.sha256) {
  throw 'El MSIX no coincide con la huella del informe de empaquetado.'
}

$reportPath = Join-Path $OutputPath 'msix-acceptance.json'
$acceptanceId = [Guid]::NewGuid().ToString()
$work = Join-Path $env:RUNNER_TEMP ('uma-msix-install-' + $acceptanceId)
[IO.Directory]::CreateDirectory($work) | Out-Null
$certificate = $null
$installed = $null
$trustedCertificatePath = $null
$report = [ordered]@{
  schemaVersion = 1; passed = $false; testingOnly = $true; acceptanceRunId = $acceptanceId
  packageFile = [IO.Path]::GetFileName($PackagePath); packageSha256 = $metadata.sha256
  packageVersion = $metadata.packageVersion; appVersion = $metadata.appVersion
  system = [Environment]::OSVersion.VersionString; platform = 'win32'
  installed = $false; launchMechanism = 'IApplicationActivationManager.ActivateApplication'
  debugLauncherUsed = $false; operatingSystemRestarted = $false; physicalNetworkDisconnected = $false
  wackExecuted = $false; storeSubmitted = $false; productionCertificateUsed = $false
  privateCertificateExported = $false; phases = [ordered]@{}; cleanup = [ordered]@{}; error = $null
}

function Save-Report {
  $json = $script:report | ConvertTo-Json -Depth 50
  [IO.File]::WriteAllText($script:reportPath, $json, (New-Object Text.UTF8Encoding($false)))
}

function Require([bool]$Condition, [string]$Message) {
  if (-not $Condition) { throw $Message }
}

function Find-SdkTool([string]$Name) {
  $base = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin'
  $versions = Get-ChildItem -LiteralPath $base -Directory | Where-Object { $_.Name -match '^10\.\d+\.\d+\.\d+$' } | Sort-Object { [Version]$_.Name } -Descending
  foreach ($version in $versions) {
    $tool = Join-Path $version.FullName ('x64\' + $Name)
    if (Test-Path -LiteralPath $tool -PathType Leaf) { return $tool }
  }
  throw ('No se encontró ' + $Name + ' en Windows SDK.')
}

function Invoke-Phase([string]$Phase, [string]$DataProfile, [string]$Manifest) {
  $output = Join-Path $script:OutputPath $Phase
  [IO.Directory]::CreateDirectory($output) | Out-Null
  $runtimePath = Join-Path $output 'smoke-runtime.json'
  Require (-not (Test-Path -LiteralPath $runtimePath)) ('Ya existe evidencia de otra ejecución: ' + $runtimePath)
  $runId = [Guid]::NewGuid().ToString()
  $arguments = '--uma-smoke-test --uma-smoke-output="' + $output + '" --uma-smoke-run-id=' + $runId
  if ($Phase -eq 'seed' -or $Phase -eq 'verify') {
    $arguments += ' --uma-smoke-phase=' + $Phase + ' --uma-smoke-profile="' + $DataProfile + '" --uma-smoke-manifest="' + $Manifest + '" --uma-acceptance-run-id=' + $script:acceptanceId
  } else {
    $arguments += ' --uma-store-screenshots'
  }
  $appUserModelId = $script:installed.PackageFamilyName + '!App'
  # Keep the actual kernel handle from activation until the exit code is read.
  # Reopening a PID through System.Diagnostics.Process can lose that information
  # after an externally activated packaged process has exited.
  $activated = [UMA.QaActivation]::Activate($appUserModelId, $arguments)
  $processId = $activated.ProcessId
  $phaseResult = [ordered]@{
    passed = $false; processId = $processId; handleProcessId = $activated.HandleProcessId
    nativeProcessHandleRetained = $true; waitCompleted = $false; exitCode = $null
    runId = $runId; runtime = $null
  }
  $script:report.phases[$Phase] = $phaseResult
  Save-Report
  try {
    Require ($activated.HandleProcessId -eq $processId) 'El handle nativo no corresponde al proceso activado.'
    $completed = $activated.WaitForExit(90000)
    $phaseResult.waitCompleted = $completed
    if (-not $completed) { $activated.Terminate(1) }
    Require $completed ('El proceso MSIX no terminó dentro del límite: ' + $Phase)
    $exitCode = $activated.ExitCode
    $phaseResult.exitCode = $exitCode
    Require ($null -ne $exitCode -and $exitCode -eq 0) ('El proceso MSIX terminó con código ' + $exitCode + ': ' + $Phase)
  } finally {
    $activated.Dispose()
    Save-Report
  }
  Require (Test-Path -LiteralPath $runtimePath -PathType Leaf) ('Falta el resultado de la aplicación MSIX: ' + $Phase)
  $runtime = Get-Content -Raw -Encoding UTF8 -LiteralPath $runtimePath | ConvertFrom-Json
  Require ($runtime.processId -eq $processId) 'La evidencia MSIX no corresponde al proceso activado.'
  Require ($runtime.runId -eq $runId -and $runtime.passed -eq $true -and $runtime.version -eq $script:metadata.appVersion) 'La ejecución MSIX no devolvió la versión o el resultado esperado.'
  Require ($runtime.packaged -eq $true -and $runtime.platform -eq 'win32') 'El ensayo no corresponde a un ejecutable Windows empaquetado.'
  Require ($runtime.nativeMsix -eq $true -and $runtime.distribution.channel -eq 'msix' -and $runtime.distribution.testingOnly -eq $true) 'El proceso no tiene identidad MSIX nativa de QA.'
  Require ($runtime.keyProtection -eq 'windows-dpapi' -and $runtime.protectedKeyReopened -eq $true -and $runtime.persistence -eq $true) 'La protección o recuperación DPAPI de MSIX no pasó.'
  Require ($runtime.runtime.offline -eq $true) 'El proceso MSIX no ejecutó el cliente de ensayo sin conexión.'
  if ($Phase -eq 'seed' -or $Phase -eq 'verify') {
    Require ($runtime.acceptance.phase -eq $Phase -and $runtime.acceptance.acceptanceRunId -eq $script:acceptanceId -and $runtime.acceptance.keyProtection -eq 'windows-dpapi') 'La fase persistente MSIX no coincide.'
    Require ($runtime.desktopAcceptance.phase -eq $Phase -and $runtime.desktopAcceptance.passed -eq $true) 'Falta la aceptación del CRM y los invitados en escritorio.'
    Require ($runtime.desktopAcceptance.checks.crmNetworkRequests -eq 0 -and $runtime.desktopAcceptance.checks.guestNetworkRequests -eq 0) 'La prueba de escritorio intentó usar la red.'
    foreach ($check in @('guestQueuedOffline','guestConsent','encryptedAttachment','guestIdempotencyIdentity','personalContact','personalProduct','crmDurableOperationUUIDs','privateFieldsEncrypted')) {
      Require ($runtime.desktopAcceptance.checks.$check -eq $true) ('No se validó el CRM o invitado offline: ' + $check)
    }
    if ($Phase -eq 'seed') {
      Require ($runtime.acceptance.checks.manifestWritten -eq $true) 'La primera fase no guardó sus datos esperados.'
    } else {
      foreach ($check in @('sameProfile','reopenedProtectedContent','encryptedFilesUnchanged','verificationDidNotSeedData')) {
        Require ($runtime.desktopAcceptance.checks.$check -eq $true) ('El CRM o invitado no se conservó entre procesos MSIX: ' + $check)
      }
      foreach ($check in @('sameProfile','persistedContentKey','guestDraft','queuedDraft','encryptedAttachment','settings','account','favorites','catalog','readNotice','resumedOnboarding','importedDraft','importedEncryptedAttachment','importLedger','privateAccountCollections','encryptedReminder','verificationDidNotSeedData')) {
        Require ($runtime.acceptance.checks.$check -eq $true) ('No se conservó un dato entre procesos MSIX: ' + $check)
      }
    }
  }
  $phaseResult.passed = $true
  $phaseResult.runtime = $runtime
  Save-Report
  return $phaseResult
}

try {
  Import-Module Appx
  Require (@(Get-AppxPackage -Name $expectedIdentity).Count -eq 0) 'Ya existe un paquete QA. El ensayo no modifica instalaciones previas.'
  Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace UMA {
  [ComImport, Guid("45BA127D-10A8-46EA-8AB7-56EA9078943C")]
  internal class ApplicationActivationManager { }
  [ComImport, Guid("2E941141-7F97-4756-BA1D-9DECDE894A3D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  internal interface IApplicationActivationManager {
    [PreserveSig] int ActivateApplication([MarshalAs(UnmanagedType.LPWStr)] string appUserModelId, [MarshalAs(UnmanagedType.LPWStr)] string arguments, uint options, out uint processId);
    [PreserveSig] int ActivateForFile([MarshalAs(UnmanagedType.LPWStr)] string appUserModelId, IntPtr itemArray, [MarshalAs(UnmanagedType.LPWStr)] string verb, out uint processId);
    [PreserveSig] int ActivateForProtocol([MarshalAs(UnmanagedType.LPWStr)] string appUserModelId, IntPtr itemArray, out uint processId);
  }
  public sealed class QaActivatedProcess : IDisposable {
    private IntPtr handle;
    private bool exited;
    public int ProcessId { get; private set; }
    public int HandleProcessId { get; private set; }

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint access, [MarshalAs(UnmanagedType.Bool)] bool inheritHandle, uint processId);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern uint GetProcessId(IntPtr process);
    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern uint WaitForSingleObject(IntPtr process, uint milliseconds);
    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetExitCodeProcess(IntPtr process, out uint exitCode);
    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool TerminateProcess(IntPtr process, uint exitCode);
    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CloseHandle(IntPtr handle);

    public QaActivatedProcess(uint processId) {
      if (processId == 0) throw new InvalidOperationException("La activacion no devolvio un PID valido.");
      ProcessId = checked((int)processId);
      // SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_TERMINATE.
      handle = OpenProcess(0x00101001, false, processId);
      if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error(), "OpenProcess no conservo el proceso MSIX.");
      try {
        var handleProcessId = GetProcessId(handle);
        if (handleProcessId == 0) throw new Win32Exception(Marshal.GetLastWin32Error(), "No se pudo identificar el proceso del handle.");
        HandleProcessId = checked((int)handleProcessId);
        if (handleProcessId != processId) throw new InvalidOperationException("El handle pertenece a otro proceso.");
      } catch { Dispose(); throw; }
    }

    private void RequireHandle() {
      if (handle == IntPtr.Zero) throw new ObjectDisposedException("QaActivatedProcess");
    }
    public bool WaitForExit(int milliseconds) {
      RequireHandle();
      if (milliseconds < 0) throw new ArgumentOutOfRangeException("milliseconds");
      var result = WaitForSingleObject(handle, checked((uint)milliseconds));
      if (result == 0) { exited = true; return true; }
      if (result == 258) return false;
      if (result == UInt32.MaxValue) throw new Win32Exception(Marshal.GetLastWin32Error(), "Fallo la espera del proceso MSIX.");
      throw new InvalidOperationException("Resultado inesperado al esperar el proceso MSIX: " + result);
    }
    public uint ExitCode {
      get {
        RequireHandle();
        if (!exited) throw new InvalidOperationException("El proceso no ha terminado.");
        uint exitCode;
        if (!GetExitCodeProcess(handle, out exitCode)) throw new Win32Exception(Marshal.GetLastWin32Error(), "No se pudo leer el codigo de salida MSIX.");
        return exitCode;
      }
    }
    public void Terminate(uint exitCode) {
      RequireHandle();
      if (WaitForExit(0)) return;
      if (!TerminateProcess(handle, exitCode) && !WaitForExit(0)) throw new Win32Exception(Marshal.GetLastWin32Error(), "No se pudo detener el proceso MSIX fuera de plazo.");
      if (!WaitForExit(5000)) throw new TimeoutException("El proceso MSIX no termino despues de solicitar su cierre.");
    }
    public void Dispose() {
      if (handle != IntPtr.Zero) { CloseHandle(handle); handle = IntPtr.Zero; }
    }
  }
  public static class QaActivation {
    public static QaActivatedProcess Activate(string appUserModelId, string arguments) {
      var manager = (IApplicationActivationManager) new ApplicationActivationManager();
      try {
        uint processId;
        var result = manager.ActivateApplication(appUserModelId, arguments, 2, out processId);
        if (result < 0) Marshal.ThrowExceptionForHR(result);
        return new QaActivatedProcess(processId);
      } finally { Marshal.FinalReleaseComObject(manager); }
    }
  }
}
'@
  $certificate = New-SelfSignedCertificate -Type Custom -Subject $expectedPublisher -FriendlyName ('UMA MSIX QA ' + $acceptanceId) -CertStoreLocation 'Cert:\CurrentUser\My' -KeyAlgorithm RSA -KeyLength 2048 -KeyUsage DigitalSignature -KeyExportPolicy NonExportable -HashAlgorithm SHA256 -NotAfter (Get-Date).AddDays(2) -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}')
  $certificatePath = Join-Path $work 'qa-public.cer'
  Export-Certificate -Cert $certificate -FilePath $certificatePath | Out-Null
  $trusted = Import-Certificate -FilePath $certificatePath -CertStoreLocation 'Cert:\LocalMachine\TrustedPeople'
  $trustedCertificatePath = 'Cert:\LocalMachine\TrustedPeople\' + $trusted.Thumbprint
  $signedPackage = Join-Path $work ([IO.Path]::GetFileName($PackagePath))
  Copy-Item -LiteralPath $PackagePath -Destination $signedPackage
  $signTool = Find-SdkTool 'signtool.exe'
  & $signTool sign /fd SHA256 /sha1 $certificate.Thumbprint /s My $signedPackage | Out-File -FilePath (Join-Path $OutputPath 'sign-test-copy.log') -Encoding utf8
  Require ($LASTEXITCODE -eq 0) 'SignTool no firmó la copia temporal QA.'
  $signature = Get-AuthenticodeSignature -LiteralPath $signedPackage
  Require ($signature.SignerCertificate.Thumbprint -eq $certificate.Thumbprint) 'La copia QA no tiene el certificado temporal esperado.'
  $report.testCertificateThumbprint = $certificate.Thumbprint
  $report.signedTestCopySha256 = (Get-FileHash -LiteralPath $signedPackage -Algorithm SHA256).Hash.ToLowerInvariant()
  Add-AppxPackage -Path $signedPackage
  $installed = Get-AppxPackage -Name $expectedIdentity
  Require ($null -ne $installed -and $installed.Publisher -eq $expectedPublisher -and $installed.Version.ToString() -eq $metadata.packageVersion) 'El paquete instalado no coincide con la identidad QA.'
  $report.installed = $true
  $report.packageFamilyName = $installed.PackageFamilyName
  $report.packageFullName = $installed.PackageFullName
  Save-Report
  Remove-Item Env:GITHUB_TOKEN -ErrorAction SilentlyContinue
  Remove-Item Env:GH_TOKEN -ErrorAction SilentlyContinue
  $startup = Invoke-Phase 'startup' '' ''
  $testProfile = Join-Path $work 'persistent-profile'
  [IO.Directory]::CreateDirectory($testProfile) | Out-Null
  $manifest = Join-Path $OutputPath 'restart-manifest.json'
  $seed = Invoke-Phase 'seed' $testProfile $manifest
  $verify = Invoke-Phase 'verify' $testProfile $manifest
  Require ($seed.processId -ne $verify.processId -and $seed.runId -ne $verify.runId) 'La reapertura MSIX no utilizó dos procesos independientes.'
  $report.independentProcessLaunches = 3
  $report.firstProcessExitedBeforeVerification = $true
  $report.nsisToMsixMigrationTested = $false
  $report.passed = $true
} catch {
  $report.error = $_.Exception.Message
  Write-Host ('UMA_MSIX_ACCEPTANCE_ERROR ' + $report.error)
} finally {
  if ($null -ne $installed) {
    try { Remove-AppxPackage -Package $installed.PackageFullName; $report.cleanup.packageRemoved = $true }
    catch { $report.cleanup.packageRemoved = $false; $report.cleanup.packageError = $_.Exception.Message; $report.passed = $false }
  }
  if ($trustedCertificatePath) {
    try { Remove-Item -LiteralPath $trustedCertificatePath -Force; $report.cleanup.trustedCertificateRemoved = $true }
    catch { $report.cleanup.trustedCertificateRemoved = $false; $report.passed = $false }
  }
  if ($null -ne $certificate) {
    try { Remove-Item -LiteralPath ('Cert:\CurrentUser\My\' + $certificate.Thumbprint) -Force; $report.cleanup.privateCertificateRemoved = $true }
    catch { $report.cleanup.privateCertificateRemoved = $false; $report.passed = $false }
  }
  try { Remove-Item -LiteralPath $work -Recurse -Force; $report.cleanup.temporaryFilesRemoved = $true }
  catch { $report.cleanup.temporaryFilesRemoved = $false; $report.passed = $false }
  Save-Report
}
Write-Host ('UMA_MSIX_ACCEPTANCE ' + ([ordered]@{ passed = $report.passed; report = $reportPath; error = $report.error } | ConvertTo-Json -Compress))
if (-not $report.passed) { exit 1 }
