import 'dart:async';
import 'dart:math';

import 'package:core_sync/core_sync.dart';
import 'package:core_utils/core_utils.dart';

import '../engine/mailbox_sync.dart';
import '../engine/sync_engine.dart';
import '../engine/sync_session.dart';
import '../household/household_keys.dart';
import '../household/household_service.dart';
import '../sync_engine_exception.dart';
import 'mailbox_status.dart';
import 'sync_status.dart';

/// Decide cuándo sincronizar y publica el estado.
///
/// Con hogar, arranca los transportes con el anuncio de la época y sincroniza:
/// - con cada dispositivo que aparece (lo inicia el de `deviceId` menor, para
///   no abrir dos sesiones a la vez);
/// - tras un cambio local, con [debounce];
/// - con [syncNow] (el botón «Sincronizar ahora») y al volver a primer plano
///   ([resume]).
///
/// Si el hogar tiene buzón remoto, sincroniza también con él en esos momentos,
/// cada [mailboxInterval] y al pasar a segundo plano ([pause]).
///
/// Acepta las sesiones que abren los demás.
class SyncController {
  SyncController({
    required SyncEngine engine,
    required HouseholdService households,
    required ChangeLog log,
    required SyncTransports transports,
    required SyncStateRepository state,
    required HlcClock hlcClock,
    Clock clock = const SystemClock(),
    MailboxSync? mailbox,
    this.debounce = const Duration(seconds: 2),
    this.mailboxInterval = const Duration(seconds: 30),
  }) : _engine = engine,
       _households = households,
       _log = log,
       _transports = transports,
       _state = state,
       _hlcClock = hlcClock,
       _clock = clock,
       _mailbox = mailbox;

  final Duration debounce;

  /// Cada cuánto se consulta el buzón remoto con la app abierta.
  final Duration mailboxInterval;

  final SyncEngine _engine;
  final HouseholdService _households;
  final ChangeLog _log;
  final SyncTransports _transports;
  final SyncStateRepository _state;
  final HlcClock _hlcClock;
  final Clock _clock;
  final MailboxSync? _mailbox;

  final StreamController<SyncStatus> _statusChanges =
      StreamController<SyncStatus>.broadcast(sync: true);
  final List<StreamSubscription<Object?>> _subscriptions =
      <StreamSubscription<Object?>>[];
  final List<StreamSubscription<Object?>> _transportSubscriptions =
      <StreamSubscription<Object?>>[];
  final Map<String, List<SyncEndpoint>> _endpoints =
      <String, List<SyncEndpoint>>{};
  final Map<String, VersionVector> _peerVectors = <String, VersionVector>{};
  final Set<String> _syncingWith = <String>{};
  final Set<Future<void>> _runningSessions = <Future<void>>{};
  Future<void> _householdTask = Future<void>.value();
  SyncStatus _status = SyncStatus();
  Household? _household;
  bool _started = false;
  bool _paused = false;
  int _sessions = 0;
  int _ownSeq = 0;
  Timer? _debounceTimer;

  /// Con hogar, arrancado y en primer plano.
  bool _active = false;
  String? _mailboxAddress;

  /// Lo que se sabe que tiene el buzón.
  VersionVector? _mailboxVector;
  Future<void>? _mailboxTask;

  /// Algo cambió con una sincronización del buzón en curso: hay que repetirla.
  bool _mailboxAgain = false;

  /// Servidores que se dejaron de usar y aún no saben cuál es el nuevo.
  final Set<String> _formerAddresses = <String>{};
  Timer? _mailboxTimer;

  SyncStatus get status => _status;

  /// Emite el estado al escuchar y cada vez que cambia.
  Stream<SyncStatus> watchStatus() {
    late final StreamController<SyncStatus> controller;
    StreamSubscription<SyncStatus>? subscription;
    controller = StreamController<SyncStatus>(
      onListen: () {
        controller.add(_status);
        subscription = _statusChanges.stream.listen(controller.add);
      },
      onCancel: () {
        unawaited(subscription?.cancel());
        unawaited(controller.close());
      },
    );
    return controller.stream;
  }

