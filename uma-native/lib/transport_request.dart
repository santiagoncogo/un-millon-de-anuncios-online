part of 'main.dart';

const _cargoFields = {
  'goods': 'Tipo de mercancía',
  'quantity': 'Cantidad',
  'weight': 'Peso aproximado',
  'dimensions': 'Dimensiones',
  'required_vehicle': 'Vehículo requerido',
  'delivery': 'Instrucciones de entrega'
};
String transportDescription(Map<String, String> values, {required bool cargo}) {
  final fields = {'time': 'Hora del servicio', if (cargo) ..._cargoFields};
  return [
    values['description']?.trim() ?? '',
    for (final f in fields.entries)
      if (txt(values[f.key]).isNotEmpty) '${f.value} · ${txt(values[f.key])}'
  ].join('\n').trim();
}

String? transportRequestError(String key, String value, {required bool cargo}) {
  final text = value.trim();
  final required = const [
        'name',
        'phone',
        'origin',
        'destination',
        'description',
        'capacity'
      ].contains(key) ||
      cargo && const ['quantity', 'goods'].contains(key);
  if (required && text.isEmpty) return 'Completa este campo';
  if (text.isEmpty) return null;
  if (key == 'phone') return mobilityFieldError('phone', text, true);
  if (key == 'budget') return mobilityFieldError('price', text, false);
  if (key == 'capacity' && !cargo)
    return mobilityFieldError('seats', text, true);
  return null;
}

class TransportRequestPage extends StatefulWidget {
  final UmaStore s;
  final String origin, destination, category;
  final int passengers, transportId;
  const TransportRequestPage(
      {super.key,
      this.category = 'taxi',
      required this.s,
      this.origin = '',
      this.destination = '',
      this.passengers = 1,
      this.transportId = 0});
  @override
  State<TransportRequestPage> createState() => _TransportRequestPageState();
}

