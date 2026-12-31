import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

Listing entry(int id, {List<int> category = const [12], Obj overrides = const {}}) =>
    Listing({
      'id': id, 'title': 'Ficha $id', 'status': 'publish',
      'url': 'https://unmillondeanuncios.online/anuncios/$id/',
      'categories': [for (final v in category) {'id':v, 'name':'Categoría $v'}],
      ...overrides,
    });

void main(){
  test('Se exige una categoría común a todos y un máximo de cuatro',(){
    expect(comparable170([entry(1),entry(2)]), isTrue);
    expect(comparable170([entry(1),entry(1)]), isFalse);
    expect(comparable170([entry(1),entry(2,category:[13])]), isFalse);
    expect(comparable170([entry(1,category:[1,2]),entry(2,category:[2,3]),entry(3,category:[1,3])]), isFalse);
    expect(comparable170([for(var i=1;i<=4;i++) entry(i)]), isTrue);
    expect(comparable170([for(var i=1;i<=5;i++) entry(i)]), isFalse);
    expect(comparable170([entry(2,category:[])]), isFalse);
    expect(comparable170([entry(1, overrides:{'subcategory_id':1}),entry(2, overrides:{'subcategory_id':2})]), isFalse);
  });
  test('No incluir transporte, registros no publicados o caducados',(){
    for(final v in <Obj>[
      {'status':'private'}, {'status':'draft'}, {'status':'pending'},
      {'url':'https://example.invalid/'}, {'transport_service':true},
      {'expires_at':'2020-01-01T00:00:00Z'}, {'id':'-1'},
    ]){
      expect(comparable170([entry(1, overrides:v)]), isFalse);
    }
  });
  test('Solo referencias disponibles en el catálogo vigente',(){
    final catalog={'1':entry(1),'2':entry(2),'3':entry(3,category:[7])};
    final result=resolveCompare170(['4','2','3','1'],catalog);
    expect(result.map((v)=>v.id).toList(),['2','1']);
    expect(compareScope170(true,1), isNot(compareScope170(true,2)));
    expect(compareScope170(false,1), isNot(compareScope170(true,1)));
    expect(compareScope170(true,''),isNull);
  });
  test('No se reutilizan contactos ni direcciones privadas',(){
    final fields=compareFields170(entry(1, overrides:{
      'location':{'city':'Oculta','address':'Privada','visible':false},
      'author':{'name':'Vendedor público','email':'interno'},
      'public_contact':{'phone':'123'},'attributes':{'ram':'8 GB'},
      'condition':'<b>Nuevo</b>',
    }));
    expect(fields['Ubicación'],'');
    expect(fields['Vendedor'],'Vendedor público');
    expect(fields['Estado'],'Nuevo');
    expect(fields['Memoria RAM'],'8 GB');
    expect(fields['Precio'],'');
    expect(fields.values.join(), isNot(contains('interno')));
    expect(fields.values.join(), isNot(contains('123')));
    expect(differs170(['','Nuevo','nuevo']),isFalse);
    expect(differs170(['Usado','Nuevo']),isTrue);
  });
}
