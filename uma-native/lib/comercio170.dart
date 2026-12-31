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
