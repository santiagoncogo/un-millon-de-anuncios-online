import 'package:web/web.dart' as web;
String? wpRestNonce()=>web.document.querySelector('meta[name="uma-rest-nonce"]')?.getAttribute('content');
