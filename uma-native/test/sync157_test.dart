import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uma_native/model.dart';

class _Feed extends PublicApi {
 final requests=<String>[];
 final marks={for(final k in ['listings','campaigns','categories','transport'])k:List.filled(32,'a').join()};
 bool broken=false;
 @override Future<Obj> get(String path,{Map<String,String>? query})async{
  requests.add(path);
  if(path==publicRevisionPath)return {'success':true,'data':marks};
  if(path.endsWith('/campaigns'))return {'square':[],'wide':[]};
  if(path.endsWith('/advertising'))return {'data':{'items':[]}};
  if(path.endsWith('/public-metrics'))return {'values':{}};
  if(path.endsWith('/publication/categories'))return {'items':[{'id':4,'name':'Servicios'}]};
  if(path.endsWith('/listings')||path.endsWith('/services')){
   if(broken)throw const FormatException('Partial catalog');
   return {'data':{'items':[],'pagination':{'page':1,'total':0,'has_next':false}}};
  }
  throw StateError('Unexpected request');
 }
}

void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('Revision probe caps backoff and rejects invalid or partial responses',(){
  expect([for(var i=0;i<7;i++)publicSyncInterval(i).inSeconds],[4,8,16,32,60,60,60]);
  expect(()=>publicRevisions({'success':true,'data':{'listings':'bad'}}),throwsFormatException);
 });
 test('One probe when unchanged, only changed section fetched, no public polling while hidden',()async{
  SharedPreferences.setMockInitialValues({});
  final api=_Feed();
  final store=UmaStore(api:api);
  addTearDown(store.dispose);
  store.prefs=await SharedPreferences.getInstance();
  await store.refresh();
  expect(store.online,isTrue);
  final firstPage=api.requests.indexOf('/wp-json/uma/v1/listings');
  expect(firstPage,greaterThanOrEqualTo(0));
  expect(firstPage,lessThan(api.requests.indexOf('/wp-json/uma-flutter/v1/transport/services')));
  expect(firstPage,lessThan(api.requests.indexOf('/wp-json/uma/v1/advertising')));
  expect(store.categories.single['label'],'Servicios');
  api.requests.clear();
  await Future.wait([store.refresh(automatic:true),store.refresh(automatic:true)]);
  expect(api.requests,[publicRevisionPath]);
  api.requests.clear();
  api.marks['transport']=List.filled(32,'b').join();
  await store.refresh(automatic:true);
  expect(api.requests,[publicRevisionPath,'/wp-json/uma-flutter/v1/transport/services']);
  api.requests.clear();
  store.background=true;
  await store.refresh(automatic:true);
  expect(api.requests,isEmpty);
  store.background=false;
  final previous=store.revision;
  api.marks['listings']=List.filled(32,'c').join();
  api.broken=true;
  await store.refresh(automatic:true);
  expect(store.revision,previous);
  expect(store.online,isFalse);
  api.broken=false;
  await store.refresh(force:true);
  expect(store.revision,api.marks['listings']);
  expect(store.online,isTrue);
 });
}
