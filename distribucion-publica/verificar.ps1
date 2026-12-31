$ErrorActionPreference='Stop'
$item = Get-Content -LiteralPath (Join-Path $PSScriptRoot "uma-windows.json") -Raw -Encoding utf8 | ConvertFrom-Json
if ($item.etiqueta -notmatch '^v[0-9]+\.[0-9]+\.[0-9]+-directa-r[0-9]+$') { throw 'Etiqueta desconocida' }
$url="https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download/$($item.etiqueta)/Un-Millon-de-Anuncios-Windows.exe"
if ($item.archivo.url -cne $url) {throw 'URL desconocida'}
$dest = Join-Path ([IO.Path]::GetTempPath()) ((New-Guid).Guid+'.exe')
function Assert-Binary([string]$Path,[string]$Hash) {
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Hash) {throw 'Unexpected SHA256'}
    $vi=[Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
    if ($vi.FileVersion -ne ($item.version+"."+$item.compilacion)) {throw 'Invalid version'}
    $a=Get-AuthenticodeSignature -LiteralPath $Path
    $fingerprint=$a.SignerCertificate.GetCertHashString([Security.Cryptography.HashAlgorithmName]::SHA256)
    if ($fingerprint -ne $item.certificado.sha256) {throw 'Unexpected signer'}
    if ($a.Status -in 'HashMismatch','NotSigned','NotSupportedFileFormat') {throw 'Invalid Authenticode'}
    $raw=[IO.File]::ReadAllBytes($Path)
    $pe=[BitConverter]::ToInt32($raw,60)
    if ([BitConverter]::ToInt16($raw,$pe+24) -ne 0x20b) {throw 'Expected PE32+'}
    $sig=[BitConverter]::ToInt32($raw,$pe+168)
    $length=[BitConverter]::ToInt32($raw,$sig)-8
    $cms=[System.Security.Cryptography.Pkcs.SignedCms]::new()
    $cms.Decode([byte[]]($raw[($sig+8)..($sig+7+$length)]))
    $cms.CheckSignature($true)
    Write-Output ('SHA256 and CMS OK ' + $vi.OriginalFilename + ' ' + $vi.FileVersion + ' Windows trust ' + $a.Status + ' ' + $a.StatusMessage)
}

try {
  Invoke-WebRequest $url -OutFile $dest
  if ((Get-Item -LiteralPath $dest).Length -ne $item.archivo.bytes) { throw 'Tamaño desconocido' }
  Assert-Binary $dest $item.archivo.sha256
} finally {
  if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest }
}
