import 'dart:async';

import 'package:core_sync/core_sync.dart';
import 'package:core_sync/testing.dart';
import 'package:core_utils/core_utils.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:sync_engine/testing.dart';
import 'package:test/test.dart';

import 'helpers/household.dart';

const String _address = 'https://buzon.example';
const String _newAddress = 'https://nuevo.example';
const Duration _shortInterval = Duration(milliseconds: 20);

Map<String, Object?> _named(String name) => <String, Object?>{'name': name};

Future<SyncStatus> _statusWhere(
  SimulatedDevice device,
  bool Function(SyncStatus status) test,
) => device.controller
    .watchStatus()
    .firstWhere(test)
    .timeout(const Duration(seconds: 5));

Future<SyncStatus> _mailboxWhere(
  SimulatedDevice device,
  bool Function(MailboxStatus status) test,
) => _statusWhere(device, (SyncStatus status) {
  final MailboxStatus? mailbox = status.mailbox;
  return mailbox != null && !mailbox.syncing && test(mailbox);
});

Future<SyncStatus> _synced(SimulatedDevice device) => _mailboxWhere(
  device,
  (MailboxStatus status) => status.lastSyncAt != null && status.problem == null,
);

Future<void> _eventually(FutureOr<bool> Function() condition) async {
  final Stopwatch watch = Stopwatch()..start();
  while (!await condition()) {
    if (watch.elapsed > const Duration(seconds: 5)) {
      fail('No se cumplió a tiempo');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// Acepta cualquier dirección la primera vez y después falla.
class _BrokenConnector implements SyncMailboxConnector {
  bool _used = false;

  @override
  SyncMailbox connect(String address) {
    if (_used) {
      throw StateError('Fallo inesperado (simulado)');
    }
    _used = true;
    return InMemoryMailboxServer().mailbox;
  }
}

void main() {
  late InMemoryMailboxServer server;
  late InMemoryMailboxServer newServer;
  late InMemorySyncNetwork network;

  setUp(() {
    server = InMemoryMailboxServer();
    newServer = InMemoryMailboxServer();
    network = InMemorySyncNetwork();
  });

  /// Dispositivos con buzón y sin verse en la red de casa.
  Future<List<SimulatedDevice>> apart(
    int count, {
    Duration interval = const Duration(seconds: 30),
  }) async {
    final List<SimulatedDevice> devices = await household(
      count,
      network: network,
      advertise: false,
      servers: <String, InMemoryMailboxServer>{
        _address: server,
        _newAddress: newServer,
      },
      mailboxInterval: interval,
    );
    await devices.first.mailbox.setAddress(_address);
    final HouseholdInvitation invitation = await devices.first.households
        .invitation();
    for (final SimulatedDevice device in devices.skip(1)) {
      await device.households.join(invitation);
      network.partition(devices.first.deviceId, device.deviceId);
    }
    return devices;
  }

  test('sincroniza al arrancar, tras un cambio y cada cierto tiempo', () async {
    final List<SimulatedDevice> devices = await apart(
      2,
      interval: _shortInterval,
    );
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    await a.store.put('leche', _named('Leche'));
    await a.controller.start();
    final SyncStatus status = await _synced(a);
    expect(status.mailbox!.address, _address);
    expect(status.lastSyncAt, isNotNull);
    expect(status.pendingChanges, 0, reason: 'el buzón ya los tiene');

    await b.controller.start();
    await _eventually(() => b.store.entities.containsKey('leche'));

    await a.store.put('pan', _named('Pan'));
    await _eventually(() => b.store.entities.containsKey('pan'));
  });

  test('sin buzón no hay estado del buzón', () async {
    final SimulatedDevice a = (await household(1, advertise: false)).single;
    await a.controller.start();
    await _statusWhere(
      a,
      (SyncStatus status) => status.phase == SyncPhase.idle,
    );
    await a.controller.syncNow();

    expect(a.controller.status.mailbox, isNull);
  });

  test('al pasar a segundo plano sube lo que falta, sin esperar a la '
      'pausa entre cambios', () async {
    final SimulatedDevice a = (await apart(1)).single;
    await a.controller.start();
    await _synced(a);
    await a.store.put('leche', _named('Leche'));
    await Future<void>.delayed(Duration.zero);

    await Future.wait(<Future<void>>[
      a.controller.pause(),
      a.controller.pause(),
    ]);

    final MailboxAccess access = await (await a.households.keys())!
        .mailboxAccess();
    expect(server.recordsIn(access.mailboxId), hasLength(2));
    expect(a.controller.status.phase, SyncPhase.disabled);

    server.requests = 0;
    await a.controller.pause();
    await a.controller.syncNow();
    expect(server.requests, 0, reason: 'ya está todo subido y en pausa');

    await a.controller.resume();
    expect(server.requests, greaterThan(0));
    expect(a.controller.status.phase, SyncPhase.idle);
  });

  test('explica cada problema y se recupera solo', () async {
    final SimulatedDevice a = (await apart(1, interval: _shortInterval)).single;
    await a.controller.start();
    await _synced(a);
    for (final MailboxFailure failure in MailboxFailure.values) {
      server.failure = failure;
      if (failure == MailboxFailure.notFound) {
        // También falla al volver a crearlo.
        server.wipe();
      }
      await _mailboxWhere(
        a,
        (MailboxStatus status) => status.problem == MailboxProblem.of(failure),
      );
    }
    expect(a.controller.status.lastError, isNull);
    expect(a.controller.status.phase, SyncPhase.idle);

    server.failure = null;
    await _mailboxWhere(a, (MailboxStatus status) => status.problem == null);
  });

  test('con el servidor pausado, la red de casa sigue sincronizando', () async {
    final List<SimulatedDevice> devices = await apart(2);
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    network.healAll();
    server.failure = MailboxFailure.paused;
    await a.controller.start();
    await b.controller.start();

    await a.store.put('leche', _named('Leche'));
    await _eventually(() => b.store.entities.containsKey('leche'));

    await _mailboxWhere(
      a,
      (MailboxStatus status) => status.problem == MailboxProblem.paused,
    );
    expect(a.controller.status.lastError, isNull);
  });

  test('avisa de una dirección inválida', () async {
    final SimulatedDevice a = (await apart(1)).single;
    final String householdId = (await a.households.current())!.id;
    await a.households.mailboxes.save(
      householdId,
      const MailboxSetting(address: ' '),
    );
    await a.controller.start();
    await _mailboxWhere(
      a,
      (MailboxStatus status) => status.problem == MailboxProblem.invalidAddress,
    );
    await a.controller.stop();
  });

  test('un error inesperado no detiene la sincronización', () async {
    final SimulatedDevice a = await SimulatedDevice.create(
      'a',
      network: network,
      clock: FixedClock(DateTime.utc(2026, 10, 30, 12)),
      ids: SequentialIds(),
      mailboxes: _BrokenConnector(),
    );
    addTearDown(a.dispose);
    await a.households.create();
    await a.mailbox.setAddress(_address);

    await a.controller.start();

    await _mailboxWhere(
      a,
      (MailboxStatus status) => status.problem == MailboxProblem.unknown,
    );
    expect(a.controller.status.phase, SyncPhase.idle);
  });

  test('avisa si hay cambios ilegibles', () async {
    final List<SimulatedDevice> devices = await apart(2);
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    final MailboxAccess access = await (await a.households.keys())!
        .mailboxAccess();
    await server.mailbox.create(access);
    await server.mailbox.push(access, <MailboxRecord>[
      MailboxRecord(
        deviceId: a.deviceId,
        seq: 1,
        ciphertext: (await b.households.keys())!.recordAssociatedData('x', 1),
      ),
    ]);

    await b.controller.start();

    await _mailboxWhere(
      b,
      (MailboxStatus status) => status.problem == MailboxProblem.unreadable,
    );
  });

  test('al cambiar de servidor, quien está fuera de casa se entera y el nuevo '
      'se llena', () async {
    final List<SimulatedDevice> devices = await apart(
      2,
      interval: _shortInterval,
    );
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    await a.store.put('leche', _named('Leche'));
    await a.controller.start();
    await b.controller.start();
    await _eventually(() => b.store.entities.containsKey('leche'));

    await a.mailbox.setAddress(_newAddress);
    await _mailboxWhere(
      b,
      (MailboxStatus status) =>
          status.address == _newAddress && status.lastSyncAt != null,
    );

    final MailboxAccess access = await (await a.households.keys())!
        .mailboxAccess();
    await _eventually(() => newServer.recordsIn(access.mailboxId).length == 3);
  });

  test('al dejar de usarlo, los demás también lo dejan', () async {
    final List<SimulatedDevice> devices = await apart(
      2,
      interval: _shortInterval,
    );
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    await a.controller.start();
    await b.controller.start();
    await _synced(a);
    await _synced(b);

    await a.mailbox.setAddress(null);

    await _statusWhere(a, (SyncStatus status) => status.mailbox == null);
    await _statusWhere(b, (SyncStatus status) => status.mailbox == null);
  });

  test('cambiar de un servidor caído no impide usar el nuevo', () async {
    final SimulatedDevice a = (await apart(1)).single;
    server.failure = MailboxFailure.unreachable;
    await a.controller.start();
    await _mailboxWhere(
      a,
      (MailboxStatus status) => status.problem == MailboxProblem.unreachable,
    );

    await a.mailbox.setAddress(_newAddress);

    await _synced(a);
    expect(a.controller.status.mailbox!.address, _newAddress);
  });

  test('expulsar cambia de buzón y cierra el anterior', () async {
    final List<SimulatedDevice> devices = await apart(
      2,
      interval: _shortInterval,
    );
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    await a.controller.start();
    await b.controller.start();
    await _synced(a);
    await _synced(b);

    final HouseholdInvitation invitation = await a.households.expel('otro');

    await _mailboxWhere(
      b,
      (MailboxStatus status) => status.problem == MailboxProblem.closed,
    );
    await b.store.put('pan', _named('Pan'));
    await b.households.join(invitation);
    await _eventually(() => a.store.entities.containsKey('pan'));
  });

  test('salir del hogar deja de usar el buzón', () async {
    final SimulatedDevice a = (await apart(1, interval: _shortInterval)).single;
    await a.controller.start();
    await _synced(a);

    await a.households.leave();
    await _statusWhere(
      a,
      (SyncStatus status) =>
          status.phase == SyncPhase.disabled && status.mailbox == null,
    );
    await Future<void>.delayed(_shortInterval);
    server.requests = 0;
    await Future<void>.delayed(_shortInterval * 3);

    expect(server.requests, 0);
  });

  test('stop deja de consultar el buzón y se puede volver a empezar', () async {
    final SimulatedDevice a = (await apart(1, interval: _shortInterval)).single;
    await a.controller.start();
    await _synced(a);

    await a.controller.stop().timeout(const Duration(seconds: 1));
    server.requests = 0;
    await Future<void>.delayed(_shortInterval * 3);
    expect(server.requests, 0);

    await a.controller.start();
    await _eventually(() => server.requests > 0);
  });
}
