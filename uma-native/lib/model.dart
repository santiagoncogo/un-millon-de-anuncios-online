import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding, AppLifecycleState;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'account.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

part 'hybrid161.dart';
part 'connection171.dart';

const host = 'unmillondeanuncios.online';
const root = 'https://$host';
typedef Obj = Map<String, dynamic>;
T? maybeFirst<T>(Iterable<T> xs)=>xs.isEmpty?null:xs.first;
Obj obj(dynamic v) => v is Map ? Map<String,dynamic>.from(v) : <String,dynamic>{};
List<Obj> objs(dynamic v) => v is List ? v.whereType<Map>().map(obj).toList() : [];
String txt(dynamic v) => v == null ? '' : v.toString().trim();
String clean(dynamic v) => txt(v).replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll('&amp;', '&').replaceAll('&nbsp;', ' ').trim();
String fold(String v) {var s=v.toLowerCase();const a='áéíóúüñàèìòùâêîôûäëïöç'; const b='aeiouunaeiouaeiouaeioc';for(var i=0;i<a.length;i++){s=s.replaceAll(a[i],b[i]);}return s;}
bool validSite(String value) { final u=Uri.tryParse(value); return u!=null && u.scheme=='https' && u.host==host && u.userInfo.isEmpty && (!u.hasPort || u.port==443); }
bool permittedRoute(String value) {
 if(!value.startsWith('/') || value.startsWith('//') || value.contains('\\') || RegExp(r'[\x00-\x1f\x7f]').hasMatch(value)) return false;
 try {
  final path=Uri.decodeComponent(value.split('?').first.split('#').first);
  if(path.startsWith('//') || path.contains('\\') || path.split('/').any((p)=>p=='.'||p=='..') || path.contains('%')) return false;
  final u=Uri.tryParse(value);
  if(u==null || u.hasAuthority || u.hasScheme || u.fragment.isNotEmpty) return false;
  return !RegExp(r'crm|canal[-_ ]?sol|gemini|asistente[-_ ]?local|wp-admin|logout|cerrar-sesion',caseSensitive:false).hasMatch(Uri.decodeComponent(value));
 } catch(_){return false;}
}
Uri? siteUri(String path) => permittedRoute(path)?Uri.parse('$root$path'):null;

/// Public category paths recovered from the classic UMA catalog. Never open an
/// external page merely to apply a local category filter.
List<Obj> classicCategoryTerms(Obj catalog){
 final terms=<String,Obj>{};
 for(final e in obj(catalog['subcategories']).entries){
  if(!permittedRoute(e.key))continue;
  final path=Uri.tryParse(e.key)?.pathSegments.where((p)=>p.isNotEmpty).toList()??[];
  if(path.length<2||path.first!='category')continue;
  final slug=path.last;
  if(!RegExp(r'^[a-z0-9-]+$').hasMatch(slug))continue;
  final label=clean(e.value).replaceFirst('Ver anuncios: ','').trim();
  if(label.isEmpty)continue;
  terms[slug]={'value':slug,'label':label,'parent':path.length>2?path[path.length-2]:''};
 }
 return terms.values.toList();
}
// The public feed authorizes published records. Explicit moderation flags
// override publication, including on a single attachment within an album.
bool publicContent173(Obj record, {bool image = false}) {
 bool marked(Object? value)=>const {'1','yes','true','on'}.contains(txt(value).toLowerCase());
 for(final key in const ['mv_suspended','mv_archived','mv_expired','suspended','archived','expired','blocked','rejected','pending','hidden','removed','disabled','password_protected','private_test']){
  if(marked(record[key]))return false;
 }
 for(final key in const ['approved','visible','public']){
  if(record.containsKey(key)&&!marked(record[key]))return false;
 }
 for(final key in ['moderation_status','review_status','post_status',if(image)'status',if(image)'state']){
  final status=txt(record[key]).toLowerCase();
  if(status.isNotEmpty&&!const {'publish','published','approved','accepted','public','active','visible','allowed','ok'}.contains(status)&&!(image&&status=='inherit'))return false;
 }
 return true;
}

// Never discard query parameters: image endpoints may identify content there.
String photoKey174(String url)=>url.split('#').first;

