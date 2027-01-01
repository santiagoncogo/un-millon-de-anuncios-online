part of 'main.dart';

// No se guardan contactos, descripciones ni instantáneas del catálogo.
String? compareScope170(bool connected, Object? owner) {
  if (!connected) return 'uma.compare170.guest';
  final id = txt(owner);
  return FavoriteLedger.validId(id) ? 'uma.compare170.member.$id' : null;
}

String? _scope170(UmaStore s) =>
    compareScope170(s.account.connected, s.account.profile['id']);

Set<String> compareCategory170(Listing x) {
  if (!FavoriteLedger.validId(x.id) || x.transportService || !x.live) return {};
  final child = txt(x.raw['subcategory_id']);
  if (FavoriteLedger.validId(child)) return {'id:$child'};
  final parents = x.categories.map((v) => txt(v['parent'])).toSet();
  final keys = <String>{};
  for (final item in x.categories) {
    final id = txt(item['id']);
    final slug = txt(item['slug']);
    if (FavoriteLedger.validId(id)) {
      if (!parents.contains(id)) keys.add('id:$id');
    } else if (RegExp(r'^[a-z0-9-]{1,100}$').hasMatch(slug)) {
      keys.add('slug:$slug');
    }
  }
  return keys;
}

bool comparable170(Iterable<Listing> items) {
  Set<String>? common;
  final ids = <String>{};
  for (final x in items) {
    if (!ids.add(x.id) || ids.length > 4) return false;
    final keys = compareCategory170(x);
    common = common == null ? keys : common.intersection(keys);
    if (common.isEmpty) return false;
  }
  return ids.isNotEmpty;
}

List<Listing> resolveCompare170(Iterable<String> ids, Map<String, Listing> catalog) {
  final out = <Listing>[];
  for (final id in ids.take(4)) {
    final item = catalog[id];
    if (item != null && item.id == id && comparable170([...out, item])) {
      out.add(item);
    }
  }
  return out;
}

String _compareText170(Object? value) {
  if (value is! String && value is! num) return '';
  return String.fromCharCodes(clean(value).replaceAll(RegExp(r'\s+'), ' ').runes.take(230));
}

Map<String, String> compareFields170(Listing item) {
  final data = item.raw;
  final specs = obj(data['attributes']);
  String field(String names) {
    for (final k in names.split(' ')) {
      final text = _compareText170(data[k] ?? specs[k]);
      if (text.isNotEmpty) return text;
    }
    return '';
  }
  bool visible(Object? v) => v == null || v == true || v == 1 || v == '1';
  final show = visible(data['show_location']) &&
      visible(item.location['public']) && visible(item.location['visible']);
  final price = double.tryParse(txt(data['price']));
  return {
    'Precio': price != null && price.isFinite && price > 0 ? item.price : '',
    'Marca': field('brand marca'),
    'Modelo': field('model modelo'),
    'Estado': field('condition condicion'),
    'Ubicación': show ? [item.city, item.country].where((v) => v.isNotEmpty).join(' · ') : '',
    'Vendedor': _compareText170(item.author['display_name']??item.author['name']),
    'Valoración': field('rating average_rating'),
    'Entrega': field('delivery entrega shipping'),
    'Garantía declarada': field('warranty garantia'),
    'Procesador': field('processor cpu procesador'),
    'Memoria RAM': field('ram'),
    'Almacenamiento': field('storage almacenamiento'),
    'Pantalla': field('screen pantalla'),
    'Año': field('year vehicle_year'),
    'Kilometraje': field('mileage kilometraje'),
    'Combustible': field('fuel combustible'),
    'Transmisión': field('transmission transmision'),
    'Operación': field('operation transaction_type property_operation operacion'),
    'Talla': field('size talla'),
    'Color': field('color colour'),
    'Material': field('material'),
    'Capacidad': field('capacity capacidad'),
    'Sector': field('sector industry'),
    'Contrato': field('contract_type contract contrato'),
    'Jornada': field('working_hours work_schedule jornada'),
    'Especialidad': field('specialty especialidad'),
    'Actividad': field('business_activity actividad'),
    'Tipo de proveedor': field('supplier_type tipo_proveedor'),
    'Superficie': field('surface area_m2 superficie'),
    'Habitaciones': field('bedrooms habitaciones'),
    'Baños': field('bathrooms'),
    'Disponibilidad': field('availability disponibilidad'),
    'Horario': field('schedule horario'),
    'Plazo': field('duration plazo'),
    'Características': field('features caracteristicas'),
    'Descripción': _compareText170(item.excerpt.isEmpty ? item.description : item.excerpt),
  };
}

