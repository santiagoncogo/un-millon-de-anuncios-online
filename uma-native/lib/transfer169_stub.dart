import 'package:flutter/foundation.dart';

/// Browsers do not have access to the Windows trust store or filesystem.
class UmaTransfer169 extends ChangeNotifier {
  final String version, url, sha256, signer;
  final int size;
  UmaTransfer169({required this.version, required this.url, required this.size,
      required this.sha256, required this.signer});
  bool get supported => false;
  int get received => 0;
  String get phase => 'idle';
  Future<void> start() async {}
  void pause() {}
  Future<void> open() async {}
}
