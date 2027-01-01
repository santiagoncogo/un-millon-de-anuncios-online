import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'model_test.dart' show FakeApi, page, row;

Listing ad(int id, [Obj more = const {}]) => Listing({
  ...row(id), 'location':{'city':'Malabo','province':'Bioko Norte'},
  'categories':[{'id':1,'name':'Vehículos'}], 'brand':'Toyota',
  'attributes':{'model':'Yaris','vehicle_year':2021,'bedrooms':5}, ...more,
});
void main(){
  test('El primer lote se entrega antes de la segunda petición y solo con anuncios públicos',()async{
    final api=FakeApi([page(1,4,true,[row(1),row(2,status:'pending'),row(3,expiry:'2001-01-01')]),page(2,4,false,[row(4)])]);
    var preview=<Listing>[];
    final full=await api.listings(firstPage:(values)=>preview=values);
    expect(preview.map((x)=>x.id),['1']);
    expect(full.map((x)=>x.id),['1','4']);
    api.client.close();
  });
  test('La previsualización no autoriza una réplica parcial, un duplicado ni otra página en pausa',()async{
    final api=FakeApi([page(1,2,true,[row(1)]),page(2,2,false,[row(1)])]);
    var active=true;
    await expectLater(api.listings(canContinue:()=>active,firstPage:(_)=>active=false),throwsStateError);
    await expectLater(api.listings(firstPage:(_){ }),throwsFormatException);
    final invalid=FakeApi([page(1,1,true,[row(1)])]);
    await expectLater(invalid.listings(firstPage:(_)=>fail('Inválido')),throwsFormatException);
    api.client.close();invalid.client.close();
  });
  test('El filtro de vehículo conserva marca, año y modelo sin habitaciones ni datos privados',(){
    final data=[ad(1),ad(2,{'show_location':false,'brand':'Honda'}),ad(3,{'brand':'Tesla','suspended':true})];
    final choices=filterOptions176(data,'1');
    expect(choices['Marca'],['Honda','Toyota']);expect(choices['Año'],['2021']);
    expect(choices['Modelo'],['Yaris']);expect(choices.containsKey('Habitaciones'),isFalse);
    expect(choices['Provincia'],['Bioko Norte']);expect(filterOptions176(data,''),isEmpty);
    const q=Search170(category:'1',facets:{'Provincia':'Bioko Norte','Modelo':'Yaris'});
    expect(Search170.parse(q.data)!.results(data).single.id,'1');
    for(final value in [{'DNI':'no'}, {'Modelo':'<x>'}, {'Año':3},[10]]){
      expect(Search170.parse({...q.data,'facets':value}),isNull);
    }
  });
  test('Un inmueble solo ofrece sus atributos publicados y admite sinónimos',(){
    final x=ad(1,{'categories':[{'name':'Inmuebles','id':2}],'title':'Apartamento amueblado','property_type':'Estudio'});
    final choices=filterOptions176([x],'2');
    expect(choices['Habitaciones'],['5']);expect(choices['Tipo de inmueble'],['Estudio']);
    expect(choices.containsKey('Marca'),isFalse);
    expect(const Search170(query:'pisos').results([x]),hasLength(1));
  });
  test('Recomendaciones sin duplicados, agotados, vencidos ni ventajas por ubicaciones ocultas',(){
    final list=[ad(1),ad(2,{'available':false}),ad(3,{'location':{'city':'Bata'},'price':40}),ad(4,{'show_location':false}),ad(5),ad(5),ad(6,{'availability':'sold'}),ad(7,{'expired':true})];
    expect(related176(list.first,list).map((x)=>x.id),['5','4','3']);
    expect(related176(list.last,list),isEmpty);
  });
}
