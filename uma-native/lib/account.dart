import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'web_context.dart';

typedef Json = Map<String,dynamic>;
class MediaAttachment {final String name; final String? path; final Uint8List? bytes; final int size; const MediaAttachment({required this.name,required this.size,this.path,this.bytes});}
bool get isAndroid => !kIsWeb&&defaultTargetPlatform==TargetPlatform.android;
bool get isWindows => !kIsWeb&&defaultTargetPlatform==TargetPlatform.windows;
Json mapOf(dynamic v)=>v is Map?Map<String,dynamic>.from(v):{};
List<Json> mapList(dynamic v)=>v is List?v.whereType<Map>().map(mapOf).toList():[];
String stringOf(dynamic v)=>v?.toString()??'';
const authority='unmillondeanuncios.online';
const win='/wp-json/uma-windows/v1';
const native='/wp-json/uma-native/v2';
bool sessionToken(String v)=>RegExp(r'^uw1_[A-Za-z0-9_-]{43}$').hasMatch(v);
bool validAccountPhone(String value){
 final phone=value.trim();
 if(!RegExp(r'^\+?[0-9 ()-]{6,24}$').hasMatch(phone))return false;
 final digits=phone.replaceAll(RegExp('[^0-9]'),'');
 return digits.length>=6&&digits.length<=15;
}
bool allowedPrivate(String path,String method){
 if((method=='GET'||method=='POST')&&path=='/wp-json/uma-flutter/v1/transport/operations')return true;
 if((method=='GET'||method=='POST')&&const {'/wp-json/uma-flutter/v1/plan-requests','/wp-json/uma-flutter/v1/plan-review'}.contains(path))return true;
 if((method=='GET'||method=='POST')&&path=='/wp-json/uma-flutter/v1/inbox')return true;
 if(method=='POST'&&path=='/wp-json/uma-flutter/v1/transport/link')return true;
 if(method=='POST'&&path=='/wp-json/uma-flutter/v1/transport/availability')return true;
 if((method=='GET'||method=='POST')&&path=='/wp-json/uma-flutter/v1/account/profile')return true;
 if(method=='GET'&&path=='/wp-json/uma-flutter/v1/account/dashboard')return true;
 if(method=='POST'&&RegExp(r'^/wp-json/uma-flutter/v1/listings/[1-9][0-9]{0,14}/reactions$').hasMatch(path))return true;
 if((method=='POST'||method=='GET')&&RegExp(r'^/wp-json/uma-flutter/v1/(?:listings/[1-9][0-9]{0,14}/edit|jobs/profile)$').hasMatch(path))return true;
 if(method=='GET'&&['/wp-json/uma-flutter/v1/moderation','/wp-json/uma-flutter/v1/directories/options'].contains(path))return true;
 if(method=='POST'&&['/wp-json/uma-flutter/v1/jobs/submit','/wp-json/uma-flutter/v1/directories/create'].contains(path))return true;
 if(method=='GET'&&['/wp-json/uma-flutter/v1/community/mine','/wp-json/uma-flutter/v1/transport/requests/mine','/wp-json/uma-flutter/v1/transport/registrations'].contains(path))return true;
 if(method=='POST'&&['/wp-json/uma-flutter/v1/community/submit','/wp-json/uma-flutter/v1/transport/request','/wp-json/uma-flutter/v1/transport/register'].contains(path))return true;
 if(method=='GET')return RegExp(r'^/wp-json/uma-windows/v1/(account|notices|account-revision|favorites|status|submissions/[a-f0-9-]{36})$|^/wp-json/uma-native/v1/google/challenge$|^/wp-json/uma-native/v2/transport/(fleet|proposals)$').hasMatch(path);
 if(method=='POST'&&(['/wp-json/uma-flutter/v1/session','/wp-json/uma-flutter/v1/account/login','/wp-json/uma-flutter/v1/account/register','/wp-json/uma-flutter/v1/account/recover','/wp-json/uma-flutter/v1/account/logout'].contains(path)||RegExp(r'^/wp-json/uma-flutter/v1/listings/[1-9][0-9]*/trash$').hasMatch(path)))return true;
 if(method=='POST')return RegExp(r'^/wp-json/uma-windows/v1/(auth/(start|poll|revoke)|notice-reads|favorites|submissions/[a-f0-9-]{36})$|^/wp-json/uma-native/v2/(google/session|transport/gps)$').hasMatch(path);
 return false;
}
String uuid4(){final r=Random.secure();final b=List<int>.generate(16,(_)=>r.nextInt(256));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;final h=b.map((v)=>v.toRadixString(16).padLeft(2,'0')).join();return '${h.substring(0,8)}-${h.substring(8,12)}-${h.substring(12,16)}-${h.substring(16,20)}-${h.substring(20)}';}
bool safePairing(Uri uri,String code)=>uri.scheme=='https'&&uri.host==authority&&uri.userInfo.isEmpty&&(!uri.hasPort||uri.port==443)&&uri.path=='/wp-admin/admin-post.php'&&uri.queryParameters['action']=='uma_windows_authorize'&&uri.queryParameters['user_code']==code;
class ApiFailure implements Exception{final int status;const ApiFailure(this.status);}
class AccountApi{
 final http.Client client;
 AccountApi([http.Client? client]):client=client??http.Client();
 Future<String?> browserNonce() async{
  if(!kIsWeb)return null;
  try{
   final u=Uri.https(authority,'/wp-admin/admin-ajax.php',{'action':'uma_flutter_session_nonce'});
   final req=http.Request('GET',u)..followRedirects=false..headers['Accept']='application/json'..headers['Cache-Control']='no-store';
   final r=await client.send(req).timeout(const Duration(seconds:10));
   if(r.statusCode!=200){await r.stream.drain<void>();return null;}
   final raw=await r.stream.bytesToString().timeout(const Duration(seconds:10));
   if(raw.length>4096)return null;
   final n=stringOf(mapOf(jsonDecode(raw))['nonce']);return RegExp(r'^[a-zA-Z0-9]{10}$').hasMatch(n)?n:null;
  }catch(_){return null;}
 }

