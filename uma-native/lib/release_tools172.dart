part of 'main.dart';

const _desktopPins172 = String.fromEnvironment('UMA_WINDOWS_SIGNERS_SHA256');
const _androidPin172 = String.fromEnvironment('UMA_ANDROID_DIRECT_SHA256');
final _digest172 = RegExp(r'^[0-9a-f]{64}$');

/// The public Android feed is for com.unmillondeanuncios.app only. Even a
/// matching certificate cannot turn its APK into an update of another ID.
bool compatibleInstaller172(
  UmaRelease item, {
  required String platform,
  bool independentAndroid = umaIndependentAndroid172,
  String windowsPins = _desktopPins172,
}) {
  if (item.platform != platform || !_digest172.hasMatch(item.signer)) {
    return false;
  }
  return switch (platform) {
    'android' => !independentAndroid && item.signer == _publicSigner171,
    'windows' => windowsPins.split(',').contains(item.signer),
    _ => false,
  };
}

/// Compute only a file digest. Never upload or open the selected package.
/// Reject truncated and oversized streams even if the file metadata was valid.
Future<String> installerDigest172(
  PlatformFile file, {
  void Function(double)? progress,
  bool Function()? canceled,
}) async {
  final stream = file.readStream;
  if (stream == null ||
      file.size < 1 ||
      file.size > 536870912 ||
      !RegExp(r'\.(apk|exe)$', caseSensitive: false).hasMatch(file.name)) {
    throw const FormatException();
  }
  int count = 0;
  final clock = Stopwatch()..start();
  final digest = await crypto.sha256.bind(
    stream.map((chunk) {
      if (canceled?.call() == true) throw const FormatException();
      count += chunk.length;
      if (count > file.size) throw const FormatException();
      if (clock.elapsedMilliseconds >= 90 || count == file.size) {
        progress?.call(count / file.size);
        clock.reset();
      }
      return chunk;
    }),
  ).single;
  if (count != file.size) throw const FormatException();
  return digest.toString();
}

class _Fingerprint172 extends StatefulWidget {
  final String lang, value;
  const _Fingerprint172(this.lang, this.value, {super.key});
  @override
  State<_Fingerprint172> createState() => _FingerprintState172();
}

class _FingerprintState172 extends State<_Fingerprint172> {
  String? message;
  Future<void> copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.value));
      if (mounted) setState(() => message = 'copied');
    } catch (_) {
      if (mounted) setState(() => message = 'copyManual');
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            widget.value,
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
          ),
          TextButton.icon(
            onPressed: copy,
            icon: const Icon(Icons.copy_outlined, size: 18),
            label: Text(releaseLabel171(widget.lang, message ?? 'copy')),
          ),
        ],
      );
}

/// Available offline even when no public installer has been published.
/// A digest match says nothing about ownership of the signing certificate.
class InstallerCheck172 extends StatefulWidget {
  final String lang;
  final UmaRelease? offer;
  final Future<PlatformFile?> Function()? pick;
  final bool manual;
  final Future<PlatformFile?> Function()? pickList;
  const InstallerCheck172(this.lang,
      {super.key, this.offer, this.pick, this.pickList, this.manual = false});
  @override
  State<InstallerCheck172> createState() => _InstallerCheck172State();
}

class _InstallerCheck172State extends State<InstallerCheck172> {
  String l(String key) => releaseLabel171(widget.lang, key);
  late final expected = TextEditingController(text: widget.offer?.sha256);
  String? digest, name, apkStatus, selectedPath, result;
  LocalReference173? reference;
  bool get android => isAndroid && umaIndependentAndroid172;
  bool get guided => widget.manual && _standalone173;
  bool get canOpen =>
      guided &&
      result != 'rejected' &&
      android &&
      apkStatus == 'apkNewer' &&
      selectedPath != null &&
      digest != null &&
      digest == expected.text.trim().toLowerCase() &&
      (reference == null || reference!.comparison > 0);

  void reset() {
    digest = null;
    name = null;
    apkStatus = null;
    selectedPath = null;
    failed = false;
    result = null;
    fraction = null;
  }

