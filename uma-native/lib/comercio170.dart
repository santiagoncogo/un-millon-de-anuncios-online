part of 'main.dart';

/// Public feature switches from UMA. No personal data, purchases or external URLs.
final comercio170=UmaComercio170();
class UmaComercio170 extends ChangeNotifier{
  bool _search=false,_compare=false;
  bool get search=>_search;
  bool get compare=>_compare;
  bool _busy=false;
  DateTime? _lastRead;
  void apply(dynamic obj){
    final valid=obj is Map&&obj.length==3&&obj['schema'] is int&&obj['schema']==1&&
        obj['search'] is bool&&obj['compare'] is bool;
    final nextSearch=valid&&obj['search']==true;
    final nextCompare=valid&&obj['compare']==true;
    if(nextSearch==_search&&nextCompare==_compare)return;
    _search=nextSearch;_compare=nextCompare;
    notifyListeners();
  }
  Future<void> refresh()async{
    if(_busy||(_lastRead!=null&&DateTime.now().difference(_lastRead!)<const Duration(minutes:5)))return;
    _busy=true;_lastRead=DateTime.now();
    final client=umaHttp.Client();
    try{
      final req=umaHttp.Request('GET',Uri.https(host,'/wp-json/uma-centro/v1/comercio'))
        ..followRedirects=false
        ..headers['Accept']='application/json';
      final rsp=await client.send(req).timeout(const Duration(seconds:6));
      if(rsp.statusCode!=200||rsp.headers['content-type']?.split(';').first.trim()!='application/json'||
         (rsp.contentLength??0)>512){throw const FormatException();}
      final bytes=<int>[];
      await for(final part in rsp.stream.timeout(const Duration(seconds:4))){
        if(bytes.length+part.length>512)throw const FormatException();
        bytes.addAll(part);
      }
      apply(jsonDecode(utf8.decode(bytes)));
    }catch(_){
      // No remote feature may become enabled after a failed read.
      apply(null);
    }finally{_busy=false;client.close();}
  }
}

// Only explicit public product identifiers, never the internal record ID,
// private inventory or similar-looking numbers in the description.
bool validProductCode177(String value) {
  if (!RegExp(r'^(?:\d{8}|\d{12,14})$').hasMatch(value)) return false;
  var sum = 0;
  for (var i=0;i<value.length;i++) {
    sum+=(value.codeUnitAt(value.length-1-i)-48)*(i.isOdd?3:1);
  }
  return sum%10==0 && !RegExp(r'^0+$').hasMatch(value);
}
final _productRef177=RegExp(r'^[A-Z0-9][A-Z0-9_./-]{1,39}$');
Set<String> productCodes177(Listing x) {
  if (!x.live || x.transportService) return {};
  final codes=<String>{};
  for (final source in [x.raw,obj(x.raw['attributes'])]) {
    for(final field in const ['ean','upc','gtin','barcode','sku','reference','referencia']){
      final raw=source[field];
      if(raw is! String && raw is! int)continue;
      final code=txt(raw).toUpperCase();
      final ref=const {'sku','reference','referencia'}.contains(field);
      if(ref ? _productRef177.hasMatch(code) : validProductCode177(code))codes.add(code);
    }
  }
  return codes;
}

