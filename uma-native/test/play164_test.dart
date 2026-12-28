import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart';
void main(){
 test('mobile web stays on the UMA origin and sends only a supported language',(){
   for(final lang in ['es','fr','en','pt','zh','ar']){
     expect(mobileUri164(lang).toString(),'https://unmillondeanuncios.online/?mv_lang=$lang');
   }
   final u=mobileUri164('es&redirect=https://example.org/');
   expect(u.host,'unmillondeanuncios.online');
   expect(u.queryParameters,isEmpty);
 });
 test('release notices have a fixed destination, independent of payload links',(){
   for(final context in ['uma_play_alpha','uma_play_production']){
     expect(noticeTarget157({'context':context,'href':'https://example.org','post_id':'15','listing':true},[]),'/aplicacion/');
   }
 });
}