  Future<void> loadList() async {
    if (busy) return;
    setState(() {
      busy = true;
    });
    try {
      final file = await (widget.pickList ?? choose)();
      if (!mounted || file == null) return;
      setState(() {
        reset();
        reference = null;
        expected.clear();
      });
      final record = await LocalReference173.read(file,
          platform: android ? 'android' : 'windows',
          certificate: _standalonePin173);
      if (mounted) {
        setState(() {
          reference = record;
          expected.text = record.digest;
        });
      }
    } catch (_) {
      if (mounted) setState(() => result = 'badList');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> install() async {
    if (busy || !canOpen) return;
    final path = selectedPath!, hash = digest!;
    setState(() {
      busy = true;
      result = null;
      fraction = null;
    });
    try {
      if (!await umaLeaveForm157() || !mounted || !canOpen) return;
      final answer = await const MethodChannel('uma/updates169')
          .invokeMethod<String>('openLocalApk', {
        'path': path,
        'sha256': hash
      }).timeout(const Duration(seconds: 45));
      if (mounted) {
        setState(() => result = const {'opened', 'settings'}.contains(answer)
            ? answer
            : 'rejected');
      }
    } catch (_) {
      if (mounted) setState(() => result = 'rejected');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool busy = false, failed = false;
  double? fraction;

  @override
  void dispose() {
    expected.dispose();
    super.dispose();
  }

  Future<PlatformFile?> choose() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      withData: false,
      withReadStream: true,
      type: FileType.any,
    );
    return result?.files.single;
  }

  Future<void> check() async {
    if (busy) return;
    setState(() {
      busy = true;
      reset();
    });
    try {
      final file = await (widget.pick ?? choose)();
      if (!mounted || file == null) return;
      setState(() => name = file.name);
      if (guided &&
          !file.name.toLowerCase().endsWith(android ? '.apk' : '.exe')) {
        setState(() => result = 'wrongOS');
        return;
      }
      final value = await installerDigest172(
        file,
        canceled: () => !mounted,
        progress: (v) {
          if (mounted) setState(() => fraction = v);
        },
      );
      String? status;
      if (mounted &&
          umaIndependentAndroid172 &&
          isAndroid &&
          file.name.toLowerCase().endsWith('.apk') &&
          file.path != null) {
        try {
          status = await const MethodChannel('uma/updates169')
              .invokeMethod<String>('inspectLocalApk', file.path)
              .timeout(const Duration(seconds: 20));
        } catch (_) {
          status = 'apkUnreadable';
        }
      }
      if (mounted) {
        setState(() {
          digest = value;
          // The web picker only supplies a stream, its path getter throws.
          selectedPath = android ? file.path : null;
          apkStatus = const {
            'apkSame',
            'apkNewer',
            'apkOlder',
            'apkOther',
            'apkUnreadable'
          }.contains(status)
              ? status
              : (guided && android ? 'apkUnreadable' : null);
        });
      }
    } catch (_) {
      if (mounted) setState(() {reset(); failed = true;});
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = expected.text.trim().toLowerCase();
    final invalid = target.isNotEmpty && !_digest172.hasMatch(target);
    final matches = target == digest;
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (guided) ...[
          Text(l('source173'), style: Theme.of(context).textTheme.titleMedium),
          gap(6),
          Text(l('trustList')),
          gap(6),
          OutlinedButton.icon(
              onPressed: busy ? null : loadList,
              icon: const Icon(Icons.description_outlined),
              label: Text(l('readList'))),
          if (reference != null) ...[
            Text(reference!.file, textDirection: TextDirection.ltr),
            Text(l(reference!.comparison == 0
                ? 'sameList'
                : reference!.comparison < 0
                    ? 'oldList'
                    : 'nextList')),
            TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                          reset();
                          reference = null;
                          expected.clear();
                        }),
                child: Text(l('clear173'))),
          ],
        ] else
          Text(l('localFile')),
        gap(10),
        TextField(
          controller: expected,
          readOnly: widget.offer != null || reference != null || busy,
          maxLines: 4,
          minLines: 1,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          autocorrect: false,
          enableSuggestions: false,
          onChanged: (_) => setState(() {
            result = null;
          }),
          decoration: InputDecoration(
            labelText: l('reference'),
            errorText: invalid ? l('invalidDigest') : null,
            errorMaxLines: 3,
          ),
        ),
        gap(8),
        if (guided) ...[
          gap(8),
          Text(l('file173'), style: Theme.of(context).textTheme.titleMedium),
          Text(l('localFile')),
        ],
        OutlinedButton.icon(
          onPressed: busy ? null : check,
          icon: const Icon(Icons.folder_open),
          label:
              Text(l(guided ? (android ? 'pickApk' : 'pickExe') : 'pickFile')),
        ),
        if (busy && fraction != null)
          Text('${(fraction! * 100).floor()} %',
              textDirection: TextDirection.ltr),
        if (name != null)
          Text(
            name!,
            textDirection: TextDirection.ltr,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        if (busy) LinearProgressIndicator(value: fraction),
        if (failed) Text(l('readError'), style: TextStyle(color: colors.error)),
        if (digest != null) ...[
          if (target.isNotEmpty && !invalid)
            Semantics(
              liveRegion: true,
              child: Text(
                l(matches ? 'match' : 'mismatch'),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: matches ? colors.primary : colors.error,
                ),
              ),
            ),
          if (umaIndependentAndroid172 &&
              apkStatus != null &&
              (target.isEmpty || matches))
            Semantics(liveRegion: true, child: Text(l(apkStatus!))),
          if (guided && target.isEmpty) Text(l('noReference')),
          if (guided &&
              matches &&
              umaWindowsDesktop172 &&
              (reference == null || reference!.comparison > 0))
            Text(l('winNext')),
          if (canOpen) ...[
            gap(10),
            Text(l('permission173')),
            FilledButton.icon(
                onPressed: busy ? null : install,
                icon: const Icon(Icons.system_update),
                label: Text(l(result == 'settings' ? 'retry' : 'install'))),
          ],
          if (guided && target.isNotEmpty && !matches) Text(l('recover173')),
          _Fingerprint172(widget.lang, digest!, key: ValueKey(digest)),
        ],
        if (result != null)
          Semantics(
              liveRegion: true,
              child: Text(l(result!),
                  style: TextStyle(
                      color: const {'settings', 'opened'}.contains(result)
                          ? colors.primary
                          : colors.error))),
      ],
    );
  }
}
