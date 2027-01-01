import 'dart:typed_data';

import 'package:core_sync/core_sync.dart';
import 'package:core_sync/testing.dart';
import 'package:core_utils/core_utils.dart';
import 'package:test/test.dart';

void main() {
  syncMailboxContract(
    'InMemoryMailboxServer',
    create: () => InMemoryMailboxServer().mailbox,
    newMailboxId: const UuidV4Generator().newId,
  );

  final MailboxAccess access = MailboxAccess(mailboxId: 'm', token: 'secreto');
  final MailboxRecord record = MailboxRecord(
    deviceId: 'a',
    seq: 1,
    ciphertext: Uint8List.fromList(<int>[1]),
  );

  Matcher failsWith(MailboxFailure failure) => throwsA(
    isA<SyncMailboxException>().having(
      (SyncMailboxException error) => error.failure,
      'failure',
      failure,
    ),
  );

  group('modelo', () {
    test('rechaza valores vacíos y posiciones menores que 1', () {
      expect(
        () => MailboxAccess(mailboxId: '', token: 't'),
        throwsArgumentError,
      );
      expect(
        () => MailboxAccess(mailboxId: 'm', token: ''),
        throwsArgumentError,
      );
      expect(
        () => MailboxRecord(deviceId: '', seq: 1, ciphertext: Uint8List(0)),
        throwsArgumentError,
      );
      expect(
        () => MailboxRecord(deviceId: 'a', seq: 0, ciphertext: Uint8List(0)),
        throwsArgumentError,
      );
    });

    test('se comparan por valor y el token no sale en el texto', () {
      expect(access, MailboxAccess(mailboxId: 'm', token: 'secreto'));
      expect(access.toString(), 'MailboxAccess(m)');
    });

    test('el error dice su motivo', () {
      expect(
        const SyncMailboxException(MailboxFailure.paused, 'x').toString(),
        'SyncMailboxException(paused): x',
      );
    });
  });

  group('InMemoryMailboxServer', () {
    late InMemoryMailboxServer server;

    setUp(() async {
      server = InMemoryMailboxServer();
      await server.mailbox.create(access);
    });

    for (final MailboxFailure failure in MailboxFailure.values) {
      test('simula ${failure.name} sin guardar nada y se recupera', () async {
        server.failure = failure;
        await expectLater(
          server.mailbox.push(access, <MailboxRecord>[record]),
          failsWith(failure),
        );
        expect(server.recordsIn('m'), isEmpty);

        server.failure = null;
        await server.mailbox.push(access, <MailboxRecord>[record]);
        expect(server.recordsIn('m'), <MailboxRecord>[record]);
        expect(server.requests, 3);
      });
    }

    test('una respuesta perdida guarda, y reintentar no duplica', () async {
      server.loseNextResponse = true;
      await expectLater(
        server.mailbox.push(access, <MailboxRecord>[record]),
        failsWith(MailboxFailure.unreachable),
      );

      await server.mailbox.push(access, <MailboxRecord>[record]);

      expect(server.recordsIn('m'), <MailboxRecord>[record]);
    });

    test('wipe pierde los buzones', () async {
      server.wipe();

      await expectLater(
        server.mailbox.vector(access),
        failsWith(MailboxFailure.notFound),
      );
      expect(server.recordsIn('m'), isEmpty);
    });
  });

  group('InMemoryMailboxConnector', () {
    test('conecta con el servidor de la dirección', () async {
      final InMemoryMailboxServer server = InMemoryMailboxServer();
      final SyncMailboxConnector connector = InMemoryMailboxConnector(
        <String, InMemoryMailboxServer>{'casa': server},
      );

      await connector.connect('casa').create(access);

      expect(server.requests, 1);
    });

    test('una dirección sin servidor no responde y una vacía no vale', () {
      final SyncMailboxConnector connector = InMemoryMailboxConnector(
        const <String, InMemoryMailboxServer>{},
      );

      expect(
        connector.connect('otra').create(access),
        failsWith(MailboxFailure.unreachable),
      );
      expect(() => connector.connect(' '), throwsFormatException);
    });
  });
}
