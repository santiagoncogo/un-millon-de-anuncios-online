import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

typedef Json = Map<String,dynamic>;
Json mapOf(dynamic v)=>v is Map?Map<String,dynamic>.from(v):{};
List<Json> mapList(dynamic v)=>v is List?v.whereType<Map>().map(mapOf).toList():[];
String stringOf(dynamic v)=>v?.toString()??'';
const authority='unmillondeanuncios.online';
const win='/wp-json/uma-windows/v1';
const native='/wp-json/uma-native/v2';
bool sessionToken(String v)=>RegExp(r'^uw1_[A-Za-z0-9_-]{43}$').hasMatch(v);
bool allowedPrivate(String path,String method){
 if(method=='GET')return RegExp(r'^/wp-json/uma-windows/v1/(account|notices|account-revision|favorites|status|submissions/[a-f0-9-]{36})$|^/wp-json/uma-native/v1/google/challenge$|^/wp-json/uma-native/v2/transport/(fleet|proposals)$').hasMatch(path);
 if(method=='POST')return RegExp(r'^/wp-json/uma-windows/v1/(auth/(start|poll|revoke)|notice-reads|submissions/[a-f0-9-]{36})$|^/wp-json/uma-native/v2/(google/session|transport/gps)$').hasMatch(path);
 return false;
}
String uuid4(){final r=Random.secure();final b=List<int>.generate(16,(_)=>r.nextInt(256));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;final h=b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();return '${h.substring(0,8)}-${h.substring(8,12)}-${h.substring(12,16)}-${h.substring(16,20)}-${h.substring(20)}';}
bool safePairing(Uri uri,String code)=>uri.scheme=='https'&&uri.host==authority&&uri.userInfo.isEmpty&&(!uri.hasPort||uri.port==443)&&uri.path=='/wp-admin/admin-post.php'&&uri.queryParameters['action']=='uma_windows_authorize'&&uri.queryParameters['user_code']==code;
class ApiFailure implements Exception{final int status;const ApiFailure(this.status);}
class AccountApi{
 final http.Client client;
 AccountApi([http.Client? client]):client=client??http.Client();
 Future<Json> send(String method,String path,{String? token,Json? body,Map<String,String>? query,Map<String,List<String>>? files}) async {
  if(!allowedPrivate(path,method))throw StateError('Endpoint not allowed');
  if(token!=null&&!sessionToken(token))throw const ApiFailure(401);
  final uri=Uri.https(authority,path,query);
  final http.BaseRequest req;
  if(files!=null){
   final m=http.MultipartRequest(method,uri);
   for(final e in (body??{}).entries){m.fields[e.key]=stringOf(e.value);}
   var total=0;
   for(final e in files.entries){if(!['featured_image','gallery[]','videos[]'].contains(e.key))throw const FormatException('Invalid attachment field');for(final path in e.value){final file=File(path);total+=await file.length();if(total>100*1024*1024)throw const FormatException('Attachment limit');m.files.add(await http.MultipartFile.fromPath(e.key,path));}}
   req=m;
  }else{
   final r=http.Request(method,uri);
   if(body!=null){r.headers['Content-Type']='application/json';r.body=jsonEncode(body);}
   req=r;
  }
  req.followRedirects=false;req.headers['Accept']='application/json';req.headers['Cache-Control']='no-store';req.headers['X-UMA-Client']='android';
  if(token!=null)req.headers['Authorization']='Bearer $token';
  final response=await client.send(req).timeout(Duration(seconds:files==null?20:120));
  final bytes=<int>[];await for(final chunk in response.stream.timeout(const Duration(seconds:30))){if(bytes.length+chunk.length>2500000)throw const FormatException('Response too large');bytes.addAll(chunk);}
  if(response.statusCode<200||response.statusCode>=300)throw ApiFailure(response.statusCode);
  final result=mapOf(jsonDecode(utf8.decode(bytes)));
  if(result.isEmpty||result['success']==false)throw const FormatException('Invalid response');
  return result;
 }
}
class AccountSession extends ChangeNotifier{
 final AccountApi api;final FlutterSecureStorage storage;
 AccountSession({AccountApi? api,FlutterSecureStorage? storage}):api=api??AccountApi(),storage=storage??const FlutterSecureStorage();
 String? _token;int expires=0;Json profile={};Json pending={};
 List<Json> notices=[];Set<String> remoteFavorites={};bool favoritesKnown=false;
 String code='',pairingMessage='';Uri? verificationUri;String? _device;DateTime? _pairUntil;Timer? _poll;bool busy=false,refreshing=false;String status='Sin cuenta conectada';int _generation=0;bool _disposed=false;
 bool get connected=>_token!=null&&expires>DateTime.now().millisecondsSinceEpoch~/1000;
 void changed(){if(!_disposed)notifyListeners();}
 void _reset(){_token=null;expires=0;profile={};notices=[];remoteFavorites={};favoritesKnown=false;pending={};}
 Future<void> restore()async{try{final v=mapOf(jsonDecode(await storage.read(key:'uma.native.session.v2')??'{}'));final t=stringOf(v['token']);final e=int.tryParse(stringOf(v['expires']))??0;if(sessionToken(t)&&e>DateTime.now().millisecondsSinceEpoch~/1000){_token=t;expires=e;status='Verificando cuenta';unawaited(refresh());}else{await storage.delete(key:'uma.native.session.v2');}}catch(_){status='No se pudo recuperar la sesión';}changed();}
 Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<String>>? files})async{
  final t=_token;final g=_generation;if(!connected||t==null)throw const ApiFailure(401);try{final result=await api.send(method,path,token:t,body:body,query:query,files:files);if(g!=_generation||t!=_token)throw const ApiFailure(401);return result;}on ApiFailure catch(e){if(e.status==401&&g==_generation){_generation++;_reset();await storage.delete(key:'uma.native.session.v2');status='Sesión caducada o revocada';changed();}rethrow;}
 }
 Future<void> _accept(Json body,int g)async{
  if(g!=_generation||_disposed)return;
  final t=stringOf(body['token']);final exp=int.tryParse(stringOf(body['expires_at']))??0;
  if(!sessionToken(t)||exp<=DateTime.now().millisecondsSinceEpoch~/1000)throw const FormatException('Invalid session');
  await storage.write(key:'uma.native.session.v2',value:jsonEncode({'token':t,'expires':exp}));
  if(g!=_generation||_disposed){await storage.delete(key:'uma.native.session.v2');return;}
  _token=t;expires=exp;profile=mapOf(body['profile']);cancelPair();status='Cuenta conectada';changed();await refresh();
 }
 void cancelPair(){_poll?.cancel();_poll=null;_device=null;code='';verificationUri=null;_pairUntil=null;pairingMessage='';changed();}
 Future<Uri?> startPair()async{
  if(busy||connected)return null;busy=true;final g=++_generation;cancelPair();changed();
  try{final r=await api.send('POST','$win/auth/start',body:{'device_name':'UMA 2027 · ${Platform.isWindows?'Windows':'Android'}'});if(g!=_generation)return null;final c=stringOf(r['user_code']),d=stringOf(r['device_code']),uri=Uri.tryParse(stringOf(r['verification_uri']));
   if(!RegExp(r'^[A-F0-9]{5}-[A-F0-9]{5}$').hasMatch(c)||!RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(d)||uri==null||!safePairing(uri,c))throw const FormatException('Invalid pairing');
   code=c;_device=d;verificationUri=uri;_pairUntil=DateTime.now().add(Duration(seconds:min(600,int.tryParse(stringOf(r['expires_in']))??600)));pairingMessage='Comprueba que coincide el código en el navegador, autoriza y vuelve a UMA.';_poll=Timer.periodic(const Duration(seconds:6),(_)=>unawaited(poll()));return uri;
  }catch(_){status='No se pudo iniciar la conexión segura';return null;}finally{busy=false;changed();}
 }
 Future<void> poll()async{final d=_device;final g=_generation;if(d==null||busy||_disposed)return;if(DateTime.now().isAfter(_pairUntil??DateTime.now())){cancelPair();status='La autorización expiró';changed();return;}busy=true;changed();try{final r=await api.send('POST','$win/auth/poll',body:{'device_code':d});if(g!=_generation)return;final state=stringOf(r['status']);if(state=='approved'){await _accept(r,g);}else if(state=='expired'){cancelPair();status='Autorización rechazada o caducada';}}on ApiFailure catch(e){if(e.status!=429)pairingMessage='Esperando conexión con el servidor.';}catch(_){pairingMessage='Esperando conexión con el servidor.';}finally{busy=false;changed();}}
 Future<void> google()async{
  if(!Platform.isAndroid||busy||connected)return;final g=++_generation;cancelPair();busy=true;status='Conectando con Google';changed();
  try{final ch=await api.send('GET','/wp-json/uma-native/v1/google/challenge');final nonce=stringOf(ch['nonce']),audience=stringOf(ch['audience']);if(!RegExp(r'^[0-9a-f]{64}$').hasMatch(nonce)||!RegExp(r'^[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$').hasMatch(audience))throw const FormatException('Invalid Google challenge');
   final google=await const MethodChannel('uma/native_google').invokeMethod<String>('signIn',{'nonce':nonce,'audience':audience});if(google==null||google.isEmpty||google.length>12000)throw const FormatException('Missing credential');
   final result=await api.send('POST','$native/google/session',body:{'nonce':nonce,'id_token':google});
   await _accept(result,g);
  }on ApiFailure catch(e){status=e.status==409?'La cuenta debe vincularse primero desde el sitio existente.':'Google no pudo completar la sesión. Usa Conectar con el sitio.';}catch(_){status='Acceso Google cancelado o no disponible. Puedes conectar con el sitio.';}finally{busy=false;changed();}
 }
 Future<void> refresh()async{
  if(!connected||refreshing||_disposed)return;final g=_generation;refreshing=true;changed();
  try{final data=await call('GET','$win/account');if(g!=_generation)return;if(stringOf(data['id']).isEmpty)throw const FormatException('Missing user');if(profile['id']!=null&&stringOf(profile['id'])!=stringOf(data['id']))throw const FormatException('Wrong account');profile=data;status='Cuenta sincronizada';final userId=stringOf(data['id']);
   try{final n=await call('GET','$win/notices',query:{'limit':'100','after':'0'});if(g==_generation&&stringOf(n['user_id'])==userId)notices=mapList(n['items']);}catch(_){}
   try{final f=await call('GET','$win/favorites');if(g==_generation&&(f['user_id']==null||stringOf(f['user_id'])==userId)){final raw=f['favorites']??f['ids']??f['items'];if(raw is List){remoteFavorites=raw.map((x)=>x is Map?stringOf(x['id']):stringOf(x)).where((x)=>RegExp(r'^\d+$').hasMatch(x)).toSet();favoritesKnown=true;}}}catch(_){}
   final p=mapOf(jsonDecode(await storage.read(key:'uma.native.pending.v2.$userId')??'{}'));if(g==_generation&&stringOf(p['owner'])==userId){pending=p;await checkReceipt();}
  }catch(_){if(connected)status='Cuenta temporalmente sin sincronizar';}finally{refreshing=false;changed();}
 }
 Future<void> signOut()async{if(!connected){cancelPair();return;}busy=true;changed();try{final r=await call('POST','$win/auth/revoke',body:{});if(r['revoked']!=true)throw const FormatException('Revocation not confirmed');_generation++;_reset();await storage.delete(key:'uma.native.session.v2');status='Sesión cerrada';}catch(_){status='No se confirmó el cierre remoto. Reintenta con Internet.';}finally{busy=false;changed();}}
 Future<void> noticeRead(String id)async{if(!RegExp(r'^\d+$').hasMatch(id))return;try{await call('POST','$win/notice-reads',body:{'ids':[id]});await refresh();}catch(_){status='No se pudo marcar el aviso';changed();}}
 Future<Json> submit(Json fields,Map<String,List<String>> files)async{
  if(!connected||profile['id']==null)throw const ApiFailure(401);
  final owner=stringOf(profile['id']);final persisted=mapOf(jsonDecode(await storage.read(key:'uma.native.pending.v2.$owner')??'{}'));if(persisted.isNotEmpty)pending=persisted;
  if(pending.isNotEmpty&&!['received','rejected'].contains(stringOf(pending['state'])))throw StateError('Check existing submission first');
  final id=uuid4();pending={'uuid':id,'owner':owner,'state':'unknown'};await storage.write(key:'uma.native.pending.v2.$owner',value:jsonEncode(pending));changed();
  try{final r=await call('POST','$win/submissions/$id',body:fields,files:files);await _receipt(r,id,owner);return r;}catch(_){status='Envío sin confirmación. Consulta su estado antes de repetir.';changed();rethrow;}
 }
 Future<void> _receipt(Json r,String id,String owner)async{if(stringOf(profile['id'])!=owner)return;final state=stringOf(r['state']);if(!['received','rejected','processing','unseen','unknown','uncertain'].contains(state))throw const FormatException('Missing receipt');pending={'uuid':id,'owner':owner,'state':state,'post_id':r['post_id'],'message':r['message']};await storage.write(key:'uma.native.pending.v2.$owner',value:jsonEncode(pending));changed();}
 Future<void> checkReceipt()async{final id=stringOf(pending['uuid']),owner=stringOf(pending['owner']);if(!connected||!RegExp(r'^[a-f0-9-]{36}$').hasMatch(id)||owner!=stringOf(profile['id']))return;try{final r=await call('GET','$win/submissions/$id');await _receipt(r,id,owner);}catch(_){}}
 // An unseen result can be abandoned explicitly, but never silently replayed with a new id.
 Future<void> discardUnseen()async{if(pending['state']!='unseen')return;final owner=stringOf(pending['owner']);pending={};await storage.delete(key:'uma.native.pending.v2.$owner');changed();}
 @override void dispose(){_disposed=true;_poll?.cancel();api.client.close();super.dispose();}
}