class Listing {
 final Obj raw;
 final String? cover173;
 Listing(this.raw):cover173=null;
 Listing._withCover(this.raw,this.cover173);
 Listing withCover173(String? photo)=>photo==null?this:Listing._withCover(raw,photo);
 String get id => txt(raw['id']);
 bool get transportService => raw['transport_service']==true;
 String get title => clean(raw['title']);
 String get description => clean(raw['description']);
 String get excerpt => clean(raw['excerpt']);
 String get url => txt(raw['url']);
 Obj get contact => obj(raw['public_contact']);
 Obj get author => obj(raw['author']);
 Obj get location {
   final loc=obj(raw['location']);
   bool visible(Object? v)=>v==null||v==true||v==1||v=='1';
   return visible(raw['show_location'])&&visible(loc['public'])&&visible(loc['visible'])
       ?loc:const {'visible':false,'public':false};
 }
 List<Obj> get categories => objs(raw['categories']);
 List<Obj> get images {
  // A reviewed feed must not fall back to approval of the parent listing.
  final strict=raw.containsKey('image_approval_required') && raw['image_approval_required']!=false;
  final photos=objs(raw['images']);
  final denied=<String>{};
  final deniedIds=<String>{};
  final urls=<String>{};
  final ids=<String>{};
  final result=<Obj>[];
  for(final photo in photos){
   final id=txt(photo['id']);
   if(!publicContent173(photo,image:true) || (strict &&
       (photo['moderation_status']!='approved'||!RegExp(r'^[1-9][0-9]{0,18}$').hasMatch(id)))){
    denied.add(photoKey174(imageUrl(photo)));
    if(id.isNotEmpty&&id!='0')deniedIds.add(id);
   }
  }
  for(final photo in photos){
   final key=photoKey174(imageUrl(photo));
   final id=txt(photo['id']);
   if(key.isEmpty||denied.contains(key)||deniedIds.contains(id)||urls.contains(key))continue;
   if(id.isNotEmpty&&id!='0'&&!ids.add(id))continue;
   urls.add(key);
   result.add(photo);
  }
  if(cover173!=null){
   final index=result.indexWhere((i)=>imageUrl(i)==cover173);
   if(index>0)result.insert(0,result.removeAt(index));
  }
  return result;
 }
 String imageUrl(Obj image){for(final candidate in [image['full_url'],image['original_url'],image['full'],obj(obj(image['sizes'])['full'])['url'],image['url']]){final u=txt(candidate);if(validSite(u))return u;}return '';}
 List<Obj> get videos => objs(raw['videos']);
 String get city => clean(location['city']);
 String get country => clean(location['country']);
 String get category => categories.map((c)=>clean(c['name'])).where((s)=>s.isNotEmpty).join(' · ');
 String get price {final n=double.tryParse(txt(raw['price']));return n==null||n<=0?'Consultar precio':'${n.toStringAsFixed(n%1==0?0:2).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_)=>'.')} ${txt(raw['currency']).isEmpty?'XAF':txt(raw['currency'])}';}
 bool get live {final end=DateTime.tryParse(txt(raw['expires_at']));return id.isNotEmpty&&title.isNotEmpty&&txt(raw['status'])=='publish'&&publicContent173(raw)&&validSite(url)&&(txt(raw['expires_at']).isEmpty||end!=null&&end.isAfter(DateTime.now().toUtc()));}
 bool matches(String q,String cat){final words=fold(q).split(RegExp(r'\s+')).where((x)=>x.isNotEmpty);final text=fold('$title $description $category $city $country');return (cat.isEmpty||categories.any((c)=>txt(c['id'])==cat||txt(c['slug'])==cat||txt(c['parent'])==cat))&&words.every(text.contains);}
}
bool transportMatches(Listing listing,String type,String origin,String destination){
 if(!listing.transportService&&!listing.categories.any((c)=>['406','2'].contains(txt(c['id']))||RegExp(r'transport|taxi|autobus|mudanza|camioneta|logistica|mercancia').hasMatch(fold('${txt(c['name'])} ${txt(c['slug'])}'))))return false;
 if(type.isNotEmpty&&!listing.matches(type,''))return false;
 final route=obj(listing.raw['route']);
 final originText=[clean(route['origin']),clean(listing.raw['origin']),listing.city].where((a)=>a.isNotEmpty).toSet().join(' ');
 final destinationText=clean(route['destination']??listing.raw['destination']??'');
 bool hasWords(String text,String value)=>fold(value).split(RegExp(r'\s+')).where((w)=>w.isNotEmpty).every(fold(text).contains);
 return hasWords(originText,origin)&&hasWords(destinationText.isEmpty?'${listing.title} ${listing.description}':destinationText,destination);
}

// Fast probes read four opaque public markers. Private account refreshes
// and the campaign schedule run on their own, slower cadence.
const publicRevisionPath='/wp-json/uma-flutter/v1/revisions';
Map<String,String> publicRevisions(Obj envelope){
 final data=obj(envelope['data']);
 const groups=['listings','transport','campaigns','categories'];
 if(envelope['success']!=true||groups.any((k)=>data[k] is! String||!RegExp(r'^[a-f0-9]{32}$').hasMatch(txt(data[k])))){
  throw const FormatException('Invalid public revisions');
 }
 return {for(final k in groups)k:txt(data[k])};
}
Duration publicSyncInterval(int failures)=>Duration(seconds:const [4,8,16,32,60][failures.clamp(0,4).toInt()]);

