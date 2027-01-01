part of 'main.dart';

// All fleet changes are authorized by WordPress. No offline replay of an
// invitation, GPS command or state transition. Never persist codes or fixes.
const transportOperationsPath = '/wp-json/uma-flutter/v1/transport/operations';
const _vehicleStates = [
  'Disponible',
  'Ocupado',
  'En servicio',
  'Fuera de servicio',
  'Desconectado'
];
const _serviceActions = {
  'receive': 'Marcar recibida',
  'propose': 'Proponer precio',
  'accept': 'Aceptar propuesta',
  'reject': 'Rechazar',
  'depart': 'En camino',
  'start': 'Iniciar servicio',
  'complete': 'Completar servicio',
  'cancel': 'Cancelar solicitud',
  'confirm': 'Confirmar entrega'
};
const _vehicleActions = {
  'edit': 'Editar y enviar a revisión',
  'withdraw': 'Retirar a borrador',
  'unlink_company': 'Desvincular empresa',
  'invite': 'Invitar conductor',
  'revoke': 'Revocar asignación',
  'leave': 'Dejar vehículo',
  'availability': 'Disponibilidad',
  'position': 'Ubicación GPS'
};
const _serviceStates = {
  'new': 'Pendiente',
  'received': 'Recibida',
  'proposed': 'Propuesta recibida',
  'accepted': 'Aceptada',
  'rejected': 'Rechazada',
  'en_route': 'En camino',
  'started': 'Servicio iniciado',
  'completed': 'Servicio completado',
  'cancelled': 'Cancelada',
  'delivered': 'Entrega confirmada'
};
const _vehiclePublications = {
  'publish': 'Publicado',
  'pending': 'Pendiente de revisión',
  'draft': 'Borrador',
  'private': 'Privado',
  'suspended': 'Suspendido',
  'rejected': 'Rechazado'
};
const _changeStatus = {
  'receive': 'received',
  'propose': 'proposed',
  'accept': 'accepted',
  'reject': 'rejected',
  'depart': 'en_route',
  'start': 'started',
  'complete': 'completed',
  'cancel': 'cancelled',
  'confirm': 'delivered'
};
String transportFailure(Object error, String fallback) {
  if (error is ApiFailure) {
    return switch (error.status) {
      400 ||
      422 =>
        'Revisa los datos. El servidor no ha aceptado la solicitud.',
      401 => 'Vuelve a conectar tu cuenta para continuar.',
      403 => 'Tu cuenta no tiene autorización para esta operación.',
      404 => 'El recurso no está disponible. Actualiza la vista.',
      409 ||
      410 ||
      412 =>
        'El estado ha cambiado o el código ha caducado. Actualiza antes de continuar.',
      429 => 'Demasiados intentos. Espera antes de volver a intentarlo.',
      503 =>
        'Transporte no está disponible temporalmente (HTTP 503). Vuelve a intentarlo más tarde.',
      _ => fallback
    };
  }
  return fallback;
}

bool validTransportCode(String code) =>
    RegExp(r'^[1-9][0-9]{0,14}-[A-F0-9]{16}$').hasMatch(code);
bool transportReceipt(Obj body, Obj reply) {
  final action = txt(body['action']);
  if (reply['ok'] != true || reply['action'] != action) return false;
  if (action == 'join')
    return validTransportCode(txt(body['code'])) &&
        txt(reply['transport_id']) == txt(body['code']).split('-').first;
  if (_serviceActions.containsKey(action)) {
    return validRecordId(txt(body['request_id'])) &&
        txt(reply['request_id']) == txt(body['request_id']) &&
        reply['status'] == _changeStatus[action];
  }
  if (!_vehicleActions.containsKey(action) ||
      !validRecordId(txt(body['transport_id'])) ||
      txt(reply['transport_id']) != txt(body['transport_id'])) return false;
  return switch (action) {
    'position' => body['active'] is bool && reply['active'] == body['active'],
    'availability' => _vehicleStates.contains(body['availability']) &&
        reply['availability'] == body['availability'],
    'invite' => validTransportCode(txt(reply['code'])) &&
        txt(reply['code']).split('-').first == txt(body['transport_id']) &&
        (int.tryParse(txt(reply['expires_in'])) ?? 0) > 0,
    _ => true,
  };
}

