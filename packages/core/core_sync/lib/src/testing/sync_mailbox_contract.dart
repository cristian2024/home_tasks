import 'dart:async';
import 'dart:typed_data';

import 'package:test/test.dart';

import '../contracts/sync_mailbox.dart';
import '../model/mailbox.dart';
import '../model/version_vector.dart';
import '../sync_exception.dart';

/// Da una conexión con un servidor para un test.
typedef SyncMailboxFactory = FutureOr<SyncMailbox> Function();

/// Da un id de buzón que el servidor no haya visto. Contra un servidor real,
/// que conserva los buzones entre tests, debe ser distinto cada vez.
typedef MailboxIdFactory = String Function();

/// Tests de contrato de [SyncMailbox]. Toda implementación debe pasarlos.
///
/// ```dart
/// syncMailboxContract(
///   'InMemoryMailboxServer',
///   create: () => InMemoryMailboxServer().mailbox,
///   newMailboxId: const UuidV4Generator().newId,
/// );
/// ```
void syncMailboxContract(
  String implementation, {
  required SyncMailboxFactory create,
  required MailboxIdFactory newMailboxId,
}) {
  group('SyncMailbox ($implementation)', () {
    const int allRecords = 1000;
    late SyncMailbox mailbox;
    late MailboxAccess access;
    late MailboxAccess intruder;

    MailboxRecord record(String deviceId, int seq, {int content = 7}) =>
        MailboxRecord(
          deviceId: deviceId,
          seq: seq,
          ciphertext: Uint8List.fromList(<int>[0, 255, content, seq]),
        );

    Future<List<MailboxRecord>> pullAll(MailboxAccess access) =>
        mailbox.pull(access, VersionVector.empty, limit: allRecords);

    Matcher failsWith(MailboxFailure failure) => throwsA(
      isA<SyncMailboxException>().having(
        (SyncMailboxException error) => error.failure,
        'failure',
        failure,
      ),
    );

    Future<void> expectAllFail(
      MailboxAccess access,
      MailboxFailure failure,
    ) async {
      await expectLater(mailbox.vector(access), failsWith(failure));
      await expectLater(pullAll(access), failsWith(failure));
      await expectLater(
        mailbox.push(access, <MailboxRecord>[record('a', 1)]),
        failsWith(failure),
      );
    }

    setUp(() async {
      mailbox = await create();
      final String mailboxId = newMailboxId();
      access = MailboxAccess(mailboxId: mailboxId, token: 'token-1');
      intruder = MailboxAccess(mailboxId: mailboxId, token: 'token-2');
    });

    test('sin crear no existe', () async {
      await expectAllFail(access, MailboxFailure.notFound);
      await expectLater(
        mailbox.close(access),
        failsWith(MailboxFailure.notFound),
      );
    });

    test('recién creado está vacío', () async {
      await mailbox.create(access);

      expect(await mailbox.vector(access), VersionVector.empty);
      expect(await pullAll(access), isEmpty);
    });

    test('devuelve los registros tal cual, por dispositivo y seq', () async {
      await mailbox.create(access);

      await mailbox.push(access, <MailboxRecord>[
        record('b', 1),
        record('a', 2),
        record('a', 1),
      ]);

      expect(await pullAll(access), <MailboxRecord>[
        record('a', 1),
        record('a', 2),
        record('b', 1),
      ]);
      expect(
        await mailbox.vector(access),
        VersionVector(<String, int>{'a': 2, 'b': 1}),
      );
    });

    test('crearlo otra vez conserva lo que tenía', () async {
      await mailbox.create(access);
      await mailbox.push(access, <MailboxRecord>[record('a', 1)]);

      await mailbox.create(access);

      expect(await pullAll(access), <MailboxRecord>[record('a', 1)]);
    });

    test('repetir un envío no duplica y conserva el primero', () async {
      await mailbox.create(access);
      await mailbox.push(access, <MailboxRecord>[record('a', 1)]);

      await mailbox.push(access, <MailboxRecord>[
        record('a', 1, content: 9),
        record('a', 2),
      ]);

      expect(await pullAll(access), <MailboxRecord>[
        record('a', 1),
        record('a', 2),
      ]);
    });

    test('un envío vacío no cambia nada', () async {
      await mailbox.create(access);

      await mailbox.push(access, const <MailboxRecord>[]);

      expect(await pullAll(access), isEmpty);
    });

    test('el vector se queda en el último seq sin huecos', () async {
      await mailbox.create(access);
      await mailbox.push(access, <MailboxRecord>[
        record('a', 1),
        record('a', 3),
        record('b', 2),
      ]);
      expect(
        await mailbox.vector(access),
        VersionVector(<String, int>{'a': 1}),
      );

      await mailbox.push(access, <MailboxRecord>[record('a', 2)]);
      expect(
        await mailbox.vector(access),
        VersionVector(<String, int>{'a': 3}),
      );
    });

    test(
      'pull devuelve solo lo que falta y se puede leer por partes',
      () async {
        await mailbox.create(access);
        await mailbox.push(access, <MailboxRecord>[
          for (int seq = 1; seq <= 3; seq++) record('a', seq),
          record('b', 1),
        ]);

        final VersionVector known = VersionVector(<String, int>{
          'a': 1,
          'c': 5,
        });
        expect(await mailbox.pull(access, known, limit: 2), <MailboxRecord>[
          record('a', 2),
          record('a', 3),
        ]);
        expect(
          await mailbox.pull(access, known.advance('a', 3), limit: 2),
          <MailboxRecord>[record('b', 1)],
        );
      },
    );

    test('con otro token no se entra', () async {
      await mailbox.create(access);
      await mailbox.push(access, <MailboxRecord>[record('a', 1)]);

      await expectAllFail(intruder, MailboxFailure.denied);
      await expectLater(
        mailbox.create(intruder),
        failsWith(MailboxFailure.denied),
      );
      await expectLater(
        mailbox.close(intruder),
        failsWith(MailboxFailure.denied),
      );
      expect(await pullAll(access), <MailboxRecord>[record('a', 1)]);
    });

    test('los buzones no se mezclan', () async {
      final MailboxAccess other = MailboxAccess(
        mailboxId: newMailboxId(),
        token: 'token-1',
      );
      await mailbox.create(access);
      await mailbox.create(other);

      await mailbox.push(access, <MailboxRecord>[record('a', 1)]);

      expect(await pullAll(other), isEmpty);
    });

    test('cerrado no se puede usar ni volver a crear', () async {
      await mailbox.create(access);
      await mailbox.push(access, <MailboxRecord>[record('a', 1)]);

      await mailbox.close(access);
      await mailbox.close(access);

      await expectAllFail(access, MailboxFailure.closed);
      await expectLater(
        mailbox.create(access),
        failsWith(MailboxFailure.closed),
      );
      await expectLater(
        mailbox.close(intruder),
        failsWith(MailboxFailure.denied),
      );
    });
  });
}