class PublicApi {
 final http.Client client;
 PublicApi([http.Client? client]):client=client??http.Client();
 Future<Obj> get(String path,{Map<String,String>? query}) async {
  if(path!=hybridPath&&path!=umaHealthPath171&&!RegExp(r'^/wp-json/uma/v1/(listings(?:/\d+)?|directories|categories|plans|featured|public-metrics|visits|advertising|reviews|comments|reactions/\d+|app/config|transport/live|transport/gps/nearby)$|^/wp-json/uma-flutter/v1/(?:transport/services(?:/\d+)?|transport/options|community|campaigns|revisions|plan-catalog|information|jobs(?:/talent)?|publication/categories|page)$|^/wp-json/uma/v2/transport/routes$|^/wp-json/uma-offline/v[12]/(catalog|version|capabilities)$').hasMatch(path))throw StateError('Recurso no permitido');
  final uri=Uri.https(host,path,query);final request=http.Request('GET',uri)..followRedirects=false..headers['Accept']='application/json';
  if(!kIsWeb&&path!=publicRevisionPath&&path!=umaHealthPath171)request.headers['Cache-Control']='no-cache';
  final res=await client.send(request).timeout(Duration(seconds:path==publicRevisionPath?10:15));if(res.statusCode!=200){try{await res.stream.drain<void>().timeout(const Duration(seconds:5));}catch(_){}throw UmaHttpFailure171(res.statusCode);}
  final chunks=<int>[];await for(final c in res.stream.timeout(Duration(seconds:path==publicRevisionPath?10:15))){if(chunks.length+c.length>(path==publicRevisionPath?1024:path==umaHealthPath171?4096:path==hybridPath?16384:2500000))throw const FormatException('Respuesta demasiado grande');chunks.addAll(c);}
  final decoded=jsonDecode(utf8.decode(chunks));if(path=='/wp-json/uma/v2/transport/routes'&&decoded is List){if(decoded.any((x)=>x is! Map))throw const FormatException('Rutas no válidas');return {'items':objs(decoded)};}final json=obj(decoded);if(json.isEmpty||json['success']==false)throw const FormatException('Respuesta no válida');return json;
 }
 Future<List<Listing>> listings({bool transport=false,bool Function()? canContinue,void Function(List<Listing>)? firstPage}) async {
  var all=<String,Listing>{};int? total;
  for(int page=1;page<=20;page++){
   if(canContinue?.call()==false)throw StateError('Paused');
   final envelope=await get(transport?'/wp-json/uma-flutter/v1/transport/services':'/wp-json/uma/v1/listings',query:{'per_page':transport?'24':'50','page':'$page'}); final body=obj(envelope['data']);if(body['items'] is! List)throw const FormatException('Catálogo incompleto');
   final pg=obj(body['pagination']);if(pg['page']!=page||pg['has_next'] is! bool)throw const FormatException('Paginación no válida');
   final t=pg['total'];if(t is! int || t<0 || (total!=null&&total!=t))throw const FormatException('Catálogo cambió durante la consulta');total=t;
   for(final i in objs(body['items'])){final l=Listing(i);if(l.id.isEmpty)throw const FormatException('Sin identificador');if(all.containsKey(l.id))throw const FormatException('Duplicado durante la consulta');all[l.id]=l;}
   if(pg['has_next']==true&&(body['items'] as List).isEmpty)throw const FormatException('Página vacía');
   if(all.length>total || pg['has_next']==true && all.length>=total)throw const FormatException('Número de resultados incoherente');
   if(page==1 && pg['has_next']==true && firstPage!=null && canContinue?.call()!=false){
    final preview=all.values.where((item)=>item.live).toList(growable:false);
    if(preview.isNotEmpty)firstPage(preview);
   }
   if(pg['has_next']==false){if(all.length!=total)throw const FormatException('Catálogo parcial');return all.values.where((l)=>l.live).toList();}
  }
  throw const FormatException('Paginación excedida');
 }
}

