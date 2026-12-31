part of 'main.dart';

// A checksum manifest is a reference from the user, not proof of provenance.
// Never infer the app, OS or signing certificate from the manifest itself.
class LocalReference173 {
  final String file, version, digest;
  const LocalReference173._(this.file, this.version, this.digest);

  static LocalReference173 parse(String raw,
      {required String platform, required String certificate}) {
    if (raw.length > 32768 ||
        !_digest172.hasMatch(certificate) ||
        !{'android', 'windows'}.contains(platform)) {
      throw const FormatException();
    }
    final android = platform == 'android';
    final cert =
        android ? 'UMA-Android-publico.cer' : 'UMA-Windows-publico.cer';
    final suffix = android ? 'Android.apk' : 'Setup-x64.exe';
    final pattern = RegExp(
        r'^UMA-((?:0|[1-9][0-9]{0,5})(?:\.(?:0|[1-9][0-9]{0,5})){2})-' +
            RegExp.escape(suffix) +
            r'$');
    final entry =
        RegExp(r'^([0-9a-fA-F]{64}) [ *]([a-zA-Z0-9_-][a-zA-Z0-9_.-]{0,179})$');
    final names = <String>{};
    var approved = false;
    LocalReference173? candidate;
    for (final line in const LineSplitter().convert(raw)) {
      if (line.isEmpty) continue;
      final parts = entry.firstMatch(line);
      if (parts == null || !names.add(parts[2]!.toLowerCase())) {
        throw const FormatException();
      }
      final name = parts[2]!, digest = parts[1]!.toLowerCase();
      if (name == cert) approved = digest == certificate;
      if (!name.toLowerCase().endsWith(android ? '.apk' : '.exe')) continue;
      final match = pattern.firstMatch(name);
      if (match == null || candidate != null) throw const FormatException();
      candidate = LocalReference173._(name, match[1]!, digest);
    }
    if (candidate == null || !approved) throw const FormatException();
    return candidate;
  }

  /// Version displayed in the supplied file list, never authoritative metadata.
  int get comparison {
    final local = umaClientVersion.split('.');
    final next = version.split('.');
    for (int i = 0; i < 3; i++) {
      final result = int.parse(next[i]).compareTo(int.parse(local[i]));
      if (result != 0) return result;
    }
    return 0;
  }

  static Future<LocalReference173> read(PlatformFile file,
      {required String platform, required String certificate}) async {
    if (file.size < 1 ||
        file.size > 32768 ||
        file.readStream == null ||
        !file.name.toLowerCase().endsWith('.txt')) {
      throw const FormatException();
    }
    final bytes = <int>[];
    await for (final chunk
        in file.readStream!.timeout(const Duration(seconds: 12))) {
      if (bytes.length + chunk.length > file.size) {
        throw const FormatException();
      }
      bytes.addAll(chunk);
    }
    if (bytes.length != file.size) throw const FormatException();
    return parse(utf8.decode(bytes),
        platform: platform, certificate: certificate);
  }
}

bool get _standalone173 =>
    umaWindowsDesktop172 || (umaIndependentAndroid172 && isAndroid);
String get _standaloneName173 =>
    umaWindowsDesktop172 ? 'Windows x64' : 'Android';
String get _standalonePin173 =>
    umaWindowsDesktop172 ? _desktopPins172 : _androidPin172;

Widget localUpdateEntry173(UmaStore store, {VoidCallback? close}) {
  if (!_standalone173) return const SizedBox.shrink();
  final lang = store.lang;
  String l(String key) => releaseLabel171(lang, key);
  return Builder(
      builder: (c) => ListTile(
          key: const ValueKey('local-update-173'),
          leading: const Icon(Icons.folder_open_outlined, color: green),
          title: Text(l('manualFile')),
          subtitle: Text('$_standaloneName173 · $umaClientVersion'),
          onTap: () {
            final nav = Navigator.of(c, rootNavigator: true);
            close?.call();
            nav.push(
                MaterialPageRoute<void>(builder: (_) => ManualUpdate173(lang)));
          }));
}

class ManualUpdate173 extends StatelessWidget {
  final String lang;
  const ManualUpdate173(this.lang, {super.key});
  @override
  Widget build(BuildContext context) {
    String l(String key) => releaseLabel171(lang, key);
    return Scaffold(
      appBar: AppBar(
          title: Text(l('manualFile'), style: const TextStyle(fontSize: 17))),
      body: SafeArea(
          child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                  umaWindowsDesktop172
                                      ? Icons.desktop_windows_outlined
                                      : Icons.phone_android,
                                  color: green),
                              title: Text('UMA · $_standaloneName173'),
                              subtitle: Text(
                                  '${l("installed")} · $umaClientVersion · $umaClientBuild')),
                          gap(8),
                          panel(InstallerCheck172(lang, manual: true)),
                          if (_digest172.hasMatch(_standalonePin173))
                            ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                title: Text(l('signer')),
                                children: [
                                  _Fingerprint172(lang, _standalonePin173)
                                ]),
                        ])),
              ))),
    );
  }
}