  /// Empieza a seguir el hogar y los cambios locales. No hace nada si ya
  /// había empezado.
  Future<void> start() async {
    if (_started) {
      return;
    }
    _started = true;
    _ownSeq = (await _log.vector())[_hlcClock.deviceId];
    _subscriptions
      ..add(
        _households.watch().listen(
          (Household? household) => _onHousehold(household),
        ),
      )
      ..add(_log.watchVector().listen(_onVector));
    final MailboxSync? mailbox = _mailbox;
    if (mailbox != null) {
      _subscriptions.add(mailbox.watchAddress().listen(_onMailboxAddress));
    }
  }

  /// Detiene los transportes y deja de seguir el hogar y los cambios. Corta
  /// las sesiones en curso y espera a que terminen: al volver, nada lee ni
  /// escribe en los repositorios y se puede cerrar la base de datos. Guarda el
  /// último HLC.
  Future<void> stop() async {
    _started = false;
    _debounceTimer?.cancel();
    for (final StreamSubscription<Object?> subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    await _householdTask;
    _deactivate();
    await _stopTransports();
    _mailbox?.cancel();
    await _engine.closeSessions();
    await Future.wait(List<Future<void>>.of(_runningSessions));
    await _state.saveLastHlc(_hlcClock.last);
    _update(_status.copyWith(phase: SyncPhase.disabled));
  }

  /// La app pasa a segundo plano: detiene los transportes y sube al buzón los
  /// cambios que falten. Termina cuando están subidos o no se puede.
  Future<void> pause() async {
    _paused = true;
    _debounceTimer?.cancel();
    await _householdTask;
    _deactivate();
    await _stopTransports();
    await _state.saveLastHlc(_hlcClock.last);
    _update(_status.copyWith(phase: SyncPhase.disabled));
    final int uploaded = _mailboxVector?[_hlcClock.deviceId] ?? 0;
    if (_started && _mailboxAddress != null && uploaded < _ownSeq) {
      await _syncMailbox();
    }
  }

  void _deactivate() {
    _active = false;
    _mailboxTimer?.cancel();
  }

  /// La app vuelve a primer plano: arranca los transportes y sincroniza.
  Future<void> resume() async {
    _paused = false;
    await _onHousehold(_household);
    await syncNow();
  }

  /// Sincroniza con todos los dispositivos visibles, uno detrás de otro, y a
  /// la vez con el buzón remoto.
  Future<void> syncNow() async {
    await _householdTask;
    await Future.wait(<Future<void>>[
      _syncVisible(),
      if (_active) _syncMailbox(),
    ]);
  }

  Future<void> _syncVisible() async {
    for (final SyncTransport transport in _transports.all) {
      for (final SyncEndpoint endpoint in List<SyncEndpoint>.of(
        _endpoints[transport.id] ?? const <SyncEndpoint>[],
      )) {
        await _syncWith(transport, endpoint);
      }
    }
  }

  Future<void> _onHousehold(Household? household) {
    if (household != _household) {
      // Lo que esté en curso usa la clave anterior.
      _mailbox?.cancel();
      _mailboxVector = null;
      _formerAddresses.clear();
    }
    _household = household;
    if (household == null) {
      _mailboxAddress = null;
      _updateMailboxAddress();
    }
    return _householdTask = _householdTask.then((_) async {
      _deactivate();
      await _stopTransports();
      final HouseholdKeys? keys = household == null
          ? null
          : await _households.keys();
      if (!_started || _paused || keys == null) {
        _update(_status.copyWith(phase: SyncPhase.disabled));
        return;
      }
      final DeviceIdentity device = (await _state.readDevice())!;
      final SyncAdvertisement advertisement = SyncAdvertisement(
        discoveryId: await keys.discoveryId(),
        deviceId: device.deviceId,
        deviceName: device.name,
      );
      for (final SyncTransport transport in _transports.all) {
        _transportSubscriptions
          ..add(
            transport.incoming.listen(
              (SyncChannel channel) => _accept(channel),
            ),
          )
          ..add(
            transport.watchEndpoints().listen(
              (List<SyncEndpoint> endpoints) =>
                  _onEndpoints(transport, endpoints),
            ),
          );
        await transport.start(advertisement);
      }
      _update(
        _status.copyWith(
          phase: _sessions > 0 ? SyncPhase.syncing : SyncPhase.idle,
        ),
      );
      _active = true;
      await _loadMailbox();
    });
  }

  Future<void> _stopTransports() async {
    for (final StreamSubscription<Object?> subscription
        in _transportSubscriptions) {
      unawaited(subscription.cancel());
    }
    _transportSubscriptions.clear();
    _endpoints.clear();
    for (final SyncTransport transport in _transports.all) {
      await transport.stop();
    }
    _update(_status.copyWith(visibleDevices: const <SyncEndpoint>[]));
  }

  void _onEndpoints(SyncTransport transport, List<SyncEndpoint> endpoints) {
    final Set<String> known = <String>{
      for (final SyncEndpoint endpoint
          in _endpoints[transport.id] ?? const <SyncEndpoint>[])
        endpoint.deviceId,
    };
    _endpoints[transport.id] = endpoints;
    _update(
      _status.copyWith(
        visibleDevices: <SyncEndpoint>[
          for (final List<SyncEndpoint> list in _endpoints.values) ...list,
        ],
      ),
    );
    for (final SyncEndpoint endpoint in endpoints) {
      if (!known.contains(endpoint.deviceId) &&
          _hlcClock.deviceId.compareTo(endpoint.deviceId) < 0) {
        unawaited(_syncWith(transport, endpoint));
      }
    }
  }

  void _onVector(VersionVector vector) {
    final int ownSeq = vector[_hlcClock.deviceId];
    if (ownSeq <= _ownSeq) {
      return;
    }
    _ownSeq = ownSeq;
    _updatePending();
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () => unawaited(syncNow()));
  }