class _TransportRequestPageState extends State<TransportRequestPage>
    with _DraftGuard157<TransportRequestPage> {
  final form = GlobalKey<FormState>();
  final fields = <String, TextEditingController>{};
  String category = 'taxi', status = '';
  bool consent = false, busy = false, sent = false, edited = false;
  final uuid = uuid4();
  late final account = widget.s.account;
  late final owner = txt(account.profile['id']);
  late final generation = account.sessionRevision;
  bool get sameOwner => account.sameSession(generation, owner);
  bool get cargo => category == 'cargo' || category == 'moving';
  @override
  bool get modified => !sent && (edited || consent);
  @override
  bool get working => busy;
  static const types = {
    'taxi': 'Taxis',
    'bus': 'Autobuses y minibuses',
    'event': 'Transporte para eventos',
    'moving': 'Camionetas y mudanzas',
    'cargo': 'Transporte de mercancías',
    'other': 'Otros transportes'
  };
  @override
  void initState() {
    super.initState();
    if (types.containsKey(widget.category)) category = widget.category;
    for (final k in [
      'name',
      'phone',
      'date',
      'time',
      'capacity',
      'budget',
      'origin',
      'destination',
      'description',
      ..._cargoFields.keys
    ]) {
      fields[k] = TextEditingController(
          text: switch (k) {
        'origin' => widget.origin,
        'destination' => widget.destination,
        'capacity' => cargo ? '' : '${widget.passengers}',
        'name' => clean(account.profile['name']),
        _ => ''
      });
    }
    // Bind even an empty form to the account that opened it.
    account.addListener(authCheck);
  }

  void authCheck() {
    if (mounted && !sameOwner) setState(() => consent = false);
  }

  @override
  void dispose() {
    account.removeListener(authCheck);
    for (final f in fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  void changed() {
    edited = true;
    changed157();
  }

  Future<void> submit() async {
    if (busy || sent || !consent || form.currentState?.validate() != true)
      return;
    if (!sameOwner) {
      setState(() =>
          status = 'Vuelve a abrir el formulario con tu cuenta conectada.');
      return;
    }
    final values = {for (final f in fields.entries) f.key: f.value.text.trim()};
    final description = transportDescription(values, cargo: cargo);
    if (description.characters.length > 2500) {
      setState(() => status =
          'El texto de la solicitud y los detalles de carga superan los 2500 caracteres.');
      return;
    }
    if (values['time']!.isNotEmpty && values['date']!.isEmpty) {
      setState(() => status = 'Selecciona una fecha para la hora indicada.');
      return;
    }
    setState(() {
      busy = true;
      status = '';
    });
    try {
      final result = await account
          .call('POST', '/wp-json/uma-flutter/v1/transport/request', body: {
        'uuid': uuid,
        'category': category,
        'consent': true,
        'transport_id': widget.transportId,
        for (final key in [
          'name',
          'phone',
          'date',
          'capacity',
          'budget',
          'origin',
          'destination'
        ])
          key: values[key],
        if (values['time']!.isNotEmpty) 'time': values['time'],
        'description': description
      });
      if (!validRecordId(txt(result['id'])) || result['status'] != 'new')
        throw const FormatException('No confirmado');
      if (mounted && sameOwner)
        setState(() {
          sent = true;
          status =
              'Solicitud n.º ${txt(result['id'])} registrada en UMA. Consulta su estado en Mis solicitudes.';
        });
      if (sameOwner) unawaited(account.refresh());
    } catch (e) {
      if (mounted)
        setState(() => status = transportFailure(e,
            'No se confirmó el registro. Revisa Mis solicitudes antes de reintentar con este formulario.'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pickLocation(String key, String label) async {
    final place = await showDialog<String>(
        context: context,
        builder: (_) => _TransportPlace(api: widget.s.api, title: label));
    if (!mounted || place == null || busy || sent) return;
    fields[key]!.text = place;
    changed();
  }

  Widget field(String k, String label,
      {int lines = 1, int max = 200, TextInputType? keyboard}) {
    final place = k == 'origin' || k == 'destination';
    return TextFormField(
        key: ValueKey('trip-$k'),
        controller: fields[k],
        enabled: !sent && !busy,
        maxLength: max,
        maxLines: lines,
        keyboardType: keyboard,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        decoration: InputDecoration(
            label: UmaLabel(label),
            suffixIcon: place
                ? IconButton(
                    icon: const Icon(Icons.place_outlined),
                    tooltip: 'Elegir localidad de $label',
                    onPressed:
                        busy || sent ? null : () => pickLocation(k, label))
                : null),
        onChanged: (_) => changed(),
        validator: (v) {
          final error = transportRequestError(k, v ?? '', cargo: cargo);
          return error == null ? null : umaValidation(context, error);
        });
  }

  Widget dateField(bool hour) {
    final field = fields[hour ? 'time' : 'date']!;
    return TextFormField(
        controller: field,
        readOnly: true,
        enabled: !sent && !busy,
        decoration: InputDecoration(
            label: UmaLabel(hour
                ? 'Hora local (opcional)'
                : 'Fecha del servicio (opcional)'),
            suffixIcon: field.text.isEmpty
                ? Icon(hour ? Icons.schedule : Icons.calendar_month)
                : IconButton(
                    icon: const Icon(Icons.clear),
                    tooltip: 'Quitar',
                    onPressed: busy || sent
                        ? null
                        : () {
                            field.clear();
                            if (!hour) fields['time']!.clear();
                            changed();
                          })),
        onTap: sent || busy
            ? null
            : () async {
                if (hour) {
                  final value = await showTimePicker(
                      context: context, initialTime: TimeOfDay.now());
                  if (!mounted || value == null) return;
                  field.text =
                      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
                } else {
                  final now = DateTime.now();
                  final d = await showDatePicker(
                      context: context,
                      initialDate: now,
                      firstDate: DateTime(now.year, now.month, now.day),
                      lastDate: DateTime(now.year + 2));
                  if (!mounted || d == null) return;
                  field.text = d.toIso8601String().split('T').first;
                }
                changed();
              });
  }

  @override
  Widget build(BuildContext c) => guard157(Scaffold(
      appBar: AppBar(title: const UmaLabel('Solicitar transporte')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Form(
                    key: form,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const PromoTile158(
                              label: 'Solicitar transporte',
                              scene: 'header-request',
                              icon: Icons.directions_car_outlined,
                              height: 115),
                          gap(12),
                          heading(cargo ? 'Tu envío' : 'Tu próximo trayecto',
                              subtitle:
                                  'Describe el servicio. La solicitud quedará registrada de forma privada.'),
                          gap(),
                          if (!sameOwner) ...[
                            const UmaLabel(
                                'Conecta tu cuenta y vuelve a abrir esta solicitud.'),
                            OutlinedButton(
                                onPressed: () => openSite(c, '/perfil/'),
                                child: const UmaLabel('Conectar mi cuenta'))
                          ] else if (!sent) ...[
                            DropdownButtonFormField<String>(
                                initialValue: category,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                    label: UmaLabel('Tipo de transporte')),
                                items: [
                                  for (final e in types.entries)
                                    DropdownMenuItem(
                                        value: e.key,
                                        child: UmaLabel(e.value,
                                            overflow: TextOverflow.ellipsis))
                                ],
                                onChanged: busy || widget.transportId > 0
                                    ? null
                                    : (v) {
                                        final before = cargo;
                                        category = v ?? 'taxi';
                                        if (before != cargo)
                                          fields['capacity']!.text = cargo
                                              ? ''
                                              : '${widget.passengers}';
                                        changed();
                                      }),
                            gap(10),
                            const UmaLabel(
                                'Escribe el lugar o usa el marcador para elegir una localidad sin GPS.'),
                            gap(10),
                            field('origin', 'Origen / recogida'),
                            field('destination', 'Destino'),
                            field(
                                'capacity',
                                cargo
                                    ? 'Capacidad de carga requerida'
                                    : 'Pasajeros',
                                max: 80,
                                keyboard: cargo ? null : TextInputType.number),
                            if (cargo)
                              for (final f in _cargoFields.entries)
                                field(f.key, f.value,
                                    lines: f.key == 'delivery' ? 3 : 1),
                            dateField(false),
                            gap(10),
                            dateField(true),
                            gap(10),
                            field('budget', 'Presupuesto orientativo (XAF)',
                                max: 80, keyboard: TextInputType.number),
                            field('name', 'Nombre', max: 100),
                            field('phone', 'WhatsApp o teléfono',
                                max: 40, keyboard: TextInputType.phone),
                            field('description',
                                'Descripción de lo que necesitas',
                                lines: 4, max: 2500),
                            CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                value: consent,
                                onChanged: busy
                                    ? null
                                    : (v) =>
                                        setState(() => consent = v == true),
                                title: const UmaLabel(
                                    'Acepto el uso de estos datos para gestionar mi solicitud.')),
                            FilledButton(
                                onPressed: busy || !consent ? null : submit,
                                child: UmaLabel(busy
                                    ? 'Enviando…'
                                    : 'Registrar solicitud')),
                          ],
                          if (status.isNotEmpty && sameOwner) ...[
                            gap(10),
                            Semantics(liveRegion: true, child: UmaLabel(status))
                          ],
                          if (sent && sameOwner) ...[
                            TransportShortcuts(s: widget.s),
                            TextButton(
                                onPressed: () => Navigator.pop(c),
                                child: const UmaLabel('Volver a Transporte'))
                          ]
                        ]))))
      ])));
}

