# Disposable, offline setup QA. Do not launch the UMA app or use a real profile.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Installer,
      [Parameter(Mandatory=$true)][string]$Payload,
      [Parameter(Mandatory=$true)][string]$ExpectedSha)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not $IsWindows -or $env:GITHUB_ACTIONS -ne 'true' -or $env:UMA_HOST -ne 'github-hosted' -or !$env:RUNNER_TEMP) {
    throw 'Se requiere un runner Windows desechable de GitHub.'
}
$Installer = (Resolve-Path -LiteralPath $Installer).Path
if ($ExpectedSha -notmatch '^[A-Fa-f0-9]{64}$' -or (Get-FileHash -LiteralPath $Installer -Algorithm SHA256).Hash -ne $ExpectedSha) {throw 'El instalador no coincide'}
$info = [Diagnostics.FileVersionInfo]::GetVersionInfo($Installer)
if ($info.ProductName -cne 'Un Millón de Anuncios' -or $info.ProductVersion -ne '2.0.34' -or $info.FileVersion -ne '2.0.34.177') { throw 'Metadatos de versión incorrectos' }
$lab = Join-Path $env:RUNNER_TEMP ('uma177-test-' + [guid]::NewGuid().ToString('N'))
$local = Join-Path $lab 'Local'
$roaming = Join-Path $lab 'Roaming'
$programs = Join-Path $local 'Programs'
$dest = Join-Path $programs 'UnMillonDeAnuncios'
$setup = Join-Path $lab 'Setup.exe'

# Restrict dialog handling to the verified setup PID, standard MessageBoxes,
# exact title, requested text and a standard IDYES/IDNO control. No global keys.
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class Uma177Dialog {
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

    public static bool Respond(uint pid,string expected,int button) {
        if(button!=6 && button!=7) throw new ArgumentException("Invalid action");
        bool done=false;
        EnumWindows((h,c)=>{
            if(!Matches(h,pid,"#32770") || Title(h)!="Un Millón de Anuncios — Instalador 2.0.34")return true;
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
        if ([Uma177Dialog]::Respond($Process.Id,$Text,$Answer)) {return}
        Start-Sleep -Milliseconds 150
    }
    throw "Timed out waiting for setup dialog: $Text"
}
function Invoke-UmaSetup([bool]$Install) {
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
        Invoke-UmaAnswer $proc 'Instalar o actualizar Un Millón de Anuncios 2.0.34' $(if($Install){6}else{7})
        if ($Install) { Invoke-UmaAnswer $proc "Instalación completada en:`n$dest" 7 }
        if (!$proc.WaitForExit(15000) -or $proc.ExitCode -ne 0) {throw 'Setup did not finish correctly'}
    } finally {
        if (!$proc.HasExited) { $proc.Kill($true) }
        $proc.Dispose()
    }
}
function Test-UmaFiles([string]$Dir) {
    $zip=[IO.Compression.ZipFile]::OpenRead($Payload)
    try {
        $n=@(Get-ChildItem -LiteralPath $Dir -Force -Recurse -File).Count
        if ($n -ne $zip.Entries.Count) { throw 'Cantidad de archivos incorrecta' }
        foreach ($entry in $zip.Entries) {
            $stream=$entry.Open()
            try { $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)) }
            finally { $stream.Dispose() }
            if ((Get-FileHash -LiteralPath (Join-Path $Dir $entry.FullName) -Algorithm SHA256).Hash -ne $hash) {
                throw 'Un archivo instalado no coincide con el paquete'
            }
        }
        Write-Output "Se verificó el contenido completo de $n archivos."
    } finally {
        $zip.Dispose()
    }
}
try {
    $null=New-Item -ItemType Directory -Path $local,$roaming
    Copy-Item -LiteralPath $Installer -Destination $setup
    if ((Get-FileHash -LiteralPath $setup).Hash -ne $ExpectedSha) { throw 'Copia no verificada' }
    $samples=@((Join-Path $local 'uma-qa-data.txt'),(Join-Path $roaming 'com.unmillondeanuncios/app/shared_preferences.json'))
    $value='{"qa":177,"preference":"preserve"}'
    foreach ($f in $samples) {
        $null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($f))
        [IO.File]::WriteAllText($f,$value)
    }
    Invoke-UmaSetup $false
    if (Test-Path -LiteralPath $dest) { throw 'La cancelación instaló archivos' }
    Invoke-UmaSetup $true
    Test-UmaFiles $dest
    # A marker distinguishes an actual previous install from a second copy.
    $old=Join-Path $dest 'version-anterior.qa'
    [IO.File]::WriteAllText($old,'previa')
    Invoke-UmaSetup $true
    Test-UmaFiles $dest
    $prior=@(Get-ChildItem -LiteralPath $programs -Directory -Filter 'UnMillonDeAnuncios.backup-*')
    if ($prior.Count -ne 1 -or (Test-Path -LiteralPath $old)) { throw 'Respaldo incorrecto' }
    $marker=Join-Path $prior[0].FullName 'version-anterior.qa'
    if ([IO.File]::ReadAllText($marker) -ne 'previa') {throw 'Respaldo incompleto'}
    Remove-Item -LiteralPath $marker
    Test-UmaFiles $prior[0].FullName
    foreach ($f in $samples) {
        if ([IO.File]::ReadAllText($f) -cne $value) { throw 'Preferencias o datos de prueba alterados' }
    }
    if (@(Get-ChildItem -LiteralPath $programs -Directory -Filter 'UMA-install-*').Count -ne 0) { throw 'Quedan archivos temporales' }
    Write-Output 'Instalador x64 · 2.0.34 (177) · cancelación, instalación, actualización, respaldo y datos simulados correctos.'
} finally {
    if (Test-Path -LiteralPath $lab) { Remove-Item -LiteralPath $lab -Recurse -Force }
}