// Stable ranking. Missing locations and undisclosed prices earn no points.
List<Listing> related176(Listing base,Iterable<Listing> source){
 if(!base.live)return [];
 final ids=base.categories.map((x)=>txt(x['id'])).where((v)=>v.isNotEmpty).toSet();
 if(ids.isEmpty)return [];
 final seen={base.id}, scores=<(Listing,int,int)>[];
 final city=fold(base.city);
 double? xaf(Listing x){
  if(!const {'XAF','FCFA','F CFA'}.contains(txt(x.raw['currency']).toUpperCase()))return null;
  final v=double.tryParse(txt(x.raw['price']));
  return v!=null && v.isFinite && v>0?v:null;
 }
 final amount=xaf(base);
 for(final x in source){
  if(!x.live||x.transportService!=base.transportService||!seen.add(x.id))continue;
  if(const {'sold','out_of_stock','unavailable','vendido','agotado','no disponible'}.contains(fold(txt(x.raw['availability'])))||x.raw['available']==false)continue;
  final matches=x.categories.map((c)=>txt(c['id'])).toSet().intersection(ids).length;
  if(matches==0)continue;
  int score=matches*10;
  if(city.isNotEmpty&&fold(x.city)==city)score+=4;
  final value=xaf(x);
  if(amount!=null&&value!=null&&(amount-value).abs()<=amount*.25)score+=2;
  if(x.raw['available']==true)score++;
  scores.add((x,score,scores.length));
 }
 scores.sort((a,b)=>a.$2==b.$2?a.$3.compareTo(b.$3):b.$2.compareTo(a.$2));
 return scores.take(8).map((a)=>a.$1).toList();
}

