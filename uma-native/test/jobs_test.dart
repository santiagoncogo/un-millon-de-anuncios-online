import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uma_native/account.dart';
import 'package:uma_native/main.dart';
import 'package:uma_native/model.dart';

class TalentApi extends PublicApi {
 final List<Uri> requests=[];
 @override Future<Obj> get(String path,{Map<String,String>? query})async{
  requests.add(Uri.https(host,path,query));
  return {'page':1,'more':false,'items':[
   {'id':17,'name':'Perfil de ensayo','profession':'Logística','city':'Bata','bio':'Perfil público','experience':'3 años',
     'email':'private@example.invalid','phone':'000000000'},
  ]};
 }
}
void main() {
  test('HTTP public talent results are decoded from UTF-8',()async{
    final client=MockClient((req)async{
      expect(req.url.path,'$jobsEndpoint/talent');expect(req.headers['authorization'],isNull);
      return http.Response.bytes(utf8.encode(jsonEncode({'items':[{'id':17,'profession':'Logística'}]})),200);
    });
    final reply=await PublicApi(client).get('$jobsEndpoint/talent');
    expect(objs(reply['items']).single['profession'],'Logística');
  });
  test('Employment paths stay native with distinct root and subpages',() {
    expect(isJobRoute('/empleos/'),isFalse); // Main tab, handled by Shell.
    for (final path in ['/empleos/?tipo=oferta-empleos','/buscar-empleo/','/buscar-talento/',
        '/buscar-talento/?usuario=18','/mi-perfil-talento/','/publicar-empleo/']) {
      expect(isJobRoute(path),isTrue,reason:path);
    }
    for (final path in ['//otro.test/empleos/','https://otro.test/buscar-talento/','/wp-admin/','/publicar-empleo/otro/','/../buscar-talento/']) {
      expect(isJobRoute(path),isFalse,reason:path);
    }
  });

  test('Search passes only supported filters and never an identity to profile writes',() {
    final params={'q':' Arquitectura ','profesion':'Arquitectura','ubicacion':'Bata',
        'usuario':'18','tipo':'oferta-empleos','fecha':'24h','company':'x','redirect_to':'https://otro.test','token':'abc'};
    expect(jobFilters(params),{'q':'Arquitectura','ubicacion':'Bata','fecha':'24h','tipo':'oferta-empleos'});
    expect(jobFilters(params,talent:true),{'q':'Arquitectura','profesion':'Arquitectura','ubicacion':'Bata','usuario':'18'});
    expect(jobFilters({'usuario':'-1'},talent:true),isEmpty);
    expect(jobFilters({'tipo':'otro','fecha':'ayer','categoria':'a/b'}),isEmpty);
    expect(allowedPrivate('$jobsEndpoint/profile','GET'),isTrue);
    expect(allowedPrivate('$jobsEndpoint/profile','POST'),isTrue);
    expect(allowedPrivate('$jobsEndpoint/profile/18','POST'),isFalse);
    expect(allowedPrivate('$jobsEndpoint/submit','POST'),isTrue);
    expect(allowedPrivate('$jobsEndpoint/submit','GET'),isFalse);
    expect(allowedPrivate('$jobsEndpoint/talent','POST'),isFalse);
  });

  test('Public API cannot request private profiles or submit offers',() async {
    final calls=<String>[];
    final api=PublicApi(MockClient((req) async {
      calls.add(req.url.path);
      expect(req.headers.containsKey('Authorization'),isFalse);
      return http.Response(jsonEncode({'items':[],'page':1,'more':false}),200);
    }));
    addTearDown(api.client.close);
    await api.get(jobsEndpoint);
    await api.get('$jobsEndpoint/talent');
    await expectLater(api.get('$jobsEndpoint/profile'),throwsStateError);
    await expectLater(api.get('$jobsEndpoint/submit'),throwsStateError);
    expect(calls,[jobsEndpoint,'$jobsEndpoint/talent']);
  });

  test('Cached filters exclude withdrawn jobs and respect the date in Malabo',() {
    final raw=<String,dynamic>{'id':14,'title':'Técnico en redes','url':'$root/anuncio/tecnico/',
      'status':'publish','categories':[{'slug':'oferta-empleos','parent':26}],
      'published_at':'2026-12-26T23:10:00Z','location':{'city':'Malabo'},
      'job':{'company':'Redes','mode':'Híbrida','salary':'1500','currency':'EUR','experience':'2 años','contract_type':'Indefinido'}};
    final now=DateTime.utc(2026,12,27,9);
    final item=Listing(raw);
    expect(matchesCachedJob(item,{'q':'tecnico','modalidad':'hibrida','ubicacion':'malabo','fecha':'today',
      'salario':'1500','tipo':'oferta-empleos','contrato':'indefinido','experiencia':'2 anos'},now:now),isTrue);
    expect(matchesCachedJob(item,{'tipo':'demandas-empleo'},now:now),isFalse);
    expect(matchesCachedJob(item,{'ubicacion':'Bata'},now:now),isFalse);
    expect(matchesCachedJob(Listing({...raw,'status':'pending'}),{}),isFalse);
    expect(matchesCachedJob(Listing({...raw,'categories':[]}),{}),isFalse);
    expect(matchesCachedJob(Listing({...raw,'published_at':'2026-12-26T22:50:00Z'}),{'fecha':'today'},now:now),isFalse);
    expect(jobPrice(item,obj(raw['job'])),'1.500 EUR');
    expect(jobPrice(item,{'salary':'A convenir'}),'A convenir');
  });

  test('Success requires the same operation, a positive ID and a moderated status',() {
    final id=uuid4();
    expect(jobReceipt({'id':9,'status':'pending','uuid':id},id),isTrue);
    expect(jobReceipt({'id':9,'status':'publish','uuid':id},id),isTrue);
    expect(jobReceipt({'id':9,'status':'draft','uuid':id},id),isFalse);
    expect(jobReceipt({'id':0,'status':'pending','uuid':id},id),isFalse);
    expect(jobReceipt({'id':9,'status':'pending','uuid':uuid4()},id),isFalse);
  });

  test('Contact publication requires opt-in. Saving a partial profile is blocked',() {
    expect(jobContactAuthorized({}),isTrue);
    expect(jobContactAuthorized({'email':'example@example.invalid'}),isFalse);
    expect(jobContactAuthorized({'phone':'111111111','contact_authorized':'0'}),isFalse);
    expect(jobContactAuthorized({'phone':'111111111','contact_authorized':'1'}),isTrue);
    final profile={'profession':'Técnica','specialty':'Redes','experience':'','availability':'','mode':'','city':'Bata',
      'bio':'','public':'0','revision':'v1','email':'private@example.invalid','user_id':'other'};
    final safe=jobProfileFields({'profile':profile});
    expect(safe.keys, isNot(contains('email')));
    expect(safe.keys, isNot(contains('user_id')));
    expect(safe['public'],'0');
    expect(()=>jobProfileFields({'profile':{...profile,'revision':''}}),throwsFormatException);
    expect(()=>jobProfileFields({'profile':{...profile,'public':'yes'}}),throwsFormatException);
    expect(()=>jobProfileFields({'profile':{'public':'0','revision':'v1'}}),throwsFormatException);
  });

  testWidgets('Public talent search and professional detail remain inside UMA',(tester) async {
    tester.view.physicalSize=const Size(360,800);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api=TalentApi();
    final requests=api.requests;
    final s=UmaStore(api:api);
    addTearDown(s.dispose);
    String destination='';
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:ListView(children:[
      JobsHub(s:s,talent:true,initial:const {'ubicacion':'Bata'},route:(p)=>destination=p,detail:(_)=>fail('Unexpected ad')),
    ]))));
    for(int frame=0;frame<6;frame++){await tester.pump(const Duration(milliseconds:100));}
    expect(find.byKey(const ValueKey('cover163-header-jobs')),findsOneWidget);
    expect(requests.single.path,'$jobsEndpoint/talent');
    expect(requests.single.queryParameters,{'page':'1','ubicacion':'Bata'});
    expect(find.text('Perfil de ensayo'),findsOneWidget);
    expect(find.textContaining('private@example.invalid'),findsNothing);
    expect(find.textContaining('000000000'),findsNothing);
    final link=find.text('Ver perfil').last;
    await tester.ensureVisible(link);
    for(int frame=0;frame<6;frame++){await tester.pump(const Duration(milliseconds:100));}
    await tester.tap(link);
    expect(destination,'/buscar-talento/?usuario=17');
    expect(tester.takeException(),isNull);
  });
}
