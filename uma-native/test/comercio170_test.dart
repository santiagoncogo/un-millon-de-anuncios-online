import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
void main(){
  test('El módulo mantiene los clasificados y no habilita opciones desconocidas',(){
    final f=UmaComercio170();addTearDown(f.dispose);
    expect(f.compare||f.search,isFalse);
    int calls=0;f.addListener(()=>calls++);
    const ok={'schema':1,'search':true,'compare':false};
    f.apply(ok);f.apply(ok);expect(calls,1);expect(f.search,isTrue);expect(f.compare,isFalse);
    f.apply({...ok,'search':false,'compare':true});expect(f.search,isFalse);expect(f.compare,isTrue);
    for(final value in <dynamic>[null,'',{},false,1,[],{'search':true},{...ok,'compare':1},{...ok,'schema':1.0},{...ok,'schema':2},{...ok,'billing':true},{...ok,'search':'true'}]){
      f.apply(ok);f.apply(value);expect(f.search||f.compare,isFalse);
    }
  });
}
