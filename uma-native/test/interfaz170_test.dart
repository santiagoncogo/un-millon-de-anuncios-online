import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

Listing fixture170(int id, int cat) => Listing({
  'id':id,'title':'Artículo $id','status':'publish',
  'url':'https://unmillondeanuncios.online/anuncio/$id/',
  'categories':[{'id':cat,'name':'Grupo $cat'}],
  'price':id*100000,'currency':'XAF',
});

void main(){
  const flags={'schema':1,'search':true,'compare':true};
  setUp((){comercio170.apply(flags);SharedPreferences.setMockInitialValues({});});
  tearDown((){comercio170.apply(null);});
  testWidgets('Comparar en móvil, guardar, borrar y desactivar en la ficha abierta',(t)async{
    await t.binding.setSurfaceSize(const Size(360,860));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    final s=UmaStore()..listings=[fixture170(1,10),fixture170(2,10),fixture170(3,20)];
    s.prefs=await SharedPreferences.getInstance();
    await t.pumpWidget(MaterialApp(home:Compare170Page(store:s,item:s.listings.first)));
    await t.pumpAndSettle();
    expect(find.text('Artículo 3'),findsNothing);
    expect(find.text('Artículo 2'),findsOneWidget);
    await t.ensureVisible(find.text('Artículo 2'));
    await t.tap(find.text('Artículo 2'));await t.pumpAndSettle();
    expect(find.byType(Table),findsOneWidget);
    final save=find.text('Guardar comparación');
    await t.ensureVisible(save);await t.tap(save);await t.pumpAndSettle();
    final key=compareScope170(false,null)!;
    expect(s.prefs.getStringList(key),['1','2']);
    final remove=find.text('Borrar guardada');
    await t.ensureVisible(remove);await t.tap(remove);await t.pumpAndSettle();
    expect(s.prefs.containsKey(key),isFalse);
    comercio170.apply({...flags,'compare':false});
    await t.pumpAndSettle();expect(find.byType(Table),findsNothing);
    expect(find.text('Comparación no disponible.'),findsOneWidget);
    expect(t.takeException(),isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Filtro de búsqueda comprueba los importes y permite volver sin perderlos',(t)async{
    await t.binding.setSurfaceSize(const Size(390,844));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    final s=UmaStore();
    s.prefs=await SharedPreferences.getInstance();
    await t.pumpWidget(MaterialApp(home:Scaffold(body:SingleChildScrollView(child:
        Categories(s:s,filter:'',search:'Toyota',onFilter:(_){},onClear:(){},detail:(_){})))));
    await t.tap(find.byIcon(Icons.tune));await t.pumpAndSettle();
    final inputs=find.byType(TextFormField);
    await t.enterText(inputs.at(0),'5000');
    await t.enterText(inputs.at(1),'3000');
    await t.tap(find.descendant(of:find.byType(AlertDialog),matching:find.byType(FilledButton)));
    await t.pumpAndSettle();expect(find.text('Min ≤ Max'),findsOneWidget);
    await t.enterText(inputs.at(1),'6000');
    await t.tap(find.descendant(of:find.byType(AlertDialog),matching:find.byType(FilledButton)));
    await t.pumpAndSettle();expect(find.byType(AlertDialog),findsNothing);
    expect(find.textContaining('6000 XAF'),findsOneWidget);
    await t.tap(find.byIcon(Icons.tune));await t.pumpAndSettle();
    expect(find.text('5000'),findsOneWidget);expect(find.text('6000'),findsOneWidget);
    await t.binding.handlePopRoute();await t.pumpAndSettle();
    expect(find.textContaining('6000 XAF'),findsOneWidget);
    expect(t.takeException(),isNull);
    await t.pumpWidget(const SizedBox());
  });
}
