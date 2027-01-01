import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';

Map<String, dynamic> row(String id, int order) => {
  'id': id, 'order': order, 'lang': 'es', 'enabled': true,
  'title': 'Pantalla $id', 'description': 'Descripción $id',
  'image': 'https://unmillondeanuncios.online/wp-content/uploads/2026/12/uma.webp',
};

void main() {
  test('Complete local guide in six languages, without network or invitations', () {
    final titles = <String>{};
    for (final lang in ['es','fr','pt','en','zh','ar']) {
      final guide = welcome169(lang);
      expect(guide.tour.length, 16);
      expect(guide.index.map((s) => s.id).toSet().length, 22);
      expect(guide.index.take(16).map((s) => s.id), guide.tour.map((s) => s.id));
      expect(guide.index.skip(16).map((s) => s.id), [
        'gallery', 'expiry', 'saved', 'drafts', 'channels', 'connection'
      ]);
      expect(guide.index.any((s) => s.id == 'testers'), isFalse);
      for (final slide in guide.index) {
        expect(slide.title, isNotEmpty);
        expect(slide.indexTitle(lang), isNotEmpty);
        expect(slide.description, isNotEmpty);
        expect(slide.path.startsWith('/'), isTrue);
      }
      titles.add(guide.tour.first.title);
    }
    expect(titles.length, 6);
    expect(welcome169('xx').tour.first.title, 'Bienvenido a Un Millón de Anuncios');
  });

  test('Studio can reorder and publish without losing access to local help', () {
    final guide = welcome169('es', data: {'schema':1,'slides':[
      row('market', 20), row('feature', 2), row('market', 1),
      {...row('jobs', 3), 'enabled':false}, {...row('business', 4), 'lang':'fr'},
    ]});
    expect(guide.tour.map((s) => s.id), ['feature','market']);
    expect(guide.tour.first.path, isEmpty);
    expect(guide.tour.last.path, '/categorias/');
    expect(guide.tour.last.image, row('market', 1)['image']);
    expect(guide.index.where((s) => s.id == 'market').length, 1);
    expect(guide.index.map((s) => s.id), contains('safety'));
  });

  test('Malformed or oversized slides fall back to the guide', () {
    for (final data in [
      {'schema':2,'slides':[row('abc', 1)]},
      {'schema':1,'slides':List.filled(25,row('abc', 1))},
      {'schema':1,'slides':[
        null, 'test', row('invalid id', 1), row('abc', -1),
        {...row('abc', 1), 'title':'<b>Invalid</b>'},
        {...row('abc', 1), 'description':'a' * 551},
        {...row('abc', 1), 'title':'x\u202Eabc'},
      ]},
    ]) {
      expect(welcome169('es', data:data).tour.first.id, 'welcome');
    }
  });

  test('No arbitrary links, host changes, credentialed URLs or path traversal', () {
    for (final unsafe in [
      'https://unmillondeanuncios.online.evil.invalid/wp-content/uploads/a.jpg',
      'https://user@unmillondeanuncios.online/wp-content/uploads/a.jpg',
      'https://unmillondeanuncios.online/wp-content/uploads/../a.jpg',
      'https://unmillondeanuncios.online/wp-content/uploads/a.jpg?x=1',
      'https://unmillondeanuncios.online/wp-content/uploads/a.svg',
      'http://unmillondeanuncios.online/wp-content/uploads/a.png',
      'data:text/html,abc', 'file:///a.jpg',
    ]) {
      final data = {'schema':1,'slides':[
        {...row('testers', 1), 'image':unsafe, 'url':unsafe, 'path':unsafe},
      ]};
      expect(welcome169('es', data:data).tour.any((e) => e.id == 'testers'), isFalse);
      final trial = welcome169('es', data:data, allowTesting:true).tour.single;
      expect(trial.image, isEmpty);
      expect(trial.path, isEmpty);
      expect(trial.id, 'testers');
      expect(joinUrl163, 'https://play.google.com/apps/testing/com.unmillondeanuncios.app');
    }
  });

  testWidgets('Open, go back, skip and reopen the index without touching the session', (t) async {
    final store = UmaStore();
    addTearDown(store.dispose);
    final revision = store.account.sessionRevision;
    addTearDown(() => t.binding.setSurfaceSize(null));
    for (final size in [const Size(320, 560), const Size(1240, 800)]) {
      await t.binding.setSurfaceSize(size);
      await t.pumpWidget(MaterialApp(home:Builder(builder:(c) => Scaffold(
        body:TextButton(onPressed: () => Navigator.push<String>(c,
            MaterialPageRoute(builder: (_) => WelcomeTour169(store:store,index:true))),
          child:const Text('UMA')),
      ))));
      Future<void> tap(Finder finder) async {
        await t.ensureVisible(finder);
        await t.pumpAndSettle();
        await t.tap(finder);
        await t.pumpAndSettle();
      }
      await tap(find.text('UMA'));
      expect(find.text('Conocer más de Un Millón de Anuncios'), findsOneWidget);
      await tap(find.byKey(const ValueKey('article169-safety')));
      expect(find.text('Compra y vende con confianza'), findsOneWidget);
      await tap(find.text('Siguiente'));
      expect(find.text('No pierdas ninguna oportunidad'), findsOneWidget);
      await tap(find.text('Atrás'));
      expect(find.text('Compra y vende con confianza'), findsOneWidget);
      await tap(find.text('Omitir presentación'));
      await tap(find.text('UMA'));
      expect(find.text('Ver presentación'), findsOneWidget);
      expect(store.account.sessionRevision, revision);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });
}
