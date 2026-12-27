import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/model.dart';
void main(){
 test('WordPress home banners only, dates and same origin',(){
  final good={'position':'home_top','image':'https://unmillondeanuncios.online/wp-content/banner.webp','id':1};
  expect(publicAds([good,{...good,'position':'sidebar'},{...good,'image':'https://evil.example/x.png'},{...good,'end':'2020-01-01T00:00:00Z'}],now:DateTime.utc(2026,12,27)).length,1);
 });
 test('maps uses public location without inventing coordinates',(){
  final x=Listing({'location':{'latitude':0,'longitude':0,'city':'Malabo','country':'Guinea Ecuatorial','address':'San Juan'}});
  expect(listingDirections(x)?.queryParameters['destination'],'San Juan, Malabo, Guinea Ecuatorial');
  expect(listingDirections(Listing({})),isNull);
  expect(listingDirections(Listing({'location':{'latitude':3.75,'longitude':8.75}}))?.queryParameters['destination'],'3.75,8.75');
 });
 test('reviews cannot be assigned to another listing',(){
  expect(listingReviews([{'listing_id':2,'rating':5},{'listing_id':1,'rating':3}],'1').single['rating'],3);
 });
}