  Future<void> _syncWith(SyncTransport transport, SyncEndpoint endpoint) async {
    if (!_started || !_syncingWith.add(endpoint.deviceId)) {
      return;
    }
    try {
      await _session(() => _engine.syncWith(transport, endpoint));
    } finally {
      _syncingWith.remove(endpoint.deviceId);
    }
  }

  Future<void> _accept(SyncChannel channel) =>
      _session(() => _engine.accept(channel));

  Future<void> _session(Future<SyncSessionResult> Function() run) =>
      _track(_runSession(run));

  /// Anota [task] para que [stop] la espere.
  Future<void> _track(Future<void> task) {
    late final Future<void> tracked;
    tracked = task.whenComplete(() => _runningSessions.remove(tracked));
    _runningSessions.add(tracked);
    return tracked;
  }

  Future<void> _runSession(Future<SyncSessionResult> Function() run) async {
    _sessions++;
    _update(_status.copyWith(phase: SyncPhase.syncing));
    SyncErrorKind? error;
    try {
      final SyncSessionResult result = await run();
      _peerVectors[result.peer.deviceId] = result.remoteVector.merge(
        result.localVector,
      );
      _update(_status.copyWith(lastSyncAt: _clock.nowUtc()));
    } on SyncTransportException {
      // Si se detuvo, el corte es nuestro: no es un error que mostrar.
      error = _started ? SyncErrorKind.transport : null;
    } on SyncAuthenticationException {
      error = SyncErrorKind.authentication;
    } on SyncProtocolException {
      error = SyncErrorKind.protocol;
    } on NotInHouseholdException {
      error = null;
    } on Object {
      error = SyncErrorKind.unknown;
    } finally {
      _sessions--;
    }
    _updatePending();
    _update(
      _status.copyWith(
        phase: _sessions > 0
            ? SyncPhase.syncing
            : (_active ? SyncPhase.idle : SyncPhase.disabled),
        lastError: () => error,
      ),
    );
  }

  void _updatePending() {
    final List<VersionVector> delivered = <VersionVector>[
      ..._peerVectors.values,
      ?_mailboxVector,
    ];
    if (delivered.isEmpty) {
      return;
    }
    final int deliveredSeq = delivered
        .map((VersionVector vector) => vector[_hlcClock.deviceId])
        .reduce(max);
    _update(_status.copyWith(pendingChanges: max(0, _ownSeq - deliveredSeq)));
  }

  Future<void> _loadMailbox() async {
    final String? address = await _mailbox?.address();
    if (!_active) {
      return;
    }
    _mailboxAddress = address;
    _updateMailboxAddress();
    _mailboxTimer?.cancel();
    if (address == null) {
      return;
    }
    _mailboxTimer = Timer.periodic(
      mailboxInterval,
      (_) => unawaited(_syncMailbox()),
    );
    unawaited(_syncMailbox());
  }

