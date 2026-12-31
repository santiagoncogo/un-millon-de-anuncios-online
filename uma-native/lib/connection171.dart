part of 'model.dart';

const umaHealthPath171 = '/wp-json/uma-centro/v1/conexion';

class UmaHttpFailure171 implements Exception {
  final int code;
  const UmaHttpFailure171(this.code);
}

String transport171(List<ConnectivityResult> results) {
  if (results.contains(ConnectivityResult.ethernet)) return 'ethernet';
  if (results.contains(ConnectivityResult.wifi)) return 'wifi';
  if (results.contains(ConnectivityResult.mobile)) return 'mobile';
  if (results.isEmpty) return 'unknown';
  return results.any((e) => e != ConnectivityResult.none) ? 'other' : 'none';
}

/// A valid HTTPS response always outranks the last OS network event.
/// A browser ClientException alone cannot distinguish DNS, TLS and CORS.
String classify171(Object error, {bool? internet, bool serverAnswered = false}) {
  if (error is UmaHttpFailure171) {
    return switch (error.code) {
      401 => 'auth', 403 => 'forbidden', 429 => 'limit',
      >= 500 => 'server', _ => 'response',
    };
  }
  if (error is FormatException) return 'response';
  final text = error.toString().toLowerCase();
  if (text.contains('certificate') || text.contains('handshake') || text.contains('tls')) return 'tls';
  if (!serverAnswered && internet == false) return 'offline';
  if (text.contains('failed host lookup') || text.contains('name resolution')) return 'dns';
  if (error is TimeoutException) return 'timeout';
  if (serverAnswered) return 'response';
  return internet == true ? 'server' : 'unconfirmed';
}

bool freshHealth171(Obj data, String echo) =>
    data['schema'] == 1 && data['ok'] == true &&
    RegExp(r'^[0-9]{6,18}$').hasMatch(echo) && data['eco'] == echo;

class UmaConnection171 {
  String transport = 'unknown', issue = 'checking';
  bool? internet;
  DateTime? checked, deployed;
  Duration? latency;
  String? version;
  int _epoch = 0;

  bool update(List<ConnectivityResult> results) {
    final next = transport171(results);
    if (next == transport) return false;
    _epoch++;
    checked = null;
    internet = null;
    transport = next;
    return true;
  }

  Future<void> probe(PublicApi api) async {
    final epoch = ++_epoch;
    bool? validated;
    try {
      if (!kIsWeb && (isAndroid || isWindows)) {
        final net = await const MethodChannel('uma/network171')
            .invokeMapMethod<String, dynamic>('read').timeout(const Duration(seconds: 2));
        if (_epoch != epoch) return;
        if (const {'none', 'wifi', 'ethernet', 'mobile', 'other'}.contains(net?['transport'])) {
          transport = net!['transport'] as String;
        }
        if (net?['internet'] is bool) validated = net!['internet'] as bool;
      }
    } catch (_) { /* Connectivity events remain available on older hosts. */ }
    if (_epoch != epoch) return;
    final echo = DateTime.now().microsecondsSinceEpoch.toString();
    final clock = Stopwatch()..start();
    try {
      final body = await api.get(umaHealthPath171, query: {'eco': echo}).timeout(const Duration(seconds: 12));
      if (_epoch != epoch) return;
      if (!freshHealth171(body, echo)) throw const FormatException();
      latency = clock.elapsed;
      deployed = DateTime.tryParse(txt(body['deployed_at']))?.toLocal();
      final build = body['build'], name = body['version'];
      version = build is int && build > 0 && name is String &&
          RegExp(r'^\d{1,6}\.\d{1,6}\.\d{1,6}$').hasMatch(name) ? '$name · $build' : null;
      internet = true;
      issue = 'connected';
    } catch (error) {
      if (_epoch != epoch) return;
      latency = null;
      internet = error is UmaHttpFailure171 ? true : validated ?? (transport=='none'?false:null);
      issue = classify171(error, internet: internet);
    } finally {
      if (_epoch == epoch) checked = DateTime.now();
    }
  }
}
