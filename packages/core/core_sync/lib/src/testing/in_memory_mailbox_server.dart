import '../contracts/sync_mailbox.dart';
import '../model/mailbox.dart';
import '../model/version_vector.dart';
import '../sync_exception.dart';

/// Servidor de buzones en memoria, con fallos a voluntad. Su [mailbox] cumple
/// `syncMailboxContract`.
///
/// ```dart
/// final InMemoryMailboxServer server = InMemoryMailboxServer();
/// server.failure = MailboxFailure.paused; // Supabase pausó el proyecto.
/// server.failure = null; // Vuelve a funcionar.
/// ```
class InMemoryMailboxServer {
  final Map<String, _StoredMailbox> _mailboxes = <String, _StoredMailbox>{};

  /// Si no es `null`, toda petición falla por este motivo sin hacer nada.
  MailboxFailure? failure;

  /// La siguiente petición se hace, pero quien la pidió ve un fallo de red:
  /// se cortó antes de recibir la respuesta. Se desactiva sola.
  bool loseNextResponse = false;

  /// Peticiones recibidas, también las que fallaron.
  int requests = 0;

  /// Una conexión con este servidor.
  late final SyncMailbox mailbox = _InMemoryMailbox(this);

  /// Pierde todos los buzones, también los cerrados, como un servidor que se
  /// volvió a crear desde cero.
  void wipe() => _mailboxes.clear();

  /// Lo guardado en el buzón [mailboxId], ordenado por `deviceId` y `seq`.
  List<MailboxRecord> recordsIn(String mailboxId) =>
      _mailboxes[mailboxId]?.missingFor(VersionVector.empty) ??
      const <MailboxRecord>[];

  Future<T> _handle<T>(T Function() run) async {
    requests++;
    final MailboxFailure? failure = this.failure;
    if (failure != null) {
      throw SyncMailboxException(failure, 'Fallo simulado');
    }
    final T result = run();
    if (loseNextResponse) {
      loseNextResponse = false;
      throw const SyncMailboxException(
        MailboxFailure.unreachable,
        'Respuesta perdida (simulado)',
      );
    }
    return result;
  }

  _StoredMailbox _open(MailboxAccess access) {
    final _StoredMailbox? stored = _mailboxes[access.mailboxId];
    if (stored == null) {
      throw SyncMailboxException(
        MailboxFailure.notFound,
        'No existe ${access.mailboxId}',
      );
    }
    _checkToken(stored, access);
    if (stored.closed) {
      throw SyncMailboxException(
        MailboxFailure.closed,
        '${access.mailboxId} está cerrado',
      );
    }
    return stored;
  }

  void _checkToken(_StoredMailbox stored, MailboxAccess access) {
    if (stored.token != access.token) {
      throw SyncMailboxException(
        MailboxFailure.denied,
        'Token incorrecto para ${access.mailboxId}',
      );
    }
  }
}

/// [SyncMailboxConnector] sobre servidores en memoria, por su dirección. Una
/// dirección sin servidor da un buzón que no responde.
class InMemoryMailboxConnector implements SyncMailboxConnector {
  InMemoryMailboxConnector(Map<String, InMemoryMailboxServer> servers)
    : _servers = Map<String, InMemoryMailboxServer>.of(servers);

  final Map<String, InMemoryMailboxServer> _servers;

  @override
  SyncMailbox connect(String address) {
    if (address.trim().isEmpty) {
      throw FormatException('Falta la dirección del buzón', address);
    }
    final InMemoryMailboxServer server =
        _servers[address] ??
        (InMemoryMailboxServer()..failure = MailboxFailure.unreachable);
    return server.mailbox;
  }
}

class _InMemoryMailbox implements SyncMailbox {
  const _InMemoryMailbox(this._server);

  final InMemoryMailboxServer _server;

  @override
  Future<void> create(MailboxAccess access) => _server._handle(() {
    if (_server._mailboxes.containsKey(access.mailboxId)) {
      _server._open(access);
    } else {
      _server._mailboxes[access.mailboxId] = _StoredMailbox(access.token);
    }
  });

  @override
  Future<VersionVector> vector(MailboxAccess access) =>
      _server._handle(() => _server._open(access).vector());

  @override
  Future<void> push(MailboxAccess access, List<MailboxRecord> records) =>
      _server._handle(() => _server._open(access).add(records));

  @override
  Future<List<MailboxRecord>> pull(
    MailboxAccess access,
    VersionVector known, {
    required int limit,
  }) => _server._handle(
    () => _server._open(access).missingFor(known).take(limit).toList(),
  );

  @override
  Future<void> close(MailboxAccess access) => _server._handle(() {
    final _StoredMailbox? stored = _server._mailboxes[access.mailboxId];
    if (stored != null && stored.closed) {
      _server._checkToken(stored, access);
    } else {
      _server._open(access).close();
    }
  });
}

class _StoredMailbox {
  _StoredMailbox(this.token);

  final String token;
  final Map<String, Map<int, MailboxRecord>> _byDevice =
      <String, Map<int, MailboxRecord>>{};
  bool closed = false;

  void add(List<MailboxRecord> records) {
    for (final MailboxRecord record in records) {
      _byDevice
          .putIfAbsent(record.deviceId, () => <int, MailboxRecord>{})
          .putIfAbsent(record.seq, () => record);
    }
  }

  void close() {
    closed = true;
    _byDevice.clear();
  }

  VersionVector vector() => VersionVector(<String, int>{
    for (final MapEntry<String, Map<int, MailboxRecord>> device
        in _byDevice.entries)
      device.key: _lastWithoutGaps(device.value),
  });

  List<MailboxRecord> missingFor(VersionVector known) =>
      <MailboxRecord>[
        for (final Map<int, MailboxRecord> records in _byDevice.values)
          ...records.values.where(
            (MailboxRecord record) => record.seq > known[record.deviceId],
          ),
      ]..sort((MailboxRecord a, MailboxRecord b) {
        final int byDevice = a.deviceId.compareTo(b.deviceId);
        return byDevice != 0 ? byDevice : a.seq.compareTo(b.seq);
      });

  static int _lastWithoutGaps(Map<int, MailboxRecord> records) {
    int seq = 0;
    while (records.containsKey(seq + 1)) {
      seq++;
    }
    return seq;
  }
}