 Future<Json> send(String method,String path,{String? token,Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files,String? wpNonce}) async {
  if(!allowedPrivate(path,method))throw StateError('Endpoint not allowed');
  if(token!=null&&!sessionToken(token))throw const ApiFailure(401);
  final uri=Uri.https(authority,path,query);
  final http.BaseRequest req;
  if(files!=null){
   final m=http.MultipartRequest(method,uri);
   for(final e in (body??{}).entries){m.fields[e.key]=stringOf(e.value);}
   var total=0;
   for(final e in files.entries){if(!['featured_image','gallery[]','videos[]','transport_image','logo_image','gallery_images[]'].contains(e.key))throw const FormatException('Invalid attachment field');for(final file in e.value){total+=file.size;if(total>100*1024*1024||file.size<0)throw const FormatException('Attachment limit');if(file.bytes!=null){if(file.bytes!.length!=file.size)throw const FormatException('Invalid file size');m.files.add(http.MultipartFile.fromBytes(e.key,file.bytes!,filename:file.name));}else if(!kIsWeb&&file.path!=null){m.files.add(await http.MultipartFile.fromPath(e.key,file.path!,filename:file.name));}else{throw const FormatException('Missing attachment');}}}
   req=m;
  }else{
   final r=http.Request(method,uri);
   if(body!=null){r.headers['Content-Type']='application/json';r.body=jsonEncode(body);}
   req=r;
  }
  req.followRedirects=false;req.headers['Accept']='application/json';req.headers['Cache-Control']='no-store';req.headers['X-UMA-Client']=kIsWeb?'web':isWindows?'windows':'android';
  if(token!=null)req.headers['Authorization']='Bearer $token';
  if(['/wp-json/uma-flutter/v1/session','/wp-json/uma-flutter/v1/account/logout'].contains(path)&&kIsWeb&&wpNonce!=null)req.headers['X-WP-Nonce']=wpNonce;
  final response=await client.send(req).timeout(Duration(seconds:files==null?20:120));
  final bytes=<int>[];await for(final chunk in response.stream.timeout(const Duration(seconds:30))){if(bytes.length+chunk.length>2500000)throw const FormatException('Response too large');bytes.addAll(chunk);}
  if(response.statusCode<200||response.statusCode>=300)throw ApiFailure(response.statusCode);
  final decoded=jsonDecode(utf8.decode(bytes));
  // The transport service returns a bare array for an empty or populated
  // fleet/proposal list. Normalize only these authenticated GET resources.
  if(method=='GET'&&['$native/transport/fleet','$native/transport/proposals'].contains(path)&&decoded is List){
   if(decoded.any((entry)=>entry is! Map))throw const FormatException('Invalid transport records');
   return {'items':mapList(decoded)};
  }
  final result=mapOf(decoded);
  if(result.isEmpty||result['success']==false)throw const FormatException('Invalid response');
  return result;
 }
}
// Account-scoped offline journal. The WordPress v2 protocol confirms each UUID
// and rejects revisions that would overwrite changes from another device.
class FavoriteLedger {
 int? revision;
 Set<String> ids={};
 List<Json> operations=[];
 Set<String> get visible {
  final result=Set<String>.of(ids);
  for(final op in operations){final id=stringOf(op['listing_id']);if(op['active']==true){result.add(id);}else{result.remove(id);}}
  return result;
 }
 static bool validId(String id)=>RegExp(r'^[1-9]\d{0,14}$').hasMatch(id);
 void restore(Json data){
  revision=data['revision'] is int && data['revision']>=0?data['revision'] as int:null;
  ids=(data['ids'] is List?(data['ids'] as List).map(stringOf):<String>[]).where(validId).toSet();
  operations=mapList(data['operations']).where((op)=>RegExp(r'^[a-f0-9-]{36}$').hasMatch(stringOf(op['operation_id']))&&validId(stringOf(op['listing_id']))&&op['active'] is bool&&op['base_revision'] is int&&op['base_revision']>=0).take(200).toList();
 }
 Json toJson()=>{'revision':revision,'ids':ids.toList(),'operations':operations};
 void toggle(String id){
  if(revision==null||!validId(id)||operations.length>=200)throw StateError('Favorites not ready');
  operations.add({'operation_id':uuid4(),'listing_id':int.parse(id),'active':!visible.contains(id),'base_revision':revision});
 }
 void accept(Json data,String user){
  if(data['protocol_version']!=2||stringOf(data['user_id'])!=user||data['revision'] is! int||data['revision']<0||data['ids'] is! List)throw const FormatException('Invalid favorites response');
  final next=(data['ids'] as List).map(stringOf).toList();
  if(next.any((id)=>!validId(id)))throw const FormatException('Invalid listing id');
  ids=next.toSet();revision=data['revision'] as int;
 }
 // A conflict explicitly leaves the server state authoritative. A subsequent
 // deliberate tap can create a new operation against that revision.
 bool receipt(Json data,String user,Json op){
  final uuid=op['operation_id'];
  final ack=data['acked'] is List&&(data['acked'] as List).contains(uuid);
  final conflict=mapList(data['conflicts']).any((c)=>c['operation_id']==uuid&&c['code']=='revision_conflict');
  if(ack==conflict)throw const FormatException('Missing or ambiguous receipt');
  final old=revision;
  accept(data,user);
  if(operations.isEmpty||operations.first['operation_id']!=uuid)throw const FormatException('Unexpected operation');
  operations.removeAt(0);
  // Advance only dependent operations if the acknowledged operation's
  // revision was current before it was sent (no external change bypass).
  if(ack&&op['base_revision']==old&&revision!=null&&old!=null&&revision!<=old+1){
   for(final queued in operations){if(queued['base_revision']==old)queued['base_revision']=revision;}
  }
  return conflict;
 }
}
typedef GoogleCredential = Future<String?> Function(String nonce,String audience);
Future<String?> nativeGoogle(String nonce,String audience)=>const MethodChannel('uma/native_google').invokeMethod<String>('signIn',{'nonce':nonce,'audience':audience});
// Release notices use a constant destination regardless of the server-supplied href.
const playNoticeUrl165='https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app';
bool playNotice165(Json n)=>const {'uma_play_alpha','uma_play_production'}.contains(stringOf(n['context']).toLowerCase());
// Un aviso de cuenta puede llegar por la bandeja, el puente anterior o FCM.
// Solo se usan los campos de texto del propio aviso autenticado.
const _genericNotice168={
 'nuevo aviso en tu cuenta','tienes un nuevo aviso en tu cuenta','new account notification',
 'nouvelle notification de compte','nova notificação da conta','你的账户有新通知','إشعار جديد لحسابك',
 'entra en un millón de anuncios para consultar tus notificaciones',
 'sign in to un millón de anuncios to read your notifications',
 'connectez-vous à un millón de anuncios pour consulter vos notifications',
 'entre em un millón de anuncios para consultar as suas notificações',
 '请登录 un millón de anuncios 查看通知详情','سجّل الدخول إلى un millón de anuncios للاطلاع على إشعاراتك',
};
String _noticePlain168(Object? value,int limit){
 if(value is! String)return '';
 final text=value.replaceAll(RegExp(r'<(script|style)\b[^>]*>[\s\S]*?</\1\s*>',caseSensitive:false),' ')
   .replaceAll(RegExp(r'<[^>]*>'),' ').replaceAll('&nbsp;',' ').replaceAll('&#039;',"'")
   .replaceAll('&quot;','"').replaceAll('&amp;','&')
   .replaceAll(RegExp(r'[\x00-\x1f\x7f\s]+'),' ').trim();
 if(_genericNotice168.contains(text.toLowerCase().replaceFirst(RegExp(r'[.!。]+$'),'')))return '';
 return String.fromCharCodes(text.runes.take(limit));
}
List<Map<dynamic,dynamic>> _noticeSources168(Json row)=>[
 row,for(final key in ['notification','data','preview','payload'])if(row[key] is Map)row[key] as Map,
];
Json normalizeNotice168(Json row){
 final sources=_noticeSources168(row);
 String pick(List<String> fields,int limit,[String avoid='']){
   var repeated='';
   for(final field in fields){
     for(final source in sources){
       final text=_noticePlain168(source[field],limit);
       if(avoid.isNotEmpty&&text==avoid){repeated=text;continue;}
       if(text.isNotEmpty)return text;
     }
   }
   return repeated;
 }
 final title=pick(['title','notification_title','notice_title','message_title','subject','heading','headline','post_title','listing_title','titulo','título'],240);
 final body=pick(['body','notification_body','notice_body','message_body','description','message','intro','text','summary','excerpt','post_excerpt','descripcion','descripción','mensaje','body_html'],4096,title);
 bool yes(dynamic v)=>v==true||v==1||v=='1'||v=='true';
 return {...row,'title':title,'body':body,'read':yes(row['read'])||yes(row['is_read'])||row['status']=='read'};
}
List<Json> newNotices165(List<Json> rows, Set<String>? previous){
 if(previous==null)return const [];
 final seen={...previous};
 return rows.where((row){
   final id=stringOf(row['id']).trim();
   if(id.isEmpty||seen.contains(id))return false;
   final n=normalizeNotice168(row);
   return n['read']!=true&&(n['title']!=''||n['body']!='')&&seen.add(id);
 }).toList();
}
Map<String,String> androidNotice165(Json row){
 final n=normalizeNotice168(row);
 final id=stringOf(row['post_id']);
 final listing=row['listing']==true&&FavoriteLedger.validId(id);
 final target=playNotice165(row)?playNoticeUrl165:listing?'/anuncios/?id=$id':stringOf(row['href']);
 final title=n['title'] as String,body=n['body'] as String;
 // Android exige encabezado. Si solo hay descripción, conservar ese texto.
 return {'id':stringOf(row['id']),'context':stringOf(row['context']).toLowerCase(),
  'title':String.fromCharCodes((title.isEmpty?body:title).runes.take(160)),
  'body':String.fromCharCodes(body.runes.skip(title.isEmpty?160:0).take(480)),
  'url':target.isEmpty?'/notificaciones/':target};
}
class AccountSession extends ChangeNotifier{
 final AccountApi api;final FlutterSecureStorage storage;final GoogleCredential? googleCredential;
 AccountSession({AccountApi? api,FlutterSecureStorage? storage,this.googleCredential}):api=api??AccountApi(),storage=storage??const FlutterSecureStorage();
 String? _token;int expires=0;Json profile={};Json pending={};
 List<Json> notices=[]; Set<String> seenListingIds={};
 String noticeStatus=''; Future<void>? _noticeFlight; String _noticeOwner=''; Set<String> _knownNotices={}; bool _noticeBaseline=false;
 int _noticeSession=-1;
 String _noticeRequest='';
 String _desktopOwner='';
 int _desktopSession=-1;
 final _desktopIds=<String>{};
 final _desktopIncomplete=<String>{};
 static const _windows168=MethodChannel('uma/windows-notices');
 int _desktopEpoch=0;
 String _nativeNoticeId='';
 Future<void> _clearDesktopWindow()async{
  if(!isWindows)return;
  try{await _windows168.invokeMethod<bool>('clear').timeout(const Duration(seconds:2));}catch(_){/* El canal es opcional. */}
 }
 Timer? _trayTimer;
 bool _trayPending=false,_trayPolling=false;
 String desktopTrayMessage='';
 bool get desktopTrayEnabled=>desktopEnabled&&_trayTimer!=null;
 bool get desktopTrayBusy=>_trayPending;
 Future<bool> _setTrayNative(bool on)async{
  try{
   return await _windows168.invokeMethod<bool>('tray',on)
       .timeout(const Duration(seconds:3))==true;
  }catch(_){return false;}
 }
 void _stopTray(){
  final running=_trayTimer!=null||_trayPending;
  _trayTimer?.cancel();
  _trayTimer=null;
  _trayPending=false;
  desktopTrayMessage='';
  if(running)unawaited(_setTrayNative(false));
 }
 Future<void> setDesktopTray(bool on)async{
  if(!isWindows||_disposed||_trayPending||!desktopEnabled)return;
  final epoch=_desktopEpoch;
  _trayPending=true;
  desktopTrayMessage='';
  _trayTimer?.cancel();
  _trayTimer=null;
  changed();
  final success=await _setTrayNative(on);
  if(epoch!=_desktopEpoch||_disposed)return;
  _trayPending=false;
  if(on&&success&&desktopEnabled){
   _trayTimer=Timer.periodic(const Duration(seconds:20),(_){
    unawaited(_pollTray(epoch));
   });
  }else if(!success||!desktopEnabled){
   // The channel can time out after Windows processed the request.
   unawaited(_setTrayNative(false));
   desktopTrayMessage='No se pudo confirmar la bandeja de Windows. Comprueba el icono de UMA antes de cerrar.';
  }
  changed();
 }
 Future<void> _pollTray(int epoch)async{
  if(_disposed||epoch!=_desktopEpoch||_trayPolling||_trayTimer==null)return;
  if(!desktopEnabled){_clearInbox168();changed();return;}
  _trayPolling=true;
  try{
   final state=await _windows168.invokeMethod<int>('trayState').timeout(const Duration(seconds:3));
   if(_disposed||epoch!=_desktopEpoch||!desktopTrayEnabled)return;
   // 1 = foreground handled by the normal sync, locked or quiet mode.
   if(state==2){
    await refreshNotices();
   }else if(state!=1){
    _stopTray();
    desktopTrayMessage='La bandeja de Windows ya no está activa.';
    changed();
   }
  }on MissingPluginException{
   if(epoch==_desktopEpoch){_stopTray();changed();}
  }catch(_){/* Retry a delayed shell query on the next tick. */}
  finally{_trayPolling=false;}
 }
 void _resetDesktopAlerts(){
  ++_desktopEpoch;
  _stopTray();
  _desktopIds.clear();
  _desktopIncomplete.clear();
  _desktopSession=-1;
  _desktopOwner='';
  if(_nativeNoticeId.isNotEmpty)unawaited(_clearDesktopWindow());
  _nativeNoticeId='';
 }
 bool _desktopReady(Json row)=>row['title']!=''&&row['body']!=''&&row['title']!=row['body'];
 Future<void> _deliverDesktop(List<Json> fresh)async{
  if(!desktopEnabled||fresh.isEmpty)return;
  final epoch=_desktopEpoch;
  final newest=fresh.lastWhere(_desktopReady,orElse:()=>fresh.last);
  final title=stringOf(newest['title']),body=stringOf(newest['body']);
  // Una sola superficie por tanda. Los demás avisos quedan en la bandeja.
  if((_desktopIds.isEmpty||desktopTrayEnabled)&&title.isNotEmpty&&body.isNotEmpty&&title!=body){
   _nativeNoticeId=stringOf(newest['id']);
   bool accepted=false;
   try{
    accepted=await _windows168.invokeMethod<bool>('show',{'title':title,'body':body}).timeout(const Duration(seconds:2))==true;
   }catch(_){/* La ventana integrada funciona sin el canal nativo. */}
   if(epoch!=_desktopEpoch||!desktopEnabled)return;
   if(accepted)return;
  }
  if(_nativeNoticeId.isNotEmpty){
   _nativeNoticeId='';
   await _clearDesktopWindow();
   if(epoch!=_desktopEpoch||!desktopEnabled)return;
  }
  _desktopIds.addAll(fresh.map((r)=>stringOf(r['id'])));
 }
 bool get desktopEnabled=>isWindows&&sameSession(_desktopSession,_desktopOwner);
 void setDesktopAlerts(bool enable){
  _resetDesktopAlerts();
  final owner=stringOf(profile['id']);
  _desktopOwner=enable&&isWindows&&sameSession(sessionRevision,owner)?owner:'';
  _desktopSession=_desktopOwner.isEmpty?-1:sessionRevision;
  changed();
 }
 Json? get desktopNotice{
  if(!desktopEnabled||_noticeOwner!=_desktopOwner||_noticeSession!=_desktopSession)return null;
  for(final n in notices.reversed){
   if(n['read']!=true&&_desktopIds.contains(stringOf(n['id'])))return n;
  }
  return null;
 }
 bool dismissDesktopNotice(Json row){
  if(!identical(desktopNotice,row)||!_desktopIds.remove(stringOf(row['id'])))return false;
  _desktopIncomplete.remove(stringOf(row['id']));
  changed();
  return true;
 }
 void _clearInbox168(){
  notices=[];seenListingIds={};noticeStatus='';_noticeOwner='';_noticeSession=-1;
  _knownNotices={};_noticeBaseline=false;_resetDesktopAlerts();
 }
 static const _alerts=MethodChannel('uma/permissions');
 Future<void> _sendToAndroid(String method,[Json? payload])async{
   if(!isAndroid)return;
   try{await _alerts.invokeMethod<void>(method,payload);}
   on PlatformException catch(_){/* Android errors must leave the inbox usable. */}
   on MissingPluginException catch(_){}
 }
 Future<void> _syncAndroid(int g,String owner,Iterable<Json> fresh)async{
   if(!isAndroid||!sameSession(g,owner)||_token==null)return;
   // Bind first. Never pass inbox text to an inactive or unconfirmed account.
   final int? epoch;
   try{
     epoch=await _alerts.invokeMethod<int>('syncNotices',{'owner':owner,'token':_token,'expires':expires});
   }on PlatformException{return;}on MissingPluginException{return;}
   if(epoch==null)return;
   for(final row in fresh){
     if(!sameSession(g,owner))return;
     await _sendToAndroid('newNotice',{...androidNotice165(row),'owner':owner,'epoch':epoch});
   }
 }
 FavoriteLedger _favorites=FavoriteLedger();String _favoriteOwner='';String favoriteStatus='Sincronizando favoritos…';
 Future<void> _favSerial=Future<void>.value();
 bool get favoritesKnown=>connected&&_favoriteOwner==stringOf(profile['id'])&&_favorites.revision!=null;
 Set<String> get remoteFavorites=>favoritesKnown?_favorites.visible:<String>{};
 int get favoritePending=>favoritesKnown?_favorites.operations.length:0;
 Future<void> _serialFavorite(Future<void> Function() work){
  final next=_favSerial.then((_)=>work());_favSerial=next.catchError((Object _){});return next;
 }
 Future<void> _loadFavorites(String user,int g)async{
  if(_favoriteOwner==user)return;
  final data=mapOf(jsonDecode(await storage.read(key:'uma.native.favorites.v2.$user')??'{}'));
  if(g!=_generation||!connected||stringOf(profile['id'])!=user)throw const ApiFailure(401);
  _favorites=FavoriteLedger()..restore(data);_favoriteOwner=user;changed();
 }
 Future<void> _saveFavorites(String user,FavoriteLedger ledger)=>storage.write(key:'uma.native.favorites.v2.$user',value:jsonEncode(ledger.toJson()));
 Future<void> changeFavorite(String id)async{
  final g=_generation,user=stringOf(profile['id']);
  if(!connected||!FavoriteLedger.validId(user)||!FavoriteLedger.validId(id))return;
  try{
   await _serialFavorite(()async{
    await _loadFavorites(user,g);
    if(g!=_generation||user!=_favoriteOwner)throw const ApiFailure(401);
    if(!favoritesKnown){favoriteStatus='Sincroniza la cuenta primero para guardar favoritos.';changed();return;}
    final ledger=_favorites;ledger.toggle(id);
    try{await _saveFavorites(user,ledger);}catch(_){ledger.operations.removeLast();rethrow;}
    if(g==_generation){favoriteStatus='Cambio pendiente de sincronizar';changed();}
   });
   unawaited(syncFavorites());
  }catch(_){if(g==_generation){favoriteStatus='No se pudo guardar el cambio';changed();}}
 }
 Future<void> syncFavorites(){
  final g=_generation,user=stringOf(profile['id']);
  if(!connected||!FavoriteLedger.validId(user))return Future<void>.value();
  return _serialFavorite(()async{
   if(g!=_generation)return;
   try{
    await _loadFavorites(user,g);final ledger=_favorites;
    final initial=await call('GET','$win/favorites');if(g!=_generation)return;
    ledger.accept(initial,user);await _saveFavorites(user,ledger);
    var conflict=false;
    for(var i=0;i<30&&ledger.operations.isNotEmpty;i++){
     if(g!=_generation)return;
     final operation=Map<String,dynamic>.of(ledger.operations.first);
     final reply=await call('POST','$win/favorites',body:{'operations':[operation]});
     if(g!=_generation)return;
     conflict=ledger.receipt(reply,user,operation)||conflict;
     await _saveFavorites(user,ledger);
    }
    if(g==_generation)favoriteStatus=conflict?'Otro dispositivo cambió un favorito. Se conserva el estado del servidor; puedes cambiarlo otra vez.':ledger.operations.isNotEmpty?'Cambios pendientes de sincronizar':'Favoritos sincronizados con UMA';
   }catch(_){if(g==_generation)favoriteStatus='Favoritos sin conexión · cambios conservados localmente';}
   if(g==_generation)changed();
  });
 }
 String code='',pairingMessage='';Uri? verificationUri;String? _device;DateTime? _pairUntil;Timer? _poll;bool busy=false,refreshing=false;String status='Sin cuenta conectada';int _generation=0;bool _disposed=false;
 bool get connected=>_token!=null&&expires>DateTime.now().millisecondsSinceEpoch~/1000;
 void changed(){
  if(_disposed)return;
  if((_noticeOwner.isNotEmpty&&!sameSession(_noticeSession,_noticeOwner))||
     (_desktopOwner.isNotEmpty&&!sameSession(_desktopSession,_desktopOwner)))_clearInbox168();
  notifyListeners();
 }
 void _reset(){if(isAndroid)unawaited(_sendToAndroid('clearNotices'));_ignoreInitialNonce=true;_webNonce=null;_webConnected=false;_waitingForGoogle=false;_token=null;expires=0;profile={};_clearInbox168();_favorites=FavoriteLedger();_favoriteOwner='';favoriteStatus='Sincronizando favoritos…';pending={};}
 Future<void> restore()async{
  if(kIsWeb){if(hasWebSession)await connectWeb();return;}
  final g=_generation;
  try{
   final v=mapOf(jsonDecode(await storage.read(key:'uma.native.session.v2')??'{}'));
   if(g!=_generation||_disposed)return;
   final t=stringOf(v['token']),owner=stringOf(v['owner']);final e=int.tryParse(stringOf(v['expires']))??0;
   if(sessionToken(t)&&e>DateTime.now().millisecondsSinceEpoch~/1000){
    _token=t;expires=e;status='Verificando cuenta';
    if(FavoriteLedger.validId(owner)){profile={'id':owner};await _loadFavorites(owner,g);favoriteStatus='Copia local de favoritos';}
    if(g==_generation)unawaited(refresh());
   }else{await _sendToAndroid('clearNotices');await storage.delete(key:'uma.native.session.v2');}
  }catch(_){if(g==_generation)status='No se pudo recuperar la sesión';}
  changed();
 }
 Future<Json> call(String method,String path,{Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files})async{
  final t=_token;final g=_generation;if(!connected||t==null)throw const ApiFailure(401);try{final result=await api.send(method,path,token:t,body:body,query:query,files:files);if(g!=_generation||t!=_token)throw const ApiFailure(401);return result;}on ApiFailure catch(e){if(e.status==401&&g==_generation){
    // An auxiliary endpoint may refuse its own scope. Keep the denied request
    // denied. Only retain the session if the core endpoint verifies this owner.
    bool valid=false;
    if(path!='$win/account'){
     try{
      final data=await api.send('GET','$win/account',token:t,query:{'_uma':uuid4()});
      final id=stringOf(data['id']);
      valid=FavoriteLedger.validId(id)&&sameSession(g,id);
     }catch(_){}
    }
    if(valid||g!=_generation||t!=_token||_disposed)rethrow;
    _generation++;_reset();busy=false;status='Sesión caducada o revocada';changed();if(!kIsWeb){try{await storage.delete(key:'uma.native.session.v2');}catch(_){}}}rethrow;}
 }
 Future<void> _accept(Json body,int g)async{
  if(g!=_generation||_disposed)return;
  final t=stringOf(body['token']);final exp=int.tryParse(stringOf(body['expires_at']))??0;final nextProfile=mapOf(body['profile']);final owner=stringOf(nextProfile['id']);
  if(!sessionToken(t)||!FavoriteLedger.validId(owner)||exp<=DateTime.now().millisecondsSinceEpoch~/1000)throw const FormatException('Invalid session');
  if(!kIsWeb)await storage.write(key:'uma.native.session.v2',value:jsonEncode({'token':t,'expires':exp,'owner':owner}));
  if(g!=_generation||_disposed)return;
  _token=t;expires=exp;profile=nextProfile;cancelPair();status='Cuenta conectada';if(kIsWeb)sessionChanged165();changed();await refresh();
 }
 void cancelPair(){_poll?.cancel();_poll=null;_device=null;code='';verificationUri=null;_pairUntil=null;pairingMessage='';changed();}
 bool _webConnected=false,_ignoreInitialNonce=false,_waitingForGoogle=false;String? _webNonce;
 bool get waitingForGoogle=>kIsWeb&&_waitingForGoogle;
 String? get _currentNonce=>_webNonce??(_ignoreInitialNonce?null:wpRestNonce());
 bool get hasWebSession=>kIsWeb&&(_currentNonce??'').isNotEmpty;
 bool get webRenewalPending=>_webConnected&&hasWebSession&&expires-DateTime.now().millisecondsSinceEpoch~/1000<120;
 Future<void> connectWeb({bool renew=false})async{
  if(!kIsWeb||(!renew&&connected)||busy)return;
  final g=++_generation,oldToken=_token,oldOwner=stringOf(profile['id']);busy=true;changed();
  try{
   final nonce=await api.browserNonce()??_currentNonce;
   if(g!=_generation||_disposed)return;
   if(nonce==null||nonce.isEmpty)throw const ApiFailure(401);
   _webNonce=nonce;
   final r=await api.send('POST','/wp-json/uma-flutter/v1/session',wpNonce:nonce,body:{});
   if(g!=_generation||_disposed)return;
   if(renew&&oldOwner.isNotEmpty&&stringOf(mapOf(r['profile'])['id'])!=oldOwner){
    final unexpected=stringOf(r['token']);
    _reset();
    if(sessionToken(unexpected)){try{await api.send('POST','$win/auth/revoke',token:unexpected,body:{});}catch(_){}}
    throw const ApiFailure(401);
   }
   _webConnected=true;
   await _accept(r,g);
   if(oldToken!=null&&oldToken!=_token){try{await api.send('POST','$win/auth/revoke',token:oldToken,body:{});}catch(_){}}
  }catch(e){
   if(g==_generation&&!_disposed){
    if(e is ApiFailure&&(e.status==401||e.status==403))_reset();
    status='No se pudo recuperar la sesión web. Abre Mi cuenta de nuevo después de iniciar sesión.';
   }
  }
  finally{busy=false;changed();}
 }
 Future<void> trashListing(String id)async{if(!RegExp(r'^[1-9][0-9]*$').hasMatch(id))throw const FormatException('Identificador inválido');final r=await call('POST','/wp-json/uma-flutter/v1/listings/$id/trash',body:{});if(stringOf(r['id'])!=id||r['status']!='trash')throw const FormatException('Retirada no confirmada');await refresh();}
 Future<Uri?> startPair()async{
  if(busy||connected)return null;busy=true;final g=++_generation;cancelPair();changed();
  try{final r=await api.send('POST','$win/auth/start',body:{'device_name':'UMA 2027 · ${umaBrowser172?'Web':isWindows||umaWindowsDesktop172?'Windows':'Android'}'});if(g!=_generation)return null;final c=stringOf(r['user_code']),d=stringOf(r['device_code']),uri=Uri.tryParse(stringOf(r['verification_uri']));
   if(!RegExp(r'^[A-F0-9]{5}-[A-F0-9]{5}$').hasMatch(c)||!RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(d)||uri==null||!safePairing(uri,c))throw const FormatException('Invalid pairing');
   code=c;_device=d;verificationUri=uri;_pairUntil=DateTime.now().add(Duration(seconds:min(600,int.tryParse(stringOf(r['expires_in']))??600)));pairingMessage='Comprueba que coincide el código en el navegador, autoriza y vuelve a UMA.';_poll=Timer.periodic(const Duration(seconds:6),(_)=>unawaited(poll()));return uri;
  }catch(_){status='No se pudo iniciar la conexión segura';return null;}finally{busy=false;changed();}
 }
 Future<void> poll()async{final d=_device;final g=_generation;if(d==null||busy||_disposed)return;if(DateTime.now().isAfter(_pairUntil??DateTime.now())){cancelPair();status='La autorización expiró';changed();return;}busy=true;changed();try{final r=await api.send('POST','$win/auth/poll',body:{'device_code':d});if(g!=_generation)return;final state=stringOf(r['status']);if(state=='approved'){await _accept(r,g);}else if(state=='expired'){cancelPair();status='Autorización rechazada o caducada';}}on ApiFailure catch(e){if(e.status!=429)pairingMessage='Esperando conexión con el servidor.';}catch(_){pairingMessage='Esperando conexión con el servidor.';}finally{busy=false;changed();}}
 Future<bool> passwordAccess(String user,String password,{String? name,String? phone,String? email,bool consent=false})async{
  if(busy||connected)return false;final registration=name!=null;
  if(name!=null&&(!consent||!validAccountPhone(phone??'')||name.trim().length<2||password.length<8)){
   status='Revisa los campos y la aceptación de las condiciones.';changed();return false;
  }
  final g=++_generation;cancelPair();busy=true;status=registration?'Creando cuenta…':'Conectando con UMA…';changed();
  try{final path='/wp-json/uma-flutter/v1/account/${registration?'register':'login'}';
   final fields=registration?{'nombre':name,'telefono':phone??'','email':email??'','password':password,'consent':consent}:{'usuario':user,'password':password};
   final data=await api.send('POST',path,body:fields);
   if(g!=_generation||_disposed)return false;
   await _accept(data,g);
   if(kIsWeb&&g==_generation&&connected){_ignoreInitialNonce=true;_webNonce=await api.browserNonce();_webConnected=_webNonce!=null;}
   return connected;
  }on ApiFailure catch(e){if(g==_generation)status=e.status==429?'Demasiados intentos. Espera unos minutos.':e.status==409?'No se pudo crear la cuenta. Comprueba tu teléfono o correo, o intenta iniciar sesión.':e.status==401?'Usuario o contraseña incorrectos.':e.status==400?'Revisa los campos y la aceptación de las condiciones.':'No se pudo completar el acceso. Reintenta con conexión.';return false;}
  catch(_){if(g==_generation)status='No se pudo completar el acceso. Comprueba la conexión.';return false;}finally{busy=false;changed();}
 }
 Future<void> recover(String user)async{
  if(busy||connected||user.trim().isEmpty)return;
  busy=true;cancelPair();status='Un momento…';changed();
  try{
   final data=await api.send('POST','/wp-json/uma-flutter/v1/account/recover',body:{'usuario':user.trim()});
   if(data['success']!=true)throw const FormatException('Recovery not confirmed');
   status='Solicitud recibida. Si tienes un correo asociado, revisa la bandeja de entrada y el correo no deseado.';
  }
  on ApiFailure catch(e){status=e.status==429?'Demasiados intentos. Espera unos minutos.':'No se pudo solicitar la recuperación. Inténtalo más tarde.';}catch(_){status='No se pudo solicitar la recuperación.';}finally{busy=false;changed();}
 }
 Future<void> googleWeb(String lang)async{
  if(!kIsWeb||busy||connected)return;
  cancelPair();
  final id=uuid4().replaceAll('-','');final g=++_generation;
  if(!startWebGoogle(lang,id)){status='Google no está disponible en esta página. Usa tu teléfono o correo.';changed();return;}
  _waitingForGoogle=true;busy=true;status='Completa el acceso en la ventana oficial de Google. UMA permanece abierta.';changed();
  try{for(int i=0;i<90&&g==_generation&&!_disposed;i++){
    await Future<void>.delayed(const Duration(seconds:3));
    final n=await api.browserNonce();
    if(n==null)continue;
    if(g!=_generation||_disposed)return;
    _webNonce=n;
    final result=await api.send('POST','/wp-json/uma-flutter/v1/session',wpNonce:n,body:{});
    if(g!=_generation||_disposed)return;
    _webConnected=true;await _accept(result,g);return;
   }if(g==_generation)status='El acceso de Google no se confirmó. Puedes intentarlo otra vez.';
  }catch(_){if(g==_generation)status='No se confirmó el acceso con Google. Si ya autorizaste la ventana, reintenta conectar la sesión.';}finally{if(g==_generation){_waitingForGoogle=false;busy=false;changed();}}
 }
 void cancelGoogleWeb(){if(waitingForGoogle&&busy&&!connected){_generation++;_waitingForGoogle=false;busy=false;status='Acceso cancelado.';changed();}}
 Future<void> refreshNotices({bool afterCurrent=false}){
  final g=sessionRevision,owner=stringOf(profile['id']);
  if(!sameSession(g,owner))return Future<void>.value();
  final request='$g/$owner',flight=_noticeFlight;
  if(flight!=null&&_noticeRequest==request){
   return afterCurrent?flight.then<void>((_)async{if(sameSession(g,owner))await refreshNotices();}):flight;
  }
  _noticeRequest=request;
  return _noticeFlight=_refreshNotices(g,owner).whenComplete((){
   if(_noticeRequest==request)_noticeFlight=null;
  });
 }
 Future<void> _refreshNotices(int g,String user)async{
  try{
   Json n;
   try{n=await call('GET','/wp-json/uma-flutter/v1/inbox');}
   on ApiFailure catch(e){
    if(e.status!=404||!sameSession(g,user))rethrow;
    n=await call('GET','$win/notices',query:{'limit':'100','after':'0'});
   }
   if(!sameSession(g,user))return;
   if(stringOf(n['user_id'])!=user||n['items'] is! List)throw const FormatException('Invalid notices');
   final byId=<String,Json>{};
   for(final item in mapList(n['items'])){
    final id=stringOf(item['id']);
    if(id.trim().isEmpty||id!=id.trim()||id.length>128)continue;
    final old=byId[id];
    
    if(_noticeSources168(item).any((source)=>
       ['user_id','recipient_id'].any((key)=>source[key]!=null&&stringOf(source[key])!=user)))continue;
    final row=normalizeNotice168(item);
    if(old==null){byId[id]=row;continue;}
    // Duplicados autenticados. Conservar una fila íntegra y respetar la lectura.
    // Never merge content across two events. A complete duplicate wins,
    // while an acknowledged read cannot become unread on replay.
    int score(Json r)=>[r['title'],r['body']].map(stringOf).where((v)=>v.isNotEmpty).toSet().length;
    final best=score(row)>score(old)?row:old;
    byId[id]={...best,'read':old['read']==true||row['read']==true};
   }
   final rows=byId.values.toList();
   if(_noticeOwner!=user||_noticeSession!=g){
    _noticeOwner=user;_noticeSession=g;_noticeBaseline=false;_knownNotices={};_desktopIds.clear();
    _desktopIncomplete.clear();
   }
   if(n['seen'] is List)seenListingIds=(n['seen'] as List).map(stringOf).toSet();
   // Solo reintentar un ID nuevo que llegó incompleto durante esta sesión.
   // Nunca reactivar históricos, leídos, descartados ni avisos de otra cuenta.
   if(desktopEnabled&&_noticeBaseline){
    for(final row in rows){
     if(row['read']==true)continue;
     final id=stringOf(row['id']);
     if(_desktopReady(row)){
      if(_desktopIncomplete.remove(id)){
       _knownNotices.remove(id);
       _desktopIds.remove(id);
      }
     }else if(!_knownNotices.contains(id)){
      _desktopIncomplete.add(id);
     }
    }
   }
   final added=newNotices165(rows,_noticeBaseline?_knownNotices:null);
   // Recordar también los IDs que salieron de la ventana de la bandeja.
   _knownNotices.addAll(byId.keys);
   _noticeBaseline=true;notices=rows;noticeStatus='Avisos actualizados';
   if(desktopEnabled){
    final unread=rows.where((r)=>r['read']!=true).map((r)=>stringOf(r['id'])).toSet();
    _desktopIds.retainAll(unread);
    _desktopIncomplete.retainAll(unread);
    if(_nativeNoticeId.isNotEmpty&&!unread.contains(_nativeNoticeId)){
     _nativeNoticeId='';
     unawaited(_clearDesktopWindow());
    }
    await _deliverDesktop(added);
    if(!sameSession(g,user))return;
   }
   changed();
   if(isAndroid)await _syncAndroid(g,user,added);
  }catch(_){if(sameSession(g,user)){noticeStatus='No se pudieron actualizar los avisos. Se conserva la última consulta.';changed();}}
 }
 Future<void> google()async{
  if((!isAndroid&&googleCredential==null)||busy||connected)return;final g=++_generation;cancelPair();busy=true;status='Conectando con Google';changed();
  try{final ch=await api.send('GET','/wp-json/uma-native/v1/google/challenge',query:{'_uma':uuid4()});final nonce=stringOf(ch['nonce']),audience=stringOf(ch['audience']);if(!RegExp(r'^[0-9a-f]{64}$').hasMatch(nonce)||!RegExp(r'^[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$').hasMatch(audience))throw const FormatException('Invalid Google challenge');
   if(g!=_generation||_disposed)return;final google=await (googleCredential??nativeGoogle)(nonce,audience);if(g!=_generation||_disposed)return;if(google==null||google.isEmpty||google.length>12000)throw const FormatException('Missing credential');
   final result=await api.send('POST','$native/google/session',body:{'nonce':nonce,'id_token':google});
   await _accept(result,g);
  }on ApiFailure catch(e){if(g!=_generation)return;status=e.status==409?'La cuenta ya existe. Vincula Google desde tu cuenta existente primero.':e.status==401?'No se pudo verificar la credencial con el servidor UMA.':'El servicio Google de UMA no respondió. Reintenta o usa otro método.';}on PlatformException catch(e){if(g!=_generation)return;status=e.code=='GOOGLE_CANCELLED'?'Acceso cancelado. Puedes intentarlo de nuevo.':e.code=='GOOGLE_NO_CREDENTIAL'?'No se encontró una cuenta Google disponible. Añade una cuenta o usa otro método.':e.code=='GOOGLE_CONFIGURATION'?'Comprueba que los Servicios de Google Play estén disponibles y actualizados.':e.code=='GOOGLE_INTERRUPTED'?'Se interrumpió el acceso. Vuelve a elegir tu cuenta de Google.':'Google no está disponible temporalmente. Reintenta o usa otro método.';}catch(_){if(g==_generation)status='No se pudo completar el acceso. Comprueba la conexión y vuelve a intentarlo.';}finally{busy=false;changed();}
 }
 Future<void> refresh()async{
  if(_disposed||refreshing)return;if(webRenewalPending&&!busy){await connectWeb(renew:true);return;}if(!connected)return;final g=_generation;refreshing=true;changed();
  try{final data=await call('GET','$win/account');if(g!=_generation)return;if(!FavoriteLedger.validId(stringOf(data['id'])))throw const FormatException('Missing user');if(profile['id']!=null&&stringOf(profile['id'])!=stringOf(data['id']))throw const FormatException('Wrong account');profile=data;status='Cuenta sincronizada';final userId=stringOf(data['id']);if(!FavoriteLedger.validId(userId))throw const FormatException('Invalid user');if(!kIsWeb)await storage.write(key:'uma.native.session.v2',value:jsonEncode({'token':_token,'expires':expires,'owner':userId}));if(g!=_generation)return;
   await Future.wait([refreshNotices(),syncFavorites()]);
   final p=mapOf(jsonDecode(await storage.read(key:'uma.native.pending.v2.$userId')??'{}'));if(g==_generation&&stringOf(p['owner'])==userId){pending=p;await checkReceipt();}
  }catch(_){if(g==_generation&&connected)status='Cuenta temporalmente sin sincronizar';}finally{refreshing=false;changed();}
 }

