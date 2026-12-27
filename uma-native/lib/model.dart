import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'account.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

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
class Listing {
 final Obj raw;
 Listing(this.raw);
 String get id => txt(raw['id']);
 bool get transportService => raw['transport_service']==true;
 String get title => clean(raw['title']);
 String get description => clean(raw['description']);
 String get excerpt => clean(raw['excerpt']);
 String get url => txt(raw['url']);
 Obj get contact => obj(raw['public_contact']);
 Obj get author => obj(raw['author']);
 Obj get location => obj(raw['location']);
 List<Obj> get categories => objs(raw['categories']);
 List<Obj> get images => objs(raw['images']).where((i)=>imageUrl(i).isNotEmpty).toList();
 String imageUrl(Obj image){for(final candidate in [image['full_url'],image['original_url'],image['full'],obj(obj(image['sizes'])['full'])['url'],image['url']]){final u=txt(candidate);if(validSite(u))return u;}return '';}
 List<Obj> get videos => objs(raw['videos']);
 String get city => clean(location['city']);
 String get country => clean(location['country']);
 String get category => categories.map((c)=>clean(c['name'])).where((s)=>s.isNotEmpty).join(' · ');
 String get price {final n=double.tryParse(txt(raw['price']));return n==null||n<=0?'Consultar precio':'${n.toStringAsFixed(n%1==0?0:2).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_)=>'.')} ${txt(raw['currency']).isEmpty?'XAF':txt(raw['currency'])}';}
 bool get live {final end=DateTime.tryParse(txt(raw['expires_at']));return id.isNotEmpty&&title.isNotEmpty&&txt(raw['status'])=='publish'&&validSite(url)&&(end==null||end.isAfter(DateTime.now().toUtc()));}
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

class PublicApi {
 final http.Client client;
 PublicApi([http.Client? client]):client=client??http.Client();
 Future<Obj> get(String path,{Map<String,String>? query}) async {
  if(!RegExp(r'^/wp-json/uma/v1/(listings(?:/\d+)?|directories|categories|plans|featured|public-metrics|advertising|reviews|comments|reactions/\d+|app/config|transport/live|transport/gps/nearby)$|^/wp-json/uma-flutter/v1/(?:transport/services(?:/\d+)?|transport/options|community|campaigns|jobs(?:/talent)?|publication/categories|page)$|^/wp-json/uma/v2/transport/routes$|^/wp-json/uma-offline/v[12]/(catalog|version|capabilities)$').hasMatch(path))throw StateError('Recurso no permitido');
  final uri=Uri.https(host,path,query);final request=http.Request('GET',uri)..followRedirects=false..headers['Accept']='application/json'..headers['Cache-Control']='no-cache';
  final res=await client.send(request).timeout(const Duration(seconds:15));if(res.statusCode!=200){await res.stream.drain<void>();throw StateError('HTTP ${res.statusCode}');}
  final chunks=<int>[];await for(final c in res.stream.timeout(const Duration(seconds:15))){if(chunks.length+c.length>2500000)throw const FormatException('Respuesta demasiado grande');chunks.addAll(c);}
  final decoded=jsonDecode(utf8.decode(chunks));if(path=='/wp-json/uma/v2/transport/routes'&&decoded is List){if(decoded.any((x)=>x is! Map))throw const FormatException('Rutas no válidas');return {'items':objs(decoded)};}final json=obj(decoded);if(json.isEmpty||json['success']==false)throw const FormatException('Respuesta no válida');return json;
 }
 Future<List<Listing>> listings({bool transport=false}) async {
  var all=<String,Listing>{};int? total;
  for(int page=1;page<=20;page++){
   final envelope=await get(transport?'/wp-json/uma-flutter/v1/transport/services':'/wp-json/uma/v1/listings',query:{'per_page':'24','page':'$page'}); final body=obj(envelope['data']);if(body['items'] is! List)throw const FormatException('Catálogo incompleto');
   final pg=obj(body['pagination']);if(pg['page']!=page||pg['has_next'] is! bool)throw const FormatException('Paginación no válida');
   final t=pg['total'];if(t is! int || t<0 || (total!=null&&total!=t))throw const FormatException('Catálogo cambió durante la consulta');total=t;
   for(final i in objs(body['items'])){final l=Listing(i);if(l.id.isEmpty)throw const FormatException('Sin identificador');if(all.containsKey(l.id))throw const FormatException('Duplicado durante la consulta');all[l.id]=l;}
   if(pg['has_next']==false){if(all.length!=total)throw const FormatException('Catálogo parcial');return all.values.where((l)=>l.live).toList();}
  }
  throw const FormatException('Paginación excedida');
 }
}

class UmaStore extends ChangeNotifier {
 final PublicApi api;
 final AccountSession account;
 UmaStore({PublicApi? api,AccountSession? account}):api=api??PublicApi(),account=account??AccountSession(){this.account.addListener(_accountChanged);}
 String _draftScope='guest';
 void _accountChanged(){final next=account.connected&&account.profile['id']!=null?'user.${account.profile['id']}':'guest';if(next!=_draftScope){_draftScope=next;draft={};unawaited(_loadDraft(next));}notifyListeners();}
 Future<void> _loadDraft(String scope)async{try{String? stored=await secure.read(key:'uma.native.private.draft.$scope');if(stored==null&&scope=='guest'){stored=await secure.read(key:'uma.native.private.draft');if(stored!=null)await secure.write(key:'uma.native.private.draft.guest',value:stored);}final result=obj(jsonDecode(stored??'{}'));if(_draftScope==scope){draft=result;notifyListeners();}}catch(_){}}
 List<Obj> squareAds=[],wideAds=[];Obj catalog={},metrics={};List<Obj> advertising=[];List<Listing> listings=[],transportListings=[];bool transportAvailable=false;
 List<Listing> get allListings=>{for(final l in [...listings,...transportListings])l.id:l}.values.toList();
 Set<String> _guestFavorites={};
 Set<String> get favorites=>account.connected?account.remoteFavorites:_guestFavorites;
 bool background=false;String lang='es';bool dark=false,loading=false,ready=false,online=false;
 DateTime? lastSync;String message='Conectando al catálogo…';Obj draft={};
 late SharedPreferences prefs;
 final secure=const FlutterSecureStorage();
 Future<void>? _flight,_queuedRefresh;
 Timer? retry,noticeRetry;StreamSubscription<List<ConnectivityResult>>? network;String revision='';
 Future<void> init({bool synchronize=true}) async {
  catalog=obj(jsonDecode(await rootBundle.loadString('assets/catalog.json')));
  prefs=await SharedPreferences.getInstance();
  _guestFavorites=(prefs.getStringList('uma.native.favorites.guest')??[]).where(FavoriteLedger.validId).toSet();lang=prefs.getString('uma.native.lang')??'es';dark=prefs.getBool('uma.native.dark')??false;
  try{final c=obj(jsonDecode(prefs.getString('uma.native.public.v1')??'{}'));lastSync=DateTime.tryParse(txt(c['at']));revision=txt(c['revision']);if(lastSync!=null&&DateTime.now().difference(lastSync!)<const Duration(days:2)){listings=objs(c['items']).map(Listing.new).where((l)=>l.live).toList();}}catch(_){}
  try{final c=obj(jsonDecode(prefs.getString('uma.native.transport.v1')??'{}'));final at=DateTime.tryParse(txt(c['at']));if(at!=null&&DateTime.now().difference(at)<const Duration(days:2))transportListings=objs(c['items']).map(Listing.new).where((x)=>x.live&&x.transportService).toList();}catch(_){}
  // Private drafts are never saved in public cache or cleartext preferences.
  await _loadDraft('guest');
  try{final old=obj(jsonDecode(prefs.getString('uma.native.presentation.v1')??'{}'));final at=DateTime.tryParse(txt(old['at']));if(at!=null&&DateTime.now().difference(at)<const Duration(hours:12)){advertising=publicAds(old['ads']);metrics=obj(old['metrics']);}}catch(_){}
  ready=true;message=listings.isEmpty?'Sin catálogo local. Conéctate para actualizar.':'Mostrando copia local';notifyListeners();
  if(synchronize){unawaited(account.restore());unawaited(refresh());retry=Timer.periodic(const Duration(seconds:45),(_){if(background)return;unawaited(refresh());});noticeRetry=Timer.periodic(const Duration(seconds:20),(_){if(background)return;if(account.connected)unawaited(account.refreshNotices());});network=Connectivity().onConnectivityChanged.listen((results){if(results.any((r)=>r!=ConnectivityResult.none)){unawaited(refresh(force:true));if(account.connected){unawaited(account.refreshNotices(afterCurrent:true));unawaited(account.refresh());}}else if(!_disposed){online=false;message='Sin conexión · copia local';notifyListeners();}},onError:(_){ });}
 }
 Future<void> refresh({bool force=false}) {if(_disposed)return Future.value();if(_flight!=null){if(!force)return _flight!;return _queuedRefresh??=_flight!.then((_)=>refresh(force:true)).whenComplete(()=>_queuedRefresh=null);}return _flight=_refresh(force:force).whenComplete((){_flight=null;});}
 Future<void> _refresh({required bool force}) async {
  if(account.connected||account.webRenewalPending)unawaited(account.refresh());
  final presentation=refreshPresentation();final groups=refreshGroups();
  final transport=refreshTransport();
  loading=true;notifyListeners();
  try{
   String serverRevision='';
   try{final v=await api.get('/wp-json/uma-offline/v1/version');final candidate=txt(v['revision']);if(RegExp(r'^[0-9a-f]{64}$').hasMatch(candidate))serverRevision=candidate;}catch(_){}
   if(!force&&serverRevision.isNotEmpty&&serverRevision==revision&&lastSync!=null&&DateTime.now().difference(lastSync!)<const Duration(minutes:2)){listings=listings.where((l)=>l.live).toList();online=true;message='Catálogo al día';return;}
   final next=await api.listings();final at=DateTime.now();
   final encoded=jsonEncode({'at':at.toIso8601String(),'revision':serverRevision,'items':next.map((l)=>l.raw).toList()});
   if(utf8.encode(encoded).length<=1800000){final saved=await prefs.setString('uma.native.public.v1',encoded);if(!saved)message='Catálogo actualizado · copia local no disponible';}
   else {await prefs.remove('uma.native.public.v1');}
   listings=next;lastSync=at;revision=serverRevision;online=true;message='Catálogo actualizado';
  }catch(_){online=false;message=listings.isEmpty?'No se pudo conectar. Reintentar.':'Sin conexión al catálogo · datos guardados';}
  finally{if(!_disposed)notifyListeners();await Future.wait([presentation,transport,groups]);loading=false;if(!_disposed)notifyListeners();}
 }
 Future<void>? _transportFlight;
 Future<void> refreshTransport()=>_transportFlight??=_loadTransport().whenComplete(()=>_transportFlight=null);
 Future<void> _loadTransport()async{
  try{final rows=await api.listings(transport:true);if(rows.any((x)=>!x.transportService))throw const FormatException('Catálogo de movilidad inválido');
   transportListings=rows;transportAvailable=true;
   final raw=jsonEncode({'at':DateTime.now().toIso8601String(),'items':rows.map((x)=>x.raw).toList()});
   if(utf8.encode(raw).length<=1000000)await prefs.setString('uma.native.transport.v1',raw);else await prefs.remove('uma.native.transport.v1');
  }catch(_){transportAvailable=false;}finally{if(!_disposed)notifyListeners();}
 }
 DateTime? campaignsTime;
 Future<void> refreshGroups()async{
 try{
 final r=await api.get('/wp-json/uma-flutter/v1/campaigns');
 if(_disposed||r['square'] is! List||r['wide'] is! List)return;
 squareAds=umaCampaigns(r['square']);wideAds=umaCampaigns(r['wide']);campaignsTime=DateTime.now();notifyListeners();
 }catch(_){if(!_disposed&&(campaignsTime==null||DateTime.now().difference(campaignsTime!)>const Duration(minutes:5))){squareAds=[];wideAds=[];}}
 }
 Future<void>? _presentation;bool _disposed=false;
 Future<void> refreshPresentation()=>_presentation??=_loadPresentation().whenComplete(()=>_presentation=null);
 Future<void> _loadPresentation()async{
  try{
   final data=await Future.wait([api.get('/wp-json/uma/v1/advertising',query:{'lang':lang}),api.get('/wp-json/uma/v1/public-metrics')]);
   advertising=publicAds(obj(data[0]['data'])['items']);metrics=obj(data[1]['values']??obj(data[1]['data'])['values']);
   if(ready){await prefs.setString('uma.native.presentation.v1',jsonEncode({'at':DateTime.now().toIso8601String(),'ads':advertising,'metrics':metrics}));}
   if(!_disposed)notifyListeners();
  }catch(_){}
 }
 Future<void> favorite(String id)async {if(!FavoriteLedger.validId(id))return;if(account.connected){await account.changeFavorite(id);return;}if(_guestFavorites.contains(id)){_guestFavorites.remove(id);}else{_guestFavorites.add(id);}notifyListeners();await prefs.setStringList('uma.native.favorites.guest',_guestFavorites.toList());}
 Future<void> language(String v)async{if(!['es','fr','en','pt','zh','ar'].contains(v))return;lang=v;notifyListeners();await prefs.setString('uma.native.lang',v);unawaited(refreshPresentation());}
 Future<void> theme()async{dark=!dark;notifyListeners();await prefs.setBool('uma.native.dark',dark);}
 Future<void> saveDraft(Obj v)async{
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
 List<Listing> related(Listing l){final ids=l.categories.map((a)=>txt(a['id'])).toSet();return (l.transportService?transportListings:listings).where((a)=>a.id!=l.id&&a.live&&a.categories.any((c)=>ids.contains(txt(c['id'])))).take(8).toList();}
 String label(String key,String fallback){return txt(obj(obj(catalog['translations'])[lang])[key]).isEmpty?fallback:txt(obj(obj(catalog['translations'])[lang])[key]);}
 @override void dispose(){_disposed=true;retry?.cancel();noticeRetry?.cancel();network?.cancel();account.removeListener(_accountChanged);account.dispose();api.client.close();super.dispose();}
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