bool differs170(Iterable<String> values) =>
    values.where((v) => v.isNotEmpty).map(fold).toSet().length > 1;

Widget compareButton170(BuildContext context, UmaStore store, [Listing? item]) {
  if (!comercio170.compare || (item != null && compareCategory170(item).isEmpty)) {
    return const SizedBox.shrink();
  }
  return OutlinedButton.icon(
    icon: const Icon(Icons.compare_arrows),
    label: const UmaLabel('Comparar'),
    onPressed: () {
      if (!comercio170.compare) return;
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Compare170Page(store: store, item: item),
      ));
    },
  );
}

class Compare170Page extends StatefulWidget {
  final UmaStore store;
  final Listing? item;
  const Compare170Page({super.key, required this.store, this.item});
  @override
  State<Compare170Page> createState() => _Compare170State();
}

class _Compare170State extends State<Compare170Page> {
  UmaStore get s => widget.store;
  late final String? scope;
  List<String> ids = [], saved = [];
  bool onlyFavorites = false, saving = false, onlyDifferences = false;
  String query = '';

  @override
  void initState() {
    super.initState();
    scope = _scope170(s);
    if (scope != null && comercio170.compare) {
      try {
        final list = s.prefs.getStringList(scope!);
        if (list != null && list.length >= 2 && list.length <= 4 &&
            list.every(FavoriteLedger.validId) && list.toSet().length == list.length) {
          saved = [...list];
        }
      } catch (_) {}
    }
    final first = widget.item;
    onlyFavorites = first == null && s.favorites.isNotEmpty;
    ids = first == null ? [...saved] : [first.id];
  }

