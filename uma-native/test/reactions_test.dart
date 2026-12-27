import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uma_native/main.dart';
import 'package:uma_native/account.dart';
import 'package:uma_native/model.dart';

class InteractionApi extends AccountApi {
  InteractionApi(this.reply);
  final Obj Function(String method,String path,Obj body,String? token) reply;
  @override Future<Json> send(String method,String path,{String? token,Json? body,Map<String,String>? query,Map<String,List<MediaAttachment>>? files,String? wpNonce})async=>reply(method,path,body!,token);
}
void main(){
  const path='/wp-json/uma-flutter/v1/listings/42/reactions';
  const counts={'love':3,'up':1,'like':0,'down':0,'dislike':0};
  final snapshot=<String,dynamic>{'listing_id':42,'counts':counts,'active':'','comments':[],'reviews':[],'status':'read'};
  test('Only allow the dedicated POST on a numeric listing',(){
    expect(allowedPrivate(path,'POST'),isTrue);
    expect(allowedPrivate(path,'GET'),isFalse);
    for(final id in ['0','-2','../42','42?','42/1']){
      expect(allowedPrivate(path.replaceFirst('42',id),'POST'),isFalse);
    }
  });
  test('Validate receipts and never mix interactions between listings',(){
    expect(checkedListingInteraction(snapshot,'42'),snapshot);
    for(final bad in [
      {...snapshot,'listing_id':23},{...snapshot,'active':'unknown'},
      {...snapshot,'counts':{'up':1}},{...snapshot,'counts':{...counts,'up':-1}},
      {...snapshot,'reviews':[{'listing_id':12}]},{...snapshot,'comments':[{'listing_id':32}]},
    ]){
      expect(()=>checkedListingInteraction(bad,'42'),throwsFormatException);
    }
    final saved={...snapshot,'status':'saved','active':'love'};
    expect(checkedListingInteraction(saved,'42',action:'react',selected:'love'),saved);
    expect(()=>checkedListingInteraction(saved,'42',action:'react',selected:'up'),throwsFormatException);
    expect(()=>checkedListingInteraction(snapshot,'42',action:'review'),throwsFormatException);
  });
  test('HTTP interaction sends a guest receipt without a bearer token',()async{
   final client=MockClient((req)async{
    expect(req.url.path,path);expect(req.method,'POST');expect(req.headers['authorization'],isNull);
    expect(jsonDecode(req.body)['action'],'read');
    return http.Response(jsonEncode(snapshot),200);
   });
   final actual=await AccountApi(client).send('POST',path,body:{'action':'read'});
   expect(checkedListingInteraction(actual,'42'),snapshot);
  });
  testWidgets('Guest reactions update on confirmed server totals and repeated taps do not add votes',(tester)async{
    SharedPreferences.setMockInitialValues({});
    String? guest;
    final calls=<String>[];
    final api=InteractionApi((method,endpoint,body,token){
      expect(endpoint,path);expect(method,'POST');expect(token,isNull);
      calls.add(body['action'] as String);
      if(body['action']=='read')return snapshot;
      expect(body['reaction'],'love');expect(body['guest'],isA<String>());
      guest??=body['guest'] as String;
      expect(body['guest'],guest);
      final active=body['expected']=='love';
      return {...snapshot,'counts':{...counts,'love':4},'active':'love','status':active?'unchanged':'saved'};
    });
    final store=UmaStore(account:AccountSession(api:api))..prefs=await SharedPreferences.getInstance();
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:ListingReactions(s:store,listingId:'42',refresh:1)))));
    for(int frame=0;frame<6;frame++){await tester.pump(const Duration(milliseconds:100));}
    expect(find.text('❤️ Amor 3'),findsOneWidget);
    for(var i=0;i<2;i++){
      await tester.tap(find.byKey(const ValueKey('reaction-love')));
      for(int frame=0;frame<6;frame++){await tester.pump(const Duration(milliseconds:100));}
      expect(find.text('❤️ Amor 4'),findsOneWidget);
    }
    expect(calls,['read','react','react']);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });
}
