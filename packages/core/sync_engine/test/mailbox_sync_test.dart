import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:core_sync/core_sync.dart';
import 'package:core_sync/testing.dart';
import 'package:core_utils/core_utils.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:sync_engine/testing.dart';
import 'package:test/test.dart';

import 'helpers/household.dart';

const String _address = 'https://buzon.example';

/// Dispositivos que no se ven en la red y comparten [server] como buzón.
Future<List<SimulatedDevice>> _apart(
  int count,
  InMemoryMailboxServer server, {
  FixedClock? clock,
}) async {
  final List<SimulatedDevice> devices = await household(
    count,
    clock: clock,
    advertise: false,
    servers: <String, InMemoryMailboxServer>{_address: server},
  );
  await devices.first.mailbox.setAddress(_address);
  final HouseholdInvitation invitation = await devices.first.households
      .invitation();
  for (final SimulatedDevice device in devices.skip(1)) {
    await device.households.join(invitation);
  }
  return devices;
}

Future<MailboxAccess> _accessOf(SimulatedDevice device) async =>
    (await device.households.keys())!.mailboxAccess();

Matcher _failsWith(MailboxFailure failure) => throwsA(
  isA<SyncMailboxException>().having(
    (SyncMailboxException error) => error.failure,
    'failure',
    failure,
  ),
);

Map<String, Object?> _named(String name) => <String, Object?>{'name': name};

/// Buzón cuyas peticiones no terminan nunca.
class _HungMailbox implements SyncMailbox {
  final Completer<void> requested = Completer<void>();

  Future<T> _hang<T>() {
    if (!requested.isCompleted) {
      requested.complete();
    }
    return Completer<T>().future;
  }

  @override
  Future<void> create(MailboxAccess access) => _hang();

  @override
  Future<VersionVector> vector(MailboxAccess access) => _hang();

  @override
  Future<void> push(MailboxAccess access, List<MailboxRecord> records) =>
      _hang();

  @override
  Future<List<MailboxRecord>> pull(
    MailboxAccess access,
    VersionVector known, {
    required int limit,
  }) => _hang();

  @override
  Future<void> close(MailboxAccess access) => _hang();
}

class _OneMailbox implements SyncMailboxConnector {
  _OneMailbox(this.mailbox);

  final SyncMailbox mailbox;

  @override
  SyncMailbox connect(String address) => mailbox;
}

MailboxSync _syncOf(
  SimulatedDevice device, {
  SyncMailbox? mailbox,
  int batchSize = 200,
  Duration timeout = const Duration(seconds: 5),
}) => MailboxSync(
  households: device.households,
  mailbox: mailbox == null
      ? device.mailbox
      : HouseholdMailbox(
          households: device.households,
          log: device.log,
          recorder: LocalRecorder(
            log: device.log,
            hlcClock: device.services.get<HlcClock>(),
          ),
          hlcClock: device.services.get<HlcClock>(),
          connector: _OneMailbox(mailbox),
        ),
  log: device.log,
  applier: RecordApplier(
    log: device.log,
    participants: SyncParticipants.of(device.services),
    conflicts: device.services.get<ConflictRepository>(),
    state: device.state,
    hlcClock: device.services.get<HlcClock>(),
  ),
  cipher: device.services.get<SyncCipher>(),
  batchSize: batchSize,
  timeout: timeout,
);