  Future<void> persist(List<String> next) async {
    if (saving || scope == null || scope != _scope170(s) || !comercio170.compare) return;
    setState(() => saving = true);
    var ok = false;
    try {
      ok = await (next.isEmpty ? s.prefs.remove(scope!) : s.prefs.setStringList(scope!, next));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      saving = false;
      if (ok) saved = [...next];
    });
    if (scope != _scope170(s)) return;
    final label = !ok ? 'No se pudo guardar el cambio.' :
        next.isEmpty ? 'Comparación local eliminada.' : 'Comparación guardada en este dispositivo.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: UmaLabel(label)));
  }

  Widget table(List<Listing> items) {
    final fields = items.map(compareFields170).toList();
    Widget cell(Widget child) => Padding(padding: const EdgeInsets.all(10), child: child);
    final colors = Theme.of(context).colorScheme;
    final width=(MediaQuery.sizeOf(context).width-32).clamp(0.0,928.0);
    final cellWidth=((width-125)/items.length).clamp(174.0,365.0);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        columnWidths: const {0: FixedColumnWidth(125)},
        defaultColumnWidth: FixedColumnWidth(cellWidth),
        border: TableBorder.all(color: colors.outlineVariant),
        children: [
          TableRow(children: [
            cell(const UmaLabel('Anuncio')),
            for (final item in items)
              cell(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(height: 98, child: listingImage(item)),
                TextButton(onPressed: () {
                  if (!comercio170.compare || scope != _scope170(s) || !item.live) return;
                  Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => Detail(s: s, item: item)));
                }, child: Text(item.title)),
                TextButton.icon(onPressed: () => setState(() => ids.remove(item.id)),
                  icon: const Icon(Icons.close), label: const UmaLabel('Quitar')),
              ])),
          ]),
          for (final label in fields.first.keys)
            if ((label == 'Precio' || fields.any((f) => f[label]!.isNotEmpty)) &&
                (!onlyDifferences || items.length<2 || differs170(fields.map((f)=>f[label]!))))
              TableRow(
                decoration: BoxDecoration(color: differs170(fields.map((f) => f[label]!))
                    ? colors.secondaryContainer : null),
                children: [
                  cell(Text(_shopLabel177(s.lang,label))),
                  for (final f in fields)
                    cell(f[label]!.isEmpty ? const UmaLabel('Sin indicar') : Text(f[label]!)),
                ],
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Listenable.merge([s, comercio170]), builder: (context, _) {
    final title = AppBar(title: const UmaLabel('Comparar anuncios'));
    if (!comercio170.compare || scope != _scope170(s)) {
      return Scaffold(appBar: title, body: const Center(child: UmaLabel('Comparación no disponible.')));
    }
    final catalog = {for (final item in s.listings) if (item.live) item.id: item};
    final chosen = resolveCompare170(ids, catalog);
    final active = chosen.map((x) => x.id).toList();
    final favorites = s.favorites;
    final matching=query.isEmpty?catalog.values:Search170(query:query).results(catalog.values);
    final options = matching.where((x) =>
      (!onlyFavorites || favorites.contains(x.id)) &&
      comparable170([...chosen, x])).take(40).toList();
    return Scaffold(appBar: title, body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const UmaLabel('Selecciona de dos a cuatro anuncios de la misma categoría.'),
        if (!s.online) const UmaLabel('Sin conexión. Los datos guardados pueden haber cambiado.'),
        if (chosen.length != ids.length)
          const UmaLabel('Algún anuncio ha dejado de estar disponible o ha cambiado de categoría.'),
        if (chosen.isNotEmpty) ...[
          if(chosen.length>1)Align(alignment:AlignmentDirectional.centerStart,child:FilterChip(
            label:Text(_shopLabel177(s.lang,'differences')),selected:onlyDifferences,
            onSelected:(value)=>setState(()=>onlyDifferences=value))),
          gap(12), table(chosen), gap(8),
          const UmaLabel('Desliza la tabla para ver las fichas. Se resaltan los datos distintos.'),
        ],
        gap(12),
        const UmaLabel('Solo en este dispositivo. Guardar sustituye la comparación anterior.'),
        Wrap(spacing: 8, children: [
          if (active.length >= 2 && scope != null)
            FilledButton(onPressed: saving ? null : () => persist(active),
                child: const UmaLabel('Guardar comparación')),
          if (saved.isNotEmpty) ...[
            TextButton(onPressed: () => setState(() => ids = [...saved]),
                child: const UmaLabel('Abrir guardada')),
            TextButton(onPressed: saving ? null : () => persist([]),
                child: const UmaLabel('Borrar guardada')),
          ],
          if (ids.isNotEmpty) TextButton(onPressed: () => setState(() => ids = []),
              child: const UmaLabel('Limpiar selección')),
        ]),
        if (chosen.length < 4) ...[
          gap(8),
          TextField(maxLength: 100, decoration: InputDecoration(
            labelText: umaLocalize(context,'Buscar anuncios'), prefixIcon: const Icon(Icons.search)),
            onChanged: (v) => setState(() => query = fold(v.trim()))),
          FilterChip(label: const UmaLabel('Solo favoritos'), selected: onlyFavorites,
            onSelected: (v) => setState(() => onlyFavorites = v)),
          if (options.isEmpty) const UmaLabel('No hay coincidencias. Cambia el filtro o la selección.'),
          for (final item in options)
            ListTile(leading: SizedBox(width: 52, height: 52, child: listingImage(item)),
              title: Text(item.title), subtitle: Text(item.category),
              trailing: const Icon(Icons.add_circle_outline),
              onTap: () => setState(() => ids = [...active, item.id])),
        ],
      ]),
    ))));
  });
}