List<Obj> _checkedRows(Object? raw, bool service) {
  if (raw is! List) throw const FormatException();
  final seen = <String>{};
  return raw.map((entry) {
    final row = obj(entry), id = txt(row['id']);
    if (!validRecordId(id) ||
        !seen.add(id) ||
        row['actions'] is! List ||
        !(service
                ? const ['owner', 'driver', 'passenger']
                : const ['owner', 'driver'])
            .contains(row['role'])) throw const FormatException();
    return row;
  }).toList();
}

Future<Obj> _confirmTransport(AccountSession account, Obj body) async {
  final reply = await account.call('POST', transportOperationsPath, body: body);
  if (!transportReceipt(body, reply))
    throw const FormatException('No confirmado');
  return reply;
}

class TransportShortcuts extends StatelessWidget {
  final UmaStore s;
  const TransportShortcuts({super.key, required this.s});
  @override
  Widget build(BuildContext c) {
    if (!s.account.connected) return const SizedBox.shrink();
    return Wrap(spacing: 8, runSpacing: 6, children: [
      for (final entry in [
        (Icons.directions_car_outlined, 'Mis vehículos'),
        (Icons.local_shipping_outlined, 'Mi flota'),
        (Icons.assignment_outlined, 'Mis solicitudes')
      ])
        OutlinedButton.icon(
            onPressed: () => Navigator.of(c).push(MaterialPageRoute(
                builder: (_) => TransportCenter(s: s, initial: entry.$2))),
            icon: Icon(entry.$1),
            label: UmaLabel(entry.$2)),
    ]);
  }
}

class TransportCenter extends StatefulWidget {
  final UmaStore s;
  final String initial;
  const TransportCenter(
      {super.key, required this.s, this.initial = 'Mis vehículos'});
  @override
  State<TransportCenter> createState() => _TransportCenterState();
}

class _TransportCenterState extends State<TransportCenter> {
  late final account = widget.s.account;
  late final owner = txt(account.profile['id']);
  late final generation = account.sessionRevision;
  late String tab = widget.initial;
  bool get authorized => account.sameSession(generation, owner);
  bool busy = false, ready = false, canJoin = false;
  String message = '', driverId = '';
  List<Obj> vehicles = [], requests = [];
  @override
  void initState() {
    super.initState();
    account.addListener(_check);
    unawaited(load());
  }

  void _check() {
    if (mounted && !authorized)
      setState(() {
        ready = false;
        vehicles = [];
        requests = [];
        message = '';
        driverId = '';
      });
  }

  @override
  void dispose() {
    account.removeListener(_check);
    super.dispose();
  }

