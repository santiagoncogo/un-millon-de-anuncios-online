import 'package:country_flags/country_flags.dart' as flags163;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

const Obj sample={
 'success':true,'data':{
  'total':50,'last24':7,'unknown':10,'unknown24':2,
  'sessions':19,'sessions24':4,'devices24':{'mobile':4,'desktop':2,'tablet':1},
  'countries':[
   {'code':'GQ','lat':1.5,'lon':10.2,'name':'Guinea Ecuatorial','total':23,'last24':1,'sessions':12,'sessions24':1},
   {'code':'ES','lat':40.4,'lon':-3.7,'name':'España','total':15,'last24':4,'sessions':7,'sessions24':3},
   {'code':'FR','lat':46.5,'lon':2.3,'name':'Francia','total':2,'last24':0,'sessions':1,'sessions24':0},
  ]
 }
};
class _Stats extends PublicApi {
 int calls=0;
 bool fail=false;
 @override Future<Obj> get(String path,{Map<String,String>? query})async{
  if(path!='/wp-json/uma/v1/visits'||query?['lang']!='es')throw StateError('Wrong endpoint');
  calls++;
  if(fail)throw StateError('Unavailable');
  return sample;
 }
}
void main(){
 test('Country ranking, hidden unknowns, sessions and period do not duplicate counts',(){
   final report=VisitReport160.parse(sample);
   expect(report.sessions,19);
   expect(report.unknown24,2);
   expect(report.ranked(true,'').map((r)=>r.code),['ES','GQ']);
   expect(report.ranked(false,'').map((r)=>r.code),['GQ','ES','FR']);
   expect(report.ranked(false,'espana').single.code,'ES');
   expect(report.ranked(false,'gq').single.code,'GQ');
   expect(report.ranked(true,'Francia'),isEmpty);
   expect(()=>VisitReport160.parse({'success':false}),throwsFormatException);
   expect(()=>VisitReport160.parse({'success':true,'data':{'total':-1,'last24':0,'countries':[]}}),throwsFormatException);
   expect(()=>VisitReport160.parse({'success':true,'data':{'total':2,'last24':1,'countries':[{},{}]}}),throwsFormatException);
 });
 for(final width in [320.0,1280.0]){
   testWidgets('Country and period selections are local at $width',(t)async{
     t.view.devicePixelRatio=1;
     t.view.physicalSize=Size(width,1600);
     addTearDown(t.view.resetPhysicalSize);
     addTearDown(t.view.resetDevicePixelRatio);
     final api=_Stats();
     addTearDown(api.client.close);
     Future<void> show(bool online)async{
       await t.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(
         child:CountryVisits160(api:api,lang:'es',online:online)))));
       await t.pumpAndSettle();
     }
     await show(false);
     expect(api.calls,0);
     await show(true);
     expect(find.text('España'),findsOneWidget);
     expect(find.text('Francia'),findsNothing);
     await t.tap(find.byKey(const ValueKey('visits-period-false')));
     await t.pumpAndSettle();
     expect(find.text('Francia'),findsOneWidget);
     final flag=find.byType(flags163.CountryFlag);
     expect(flag,findsNWidgets(6));
     final pin=find.byKey(const ValueKey('visits-pin-GQ'));
     expect(find.descendant(of:pin,matching:flag),findsOneWidget);
     expect(t.getRect(find.byKey(const ValueKey('visits-pin-ES'))).overlaps(
        t.getRect(find.byKey(const ValueKey('visits-pin-FR')))),isFalse);
     await t.tap(pin);
     await t.pumpAndSettle();
     expect(find.descendant(of:find.byKey(const ValueKey('visits-selected-flag')),matching:flag),findsOneWidget);
     expect(flag,findsNWidgets(3));
     expect(find.byKey(const ValueKey('visits-row-GQ')),findsOneWidget);
     expect(find.byKey(const ValueKey('visits-pin-FR')),findsNothing);
     await t.tap(find.text('Todos los países'));
     await t.pumpAndSettle();
     await t.tap(find.byKey(const ValueKey('visits-row-FR')));
     await t.pumpAndSettle();
     expect(find.text('Todos los países'),findsOneWidget);
     expect(find.descendant(of:find.byKey(const ValueKey('visits-row-FR')),matching:flag),findsOneWidget);
     expect(find.text('España'),findsNothing);
     await t.tap(find.text('Todos los países'));
     await t.pumpAndSettle();
     await t.enterText(find.byKey(const ValueKey('visits-search')),'espana');
     await t.pumpAndSettle();
     expect(find.text('España'),findsOneWidget);
     expect(find.text('Francia'),findsNothing);
     expect(api.calls,1);
     await show(false);
     expect(find.text('España'),findsOneWidget);
     api.fail=true;
     await show(true);
     expect(api.calls,2);
     expect(find.text('España'),findsOneWidget);
     expect(find.text('No se pudieron actualizar las visitas.'),findsOneWidget);
     expect(t.takeException(),isNull);
   });
 }
}