class UmaStore extends ChangeNotifier {
 final PublicApi api;
 final AccountSession account;
 UmaStore({PublicApi? api,AccountSession? account}):api=api??PublicApi(),account=account??AccountSession(){this.account.addListener(_accountChanged);}
 final _hybrid=HybridCache();
 HybridHome get home=>_hybrid.current;
 Future<void> _refreshHome(String? marker)async{
  try{
   final candidate=HybridHome.parse(await api.get(hybridPath));
   if(!_foreground)return;
   final encoded=_hybrid.accept(candidate);
   _record('home',marker,true);
   notifyListeners();
   try{await prefs.setString(hybridCacheKey,encoded);}catch(_){}
  }catch(_){_record('home',marker,false);}
 }
 String _draftScope='guest';
 void _accountChanged(){final next=account.connected&&account.profile['id']!=null?'user.${account.profile['id']}':'guest';if(next!=_draftScope){_draftScope=next;draft={};unawaited(_loadDraft(next));}notifyListeners();}
 // A timeout must never turn an unread private draft into an empty writable one.
 bool draftUnavailable=false,readingDraft175=false;
 int _draftRead=0;
 Future<void> retryDraft173()=>_loadDraft(_draftScope);
 Future<void> _loadDraft(String scope)async{
  final read=++_draftRead;
  draftUnavailable=true;readingDraft175=true;
  try{
   final stored=await secure.read(key:'uma.native.private.draft.$scope').timeout(const Duration(seconds:3));
   if(_disposed||read!=_draftRead||_draftScope!=scope)return;
   final raw=stored??(scope=='guest'?await secure.read(key:'uma.native.private.draft').timeout(const Duration(seconds:3)):null);
   final result=jsonDecode(raw??'{}');
   if(result is! Map<String,dynamic>||_disposed||read!=_draftRead||_draftScope!=scope)return;
   draft=result;
   draftUnavailable=false;
  }catch(_){/* Keep the protected copy intact until an explicit retry. */}
  finally{if(!_disposed&&read==_draftRead){readingDraft175=false;notifyListeners();}}
 }
 List<Obj> squareAds=[],wideAds=[];Obj catalog={},metrics={};List<Obj> advertising=[];List<Listing> listings=[],transportListings=[];bool transportAvailable=false;
 List<Listing> get allListings=>{for(final l in [...listings,...transportListings])l.id:l}.values.toList();
 Set<String> _guestFavorites={};
 Set<String> get favorites=>account.connected?account.remoteFavorites:_guestFavorites;
 final connection = UmaConnection171();
 bool _background=false,_autoSync=false;
 String get connectionState=>loading?'syncing':online?'connected':connection.issue;
 Timer? _links;
 int connectivityRevision=0;
 void networkChanged171(List<ConnectivityResult> results){
  if(_disposed)return;
  // Initial connectivity describes the network our first sync already uses.
  // Preserve its health probe, but do not hide a later handover or reconnect.
  if(_autoSync&&connection.transport=='unknown'&&(_flight!=null||online)){
   connection.transport=transport171(results);
   return;
  }
  if(!connection.update(results))return;
  // The browser may report offline after sleep or a transient handover.
  // Never permanently suppress retry or a user-initiated refresh.
  _links?.cancel();
  _links=Timer(const Duration(milliseconds:600),(){
   if(!_foreground)return;
   _failures=0;
   _retryAfter.clear();
   if(account.connected && connection.transport!="none")unawaited(account.refreshNotices(afterCurrent:true));
   unawaited(refresh(force:true));
  });
 }
 bool get background=>_background;
 bool get _foreground=>!_disposed&&!_background;
 set background(bool value){
  if(_background==value)return;
  _background=value;
  if(value){retry?.cancel();}else{_scheduleProbe();}
 }
 int _failures=0;
 final Map<String,String> _seen={};
 final Map<String,DateTime> _checked={},_retryAfter={};
 bool _due(String group,String? marker,Duration lifetime,bool force){
  if(force)return true;
  final now=DateTime.now();
  if(_retryAfter[group]?.isAfter(now)==true)return false;
  final at=_checked[group];
  return at==null||now.isBefore(at)||now.difference(at)>=lifetime||(marker!=null&&_seen[group]!=marker);
 }
 void _record(String group,String? marker,bool success){
  if(!success){_retryAfter[group]=DateTime.now().add(const Duration(seconds:30));return;}
  _retryAfter.remove(group);_checked[group]=DateTime.now();
  if(marker!=null){_seen[group]=marker;}else{_seen.remove(group);}
 }
 void _scheduleProbe(){
  retry?.cancel();
  if(!_autoSync||!_foreground)return;
  retry=Timer(publicSyncInterval(_failures),(){
   if(!_foreground)return;
   if(WidgetsBinding.instance.lifecycleState!=null&&WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed){_scheduleProbe();return;}
   unawaited(refresh(automatic:true));
  });
 }
 String lang='es';bool dark=false,loading=false,ready=false,online=false;
 DateTime? lastSync;String message='Conectando al catálogo…';Obj draft={};
 SharedPreferences? _preferences;
 bool get hasPreferences171=>_preferences!=null;
 SharedPreferences get prefs=>_preferences!;
 set prefs(SharedPreferences value){_preferences=value;}
 final secure=const FlutterSecureStorage();
 Future<void>? _flight,_queuedRefresh;
 Timer? retry,noticeRetry;StreamSubscription<List<ConnectivityResult>>? network;String revision='';
 Future<void> init({bool synchronize=true}) async {
  final (bundled,storage)=await (rootBundle.loadString('assets/catalog.json'),SharedPreferences.getInstance()).wait;
  if(_disposed)return;
  catalog=obj(jsonDecode(bundled));
  prefs=storage;
  _hybrid.restore(prefs);
  _guestFavorites=(prefs.getStringList('uma.native.favorites.guest')??[]).where(FavoriteLedger.validId).toSet();lang=prefs.getString('uma.native.lang')??'es';dark=prefs.getBool('uma.native.dark')??false;
  try{final c=obj(jsonDecode(prefs.getString('uma.native.public.v1')??'{}'));lastSync=DateTime.tryParse(txt(c['at']));revision=txt(c['revision']);if(lastSync!=null&&!lastSync!.isAfter(DateTime.now())&&DateTime.now().difference(lastSync!)<const Duration(days:2)){listings=objs(c['items']).map(Listing.new).where((l)=>l.live).toList();}}catch(_){}
  try{final c=obj(jsonDecode(prefs.getString('uma.native.transport.v1')??'{}'));final at=DateTime.tryParse(txt(c['at']));if(at!=null&&!at.isAfter(DateTime.now())&&DateTime.now().difference(at)<const Duration(days:2))transportListings=objs(c['items']).map(Listing.new).where((x)=>x.live&&x.transportService).toList();}catch(_){}
  // Private drafts are never saved in public cache or cleartext preferences.
  // Public browsing does not depend on a keychain read. _loadDraft blocks
  // all edits synchronously until the correct owner's read has completed.
  final privateRead=_loadDraft(_draftScope);
  try{final old=obj(jsonDecode(prefs.getString('uma.native.presentation.v1')??'{}'));final at=DateTime.tryParse(txt(old['at']));if(at!=null&&!at.isAfter(DateTime.now())&&DateTime.now().difference(at)<const Duration(hours:12)){advertising=publicAds(old['ads']);metrics=obj(old['metrics']);}}catch(_){}
  if(_disposed)return;
  ready=true;message=listings.isEmpty?'Sin catálogo local. Conéctate para actualizar.':'Mostrando copia local';notifyListeners();
  if(synchronize&&!_disposed){
   _autoSync=true;unawaited(account.restore());
   unawaited(refresh());
   noticeRetry=Timer.periodic(const Duration(seconds:20),(_){
    if(_foreground&&account.connected&&WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed)unawaited(account.refreshNotices());
   });
   network=Connectivity().onConnectivityChanged.listen(networkChanged171,onError:(_){});
   unawaited(Connectivity().checkConnectivity().then((value){
    if(connection.transport=='unknown')networkChanged171(value);
   }).catchError((Object _){}));
  }
  await privateRead;
 }
 Future<void> refresh({bool force=false,bool automatic=false}){
  if(!_foreground)return Future.value();
  if(_flight!=null){
   if(!force)return _flight!;
   return _queuedRefresh??=_flight!.then((_)=>refresh(force:true)).whenComplete(()=>_queuedRefresh=null);
  }
  retry?.cancel();
  return _flight=_refresh(force:force,automatic:automatic).whenComplete((){_flight=null;_scheduleProbe();});
 }
 Future<void> _refresh({required bool force,required bool automatic})async{
  if(!automatic){loading=true;notifyListeners();}
  final before=online,priorMessage=message;
  final jobs=<Future<void>>[];
  var changed=false;
  final healthDue=force||(!online&&_failures>0)||connection.checked==null||DateTime.now().difference(connection.checked!)>=const Duration(minutes:2);
  final health=healthDue?connection.probe(api):null;
  bool serverAnswered=false;
  try{
   Map<String,String>? marks;
   String? homeMarker;
   try{
    final probe=await api.get(publicRevisionPath);
    marks=publicRevisions(probe);serverAnswered=true;
    final marker=obj(probe['data'])['home'];
    if(marker is String && RegExp(r'^[a-f0-9]{32}$').hasMatch(marker))homeMarker=marker;
   }catch(_){}
   if(!_foreground)return;
   if(marks==null){if(_failures<4)_failures++;}else{_failures=0;}
   if((account.connected||account.webRenewalPending)&&_due('account',null,const Duration(seconds:45),!automatic)){
    _record('account',null,true);jobs.add(account.refresh());
   }
   // Old servers don't advertise the extra section. Only probe it on legacy fallback.
   if(homeMarker!=null||marks==null){
    if(_due('home',homeMarker,const Duration(minutes:10),force)){
     jobs.add(_refreshHome(homeMarker));
    }
   }else if(!identical(home,HybridHome.defaults)){
    _hybrid.clear();_seen.remove('home');_checked.remove('home');changed=true;
    try{await prefs.remove(hybridCacheKey);}catch(_){}
   }
   // Public photos and titles take the first free HTTP slot. Additional
   // feeds can run in parallel, regardless of whether the catalog changed.
   void secondary(){
    final promo=marks?['campaigns'];
    if(_due('campaigns',promo,const Duration(minutes:1),force)){
     jobs.add(refreshGroups().then((_)=>_record('campaigns',promo,_groupsOk)));
    }
    if(_due('presentation',promo,const Duration(minutes:1),force)){
     jobs.add(refreshPresentation().then((_)=>_record('presentation',promo,_presentationOk)));
    }
    final mobility=marks?['transport'];
    if(_due('transport',mobility,const Duration(minutes:2),force)){
     jobs.add(refreshTransport().then((_)=>_record('transport',mobility,transportAvailable)));
    }
    final categoriesMarker=marks?['categories'];
    if(_due('categories',categoriesMarker,const Duration(minutes:10),force)){
     jobs.add(_updateCategories(categoriesMarker));
    }
   }
   // A missed hook is reconciled periodically. The legacy endpoint is
   // queried only on fallback, never alongside a successful fast probe.
   var stamp=marks?['listings'];
   if(stamp==null&&_due('legacy',null,const Duration(seconds:45),force)){
    try{
     final v=await api.get('/wp-json/uma-offline/v1/version');
     final candidate=txt(v['revision']);
     if(RegExp(r'^[a-f0-9]{64}$').hasMatch(candidate))stamp=candidate;
    }catch(_){}
    _record('legacy',null,true);
   }
   if(!_foreground)return;
   final expired=listings.any((entry)=>!entry.live)||transportListings.any((entry)=>!entry.live);
   if(expired){
    listings=listings.where((l)=>l.live).toList();
    transportListings=transportListings.where((l)=>l.live).toList();
    changed=true;
   }
   if(!force&&marks!=null&&stamp!=null&&stamp==revision&&lastSync!=null){
    final age=DateTime.now().difference(lastSync!);
    if (!age.isNegative && age < const Duration(minutes: 10)) {
     secondary();online=true;if(!automatic||!before)message='Catálogo al día';return;
    }
   }
   if(!_due('listings',stamp,marks==null?const Duration(minutes:2):const Duration(minutes:10),force)){
    secondary();
    if(marks==null){
     if(health!=null){await health;}else if(_failures==1){await connection.probe(api);}
     if(connection.issue!='connected')online=false;
    }
    return;
   }
   final primary=api.listings(canContinue:()=>_foreground,firstPage:(preview){
    // Only for a cold start. The revision and the durable snapshot are committed
    // together after the last page has passed pagination and duplicate checks.
    if(!_foreground||_disposed||listings.isNotEmpty||lastSync!=null)return;
    listings=preview;message='Primeros anuncios disponibles · actualizando';notifyListeners();
   });
   secondary();
   final next=await primary;final at=DateTime.now();
   if(!_foreground)return;
   listings=next;lastSync=at;revision=stamp??'';online=true;message='Catálogo actualizado';changed=true;
   _record('listings',stamp,true);
   try{
    final encoded=jsonEncode({'at':at.toIso8601String(),'revision':revision,'items':next.map((l)=>l.raw).toList()});
    if(utf8.encode(encoded).length<=1800000){
     if(!await prefs.setString('uma.native.public.v1',encoded))message='Catálogo actualizado · copia local no disponible';
    }else{await prefs.remove('uma.native.public.v1');}
   }catch(_){message='Catálogo actualizado · copia local no disponible';}
  }catch(error){
   if(!_foreground)return;
   _record('listings',null,false);
   if(health!=null){await health;}else{await connection.probe(api);}
   if(!_foreground)return;
   final issue=classify171(error,internet:connection.internet,
      serverAnswered:serverAnswered||connection.issue=='connected');
   connection.issue=issue;
   online=false;message=listings.isEmpty?'No se pudo actualizar el catálogo.':lastSync==null?'Resultados parciales · reintenta la actualización':'Catálogo guardado · actualización pendiente';
   changed=true;
  }finally{
   if(online){
    if(!before||force)connectivityRevision++;
    connection.issue='connected';
   }
   if(!_disposed&&(changed||before!=online||priorMessage!=message))notifyListeners();
   await Future.wait(jobs);
   await health;
   if(online){connection.issue='connected';connection.internet=true;}
   if(!automatic){loading=false;if(!_disposed)notifyListeners();}
  }
 }
 Future<void> _updateCategories(String? stamp)async{
  try{
   final r=await api.get('/wp-json/uma-flutter/v1/publication/categories');
   final items=objs(r['items']);
   final ids=<String>{};
   if(items.isEmpty||items.length>500||items.length!=(r['items'] as List).length||
     items.any((x)=>!FavoriteLedger.validId(txt(x['id']))||!ids.add(txt(x['id']))||clean(x['name']).isEmpty)){
    throw const FormatException('Invalid categories');
   }
   if(_disposed)return;
   final rows=[for(final x in items){'value':txt(x['id']),'label':clean(x['name'])}];
   catalog={...catalog,'categories':rows};
   _record('categories',stamp,true);notifyListeners();
  }catch(_){_record('categories',stamp,false);}
 }
 Future<void>? _transportFlight;
 Future<void> refreshTransport()=>_transportFlight??=_loadTransport().whenComplete(()=>_transportFlight=null);
 Future<void> _loadTransport()async{
  try{final rows=await api.listings(transport:true,canContinue:()=>_foreground);if(rows.any((x)=>!x.transportService))throw const FormatException('Catálogo de movilidad inválido');
   transportListings=rows;transportAvailable=true;
   final raw=jsonEncode({'at':DateTime.now().toIso8601String(),'items':rows.map((x)=>x.raw).toList()});
   if(utf8.encode(raw).length<=1000000)await prefs.setString('uma.native.transport.v1',raw);else await prefs.remove('uma.native.transport.v1');
  }catch(_){transportAvailable=false;}finally{if(!_disposed)notifyListeners();}
 }
 DateTime? campaignsTime;
 bool _groupsOk=false,_presentationOk=false;
 Future<void> refreshGroups()async{
 _groupsOk=false;
 try{
 final r=await api.get('/wp-json/uma-flutter/v1/campaigns');
 if(_disposed||r['square'] is! List||r['wide'] is! List)return;
 squareAds=umaCampaigns(r['square']);wideAds=umaCampaigns(r['wide']);campaignsTime=DateTime.now();_groupsOk=true;notifyListeners();
 }catch(_){if(!_disposed&&(campaignsTime==null||DateTime.now().difference(campaignsTime!)>const Duration(minutes:5))){squareAds=[];wideAds=[];}}
 }
 Future<void>? _presentation;bool _disposed=false;
 Future<void> refreshPresentation()=>_presentation??=_loadPresentation().whenComplete(()=>_presentation=null);
 Future<void> _loadPresentation()async{
  _presentationOk=false;
  try{
   final data=await Future.wait([api.get('/wp-json/uma/v1/advertising',query:{'lang':lang}),api.get('/wp-json/uma/v1/public-metrics')]);
   advertising=publicAds(obj(data[0]['data'])['items']);metrics=obj(data[1]['values']??obj(data[1]['data'])['values']);
   _presentationOk=true;
   if(ready){await prefs.setString('uma.native.presentation.v1',jsonEncode({'at':DateTime.now().toIso8601String(),'ads':advertising,'metrics':metrics}));}
   if(!_disposed)notifyListeners();
  }catch(_){}
 }
 Future<void> favorite(String id)async {if(!FavoriteLedger.validId(id))return;if(account.connected){await account.changeFavorite(id);return;}if(_guestFavorites.contains(id)){_guestFavorites.remove(id);}else{_guestFavorites.add(id);}notifyListeners();await prefs.setStringList('uma.native.favorites.guest',_guestFavorites.toList());}
 Future<void> language(String v)async{if(!['es','fr','en','pt','zh','ar'].contains(v))return;lang=v;notifyListeners();await prefs.setString('uma.native.lang',v);unawaited(refreshPresentation());}
 Future<void> theme()async{dark=!dark;notifyListeners();await prefs.setBool('uma.native.dark',dark);}
 // Remove a confirmed withdrawal even if the following sync goes offline.
 void withdrawListing175(String id){
  if(_disposed||!listings.any((l)=>l.id==id))return;
  listings=listings.where((l)=>l.id!=id).toList();
  revision='';_checked.remove('listings');
  if(_preferences!=null)unawaited(prefs.remove('uma.native.public.v1').catchError((Object _)=>false));
  notifyListeners();
 }
 Future<void> saveDraft(Obj v)async{
  if(draftUnavailable)throw StateError('Draft not loaded');
  final scope=_draftScope,g=account.sessionRevision;
  final snapshot=Map<String,dynamic>.of(v);
  for(final field in objs(catalog['publicationForm'])){
   if(field['type']=='file')snapshot.remove(txt(field['name']));
  }
  await secure.write(key:'uma.native.private.draft.$scope',value:jsonEncode(snapshot));
  if(_disposed||_draftScope!=scope||g!=account.sessionRevision)throw const ApiFailure(401);
  draft=snapshot;notifyListeners();
 }
 List<Obj> get routes=>objs(catalog['routes']).where((r)=>permittedRoute(txt(r['path']))).toList();
 List<Obj> get categories=>objs(catalog['categories']);
 List<Obj> get campaigns=>objs(catalog['campaigns']);
 List<Obj> get activeAds=>publicAds(advertising);
 List<Listing> related(Listing l)=>related176(l,l.transportService?transportListings:listings);
 String label(String key,String fallback){return txt(obj(obj(catalog['translations'])[lang])[key]).isEmpty?fallback:txt(obj(obj(catalog['translations'])[lang])[key]);}
 @override void dispose(){_disposed=true;_links?.cancel();retry?.cancel();noticeRetry?.cancel();network?.cancel();account.removeListener(_accountChanged);account.dispose();api.client.close();super.dispose();}
}