  Future<void> load({String confirmation = ''}) async {
    if (!mounted || busy || !authorized) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final result = await account.call('GET', transportOperationsPath);
      if (!mounted || !authorized) return;
      if (result['schema'] != 1 || txt(result['owner']) != owner)
        throw const FormatException();
      final cars = _checkedRows(result['vehicles'], false),
          trips = _checkedRows(result['requests'], true);
      setState(() {
        vehicles = cars;
        requests = trips;
        canJoin = result['can_join'] == true;
        driverId = txt(result['driver_id']);
        ready = true;
        message = confirmation;
      });
    } catch (e) {
      if (mounted)
        setState(() {
          ready = false;
          vehicles = [];
          requests = [];
          message = [
            if (confirmation.isNotEmpty) confirmation,
            transportFailure(e,
                'No se pudo consultar la cuenta de Transporte. Actualiza para reintentar.')
          ].join(' ');
        });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> act(String action, {Obj? vehicle, Obj? request}) async {
    if (!authorized || busy || !ready) return;
    final row = vehicle ?? request;
    if (row == null
        ? !(action == 'join' && canJoin)
        : !(row['actions'] as List).contains(action)) return;
    if (action == 'position') {
      await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
          builder: (_) => DriverLocation(
              account: account,
              owner: owner,
              generation: generation,
              transportId: int.parse(txt(vehicle!['id'])),
              title: clean(vehicle['title']),
              available: vehicle['availability'] == 'Disponible')));
      await load();
      return;
    }
    final values = await showDialog<Obj>(
        context: context,
        builder: (_) => _TransportDialog(action: action, row: row ?? {}));
    if (!mounted || !authorized || busy || values == null) return;
    final body = <String, dynamic>{
      'action': action,
      if (vehicle != null) 'transport_id': int.parse(txt(vehicle['id'])),
      if (vehicle != null && (action == 'edit' || action == 'withdraw'))
        'version': vehicle['version'] ?? 0,
      if (request != null) 'request_id': int.parse(txt(request['id'])),
      ...values
    };
    setState(() {
      busy = true;
      message = '';
    });
    var confirmation = 'Cambio confirmado por UMA.';
    try {
      final result = await _confirmTransport(account, body);
      if (!mounted || !authorized) return;
      if (action == 'invite') {
        await showDialog<void>(
            context: context,
            builder: (c) => _InviteCode(
                account: account,
                owner: owner,
                generation: generation,
                code: txt(result['code']),
                seconds: int.parse(txt(result['expires_in']))));
      }
      if (vehicle != null || action == 'join')
        unawaited(widget.s.refreshTransport());
    } catch (e) {
      confirmation = transportFailure(e,
          'No se confirmó el cambio. Comprueba el estado antes de repetirlo.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
    await load(confirmation: confirmation);
  }

  Widget record(Obj row, {required bool service}) {
    final state = txt(row['status']), role = txt(row['role']);
    final options = service ? _serviceActions : _vehicleActions;
    final actions = (row['actions'] as List)
        .whereType<String>()
        .where(options.containsKey)
        .toSet();
    final title = clean(row['title']);
    final fields = service
        ? const {
            'origin': 'Origen',
            'destination': 'Destino',
            'date': 'Fecha',
            'time': 'Hora',
            'description': 'Descripción',
            'price_xaf': 'Precio (XAF)',
            'eta_minutes': 'Minutos estimados',
            'capacity': 'Capacidad',
            'conditions': 'Condiciones'
          }
        : const {
            'company_id': 'Empresa n.º',
            'driver_name': 'Conductor',
            'availability': 'Disponibilidad',
            'description': 'Descripción'
          };
    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: panel(
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title.isEmpty ? (service ? 'Solicitud' : 'Vehículo') : title,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
          Text([
            'N.º ${txt(row['id'])}',
            (service ? _serviceStates : _vehiclePublications)[state] ??
                'Estado sin confirmar',
            switch (role) {
              'driver' => 'Conductor',
              'passenger' => 'Pasajero',
              _ => 'Propietario'
            }
          ].join(' · ')),
          gap(6),
          for (final field in fields.entries)
            if (clean(row[field.key]).isNotEmpty && txt(row[field.key]) != '0')
              Text('${field.value} · ${clean(row[field.key])}'),
          if (actions.isNotEmpty) ...[
            gap(8),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final action in actions)
                OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => act(action,
                            vehicle: service ? null : row,
                            request: service ? row : null),
                    child: UmaLabel(options[action]!))
            ])
          ]
        ])));
  }

  Future<void> register() async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) =>
            TransportRegistrationPage(s: widget.s, kind: 'vehicle')));
    await load();
  }

  @override
  Widget build(BuildContext c) {
    final service = tab == 'Mis solicitudes' ||
        tab == 'Servicios activos' ||
        tab == 'Historial';
    final rows = service
        ? requests.where((r) {
            final state = txt(r['status']);
            if (tab == 'Servicios activos')
              return const ['accepted', 'en_route', 'started'].contains(state);
            if (tab == 'Historial')
              return const ['rejected', 'completed', 'cancelled', 'delivered']
                  .contains(state);
            return true;
          })
        : vehicles.where((r) =>
            tab != 'Mi flota' ||
            (r['role'] == 'owner' && validRecordId(txt(r['company_id']))));
    return Scaffold(
        appBar: AppBar(title: const UmaLabel('Transporte'), actions: [
          if (authorized)
            IconButton(
                tooltip: 'Actualizar',
                icon: const Icon(Icons.refresh),
                onPressed: busy ? null : load)
        ]),
        body: !authorized
            ? const Center(child: UmaLabel('Conecta tu cuenta para continuar.'))
            : SafeArea(
                child: ListView(padding: const EdgeInsets.all(16), children: [
                Wrap(spacing: 6, children: [
                  for (final name in [
                    'Mis vehículos',
                    'Mi flota',
                    'Mis solicitudes',
                    'Servicios activos',
                    'Historial'
                  ])
                    ChoiceChip(
                        label: UmaLabel(name),
                        selected: tab == name,
                        onSelected:
                            busy ? null : (_) => setState(() => tab = name))
                ]),
                gap(12),
                if (busy) const LinearProgressIndicator(),
                if (message.isNotEmpty)
                  Semantics(liveRegion: true, child: UmaLabel(message)),
                if (!service) ...[
                  if (tab == 'Mi flota')
                    const UmaLabel(
                        'Vehículos asociados a tus empresas. Vincula los registros aprobados desde Transporte.'),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    FilledButton.icon(
                        onPressed: busy ? null : register,
                        icon: const Icon(Icons.add),
                        label: const UmaLabel('Publicar vehículo o servicio')),
                    if (ready && canJoin)
                      OutlinedButton(
                          onPressed: busy ? null : () => act('join'),
                          child: const UmaLabel('Aceptar invitación'))
                  ]),
                  if (ready && canJoin && validRecordId(driverId))
                    Text(
                        'Tu registro de conductor es el n.º $driverId. Facilítalo al propietario para que pueda invitarte.'),
                ],
                gap(12),
                if (ready && rows.isEmpty && !busy)
                  const UmaLabel('No hay registros en esta sección.'),
                if (ready)
                  for (final row in rows) record(row, service: service),
              ])));
  }
}

