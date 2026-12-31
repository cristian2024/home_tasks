import 'package:core_sync/core_sync.dart';
import 'package:core_utils/core_utils.dart';

import '../household/household_keys.dart';
import '../household/household_service.dart';
import '../sync_engine_exception.dart';
import 'record_applier.dart';
import 'sync_session.dart';

/// Abre y acepta sesiones de sincronización con otros dispositivos del hogar.
class SyncEngine {
  SyncEngine({
    required HouseholdService households,
    required SyncStateRepository state,
    required ChangeLog log,
    required RecordApplier applier,
    required SyncCipher cipher,
    Clock clock = const SystemClock(),
    this.batchSize = 200,
    this.timeout = const Duration(seconds: 30),
  })  : _households = households,
        _state = state,
        _log = log,
        _applier = applier,
        _cipher = cipher,
        _clock = clock;

  final int batchSize;
  final Duration timeout;
  final HouseholdService _households;
  final SyncStateRepository _state;
  final ChangeLog _log;
  final RecordApplier _applier;
  final SyncCipher _cipher;
  final Clock _clock;

  final Set<SyncChannel> _openChannels = <SyncChannel>{};

  /// Aumenta con cada [closeSessions]: una sesión que aún estaba conectando
  /// ve que cambió y no empieza.
  int _generation = 0;

  /// Corta las sesiones en curso cerrando sus canales, también las que aún
  /// están conectando. Cada una acaba el lote que esté aplicando y termina
  /// con [SyncTransportException], como si se cortara la red; quien las lanzó
  /// espera su futuro. Las sesiones posteriores funcionan con normalidad.
  Future<void> closeSessions() async {
    _generation++;
    await Future.wait(<Future<void>>[for (final SyncChannel channel in _openChannels) channel.close()]);
  }

  /// Conecta con [endpoint] por [transport] y sincroniza. Lanza
  /// [NotInHouseholdException] sin hogar; ver [SyncSession.run] para el resto.
  Future<SyncSessionResult> syncWith(SyncTransport transport, SyncEndpoint endpoint) async {
    final int generation = _generation;
    final (DeviceIdentity device, HouseholdKeys keys) = await _context();
    return _run(await transport.connect(endpoint), device, keys, generation);
  }

  /// Sincroniza por un canal que abrió otro dispositivo. Sin hogar, lo cierra
  /// y lanza [NotInHouseholdException].
  Future<SyncSessionResult> accept(SyncChannel channel) async {
    final int generation = _generation;
    try {
      final (DeviceIdentity device, HouseholdKeys keys) = await _context();
      return await _run(channel, device, keys, generation);
    } on NotInHouseholdException {
      await channel.close();
      rethrow;
    }
  }

  Future<(DeviceIdentity, HouseholdKeys)> _context() async {
    final HouseholdKeys? keys = await _households.keys();
    final DeviceIdentity? device = await _state.readDevice();
    if (keys == null || device == null) {
      throw const NotInHouseholdException();
    }
    return (device, keys);
  }

  Future<SyncSessionResult> _run(
    SyncChannel channel,
    DeviceIdentity device,
    HouseholdKeys keys,
    int generation,
  ) async {
    if (generation != _generation) {
      await channel.close();
      throw const SyncTransportException('La sincronización se detuvo');
    }
    _openChannels.add(channel);
    final SyncSessionResult result;
    try {
      result = await SyncSession(
        channel: channel,
        device: device,
        keys: keys,
        log: _log,
        applier: _applier,
        cipher: _cipher,
        batchSize: batchSize,
        timeout: timeout,
      ).run();
    } finally {
      _openChannels.remove(channel);
    }
    await _state.savePeer(
      SyncPeer(deviceId: result.peer.deviceId, name: result.peer.name, lastSyncedAt: _clock.nowUtc()),
    );
    return result;
  }
}
