# Run only in an ephemeral GitHub-hosted Windows runner. Requires PowerShell 7.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Installer)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not $IsWindows -or $env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or !$env:RUNNER_TEMP) {
    throw 'This QA script requires a disposable GitHub-hosted Windows runner.'
}
$Installer = (Resolve-Path -LiteralPath $Installer).Path
$expected = '09742f7e357cb8fdfb173117f3ea269d1fcda0d931e86343a02a7c2cd605ef48'
if ((Get-FileHash -LiteralPath $Installer -Algorithm SHA256).Hash -ne $expected) { throw 'Unexpected installer SHA256' }
Write-Output "Installer SHA256 verified: $expected"
Write-Output "Authenticode (before signing): $((Get-AuthenticodeSignature -LiteralPath $Installer).Status)"
Write-Output "Windows: $([System.Environment]::OSVersion.VersionString) - $env:ImageOS"
$lab = Join-Path $env:RUNNER_TEMP ('uma163-' + [guid]::NewGuid().ToString('N'))
$local = Join-Path $lab 'Local'
$roaming = Join-Path $lab 'Roaming'
$programs = Join-Path $local 'Programs'
$dest = Join-Path $programs 'UnMillonDeAnuncios'
$exe = Join-Path $dest 'app.exe'
$setup = Join-Path $lab 'Setup.exe'
$null = New-Item -ItemType Directory -Path $local,$roaming
Copy-Item -LiteralPath $Installer -Destination $setup
if ((Get-FileHash -LiteralPath $setup).Hash -ne $expected) { throw 'Unexpected copy SHA256' }
# Restrict dialog handling to the verified setup PID, standard MessageBoxes,
# exact title, requested text and a standard IDYES/IDNO control. No global keys.
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class Uma163Dialog {
    public delegate bool Callback(IntPtr h, IntPtr context);
    [DllImport("user32.dll")] static extern bool EnumWindows(Callback cb,IntPtr data);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr root,Callback cb,IntPtr data);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h,out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetClassName(IntPtr h,StringBuilder sb,int len);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern int GetWindowText(IntPtr h,StringBuilder sb,int len);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern IntPtr SendMessageTimeout(IntPtr h,uint msg,IntPtr wp,StringBuilder lp,uint flags,uint timeout,out IntPtr result);
    [DllImport("user32.dll")] static extern IntPtr GetDlgItem(IntPtr h,int id);
    [DllImport("user32.dll",CharSet=CharSet.Unicode)] static extern bool PostMessage(IntPtr h,uint msg,IntPtr wp,IntPtr lp);
    private static string Class(IntPtr h) {var s=new StringBuilder(150); GetClassName(h,s,s.Capacity);return s.ToString();}
    private static string Title(IntPtr h) {var s=new StringBuilder(256); GetWindowText(h,s,s.Capacity);return s.ToString();}
    private static bool Matches(IntPtr h,uint pid,string cls){uint owner;GetWindowThreadProcessId(h,out owner);return owner==pid && IsWindowVisible(h) && Class(h)==cls;}
    public static bool Flutter(uint pid) {
        bool found=false;
        EnumWindows((h,c)=>{ if(Matches(h,pid,"FLUTTER_RUNNER_WIN32_WINDOW")) found=true;return !found;},IntPtr.Zero);
        return found;
    }
    public static bool Respond(uint pid,string expected,int button) {
        if(button!=6 && button!=7) throw new ArgumentException("Invalid action");
        bool done=false;
        EnumWindows((h,c)=>{
            if(!Matches(h,pid,"#32770") || Title(h)!="Un Millón de Anuncios — Instalador 2.0.20")return true;
            var lines=new StringBuilder();
            EnumChildWindows(h,(child,x)=>{
                if(Class(child)=="Static"){
                    var txt=new StringBuilder(2048);IntPtr result;
                    SendMessageTimeout(child,0xD,(IntPtr)txt.Capacity,txt,2,700,out result);
                    lines.AppendLine(txt.ToString());
                }
                return true;
            },IntPtr.Zero);
            var label=lines.ToString().Replace("\r\n","\n");
            if(label.Contains("No se pudo instalar") || label.Contains("no se pudo iniciar"))throw new InvalidOperationException(label);
            var b=GetDlgItem(h,button);
            if(label.Contains(expected) && b!=IntPtr.Zero && Matches(b,pid,"Button"))
                done=PostMessage(h,0x111,(IntPtr)button,b);
            return !done;
        },IntPtr.Zero);
        return done;
    }
}
'@
function Invoke-UmaAnswer([Diagnostics.Process]$Process, [string]$Text, [int]$Answer) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt 45) {
        if ($Process.HasExited) {throw "Setup closed before dialog: $Text"}
        if ([Uma163Dialog]::Respond($Process.Id,$Text,$Answer)) {return}
        Start-Sleep -Milliseconds 150
    }
    throw "Timed out waiting for setup dialog: $Text"
}
function Invoke-UmaSetup([bool]$Install,[bool]$Launch) {
    $config = [Diagnostics.ProcessStartInfo]::new()
    $config.FileName=$setup
    $config.WorkingDirectory=$lab
    $config.UseShellExecute=$false
    $config.Environment.Clear()
    foreach ($n in 'SystemRoot','windir','ComSpec','SystemDrive','Path','ProgramData','ProgramFiles','CommonProgramFiles','PROCESSOR_ARCHITECTURE','NUMBER_OF_PROCESSORS','OS','USERNAME') {
        $v=[Environment]::GetEnvironmentVariable($n)
        if ($v) { $config.Environment[$n]=$v }
    }
    $config.Environment['USERPROFILE']=$lab
    $config.Environment['APPDATA']=$roaming
    $config.Environment['LOCALAPPDATA']=$local
    $config.Environment['TEMP']=$lab
    $config.Environment['TMP']=$lab
    $proc=[Diagnostics.Process]::Start($config)
    try {
        Invoke-UmaAnswer $proc 'Instalar o actualizar Un Millón de Anuncios 2.0.20' $(if($Install){6}else{7})
        if ($Install) { Invoke-UmaAnswer $proc "Instalación completada en:`n$dest" $(if($Launch){6}else{7}) }
        if (!$proc.WaitForExit(15000) -or $proc.ExitCode -ne 0) {throw 'Setup did not finish correctly'}
    } finally {
        if (!$proc.HasExited) { $proc.Kill($true) }
        $proc.Dispose()
    }
}
function Get-UmaRunning {
    Get-Process -Name app -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe }
}
function Test-UmaOpened {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    while ($watch.Elapsed.TotalSeconds -lt 45) {
        foreach ($p in @(Get-UmaRunning)) {
            if ([Uma163Dialog]::Flutter($p.Id) -and $p.Responding) {
                Start-Sleep -Seconds 3
                $p.Refresh()
                if ($p.HasExited -or !$p.Responding -or ![Uma163Dialog]::Flutter($p.Id)) {throw 'App closed or is not responsive'}
                Write-Output 'PASS: visible responsive Flutter window from the installed app'
                if (!$p.CloseMainWindow() -or !$p.WaitForExit(12000)) {throw 'No clean close'}
                return
            }
        }
        Start-Sleep -Milliseconds 250
    }
    throw 'No responsive Flutter window on this Windows runner'
}
function Test-UmaFiles([string]$Dir) {
    $files = @(Get-ChildItem -LiteralPath $Dir -Recurse -File -Force)
    if ($files.Count -ne 341) {throw "Unexpected payload file count $($files.Count)"}
    $checks=@{
      'app.exe'='68787b103de9bf874fe147ae29dad1193e3f860f61d82cdddbbaf61964b652f7'
      'data/app.so'='9677f4e3f19ca720cdf0250d8783c7f297e5f2776e4808e98424fa989cd040eb'
      'flutter_windows.dll'='f305282174da15723cee0913d805db06accb0b0de513fbd313affc9b173353ca'
    }
    foreach ($k in $checks.Keys) {
        if ((Get-FileHash -LiteralPath (Join-Path $Dir $k)).Hash -ne $checks[$k]) {throw "Unexpected hash for $k"}
    }
    Write-Output 'PASS: 341 installed files and expected executable, engine and app hashes'
}
try {
    Invoke-UmaSetup $false $false
    if (Test-Path -LiteralPath $dest) {throw 'Unexpected files after cancellation'}
    Write-Output 'PASS: cancellation'
    Invoke-UmaSetup $true $true
    Test-UmaFiles $dest
    Test-UmaOpened
    $sentinels = @( (Join-Path $local 'uma-test-data.txt'), (Join-Path $roaming 'uma-test-prefs.txt') )
    $sentinelValue=[guid]::NewGuid().ToString()
    foreach ($f in $sentinels) { [IO.File]::WriteAllText($f,$sentinelValue) }
    # Look for preferences actually written by Flutter on this ephemeral runner.
    $userData=@{}
    foreach ($d in @($roaming,[Environment]::GetFolderPath('ApplicationData')) | Select-Object -Unique) {
        $prefs = Join-Path $d 'com.unmillondeanuncios/app/shared_preferences.json'
        if (Test-Path -LiteralPath $prefs) { $userData[$prefs]=(Get-FileHash -LiteralPath $prefs).Hash }
    }
    Invoke-UmaSetup $true $false
    Test-UmaFiles $dest
    $prior=@(Get-ChildItem -LiteralPath $programs -Directory -Filter 'UnMillonDeAnuncios.backup-*')
    if ($prior.Count -ne 1) {throw 'Unexpected backup count'}
    Test-UmaFiles $prior[0].FullName
    foreach ($f in $sentinels) { if([IO.File]::ReadAllText($f) -ne $sentinelValue){throw 'Test data changed'} }
    foreach ($f in $userData.Keys) { if((Get-FileHash -LiteralPath $f).Hash -ne $userData[$f]){throw 'App preferences changed'} }
    Write-Output "PASS: reinstall, backup and two synthetic data files. Real preference files checked: $($userData.Count)"
} finally {
    foreach ($owned in @(Get-UmaRunning)) { if(!$owned.HasExited) { $owned.Kill($true);$null=$owned.WaitForExit(5000) } }
    Remove-Item -LiteralPath $lab -Recurse -Force
}