class _TransportPlace extends StatefulWidget {
  final PublicApi api;
  final String title;
  const _TransportPlace({required this.api, required this.title});
  @override
  State<_TransportPlace> createState() => _TransportPlaceState();
}

class _TransportPlaceState extends State<_TransportPlace> {
  static const names = [
    'Región',
    'Provincia',
    'Distrito',
    'Ciudad o municipio'
  ];
  static const types = ['region', 'province', 'district', 'municipality'];
  final choices = <int, List<Obj>>{};
  final selected = <int, Obj>{};
  String neighborhood = '', landmark = '', message = '';
  bool busy = false;
  @override
  void initState() {
    super.initState();
    unawaited(load(0));
  }

  Future<void> load(int index) async {
    if (index >= types.length || busy) return;
    final parent = index == 0 ? '0' : txt(selected[index - 1]!['id']);
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final result = await widget.api.get(
          '/wp-json/uma-flutter/v1/transport/options',
          query: {'type': types[index], 'parent': parent});
      final valid = transportLocations(result['items'], parent);
      if (!mounted) return;
      setState(() {
        choices[index] = valid;
        if (valid.isEmpty)
          message =
              'No hay más localidades para esta selección. Puedes completar el lugar a mano.';
      });
    } catch (e) {
      if (mounted)
        setState(() => message = e is UmaHttpFailure171 && e.code == 503
            ? 'Localidades no disponibles temporalmente (HTTP 503).'
            : 'No se pudo actualizar la lista. Puedes escribir el lugar a mano.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void save() {
    final value = [
      for (final i in [1, 2, 3])
        if (selected.containsKey(i)) clean(selected[i]!['name']),
      neighborhood.trim(),
      landmark.trim()
    ].where((s) => s.isNotEmpty).join(', ');
    if (value.isEmpty || value.characters.length > 200) {
      setState(() => message = 'Elige un lugar y usa hasta 200 caracteres.');
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext c) => AlertDialog(
          title: UmaLabel(widget.title),
          scrollable: true,
          content: SizedBox(
              width: 440,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (busy) const LinearProgressIndicator(),
                for (var i = 0; i < 4; i++)
                  if (choices[i]?.isNotEmpty == true)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: DropdownButtonFormField<String>(
                            key: ValueKey('zone-$i-${selected[i - 1]?['id']}'),
                            initialValue: selected[i] == null
                                ? null
                                : txt(selected[i]!['id']),
                            isExpanded: true,
                            decoration:
                                InputDecoration(label: UmaLabel(names[i])),
                            items: [
                              for (final item in choices[i]!)
                                DropdownMenuItem(
                                    value: txt(item['id']),
                                    child: Text(clean(item['name']),
                                        overflow: TextOverflow.ellipsis))
                            ],
                            onChanged: busy
                                ? null
                                : (id) {
                                    if (id == null) return;
                                    setState(() {
                                      selected.removeWhere(
                                          (index, _) => index >= i);
                                      choices
                                          .removeWhere((index, _) => index > i);
                                      selected[i] = choices[i]!.firstWhere(
                                          (o) => txt(o['id']) == id);
                                      message = '';
                                    });
                                    unawaited(load(i + 1));
                                  })),
                if (message.isNotEmpty) ...[
                  UmaLabel(message),
                  if (selected.length < 4)
                    TextButton(
                        onPressed: busy ? null : () => load(selected.length),
                        child: const UmaLabel('Reintentar'))
                ],
                TextField(
                    maxLength: 70,
                    decoration:
                        const InputDecoration(label: UmaLabel('Barrio')),
                    onChanged: (v) => neighborhood = v),
                TextField(
                    maxLength: 100,
                    decoration: const InputDecoration(
                        label: UmaLabel('Punto de referencia')),
                    onChanged: (v) => landmark = v)
              ])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c),
                child: const UmaLabel('Volver')),
            FilledButton(
                onPressed: busy ? null : save,
                child: const UmaLabel('Usar este lugar'))
          ]);
}
