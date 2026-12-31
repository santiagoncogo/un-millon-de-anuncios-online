import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
void main(){
  test('Medir búsqueda local con datos ficticios sin cuentas ni internet',(){
    final rows=List.generate(500,(i)=>Listing({
      'id':i+1,'title':'Toyota Corolla ${i+1}','status':'publish',
      'url':'https://unmillondeanuncios.online/anuncio/${i+1}/',
      'location':{'city':i.isEven?'Malabo':'Bata'},'price':2000000+i,'currency':'XAF',
      'categories':[{'id':22,'name':'Vehículos'}]}));
    const q=Search170(query:'Toyota',city:'Bata',sort:'asc');
    expect(q.results(rows),hasLength(250));
    final times=<int>[];
    for(var i=0;i<15;i++){
      final sw=Stopwatch()..start();
      final result=q.results(rows);sw.stop();times.add(sw.elapsedMicroseconds);
      expect(result,hasLength(250));expect(result.first.id,'2');
    }
    times.sort();
    print('BUSQUEDA_UMA_170 filas=500 ciclos=15 mediana_us=${times[7]} maximo_us=${times.last}');
  });
}