void main() {
  late InMemoryMailboxServer server;

  setUp(() => server = InMemoryMailboxServer());

  test('dos dispositivos que nunca coinciden se ponen al día', () async {
    final List<SimulatedDevice> devices = await _apart(2, server);
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    await a.store.put('leche', _named('Leche'));
    await b.store.put('pan', _named('Pan'));

    await a.mailboxSync.sync(_address);
    final MailboxSyncResult result = await b.mailboxSync.sync(_address);
    await a.mailboxSync.sync(_address);

    expect(result.sent, 1);
    expect(result.outcome.applied, 2, reason: 'la leche y la dirección');
    expect(result.unreadable, 0);
    expect(a.store.snapshot(), b.store.snapshot());
    expect(a.store.entities.keys, unorderedEquals(<String>['leche', 'pan']));
  });

  test('los resultados se comparan por valor', () async {
    final SimulatedDevice a = (await _apart(1, server)).single;
    await a.mailboxSync.sync(_address);

    expect(
      await a.mailboxSync.sync(_address),
      await a.mailboxSync.sync(_address),
    );
    expect(
      MailboxSetting.fromJson(const MailboxSetting(address: 'x').toJson()),
      const MailboxSetting(address: 'x'),
    );
  });

  test('sin nada nuevo hace una sola petición', () async {
    final SimulatedDevice a = (await _apart(1, server)).single;
    await a.mailboxSync.sync(_address);
    server.requests = 0;

    final MailboxSyncResult result = await a.mailboxSync.sync(_address);

    expect(server.requests, 1);
    expect(result.sent, 0);
    expect(result.outcome, ApplyOutcome.none);
  });

  test('sube y recoge por partes', () async {
    final List<SimulatedDevice> devices = await _apart(2, server);
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    for (int i = 0; i < 7; i++) {
      await a.store.put('n$i', _named('$i'));
    }

    await _syncOf(a, batchSize: 3).sync(_address);
    await _syncOf(b, batchSize: 3).sync(_address);

    expect(b.store.snapshot(), a.store.snapshot());
  });

  test('un servidor vaciado se llena con lo de todos, también de quien ya no '
      'vuelve', () async {
    final List<SimulatedDevice> devices = await _apart(3, server);
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    await a.store.put('leche', _named('Leche'));
    await a.mailboxSync.sync(_address);
    await b.mailboxSync.sync(_address);
    server.wipe();

    await b.mailboxSync.sync(_address);
    await devices[2].mailboxSync.sync(_address);

    expect(devices[2].store.entities.keys, <String>['leche']);
  });

  test('perder cualquier respuesta no pierde ni duplica cambios', () async {
    // Crear, vector, subir y recoger: se pierde una distinta cada vez.
    for (int lost = 0; lost < 6; lost++) {
      final InMemoryMailboxServer server = InMemoryMailboxServer();
      final List<SimulatedDevice> devices = await _apart(2, server);
      final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
      await a.store.put('leche', _named('Leche'));
      final _LosingMailbox mailbox = _LosingMailbox(server, lost);

      for (int attempt = 0; attempt < 3; attempt++) {
        for (final SimulatedDevice device in <SimulatedDevice>[a, b]) {
          try {
            await _syncOf(device, mailbox: mailbox).sync(_address);
          } on SyncMailboxException catch (error) {
            expect(error.failure, MailboxFailure.unreachable);
          }
        }
      }

      expect(b.store.snapshot(), a.store.snapshot(), reason: 'corte $lost');
      expect(
        server.recordsIn((await _accessOf(a)).mailboxId),
        hasLength(2),
        reason: 'corte $lost',
      );
    }
  });

  test('un fallo del servidor llega con su motivo', () async {
    final SimulatedDevice a = (await _apart(1, server)).single;
    for (final MailboxFailure failure in <MailboxFailure>[
      MailboxFailure.unreachable,
      MailboxFailure.paused,
      MailboxFailure.full,
      MailboxFailure.denied,
      MailboxFailure.closed,
    ]) {
      server.failure = failure;
      await expectLater(a.mailboxSync.sync(_address), _failsWith(failure));
    }
  });

  test('sin hogar o con una dirección inválida falla', () async {
    final SimulatedDevice a = (await _apart(1, server)).single;
    await expectLater(
      a.mailboxSync.sync(' '),
      throwsA(isA<InvalidMailboxAddressException>()),
    );

    await a.households.leave();
    await expectLater(
      a.mailboxSync.sync(_address),
      throwsA(isA<NotInHouseholdException>()),
    );
    await a.mailboxSync.closePending();
  });

  test('el servidor no ve los datos ni el id del hogar', () async {
    final SimulatedDevice a = (await _apart(1, server)).single;
    await a.store.put('leche-entera', _named('Leche entera'));
    await a.mailboxSync.sync(_address);

    final Household home = (await a.households.current())!;
    final MailboxAccess access = await _accessOf(a);
    final String stored = <String>[
      access.mailboxId,
      access.token,
      for (final MailboxRecord record in server.recordsIn(access.mailboxId))
        latin1.decode(record.ciphertext),
    ].join('|');

    expect(server.recordsIn(access.mailboxId), isNotEmpty);
    for (final String secret in <String>['leche-entera', home.id, _address]) {
      expect(stored, isNot(contains(secret)));
    }
  });

  group('expulsar', () {
    test('cierra el buzón anterior; el nuevo se llena y el expulsado no '
        'entra', () async {
      final List<SimulatedDevice> devices = await _apart(3, server);
      final SimulatedDevice a = devices[0];
      final SimulatedDevice b = devices[1];
      final SimulatedDevice expelled = devices[2];
      await a.store.put('leche', _named('Leche'));
      await a.mailboxSync.sync(_address);
      final MailboxAccess old = await _accessOf(a);

      final HouseholdInvitation invitation = await a.households.expel(
        expelled.deviceId,
      );
      await a.mailboxSync.sync(_address);
      await a.mailboxSync.closePending();
      await b.households.join(invitation);
      await b.mailboxSync.sync(_address);

      expect(b.store.entities.keys, <String>['leche']);
      expect(server.recordsIn(old.mailboxId), isEmpty);
      await expectLater(
        expelled.mailboxSync.sync(_address),
        _failsWith(MailboxFailure.closed),
      );
      final MailboxAccess current = await _accessOf(a);
      await expectLater(
        server.mailbox.vector(
          MailboxAccess(mailboxId: current.mailboxId, token: old.token),
        ),
        _failsWith(MailboxFailure.denied),
      );
    });

    test('sin internet, el cierre queda pendiente y se hace después', () async {
      final List<SimulatedDevice> devices = await _apart(2, server);
      final SimulatedDevice a = devices.first;
      await a.mailboxSync.sync(_address);
      final String householdId = (await a.households.current())!.id;
      final MailboxAccess old = await _accessOf(a);
      await a.households.expel(devices.last.deviceId);

      for (final MailboxFailure failure in <MailboxFailure>[
        MailboxFailure.unreachable,
        MailboxFailure.paused,
        MailboxFailure.full,
      ]) {
        server.failure = failure;
        await a.mailboxSync.closePending();
        expect(
          await a.households.mailboxes.closings(householdId),
          hasLength(1),
        );
      }

      server.failure = null;
      await a.mailboxSync.closePending();
      expect(await a.households.mailboxes.closings(householdId), isEmpty);
      await expectLater(
        server.mailbox.vector(old),
        _failsWith(MailboxFailure.closed),
      );
    });

    test(
      'no cierra el buzón en uso ni insiste con uno que no existe',
      () async {
        final SimulatedDevice a = (await _apart(1, server)).single;
        await a.mailboxSync.sync(_address);
        final String householdId = (await a.households.current())!.id;
        final MailboxStore store = a.households.mailboxes;
        await store.addClosing(
          householdId,
          MailboxClosing(address: _address, access: await _accessOf(a)),
        );
        await store.addClosing(
          householdId,
          MailboxClosing(
            address: _address,
            access: MailboxAccess(mailboxId: 'otro', token: 't'),
          ),
        );

        await store.addClosing(
          householdId,
          MailboxClosing(
            address: ' ',
            access: MailboxAccess(mailboxId: 'sin-servidor', token: 't'),
          ),
        );

        await a.mailboxSync.closePending();

        expect(await store.closings(householdId), isEmpty);
        await a.mailboxSync.sync(_address);
      },
    );
  });

  group('registros que no se pueden aplicar', () {
    test('uno ilegible no impide recibir los siguientes ni se descarga en '
        'cada vuelta', () async {
      final FixedClock clock = FixedClock(DateTime.utc(2026, 10, 30, 12));
      final List<SimulatedDevice> devices = await _apart(
        2,
        server,
        clock: clock,
      );
      final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
      await a.mailboxSync.sync(_address);
      // Ocupa el sitio del siguiente registro de A con algo ilegible.
      await server.mailbox.push(await _accessOf(a), <MailboxRecord>[
        MailboxRecord(
          deviceId: a.deviceId,
          seq: 2,
          ciphertext: Uint8List.fromList(List<int>.filled(64, 7)),
        ),
      ]);
      await a.store.put('leche', _named('Leche'));
      await a.store.put('pan', _named('Pan'));
      await a.mailboxSync.sync(_address);

      final MailboxSyncResult first = await b.mailboxSync.sync(_address);
      expect(first.unreadable, 1);
      expect(b.store.entities.keys, <String>['pan']);

      server.requests = 0;
      final MailboxSyncResult second = await b.mailboxSync.sync(_address);
      expect(server.requests, 1, reason: 'no lo vuelve a descargar');
      expect(second.unreadable, 1, reason: 'el problema sigue');

      clock.advance(b.mailboxSync.retrySkippedAfter);
      server.requests = 0;
      await b.mailboxSync.sync(_address);
      expect(server.requests, greaterThan(1), reason: 'lo reintenta');
    });

    test('uno de un reloj adelantado se recibe cuando llega su hora', () async {
      final FixedClock clock = FixedClock(DateTime.utc(2026, 10, 30, 12));
      final List<SimulatedDevice> devices = await _apart(
        2,
        server,
        clock: clock,
      );
      final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
      await a.mailboxSync.sync(_address);
      await b.mailboxSync.sync(_address);
      await a.log.append(<ChangeRecord>[
        ChangeRecord(
          opId: 'adelantado',
          deviceId: a.deviceId,
          seq: 2,
          collection: 'kv',
          entityId: 'leche',
          hlc: Hlc.fromDateTime(
            clock.nowUtc().add(const Duration(days: 1)),
            deviceId: a.deviceId,
          ),
          changes: <FieldChange>[ValueChange('name', 'Leche')],
        ),
      ]);
      await a.mailboxSync.sync(_address);

      final MailboxSyncResult early = await b.mailboxSync.sync(_address);
      expect(early.outcome.rejected, 1);
      expect(early.unreadable, 0);

      clock.advance(const Duration(days: 1));
      final MailboxSyncResult late = await b.mailboxSync.sync(_address);
      expect(late.outcome.applied, 1);
      expect((await b.log.vector())[a.deviceId], 2);
    });
  });

  test('un servidor que no responde se da por caído', () async {
    final SimulatedDevice a = (await _apart(1, server)).single;
    final MailboxSync sync = _syncOf(
      a,
      mailbox: _HungMailbox(),
      timeout: const Duration(milliseconds: 20),
    );

    await expectLater(
      sync.sync(_address),
      _failsWith(MailboxFailure.unreachable),
    );
  });

  test('cancel no espera a la red y deja sincronizar después', () async {
    final SimulatedDevice a = (await _apart(1, server)).single;
    final _HungMailbox hung = _HungMailbox();
    final MailboxSync sync = _syncOf(a, mailbox: hung)..cancel();

    final Future<void> running = expectLater(
      sync.sync(_address),
      throwsA(isA<SyncTransportException>()),
    );
    await hung.requested.future;
    sync
      ..cancel()
      ..cancel();
    await running.timeout(const Duration(seconds: 1));

    await a.mailboxSync.sync(_address);
  });

  test('cancelar entre dos peticiones no hace la siguiente', () async {
    final SimulatedDevice a = (await _apart(1, server)).single;
    late final MailboxSync sync;
    final _LosingMailbox mailbox = _LosingMailbox(
      server,
      -1,
      onRequest: () => sync.cancel(),
    );
    sync = _syncOf(a, mailbox: mailbox);

    await expectLater(
      sync.sync(_address),
      throwsA(isA<SyncTransportException>()),
    );
    expect(mailbox.count, 1);
  });

  group('comprobar un servidor', () {
    const String other = 'https://otro.example';

    Future<SimulatedDevice> creator(InMemoryMailboxServer checked) async =>
        (await household(
          1,
          advertise: false,
          servers: <String, InMemoryMailboxServer>{other: checked},
        )).single;

    test('no lo elige ni le sube nada, y se puede repetir', () async {
      final SimulatedDevice device = await creator(server);
      await device.store.put('pan', _named('Pan'));

      await device.mailboxSync.check(other);
      await device.mailboxSync.check(other);

      expect(await device.mailbox.address(), isNull);
      expect(
        await server.mailbox.vector(await _accessOf(device)),
        VersionVector.empty,
      );
    });

    for (final MailboxFailure failure in MailboxFailure.values) {
      test('avisa de ${failure.name}', () async {
        server.failure = failure;
        final SimulatedDevice device = await creator(server);

        await expectLater(device.mailboxSync.check(other), _failsWith(failure));
      });
    }

    test('sin respuesta, termina como sin conexión', () async {
      final SimulatedDevice device = await creator(server);

      await expectLater(
        _syncOf(
          device,
          mailbox: _HungMailbox(),
          timeout: const Duration(milliseconds: 10),
        ).check(other),
        _failsWith(MailboxFailure.unreachable),
      );
    });

    test('exige una dirección que valga y un hogar', () async {
      final SimulatedDevice device = await creator(server);
      await expectLater(
        device.mailboxSync.check(''),
        throwsA(isA<InvalidMailboxAddressException>()),
      );

      await device.households.leave();
      await expectLater(
        device.mailboxSync.check(other),
        throwsA(isA<NotInHouseholdException>()),
      );
    });
  });
}

/// Buzón de [_server] que pierde la respuesta de la petición número [_lost].
class _LosingMailbox implements SyncMailbox {
  _LosingMailbox(this._server, this._lost, {this.onRequest});

  final InMemoryMailboxServer _server;
  final int _lost;
  final void Function()? onRequest;
  int count = 0;

  SyncMailbox get _next {
    _server.loseNextResponse = count++ == _lost;
    onRequest?.call();
    return _server.mailbox;
  }

  @override
  Future<void> create(MailboxAccess access) => _next.create(access);

  @override
  Future<VersionVector> vector(MailboxAccess access) => _next.vector(access);

  @override
  Future<void> push(MailboxAccess access, List<MailboxRecord> records) =>
      _next.push(access, records);

  @override
  Future<List<MailboxRecord>> pull(
    MailboxAccess access,
    VersionVector known, {
    required int limit,
  }) => _next.pull(access, known, limit: limit);

  @override
  Future<void> close(MailboxAccess access) => _next.close(access);
}