final _less177=RegExp(r'(?:^|\s)(?:por\s+)?(menos de|hasta|maximo(?: de)?|mas de|desde|minimo(?: de)?|under|less than|up to|over|from|moins de|jusqu.a|plus de|ate|mais de|اقل من|أقل من|أكثر من)\s+([0-9]{1,3}(?:[., ][0-9]{3}){1,3}|[0-9]{1,12})\s*(?:f\s*cfa|xaf)?$',unicode:true);
final _state177=RegExp(r"(?:^|\s)(usad[oa]s?|segunda mano|de segunda mano|used|occasion|d['’]occasion|seminuev[oa]s?|مستعمل|二手|nuev[oa]s?|new|neuf|neuve|nov[oa]s?|جديد|全新)(?=\s|$)");
String _quality177(String text) {
  final state=_state177.firstMatch(fold(text))?[1]??'';
  if(state.isEmpty)return '';
  return RegExp(r'^(?:nuev|new|neu|nov|جديد|全新)').hasMatch(state)?'new':'used';
}
bool _conditionMatches177(Listing item,String expected){
  if(expected.isEmpty)return true;
  final value=_compareText170(item.raw['condition']??item.raw['condicion']??obj(item.raw['attributes'])['condition']??obj(item.raw['attributes'])['condicion']);
  if(value.isNotEmpty)return _quality177(value.replaceAll('_',' '))==expected;
  // Fallback only to an explicit, unambiguous declaration in the public title.
  final title=fold(item.title).replaceAll(_separators170,' ');
  if(RegExp(r'\b(no|sin|not|como|like|casi|as|quasi|presque)\b').hasMatch(title))return false;
  return _state177.allMatches(title).length==1&&_quality177(title)==expected;
}

/// Interpret only explicit constraints. Unknown currency, malformed groups and
/// unseen locations stay as literal search terms and do not relax the search.
Search170 naturalSearch177(Search170 source,Iterable<Listing> items){
  final original=source.query.trim();
  if(original.isEmpty||original.length>160||source.code.isNotEmpty)return source;
  final ref=RegExp(r'^(?:ref|sku|ean|upc|gtin)\s*[:#]\s*([a-zA-Z0-9_./-]{2,40})$',caseSensitive:false).firstMatch(original);
  if(ref!=null&&_productRef177.hasMatch(ref[1]!.toUpperCase())){
    return source.interpreted177('',code:ref[1]!.toUpperCase());
  }
  final q=fold(original).replaceAll(RegExp(r'\s+'),' ');
  if(!q.contains(' ') && _quality177(q).isEmpty)return source;
  var words=original.replaceAll(RegExp(r'\s+'),' '),city=source.city,condition=source.condition;
  var min=source.min,max=source.max;
  final price=_less177.firstMatch(q);
  if(price!=null){
    final separators=price[2]!.replaceAll(RegExp(r'\d'),'').split('').toSet();
    if(separators.length>1)return source;
    final n=int.tryParse(price[2]!.replaceAll(RegExp(r'\D'),''));
    if(n==null||n<1||n>999999999999)return source;
    final op=price[1]!;
    if(const {'mas de','mais de','plus de','over','أكثر من','desde','minimo','minimo de','from'}.contains(op)){
      final bound=n+(const {'desde','minimo','minimo de','from'}.contains(op)?0:1);
      if(min==null||bound>min)min=bound;
    }else{
      final bound=n-(const {'hasta','maximo','maximo de','up to','ate'}.contains(op)||op.startsWith('jusqu')?0:1);
      if(max==null||bound<max)max=bound;
    }
    if(min!=null&&max!=null&&min>max||min!=null&&min>999999999999)return source;
    words=words.substring(0,price.start).trim();
  }
  final match=RegExp(r'(?:^|\s)(?:en|in|a|em|في)\s+(.+)$').firstMatch(fold(words));
  if(match!=null&&city.isEmpty){
    final where=_norm170(match[1]!);
    final found=maybeFirst(searchCities170(items).where((name)=>_norm170(name)==where));
    if(found!=null){
      city=found;
      words=words.substring(0,match.start).trim();
    }
  }
  final folded=fold(words);
  final marker=_state177.firstMatch(folded);
  if(marker!=null&&condition.isEmpty&&_state177.allMatches(folded).length==1&&
      !RegExp(r'\b(no|como|like|casi|as|quasi|presque)\b').hasMatch(folded)){
    condition=_quality177(folded);
    words=words.replaceRange(marker.start,marker.end,' ').trim().replaceAll(RegExp(r'\s+'),' ');
  }
  if(words==original&&city==source.city&&condition==source.condition&&min==source.min&&max==source.max)return source;
  return source.interpreted177(words,city:city,condition:condition,min:min,max:max);
}