// The API is authoritative; reject expired, non-HTTPS and non-home-top entries.
List<Obj> publicAds(dynamic value,{DateTime? now}){
 final time=now??DateTime.now();return objs(value).where((a){
  final start=DateTime.tryParse(txt(a['start'])),end=DateTime.tryParse(txt(a['end']));
  return txt(a['position'])=='home_top'&&validSite(txt(a['image']))&&(start==null||!start.isAfter(time))&&(end==null||end.isAfter(time));
 }).take(12).toList();
}
Uri? listingDirections(Listing x){
 final lat=double.tryParse(txt(x.location['latitude'])),lon=double.tryParse(txt(x.location['longitude']));
 final precise=lat!=null&&lon!=null&&lat.isFinite&&lon.isFinite&&lat.abs()<=90&&lon.abs()<=180&&(lat!=0||lon!=0);
 final dest=precise?'$lat,$lon':[clean(x.location['address']),x.city,x.country].where((a)=>a.isNotEmpty).join(', ');
 if(dest.isEmpty)return null;return Uri.https('www.google.com','/maps/dir/',{'api':'1','destination':dest});
}
List<Obj> listingReviews(dynamic value,String id)=>objs(value).where((x)=>txt(x['listing_id'])==id).toList();

List<Obj> umaCampaigns(dynamic source){
 final seen=<String>{};
 return objs(source).where((row){
 final image=txt(row['image']);
 return validSite(image)&&permittedRoute(txt(row['path']))&&seen.add(Uri.parse(image).path);
 }).take(60).toList();
}