  /// Estado del buzón con la dirección actual. Si es la misma, lo conserva.
  void _updateMailboxAddress() {
    final String? address = _mailboxAddress;
    if (_status.mailbox?.address != address) {
      _update(
        _status.copyWith(
          mailbox: () =>
              address == null ? null : MailboxStatus(address: address),
        ),
      );
    }
  }

  void _onMailboxAddress(String? address) {
    final String? former = _mailboxAddress;
    if (!_active || address == former) {
      return;
    }
    _mailboxAddress = address;
    _mailboxVector = null;
    if (former != null &&
        (_household?.isCreator(_hlcClock.deviceId) ?? false)) {
      // Quien solo sincroniza por ahí no se enteraría del cambio.
      _formerAddresses.add(former);
      unawaited(_syncMailbox());
    }
    unawaited(_loadMailbox());
  }

  /// Sincroniza con el buzón. Si ya lo está haciendo, lo repite al acabar y
  /// devuelve el mismo futuro.
  Future<void> _syncMailbox() {
    final Future<void>? running = _mailboxTask;
    if (running != null) {
      _mailboxAgain = true;
      return running;
    }
    return _mailboxTask = _track(
      Future<void>.microtask(_runMailbox),
    ).whenComplete(() => _mailboxTask = null);
  }

  Future<void> _runMailbox() async {
    final MailboxSync? mailbox = _mailbox;
    do {
      _mailboxAgain = false;
      final String? address = _mailboxAddress;
      if (mailbox != null && _started && address != null) {
        await _syncWithMailbox(mailbox, address);
      }
      while (mailbox != null && _started && _formerAddresses.isNotEmpty) {
        final String former = _formerAddresses.first;
        _formerAddresses.remove(former);
        await _sayGoodbye(mailbox, former);
      }
    } while (_mailboxAgain && _started);
  }

  Future<void> _syncWithMailbox(MailboxSync mailbox, String address) async {
    final Household? household = _household;
    _updateMailbox(
      address,
      (MailboxStatus status) => status.copyWith(syncing: true),
    );
    MailboxProblem? problem;
    try {
      final MailboxSyncResult result = await mailbox.sync(address);
      if (household == _household && address == _mailboxAddress) {
        _mailboxVector = result.delivered;
        _updatePending();
        final DateTime now = _clock.nowUtc();
        _update(_status.copyWith(lastSyncAt: now));
        _updateMailbox(
          address,
          (MailboxStatus status) => status.copyWith(lastSyncAt: now),
        );
      }
      problem = result.unreadable > 0 ? MailboxProblem.unreadable : null;
      await mailbox.closePending();
    } on SyncMailboxException catch (error) {
      problem = MailboxProblem.of(error.failure);
    } on InvalidMailboxAddressException {
      problem = MailboxProblem.invalidAddress;
    } on SyncTransportException {
      // El corte es nuestro (se detuvo o cambió el hogar): no es un problema.
      problem = null;
    } on NotInHouseholdException {
      problem = null;
    } on Object {
      problem = MailboxProblem.unknown;
    }
    _updateMailbox(
      address,
      (MailboxStatus status) =>
          status.copyWith(syncing: false, problem: () => problem),
    );
  }

  /// Deja en un servidor que ya no se usa el cambio de dirección. Si no
  /// responde, los demás la reciben en casa o con el QR.
  Future<void> _sayGoodbye(MailboxSync mailbox, String address) async {
    try {
      await mailbox.sync(address);
    } on Object {
      // Lo mismo da por qué: ya no es el servidor del hogar.
    }
  }

  /// Cambia el estado del buzón si sigue siendo el de [address].
  void _updateMailbox(
    String address,
    MailboxStatus Function(MailboxStatus status) change,
  ) {
    final MailboxStatus? mailbox = _status.mailbox;
    if (mailbox != null && mailbox.address == address) {
      _update(_status.copyWith(mailbox: () => change(mailbox)));
    }
  }

  void _update(SyncStatus status) {
    if (status == _status) {
      return;
    }
    _status = status;
    _statusChanges.add(status);
  }
}