 Future<void> signOut()async{
  if(busy)return;
  busy=true;_webConnected=false;changed();
  const pendingClose='No se confirmó el cierre remoto. Reintenta con Internet.';
  try{
   if(connected){
    final r=await call('POST','$win/auth/revoke',body:{});
    if(r['revoked']!=true)throw const FormatException('Revocation not confirmed');
   }
   // Remove the revoked bearer even if the independent WordPress session cannot be closed.
   _generation++;_reset();cancelPair();_webNonce=null;
   if(kIsWeb){
    final n=await api.browserNonce();
    if(n==null)throw const FormatException('Missing WordPress sign-out confirmation');
    final result=await api.send('POST','/wp-json/uma-flutter/v1/account/logout',wpNonce:n,body:{});
    if(result['success']!=true)throw const FormatException('WordPress sign-out not confirmed');
    sessionChanged165();
   }else{
    await storage.delete(key:'uma.native.session.v2');
   }
   status='Sesión cerrada';
   if(isAndroid){try{await const MethodChannel('uma/native_google').invokeMethod<void>('signOut');}catch(_){}}
  }catch(_){status=pendingClose;}finally{busy=false;changed();}
 }
 int get sessionRevision=>_generation;
 bool sameSession(int g,String owner)=>!_disposed&&connected&&g==_generation&&FavoriteLedger.validId(owner)&&stringOf(profile['id'])==owner;
 int _listingRevision=0,_listingSession=-1;
 int get listingRevision=>_listingSession==_generation?_listingRevision:0;
 Future<Json> submitListingEdit(String id,Json body,int session,String actor)async{
  if(!sameSession(session,actor))throw const ApiFailure(401);
  if(!FavoriteLedger.validId(id))throw const FormatException();
  try{
   final result=await call('POST','/wp-json/uma-flutter/v1/listings/$id/edit',body:body);
   if(!sameSession(session,actor))throw const ApiFailure(401);
   return result;
  }finally{
   // Un error de transporte también puede ocurrir después de guardar.
   if(sameSession(session,actor)){_listingSession=session;_listingRevision++;changed();}
  }
 }
 Future<void> noticeRead(String id)async{final inbox=RegExp(r'^[a-f0-9]{64}$').hasMatch(id);if(!inbox&&!RegExp(r'^\d+$').hasMatch(id))return;try{await call('POST',inbox?'/wp-json/uma-flutter/v1/inbox':'$win/notice-reads',body:{'ids':[id]});await refreshNotices(afterCurrent:true);}catch(_){status='No se pudo marcar el aviso';changed();}}
 Future<Json> submit(Json fields,Map<String,List<MediaAttachment>> files)async{
  if(!connected||profile['id']==null)throw const ApiFailure(401);
  final owner=stringOf(profile['id']),g=_generation;
  if(!sameSession(g,owner))throw const ApiFailure(401);
  final persisted=mapOf(jsonDecode(await storage.read(key:'uma.native.pending.v2.$owner')??'{}'));
  if(!sameSession(g,owner))throw const ApiFailure(401);
  if(persisted.isNotEmpty){
   if(stringOf(persisted['owner'])!=owner)throw const FormatException('Wrong pending account');
   pending=persisted;
  }
  if(pending.isNotEmpty&&!['received','rejected'].contains(stringOf(pending['state'])))throw StateError('Check existing submission first');
  final id=uuid4();pending={'uuid':id,'owner':owner,'state':'unknown'};await storage.write(key:'uma.native.pending.v2.$owner',value:jsonEncode(pending));changed();
  if(!sameSession(g,owner)||pending['uuid']!=id)throw const ApiFailure(401);
  try{
   final r=await call('POST','$win/submissions/$id',body:fields,files:files);
   if(!sameSession(g,owner))throw const ApiFailure(401);
   await _receipt(r,id,owner,g);
   if(!sameSession(g,owner))throw const ApiFailure(401);
   return r;
  }catch(_){if(sameSession(g,owner)){status='Envío sin confirmación. Consulta su estado antes de repetir.';changed();}rethrow;}
 }
 Future<void> _receipt(Json r,String id,String owner,int session)async{
  if(!sameSession(session,owner)||pending['uuid']!=id||stringOf(pending['owner'])!=owner)throw const ApiFailure(401);
  final state=stringOf(r['state']);
  if(!['received','rejected','processing','unseen','unknown','uncertain'].contains(state)||
    (r.containsKey('uuid')&&r['uuid']!=id)||
    (r.containsKey('actor')&&stringOf(r['actor'])!=owner)||
    (r.containsKey('owner')&&stringOf(r['owner'])!=owner)){
   throw const FormatException('Mismatched receipt');
  }
  final received=state=='received'&&pending['state']!='received';
  pending={'uuid':id,'owner':owner,'state':state,'post_id':r['post_id'],'message':r['message']};
  await storage.write(key:'uma.native.pending.v2.$owner',value:jsonEncode(pending));
  if(!sameSession(session,owner)||pending['uuid']!=id)return;
  if(received){_listingSession=session;_listingRevision++;}
  changed();
 }
 int _receiptSerial=0;
 Future<void> checkReceipt()async{
  final id=stringOf(pending['uuid']),owner=stringOf(pending['owner']),g=_generation;
  if(!sameSession(g,owner)||!RegExp(r'^[a-f0-9-]{36}$').hasMatch(id))return;
  final serial=++_receiptSerial;
  try{
   final r=await call('GET','$win/submissions/$id');
   if(serial==_receiptSerial)await _receipt(r,id,owner,g);
  }catch(_){/* Keep the last verified receipt and never replay the submission. */}
 }
 // An unseen result can be abandoned explicitly, but never silently replayed with a new id.
 Future<void> discardUnseen()async{if(pending['state']!='unseen')return;final owner=stringOf(pending['owner']);pending={};await storage.delete(key:'uma.native.pending.v2.$owner');changed();}
 @override void dispose(){_disposed=true;_resetDesktopAlerts();_poll?.cancel();api.client.close();super.dispose();}
}
