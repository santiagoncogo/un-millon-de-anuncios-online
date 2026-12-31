part of 'main.dart';

// Only display local history. Never consult these entries to authorize a file,
// start an installer or supply an expected checksum.
class LocalCheck174 {
  final int time, bytes;
  final String digest, outcome;
  final String? version, apk;
  const LocalCheck174(
    this.time,
    this.bytes,
    this.digest,
    this.outcome, {
    this.version,
    this.apk,
  });
  static const statuses = {
    'apkOlder',
    'apkSame',
    'apkNewer',
    'apkOther',
    'apkUnreadable',
  };
  static const limit = 10;
  static String get key =>
      'uma.checks.174.${umaWindowsDesktop172 ? "win" : "apk"}';
  String encode() => jsonEncode([time, bytes, digest, outcome, version, apk]);
  static LocalCheck174? decode(String s) {
    if (s.length > 240) return null;
    try {
      final v = jsonDecode(s);
      if (v is! List ||
          v.length != 6 ||
          v[0] is! int ||
          v[0] < 1 ||
          v[0] > 253402300799999 ||
          v[1] is! int ||
          v[1] < 1 ||
          v[1] > 536870912 ||
          !_digest172.hasMatch(v[2]) ||
          !const {'noReference', 'match', 'mismatch'}.contains(v[3]) ||
          (v[4] != null &&
              !RegExp(r'^\d{1,6}\.\d{1,6}\.\d{1,6}$').hasMatch(v[4])) ||
          (v[5] != null && !statuses.contains(v[5]))) {
        return null;
      }
      return LocalCheck174(v[0], v[1], v[2], v[3], version: v[4], apk: v[5]);
    } catch (_) {
      return null;
    }
  }

  static List<LocalCheck174> read(SharedPreferences p) {
    final stored = p.get(key);
    return stored is List
        ? stored
            .take(limit)
            .whereType<String>()
            .map(decode)
            .whereType<LocalCheck174>()
            .toList()
        : [];
  }

  String get stamp =>
      DateTime.fromMillisecondsSinceEpoch(time).toString().substring(0, 16);
  String summary(String lang) => [
        'UMA · $_standaloneName173 · $stamp',
        if (version != null) 'SHA256SUMS.txt · $version',
        '$bytes B',
        'SHA-256 · $digest',
        releaseLabel171(lang, outcome),
        if (apk != null && outcome != 'mismatch') releaseLabel171(lang, apk!),
      ].join('\n');
}

class _CheckHistory174 extends StatefulWidget {
  final String lang;
  const _CheckHistory174(this.lang, {super.key});
  @override
  State<_CheckHistory174> createState() => _HistoryState174();
}

class _HistoryState174 extends State<_CheckHistory174> {
  String l(String k) => releaseLabel171(widget.lang, k);
  List<LocalCheck174> rows = [];
  bool unavailable = false;
  int revision = 0;
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load({LocalCheck174? add, bool clear = false}) async {
    final ticket = ++revision;
    try {
      final p = await SharedPreferences.getInstance();
      final next = clear
          ? <LocalCheck174>[]
          : [
              if (add != null) add,
              ...LocalCheck174.read(p),
            ].take(LocalCheck174.limit).toList();
      if (clear) {
        if (!await p.remove(LocalCheck174.key)) throw StateError('remove');
      } else if (add != null &&
          !await p.setStringList(
            LocalCheck174.key,
            next.map((r) => r.encode()).toList(),
          )) {
        throw StateError('write');
      }
      if (mounted && ticket == revision) {
        setState(() {
          rows = next;
          unavailable = false;
        });
      }
    } catch (_) {
      if (mounted && ticket == revision) setState(() => unavailable = true);
    }
  }

  Future<void> clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l('erase174')),
        content: Text(l('privacy174')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(MaterialLocalizations.of(c).deleteButtonTooltip),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await load(clear: true);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExpansionTile(
            key: const ValueKey('checks174'),
            tilePadding: EdgeInsets.zero,
            title: Text(l('checks174')),
            children: [
              Text(l('privacy174')),
              if (unavailable) Text(l('saveError174')),
              if (rows.isEmpty && !unavailable) Text(l('empty174')),
              for (final (position, r) in rows.indexed)
                ExpansionTile(
                  key: ValueKey((position, r.encode())),
                  tilePadding: EdgeInsets.zero,
                  title: Text(r.stamp, textDirection: TextDirection.ltr),
                  subtitle: Text(l(r.outcome)),
                  children: [
                    _Fingerprint172(
                      widget.lang,
                      r.summary(widget.lang),
                      summary: true,
                    ),
                  ],
                ),
              if (rows.isNotEmpty)
                TextButton.icon(
                  onPressed: clear,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(l('erase174')),
                ),
              if (unavailable)
                TextButton(onPressed: () => load(), child: Text(l('retry'))),
            ],
          ),
        ],
      );
}