class _TransportDialog extends StatefulWidget {
  final String action;
  final Obj row;
  const _TransportDialog({required this.action, required this.row});
  @override
  State<_TransportDialog> createState() => _TransportDialogState();
}

class _TransportDialogState extends State<_TransportDialog> {
  final form = GlobalKey<FormState>();
  final values = <String, dynamic>{};
  Widget input(String key, String label, int max,
      {bool numeric = false, int lines = 1, bool optional = false}) {
    return TextFormField(
        initialValue: widget.action == 'edit' ? clean(widget.row[key]) : '',
        maxLength: max,
        maxLines: lines,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: numeric ? TextInputType.number : null,
        decoration: InputDecoration(label: UmaLabel(label)),
        onSaved: (v) {
          final text = (v ?? '').trim();
          values[key] = numeric
              ? int.parse(text)
              : key == 'code'
                  ? text.toUpperCase()
                  : text;
        },
        validator: (v) {
          final text = (v ?? '').trim();
          if (text.isEmpty && !optional) return 'Completa este campo';
          if (key == 'code' && !validTransportCode(text.toUpperCase()))
            return 'Revisa el código';
          if (numeric && !validRecordId(text))
            return 'Introduce un número entero positivo';
          if (key == 'eta_minutes' && int.parse(text) > 1440)
            return 'Máximo de 1440 minutos';
          return null;
        });
  }

