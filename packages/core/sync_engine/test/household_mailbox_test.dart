import 'package:core_sync/core_sync.dart';
import 'package:core_sync/testing.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:sync_engine/testing.dart';
import 'package:test/test.dart';

import 'helpers/household.dart';

const String _first = 'https://uno.example';
const String _second = 'https://dos.example';

Future<List<SimulatedDevice>> _devices(int count) => household(
  count,
  servers: <String, InMemoryMailboxServer>{
    _first: InMemoryMailboxServer(),
    _second: InMemoryMailboxServer(),
  },
);

ChangeRecord _addressRecord(
  SimulatedDevice author,
  Household home, {
  required Object? value,
  int seq = 1,
  int wallTime = 1,
}) => ChangeRecord(
  opId: '${author.deviceId}-$seq',
  deviceId: author.deviceId,
  seq: seq,
  collection: HouseholdMailbox.collection,
  entityId: home.id,
  hlc: Hlc(wallTime: wallTime, counter: 0, deviceId: author.deviceId),
  changes: <FieldChange>[ValueChange(HouseholdMailbox.addressField, value)],
);

void main() {
  test(
    'el creador elige la dirección y los demás la reciben en casa',
    () async {
      final List<SimulatedDevice> devices = await _devices(2);
      final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
      expect(await a.mailbox.address(), isNull);

      await a.mailbox.setAddress('  $_first ');
      await a.syncWith(b);
      expect(await b.mailbox.address(), _first);

      await a.mailbox.setAddress(_second);
      await a.syncWith(b);
      expect(await b.mailbox.address(), _second);

      await a.mailbox.setAddress('');
      await a.syncWith(b);
      expect(await a.mailbox.address(), isNull);
      expect(await b.mailbox.address(), isNull);
    },
  );

  test('elegir la misma no registra otro cambio', () async {
    final SimulatedDevice a = (await _devices(1)).single;
    await a.mailbox.setAddress(_first);
    final VersionVector before = await a.log.vector();

    await a.mailbox.setAddress(_first);

    expect(await a.log.vector(), before);
  });

  test('solo la elige el creador, en un hogar y con un adaptador que la '
      'entienda', () async {
    final List<SimulatedDevice> devices = await _devices(2);
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    await expectLater(
      b.mailbox.setAddress(_first),
      throwsA(isA<NotHouseholdCreatorException>()),
    );

    await a.households.leave();
    expect(await a.mailbox.address(), isNull);
    await expectLater(
      a.mailbox.setAddress(_first),
      throwsA(isA<NotInHouseholdException>()),
    );

    final SimulatedDevice without = (await household(1)).single;
    expect(without.mailbox.isSupported, isFalse);
    expect(await without.mailboxSync.address(), isNull);
    expect(await without.mailboxSync.watchAddress().isEmpty, isTrue);
    await expectLater(without.mailbox.setAddress(_first), throwsStateError);
  });

  test('avisa de los cambios', () async {
    final SimulatedDevice a = (await _devices(1)).single;
    final Future<void> changes = expectLater(
      a.mailboxSync.watchAddress(),
      emitsInOrder(<Object?>[emitsThrough(_first), emitsThrough(isNull)]),
    );

    await a.mailbox.setAddress(_first);
    await Future<void>.delayed(Duration.zero);
    await a.mailbox.setAddress(null);

    await changes;
  });

  test('una más vieja, de otro dispositivo, de otro hogar o que no es texto '
      'no cuenta', () async {
    final List<SimulatedDevice> devices = await _devices(2);
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    final Household home = (await a.households.current())!;
    await b.mailbox.applyRemote(<ChangeRecord>[
      _addressRecord(a, home, value: _first, wallTime: 5),
    ]);

    await b.mailbox.applyRemote(<ChangeRecord>[
      _addressRecord(a, home, value: _second, wallTime: 4),
      _addressRecord(b, home, value: _second, wallTime: 9),
      _addressRecord(
        a,
        Household(id: 'otro', epoch: 1, creatorDeviceId: a.deviceId),
        value: _second,
        wallTime: 9,
      ),
      _addressRecord(a, home, value: 7, wallTime: 9),
    ]);
    expect(await b.mailbox.address(), _first);

    await b.households.leave();
    await b.mailbox.applyRemote(<ChangeRecord>[
      _addressRecord(a, home, value: _second, wallTime: 10),
    ]);
    expect(await b.mailbox.address(), isNull);
  });

  test('encuentra la que llegó cuando la app aún no la entendía', () async {
    final List<SimulatedDevice> devices = await _devices(2);
    final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
    final Household home = (await a.households.current())!;
    // La versión anterior solo la guardaba en el registro de cambios.
    await b.log.append(<ChangeRecord>[
      _addressRecord(a, home, value: _first, wallTime: 1),
      _addressRecord(a, home, value: _second, seq: 2, wallTime: 2),
    ]);
    await b.store.put('pan', <String, Object?>{'name': 'Pan'});

    expect(await b.mailbox.address(), _second);
  });

  group('invitación', () {
    test('lleva la dirección, y unirse la adopta', () async {
      final List<SimulatedDevice> devices = await _devices(2);
      final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
      await a.mailbox.setAddress(_first);
      final HouseholdInvitation invitation = HouseholdInvitation.parse(
        (await a.households.invitation()).encode(),
      );
      expect(invitation.relayUrl, _first);

      // Ya estaba en el hogar, en la misma época.
      await b.households.join(invitation);
      expect(await b.mailbox.address(), _first);

      await b.households.leave();
      expect(await b.mailbox.address(), isNull);
      await b.households.join(invitation);
      expect(await b.mailbox.address(), _first);
    });

    test('una sin dirección conserva la que hay; un cambio posterior '
        'gana', () async {
      final List<SimulatedDevice> devices = await _devices(2);
      final (SimulatedDevice a, SimulatedDevice b) = (devices[0], devices[1]);
      final HouseholdInvitation without = await a.households.invitation();
      await a.mailbox.setAddress(_first);
      await b.households.join(await a.households.invitation());

      await b.households.join(without);
      expect(await b.mailbox.address(), _first);

      await a.mailbox.setAddress(_second);
      await a.syncWith(b);
      expect(await b.mailbox.address(), _second);
    });

    test('la de expulsar también la lleva', () async {
      final List<SimulatedDevice> devices = await _devices(2);
      await devices.first.mailbox.setAddress(_first);

      final HouseholdInvitation invitation = await devices.first.households
          .expel(devices.last.deviceId);

      expect(invitation.relayUrl, _first);
    });
  });
}
