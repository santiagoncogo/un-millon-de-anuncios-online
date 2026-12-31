import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';

const _origin = 'https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download';
const _pins = String.fromEnvironment('UMA_WINDOWS_SIGNERS_SHA256');
final _version = RegExp(r'^(?:0|[1-9][0-9]{0,5})(?:[.](?:0|[1-9][0-9]{0,5})){2}$');
final _hex = RegExp(r'^[0-9a-f]{64}$');

/// This list is built from distribucion/firmantes.json, never from the offer.
bool _allowed(String version, String url, int size, String sha256, String signer) =>
    _version.hasMatch(version) && size > 0 && size <= 536870912 &&
    _hex.hasMatch(sha256) && _hex.hasMatch(signer) && _pins.split(',').contains(signer) &&
    url == '$_origin/v$version/UMA-$version-Setup-x64.exe';

bool _releaseAsset(Uri uri) =>
    uri.scheme == 'https' && uri.userInfo.isEmpty && !uri.hasFragment && uri.port == 443 &&
    const {'release-assets.githubusercontent.com', 'objects.githubusercontent.com'}.contains(uri.host) &&
    RegExp(r'^/github-production-release-asset/[0-9]+/[A-Za-z0-9_-]+$').hasMatch(uri.path);

/// Fixed script. The catalog, the file name and all expected values are data,
/// never PowerShell expressions. Hold the read lock through signature checks
/// and the explicit ShellExecute so no writer can replace a verified EXE.
const _verify = r'''
$ErrorActionPreference = 'Stop'
$file = $env:UMA_VERIFY_FILE
$stream = [System.IO.File]::Open($file, 'Open', 'Read', 'Read')
try {
  if ($stream.Length -ne [int64]$env:UMA_VERIFY_SIZE) { exit 5 }
  $hash = [System.Security.Cryptography.SHA256]::Create()
  try {
    $digest = [BitConverter]::ToString($hash.ComputeHash($stream)).Replace('-', '').ToLowerInvariant()
    if ($digest -cne $env:UMA_VERIFY_SHA256) { exit 5 }
    $sig = Get-AuthenticodeSignature -LiteralPath $file
    if ($sig.Status -ne 'Valid' -or $null -eq $sig.SignerCertificate) { exit 5 }
    $cert = [BitConverter]::ToString($hash.ComputeHash($sig.SignerCertificate.RawData)).Replace('-', '').ToLowerInvariant()
    if ($cert -cne $env:UMA_VERIFY_SIGNER) { exit 5 }
    $info = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($file)
    if ($info.ProductName -cne 'Un Millón de Anuncios') { exit 5 }
    $v = $env:UMA_VERIFY_VERSION
    if ($info.ProductVersion -cne $v -and $info.ProductVersion -cne ($v + '.0')) { exit 5 }
    if ($env:UMA_VERIFY_OPEN -ceq 'yes') {
      $psi = [System.Diagnostics.ProcessStartInfo]::new()
      $psi.FileName = $file
      $psi.UseShellExecute = $true
      $psi.WorkingDirectory = [System.IO.Path]::GetDirectoryName($file)
      try {
        $child = [System.Diagnostics.Process]::Start($psi)
        if ($null -eq $child) { exit 6 }
        $child.Dispose()
      } catch { exit 6 }
    }
  } finally { $hash.Dispose() }
} finally { $stream.Dispose() }
exit 0
''';

class _Rejected implements Exception {
  const _Rejected();
}

/// One transfer per immutable Windows catalog entry. The caller refreshes the
/// catalog and requires samePackage before allowing a foreground open().
class UmaTransfer169 extends ChangeNotifier {
  final String version, url, sha256, signer;
  final int size;
  UmaTransfer169({required this.version, required this.url, required this.size,
      required this.sha256, required this.signer});

  String get _powershell => (Platform.environment['SystemRoot'] ?? '') +
      r'\System32\WindowsPowerShell\v1.0\powershell.exe';
  bool get supported => Platform.isWindows &&
      _allowed(version, url, size, sha256, signer) &&
      RegExp(r'^[a-zA-Z]:\\').hasMatch(_powershell) &&
      File(_powershell).existsSync();

  Directory? _folder;
  File? _partial, _installer;
  HttpClient? _client;
  Process? _verifier;
  bool _disposed = false, _busy = false, _pause = false;
  int _received = 0;
  int get received => _received;
  String _phase = 'idle';
  String get phase => _phase;
  void _set(String next) {
    _phase = next;
    if (!_disposed) notifyListeners();
  }

  Future<void> start() async {
    if (_disposed || _busy || !const {'idle','paused','error'}.contains(phase)) return;
    if (!supported) {
      _set('rejected');
      return;
    }
    _busy = true;
    _pause = false;
    String result = 'error';
    try {
      if (_installer == null) {
        _set('downloading');
        _folder ??= await Directory.systemTemp.createTemp('UMA-update-');
        _partial ??= File('${_folder!.path}\\download.partial');
        if (_received < size && !_pause && !_disposed) await _download(_partial!);
        if (_disposed || _pause) {
          result = 'paused';
          return;
        }
        if (_received != size) throw const _Rejected();
        final path = '${_folder!.path}\\UMA-$version-Setup-x64.exe';
        if (await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.notFound) {
          throw const _Rejected();
        }
        _installer = await _partial!.rename(path);
        _partial = null;
      }
      if (_disposed) return;
      _set('checking');
      // Preserve Windows internet-zone checks even though the app downloaded it.
      await File('${_installer!.path}:Zone.Identifier')
          .writeAsString('[ZoneTransfer]\r\nZoneId=3\r\n', flush: true);
      await _verifyInstaller(open: false);
      result = 'ready';
    } on _Rejected {
      result = 'rejected';
      await _clean();
    } catch (_) {
      result = _pause ? 'paused' : 'error';
    } finally {
      _client?.close(force:true);
      _client = null;
      _busy = false;
      _set(result);
      if (_disposed) await _clean();
    }
  }