  @override
  Widget build(BuildContext c) {
    final action = widget.action, row = widget.row;
    final title = _vehicleActions[action] ??
        _serviceActions[action] ??
        'Aceptar invitación';
    final warning = switch (action) {
      'edit' =>
        'Al guardar pasará a revisión y dejará de aparecer en el catálogo hasta su aprobación.',
      'withdraw' =>
        'El vehículo se retirará del catálogo y quedará en borrador.',
      'join' =>
        'Acepta solo una invitación del propietario que reconozcas. No cambiará la titularidad.',
      'invite' =>
        'Utiliza el número de registro aprobado del conductor. Tendrá que aceptar antes de operar.',
      'propose' =>
        'El pasajero debe aceptar la propuesta para confirmar el servicio.',
      'accept' =>
        'Precio acordado de ${clean(row['price_xaf'])} XAF. ${clean(row['conditions'])}',
      'confirm' => 'Confirma únicamente si has recibido la entrega.',
      'availability' =>
        'Al dejar de estar disponible se detiene la ubicación pública.',
      _ => 'Se actualizará el registro de Transporte en UMA.'
    };
    return AlertDialog(
        title: UmaLabel(title),
        scrollable: true,
        content: SizedBox(
            width: 400,
            child: Form(
                key: form,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (row.isNotEmpty)
                        Text('${clean(row['title'])} · n.º ${txt(row['id'])}'),
                      gap(6),
                      UmaLabel(warning),
                      gap(12),
                      if (action == 'edit') ...[
                        input('title', 'Título', 140),
                        input('description', 'Descripción', 2500, lines: 4)
                      ],
                      if (action == 'join')
                        input('code', 'Código de invitación', 32),
                      if (action == 'invite')
                        input('driver_id', 'N.º de conductor', 15,
                            numeric: true),
                      if (action == 'propose') ...[
                        input('price_xaf', 'Precio en XAF', 9, numeric: true),
                        input('eta_minutes', 'Tiempo estimado (minutos)', 4,
                            numeric: true),
                        input('capacity', 'Capacidad', 80),
                        input('conditions', 'Condiciones', 500,
                            lines: 3, optional: true)
                      ],
                      if (action == 'availability')
                        DropdownButtonFormField<String>(
                            isExpanded: true,
                            decoration: const InputDecoration(
                                label: UmaLabel('Estado')),
                            initialValue:
                                _vehicleStates.contains(row['availability'])
                                    ? row['availability'] as String
                                    : null,
                            items: [
                              for (final name in _vehicleStates)
                                DropdownMenuItem(
                                    value: name, child: UmaLabel(name))
                            ],
                            onChanged: (_) {},
                            validator: (v) => _vehicleStates.contains(v)
                                ? null
                                : 'Selecciona el estado',
                            onSaved: (v) => values['availability'] = v),
                    ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: const UmaLabel('Volver')),
          FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  form.currentState!.save();
                  Navigator.pop(c, values);
                }
              },
              child: const UmaLabel('Confirmar'))
        ]);
  }
}

class _InviteCode extends StatefulWidget {
  final AccountSession account;
  final String code, owner;
  final int seconds, generation;
  const _InviteCode(
      {required this.account,
      required this.owner,
      required this.generation,
      required this.code,
      required this.seconds});
  @override
  State<_InviteCode> createState() => _InviteCodeState();
}

class _InviteCodeState extends State<_InviteCode> with WidgetsBindingObserver {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer(Duration(seconds: widget.seconds), dismiss);
    widget.account.addListener(check);
  }

  void check() {
    if (!widget.account.sameSession(widget.generation, widget.owner)) dismiss();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) dismiss();
  }

  void dismiss() {
    if (mounted && ModalRoute.of(context)?.isCurrent == true)
      Navigator.of(context).pop();
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.account.removeListener(check);
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => AlertDialog(
          title: const UmaLabel('Código de un solo uso'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SelectableText(widget.code,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            gap(8),
            UmaLabel(
                'Compártelo en privado con el conductor invitado. Caduca en ${widget.seconds ~/ 60} minutos.')
          ]),
          actions: [
            TextButton(onPressed: dismiss, child: const UmaLabel('Cerrar'))
          ]);
}

// Only the visible, user-started driver page owns the heartbeat. Do not leave
// a watcher in a tab, an IndexedStack or the operating system.
Duration transportHeartbeat(double speed, double accuracy) {
  if (!accuracy.isFinite || accuracy > 50) return const Duration(seconds: 45);
  if (speed.isFinite && speed > 3) return const Duration(seconds: 20);
  if (speed.isFinite && speed > .8) return const Duration(seconds: 30);
  return const Duration(seconds: 55);
}

class DriverLocation extends StatefulWidget {
  final AccountSession account;
  final int transportId, generation;
  final String title, owner;
  final bool available;
  final Future<Position> Function(bool)? readPosition;
  const DriverLocation(
      {super.key,
      required this.account,
      required this.transportId,
      required this.generation,
      required this.title,
      required this.owner,
      required this.available,
      this.readPosition});
  @override
  State<DriverLocation> createState() => _DriverLocationState();
}

