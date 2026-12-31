import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

Listing item(int id,String title,{String city='Malabo',int? price,
    String code='XAF',String status='publish',String? expires})=>Listing({
  'id':id,'title':title,'status':status,'url':'https://unmillondeanuncios.online/anuncio/$id/',
  'location':{'city':city},'price':price,'currency':code,'expires_at':expires,
  'categories':[{'id':22,'name':'Vehículos'}], 'created_at':'2026-01-0${id}T10:00:00Z',
});
void main(){
  final rows=[item(1,'Toyota Corolla',price:4000000),item(2,'Toyota RAV4',city:'Bata',price:2000000),
    item(3,'Frigorífico',price:500000),item(4,'Toyota Hilux'),
    item(5,'Toyota Yaris',price:4000,code:'EUR'),item(6,'Toyota Camry',status:'pending'),
    item(7,'Toyota Land Cruiser',expires:'2001-01-01')];
  List<String> ids(Search170 query)=>query.results(rows).map((x)=>x.id).toList();
  test('Catalog search tolerates spelling, accents, aliases and case',(){
    for(final q in ['FRIGORIFICO','neveras','refrigerador','frigorifcio']){
      expect(ids(Search170(query:q)),['3']);
    }
    expect(ids(const Search170(query:'toytoa malabo')),['1','4','5']);
    expect(ids(const Search170(query:'toyota RAV9')),isEmpty);
    expect(ids(const Search170(query:'toyota',category:'99')),isEmpty);
  });
  test('Only real public terms are suggested, with no retired or unpublished listings',(){
    expect(suggestions170(rows,'toyo'),['Toyota Corolla','Toyota RAV4','Toyota Hilux','Toyota Yaris']);
    expect(suggestions170(rows,'vehic'),contains('Vehículos'));
    expect(suggestions170(rows,'mala'),contains('Malabo'));
    expect(suggestions170(rows,'camry'),isEmpty);
    expect(suggestions170(rows,'cruiser'),isEmpty);
  });
  test('Private locations cannot be suggested, matched, filtered or shown on cards',(){
    const location={'city':'Evinayong','region':'Centro Sur','province':'Djibloho','country':'Guinea Ecuatorial'};
    for(final flag in ['show_location','public','visible']){
      for(final value in [false,0,'0','false']){
        final ad=Listing({...rows.first.raw,if(flag=='show_location')flag:value,
          'location':{...location,if(flag!='show_location')flag:value}});
        for(final place in location.values){
          expect(suggestions170([ad],place),isEmpty);
          expect(Search170(query:place).results([ad]),isEmpty);
        }
        expect(searchCities170([ad]),isEmpty);
        expect(const Search170(city:'Evinayong').results([ad]),isEmpty);
        final card=const Search170(query:'Toyota').results([ad]).single;
        expect(card.city,isEmpty);
        expect(card.country,isEmpty);
        expect(card.location.containsKey('province'),isFalse);
        expect(card.location.containsKey('region'),isFalse);
        expect(ad.city,isEmpty);
        expect(ad.raw['location']['city'],'Evinayong');
        expect(ad.matches('Evinayong',''),isFalse);
      }
    }
    final public=Listing({...rows.first.raw,'show_location':1,
      'location':{...location,'public':'1','visible':true}});
    expect(searchCities170([public]),['Evinayong']);
    expect(suggestions170([public],'djib'),contains('Djibloho'));
    expect(const Search170(query:'Centro Sur',city:'Evinayong').results([public]),[public]);
  });
  test('Price boundaries in XAF exclude other currencies and unknown amounts',(){
    expect(ids(const Search170(query:'Toyota',city:'malabo',max:4000000)),['1']);
    expect(ids(const Search170(min:500000,max:2000000,sort:'asc')),['3','2']);
    expect(ids(const Search170(sort:'desc')),['1','2','3','4','5']);
    expect(ids(const Search170(sort:'recent')),['5','4','3','2','1']);
    expect(const Search170().results([...rows,...rows]),hasLength(5));
  });
  test('Local search records preserve all filters and reject invalid data',(){
    const query=Search170(query:'Toyota',category:'22',city:'Malabo',min:100,max:5000000,sort:'asc');
    expect(Search170.parse(query.data)?.data,query.data);
    expect(Search170.parse({...query.data,'max':10}),isNull);
    expect(Search170.parse({...query.data,'sort':'paid'}),isNull);
    expect(Search170.parse({...query.data,'city':1}),isNull);
  });
}
