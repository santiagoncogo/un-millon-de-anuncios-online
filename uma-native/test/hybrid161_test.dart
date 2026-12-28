import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uma_native/model.dart';

Obj payload([Obj overrides=const {}])=>{'success':true,'schema':1,'data':{
 'services':['jobs','transport'],'notice':'Hoy','recent':4,'featured':8,'viewed':5,
 'pages':[{'id':10,'title':'Malabo'}],...overrides}};
class Feed161 extends PublicApi{
 int count=0;
 Obj data=payload();
 final marks={for(final k in ['listings','campaigns','categories','transport','home'])k:List.filled(32,'a').join()};
 @override Future<Obj> get(String path,{Map<String,String>? query}) async{
  if(path==publicRevisionPath)return {'success':true,'data':marks};
  if(path==hybridPath){count++;return data;}
  if(path.endsWith('/campaigns'))return {'square':[],'wide':[]};
  if(path.endsWith('/advertising'))return {'data':{'items':[]}};
  if(path.endsWith('/public-metrics'))return {'values':{}};
  if(path.endsWith('/publication/categories'))return {'items':[{'id':4,'name':'Servicios'}]};
  return {'data':{'items':[],'pagination':{'page':1,'total':0,'has_next':false}}};
 }
}
void main(){
 TestWidgetsFlutterBinding.ensureInitialized();
 test('Only allowlisted visuals and bounded notices can sync',(){
  final a=HybridHome.parse(payload({'accent':'blue','radius':22,'invitations':false,'securityBuild':170}));
  expect(a.accent,'blue');expect(a.invitations,false);expect(a.radius,22);
  expect(HybridHome.parse(a.toJson()).securityBuild,170);
  final b=HybridHome.parse(payload({'accent':'javascript:invalid','radius':999,'securityBuild':'fake'}));
  expect(b.accent,'green');expect(b.securityBuild,0);expect(b.radius,14);
 });
 test('Only bounded public data and numeric page IDs',(){
  expect(HybridHome.parse(payload()).pages.first.id,10);
  for(final patch in <Obj>[{'services':['jobs','jobs']},{'services':['admin']},{'pages':[{'id':1,'title':'A','url':'https://other.test'}]},{'recent':-1},{'notice':'<iframe>'}]){
    expect(()=>HybridHome.parse(payload(patch)),throwsFormatException);
  }
 });
 test('WordPress revision updates home, preserves cache after invalid data, restores on rollback',()async{
  SharedPreferences.setMockInitialValues({});
  final api=Feed161(),s=UmaStore(api:api);
  addTearDown(s.dispose);
  s.prefs=await SharedPreferences.getInstance();
  await s.refresh();await s.refresh(automatic:true);
  expect(api.count,1);expect(s.home.services.first,'jobs');
  api.marks['home']=List.filled(32,'b').join();api.data=payload({'notice':'Nuevo'});
  await s.refresh(automatic:true);expect(s.home.notice,'Nuevo');
  api.data={'schema':2};await s.refresh(force:true);
  expect(s.home.notice,'Nuevo');
  final cache=HybridCache()..restore(s.prefs);
  expect(cache.current.notice,'Nuevo');
  final stale=jsonDecode(s.prefs.getString(hybridCacheKey)!) as Obj;
  stale['at']='2020-01-01T00:00:00Z';
  await s.prefs.setString(hybridCacheKey,jsonEncode(stale));
  cache.restore(s.prefs);expect(cache.current,HybridHome.defaults);
  api.marks.remove('home');await s.refresh(automatic:true);
  expect(s.home,HybridHome.defaults);expect(s.prefs.containsKey(hybridCacheKey),isFalse);
 });
}