class _DriverLocationState extends State<DriverLocation>
    with WidgetsBindingObserver {
  Timer? timer;
  bool active = false, stopping = false, pending = false;
  int round = 0;
  String status = '';
  Future<Obj>? writing;
  String? gpsSession;
  late final account = widget.account;
  late final generation = widget.generation;
  late final owner = widget.owner;
  late final vehicle = widget.transportId;
  bool get authorized => account.sameSession(generation, owner);
  bool visible(int n) =>
      mounted &&
      active &&
      authorized &&
      round == n &&
      ModalRoute.of(context)?.isCurrent == true &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    account.addListener(check);
  }

  void check() {
    if (!authorized && mounted) {
      timer?.cancel();
      round++;
      setState(() {
        active = false;
        status = '';
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (active && state != AppLifecycleState.resumed) unawaited(stop());
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    account.removeListener(check);
    if ((active || pending) && !stopping) unawaited(stop(leaving: true));
    super.dispose();
  }

  void start() {
    if (!mounted ||
        !authorized ||
        !widget.available ||
        active ||
        stopping ||
        pending) return;
    setState(() {
      active = true;
      gpsSession = uuid4();
      status = 'Comprobando GPS y permiso de ubicación…';
    });
    unawaited(send(++round, first: true));
  }

  Future<void> send(int n, {bool first = false}) async {
    try {
      if (!visible(n)) {
        if (mounted && n == round) await stop();
        return;
      }
      final pos = await (widget.readPosition?.call(first) ??
          _readMobilityPosition(askPermission: first));
      if (!visible(n)) {
        if (mounted && n == round) await stop();
        return;
      }
      if (!_geoPoint(pos.latitude, pos.longitude) ||
          !pos.accuracy.isFinite ||
          pos.accuracy < 0 ||
          pos.accuracy > 100 ||
          DateTime.now().difference(pos.timestamp).inSeconds.abs() > 20)
        throw StateError('GPS');
      final next = transportHeartbeat(pos.speed, pos.accuracy);
      pending = true;
      writing = _confirmTransport(account, {
        'action': 'position',
        'transport_id': vehicle,
        'active': true,
        'session': gpsSession,
        'begin': first,
        'consent': true,
        'latitude': pos.latitude,
        'longitude': pos.longitude,
        'accuracy': pos.accuracy
      });
      try {
        await writing;
      } finally {
        writing = null;
      }
      if (!visible(n)) {
        if (mounted && n == round) await stop();
        return;
      }
      setState(() => status =
          'Última posición confirmada · ${pos.timestamp.toLocal().toString().split('.').first} · precisión ±${pos.accuracy.ceil()} m. Próxima lectura en ${next.inSeconds} s.');
      timer = Timer(next, () => unawaited(send(n)));
    } catch (e) {
      if (mounted && n == round) {
        await stop(
            error: transportFailure(e,
                'No se confirmó la posición. Comprueba el GPS, el permiso, la precisión y la conexión.'));
      }
    }
  }

  Future<void> stop(
      {bool leaving = false, String error = '', bool force = false}) async {
    if (stopping) return;
    timer?.cancel();
    round++;
    active = false;
    stopping = true;
    if (!leaving && mounted) setState(() => status = 'Deteniendo el envío…');
    var result = 'Envío detenido en este dispositivo.';
    try {
      // Finish an in-flight write before the deletion so an old response cannot
      // reactivate a stopped session.
      try {
        await writing;
      } catch (_) {}
      if (force || pending) {
        if (!authorized) throw const ApiFailure(401);
        await _confirmTransport(account, {
          'action': 'position',
          'transport_id': vehicle,
          'active': false,
          if (gpsSession != null) 'session': gpsSession,
          'consent': false
        });
        pending = false;
        gpsSession = null;
        result = 'UMA confirmó la retirada de la ubicación.';
      }
    } catch (_) {
      pending = true;
      result =
          'Envío detenido. UMA no confirmó la retirada de la última posición. Reintenta la retirada.';
    } finally {
      stopping = false;
      if (!leaving && mounted)
        setState(
            () => status = [if (error.isNotEmpty) error, result].join(' '));
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
      appBar: AppBar(title: const UmaLabel('Ubicación GPS')),
      body: SafeArea(
          child: !authorized
              ? const Center(child: UmaLabel('Sesión terminada'))
              : ListView(padding: const EdgeInsets.all(18), children: [
                  heading(widget.title),
                  gap(12),
                  Icon(active ? Icons.location_on : Icons.location_off,
                      size: 42, color: active ? green : null),
                  gap(),
                  const UmaLabel(
                      'Al activar el GPS compartirás la ubicación del vehículo con UMA. Podrá aparecer en la búsqueda pública de vehículos cercanos.'),
                  gap(),
                  const UmaLabel(
                      'Solo mientras esta pantalla esté abierta y la aplicación esté en primer plano. Al salir se detendrán los envíos y se solicitará retirar la última posición.'),
                  if (!widget.available) ...[
                    gap(),
                    const UmaLabel('Primero marca el vehículo como disponible.')
                  ],
                  gap(),
                  Semantics(liveRegion: true, child: UmaLabel(status)),
                  gap(),
                  if (!active && !pending && widget.available)
                    FilledButton(
                        onPressed: stopping ? null : start,
                        child: const UmaLabel('Acepto y activo el GPS')),
                  gap(8),
                  OutlinedButton(
                      onPressed: stopping ? null : () => stop(force: true),
                      child: UmaLabel(active
                          ? 'Detener y retirar ubicación'
                          : pending
                              ? 'Reintentar retirada'
                              : 'Retirar posición anterior'))
                ])));
}

bool legacyPositionReceipt(Obj reply, int id, bool active) {
  final data = reply['active'] is bool ? reply : obj(reply['data']);
  return id > 0 &&
      reply['success'] != false &&
      data['active'] == active &&
      txt(data['id'] ?? data['transport_id']) == '$id';
}

List<Obj> transportLocations(Object? raw, String parent) {
  return {
    for (final row in objs(raw))
      if (validRecordId(txt(row['id'])) &&
          txt(row['parent_id']) == parent &&
          clean(row['name']).isNotEmpty)
        txt(row['id']): row
  }.values.toList();
}

class NearbyVehicle extends StatelessWidget {
  final Listing service;
  final Obj point;
  final void Function(Listing) detail;
  final UmaStore s;
  final String origin, destination;
  final int passengers;
  const NearbyVehicle(
      {super.key,
      required this.service,
      required this.point,
      required this.detail,
      required this.s,
      required this.origin,
      required this.destination,
      required this.passengers});
  @override
  Widget build(BuildContext c) {
    final seen = DateTime.fromMillisecondsSinceEpoch(
        int.parse(txt(point['seen'])) * 1000);
    final time = TimeOfDay.fromDateTime(seen).format(c);
    return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: panel(
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox.square(
                      dimension: 52, child: listingImage(service, width: 160))),
              title: Text(service.title),
              subtitle: Text([
                'Aprox. ${(point['metres'] as double).round()} m en línea recta',
                'Disponible · $time',
                clean(service.raw['service_kind']),
                if (validRecordId(txt(service.raw['seats'])))
                  '${txt(service.raw['seats'])} plazas',
                clean(service.raw['load_capacity']),
                clean(service.raw['company_name'])
              ].where((x) => x.isNotEmpty).join(' · ')),
              onTap: () => detail(service)),
          Wrap(spacing: 8, runSpacing: 6, children: [
            FilledButton(
                onPressed: () => Navigator.of(c).push(MaterialPageRoute(
                    builder: (_) => TransportRequestPage(
                        s: s,
                        category: serviceRequestCategory(service),
                        origin: origin,
                        destination: destination,
                        passengers: passengers,
                        transportId: int.parse(service.id)))),
                child: const UmaLabel('Solicitar servicio')),
            TextButton(
                onPressed: () => detail(service),
                child: const UmaLabel('Ver ficha')),
            IconButton(
                tooltip: umaLocalize(c, 'Cómo llegar · Google Maps'),
                icon: const Icon(Icons.map_outlined),
                onPressed: () => openLink(
                    c,
                    Uri.https('www.google.com', '/maps/search/', {
                      'api': '1',
                      'query': '${point['latitude']},${point['longitude']}'
                    })))
          ])
        ])));
  }
}
