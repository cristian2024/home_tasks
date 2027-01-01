import 'dart:convert';
import 'dart:typed_data';

import 'package:core_di/core_di.dart';
import 'package:core_sync/core_sync.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sync_supabase/sync_supabase.dart';
import 'package:test/test.dart';

const String _address = 'https://abc.supabase.co#sb_publishable_x';
final MailboxAccess _access = MailboxAccess(mailboxId: 'm', token: 't');

SyncMailbox _mailbox(MockClientHandler handler) =>
    SupabaseMailboxConnector(MockClient(handler)).connect(_address);

SyncMailbox _answering(int status, String body) => _mailbox(
  (http.Request request) async =>
      http.Response.bytes(utf8.encode(body), status),
);

Matcher _failsWith(MailboxFailure failure) => throwsA(
  isA<SyncMailboxException>().having(
    (SyncMailboxException error) => error.failure,
    'failure',
    failure,
  ),
);

/// Cliente que anota si se cerró.
class _ClosableClient extends MockClient {
  _ClosableClient()
    : super((http.Request request) async => http.Response('', 204));

  bool closed = false;

  @override
  void close() {
    closed = true;
    super.close();
  }
}

void main() {
  test('llama a la función con la clave pública y el acceso', () async {
    late http.Request sent;
    final SyncMailbox mailbox = _mailbox((http.Request request) async {
      sent = request;
      return http.Response('', 204);
    });

    await mailbox.push(_access, <MailboxRecord>[
      MailboxRecord(
        deviceId: 'a',
        seq: 1,
        ciphertext: Uint8List.fromList(<int>[0, 255]),
      ),
    ]);

    expect(sent.method, 'POST');
    expect(
      sent.url,
      Uri.parse('https://abc.supabase.co/rest/v1/rpc/home_tasks_mailbox_push'),
    );
    expect(sent.headers['apikey'], 'sb_publishable_x');
    expect(sent.headers.containsKey('authorization'), isFalse);
    expect(jsonDecode(sent.body), <String, Object?>{
      'p_mailbox_id': 'm',
      'p_token': 't',
      'p_records': <Object?>[
        <String, Object?>{'device_id': 'a', 'seq': 1, 'ciphertext': 'AP8='},
      ],
    });
  });

  test('lee los registros y pide solo lo que falta', () async {
    late http.Request sent;
    final SyncMailbox mailbox = _mailbox((http.Request request) async {
      sent = request;
      return http.Response(
        '[{"device_id":"a","seq":3,"ciphertext":"AP8="}]',
        200,
      );
    });

    final List<MailboxRecord> records = await mailbox.pull(
      _access,
      VersionVector(<String, int>{'a': 2}),
      limit: 5,
    );

    expect(records, <MailboxRecord>[
      MailboxRecord(
        deviceId: 'a',
        seq: 3,
        ciphertext: Uint8List.fromList(<int>[0, 255]),
      ),
    ]);
    expect(
      jsonDecode(sent.body),
      allOf(
        containsPair('p_known', <String, Object?>{'a': 2}),
        containsPair('p_limit', 5),
      ),
    );

    await _answering(204, '').close(_access);
  });

  test('explica cada fallo', () async {
    final Map<(int, String), MailboxFailure> cases =
        <(int, String), MailboxFailure>{
          (400, '{"code":"HT001"}'): MailboxFailure.notFound,
          (400, '{"code":"HT002"}'): MailboxFailure.denied,
          (400, '{"code":"HT003"}'): MailboxFailure.closed,
          (404, '{"code":"PGRST202"}'): MailboxFailure.notFound,
          (405, '{"code":"25006"}'): MailboxFailure.full,
          (500, '{"code":"53100"}'): MailboxFailure.full,
          (402, 'exceed_db_size_quota'): MailboxFailure.full,
          (540, '<html>'): MailboxFailure.paused,
          (401, '{"message":"Invalid API key"}'): MailboxFailure.denied,
          (403, '[]'): MailboxFailure.denied,
          (429, ''): MailboxFailure.unreachable,
          (503, '{"code":7}'): MailboxFailure.unreachable,
        };
    for (final MapEntry<(int, String), MailboxFailure> entry in cases.entries) {
      final (int status, String body) = entry.key;
      await expectLater(
        _answering(status, body).create(_access),
        _failsWith(entry.value),
        reason: '$status $body',
      );
    }
  });

  test('sin red no responde', () async {
    final SyncMailbox mailbox = _mailbox(
      (http.Request request) async => throw http.ClientException('sin red'),
    );

    await expectLater(
      mailbox.vector(_access),
      _failsWith(MailboxFailure.unreachable),
    );
  });

  test(
    'una página web en lugar de la respuesta es no tener conexión',
    () async {
      for (final String body in <String>['<html>', '[]', '[{"seq":1}]', '7']) {
        if (body != '[]') {
          await expectLater(
            _answering(200, body).pull(_access, VersionVector.empty, limit: 1),
            _failsWith(MailboxFailure.unreachable),
            reason: body,
          );
        }
        await expectLater(
          _answering(200, body).vector(_access),
          _failsWith(MailboxFailure.unreachable),
          reason: body,
        );
      }
    },
  );

  test('el módulo registra el conector y cierra el cliente', () async {
    final _ClosableClient client = _ClosableClient();
    final ServiceLocator services = ServiceLocator();

    await SupabaseSyncMailbox(clientFactory: () => client).register(services);
    final SyncMailboxConnector connector = services.get<SyncMailboxConnector>();
    await connector.connect(_address).create(_access);
    expect(() => connector.connect('x'), throwsFormatException);
    expect(client.closed, isFalse);

    await services.reset();
    expect(client.closed, isTrue);
  });
}