  void pause() {
    if (_disposed || phase != 'downloading') return;
    _pause = true;
    _client?.close(force:true);
  }

  Future<void> _download(File dest) async {
    final client = HttpClient()..autoUncompress = false
        ..connectionTimeout = const Duration(seconds: 15);
    _client = client;
    final src = Uri.parse(url);
    var target = src;
    for (var hops = 0; hops <= 2; hops++) {
      if (_disposed || _pause) return;
      final request = await client.getUrl(target).timeout(const Duration(seconds:20));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      request.headers.set(HttpHeaders.userAgentHeader, 'UMA-Updater');
      if (_received != 0) request.headers.set(HttpHeaders.rangeHeader, 'bytes=$_received-');
      final response = await request.close().timeout(const Duration(seconds:25));
      if (response.isRedirect) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        final next = location == null ? null : Uri.tryParse(location);
        if (next == null || !_releaseAsset(next)) throw const _Rejected();
        await response.drain<void>().timeout(const Duration(seconds:10));
        target = next;
        continue;
      }
      if (response.statusCode == HttpStatus.ok) {
        _received = 0; // The origin did not support Range. Start from byte 0.
      } else if (response.statusCode == HttpStatus.partialContent) {
        final range = response.headers.value(HttpHeaders.contentRangeHeader);
        if (range != 'bytes $_received-${size - 1}/$size') throw const _Rejected();
      } else {
        throw const HttpException('Transfer unavailable');
      }
      if (response.contentLength != -1 && response.contentLength != size - _received) {
        throw const _Rejected();
      }
      final type = await FileSystemEntity.type(dest.path, followLinks:false);
      if (type != FileSystemEntityType.notFound && type != FileSystemEntityType.file) {
        throw const _Rejected();
      }
      if (_received > 0 && (type != FileSystemEntityType.file || await dest.length() != _received)) {
        throw const _Rejected();
      }
      final file = await dest.open(mode: _received == 0 ? FileMode.write : FileMode.append);
      final clock = Stopwatch()..start();
      try {
        await for (final chunk in response.timeout(const Duration(seconds:30))) {
          if (_disposed || _pause) return;
          if (chunk.length > size - _received) throw const _Rejected();
          await file.writeFrom(chunk);
          _received += chunk.length;
          if (!_disposed && (clock.elapsedMilliseconds >= 100 || _received == size)) {
            notifyListeners();
            clock.reset();
          }
        }
        await file.flush();
      } finally {
        await file.close();
      }
      if (!_disposed && !_pause && _received < size) throw const HttpException('Incomplete');
      return;
    }
    throw const _Rejected();
  }

  Future<void> _verifyInstaller({required bool open}) async {
    final file = _installer;
    if (file == null || !supported ||
        await FileSystemEntity.type(file.path, followLinks:false) != FileSystemEntityType.file ||
        await file.length() != size || _disposed) throw const _Rejected();
    final process = await Process.start(_powershell,
      const ['-NoLogo','-NoProfile','-NonInteractive','-Command',_verify],
      environment: {
        'UMA_VERIFY_FILE': file.path, 'UMA_VERIFY_SIGNER': signer,
        'UMA_VERIFY_VERSION': version, 'UMA_VERIFY_SIZE': size.toString(),
        'UMA_VERIFY_SHA256': sha256, 'UMA_VERIFY_OPEN': open ? 'yes' : 'no',
      }, runInShell:false);
    _verifier = process;
    if (_disposed) process.kill();
    unawaited(process.stdin.close());
    unawaited(process.stdout.drain<void>());
    unawaited(process.stderr.drain<void>());
    try {
      final code = await process.exitCode.timeout(const Duration(seconds:90), onTimeout:(){
        process.kill();
        return 1;
      });
      if (code == 5) throw const _Rejected();
      if (code != 0) throw const FileSystemException('Verification unavailable');
    } finally {
      _verifier = null;
    }
  }

  Future<void> open() async {
    if (_disposed || _busy || phase != 'ready') return;
    _busy = true;
    _set('opening');
    String result = 'error';
    try {
      await _verifyInstaller(open: true);
      result = 'opened';
    } on _Rejected {
      result = 'rejected';
      await _clean();
    } catch (_) {
      result = 'error';
    } finally {
      _busy = false;
      _set(result);
      if (_disposed && result != 'opened') await _clean();
    }
  }

  Future<void> _clean() async {
    // Never recursively delete an environment-controlled directory.
    for (final file in [_partial, _installer]) {
      if (file != null) {
        try { await file.delete(); } catch (_) {}
      }
    }
    try { await _folder?.delete(); } catch (_) {}
  }

  @override void dispose() {
    _disposed = true;
    _client?.close(force:true);
    _verifier?.kill();
    if (!_busy && phase != 'opened') unawaited(_clean());
    super.dispose();
  }
}
