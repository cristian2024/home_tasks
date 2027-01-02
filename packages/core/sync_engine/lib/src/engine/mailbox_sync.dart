import 'dart:async';
import 'dart:typed_data';

import 'package:core_sync/core_sync.dart';
import 'package:core_utils/core_utils.dart';
import 'package:equatable/equatable.dart';

import '../household/household_keys.dart';
import '../household/household_mailbox.dart';
import '../household/household_service.dart';
import '../household/mailbox_store.dart';
import '../sync_engine_exception.dart';
import 'record_applier.dart';
import 'record_sealer.dart';

/// Pone al día este dispositivo con el buzón remoto del hogar: sube lo que le
/// falta al buzón, también lo de otros dispositivos, y recoge lo que falta
/// aquí.
///
/// Así un buzón vacío (nuevo, de otra época o de un servidor que se vació) se
/// llena solo.
class MailboxSync {
  MailboxSync({
    required HouseholdService households,
    required HouseholdMailbox mailbox,
    required ChangeLog log,
    required RecordApplier applier,
    required SyncCipher cipher,
    Clock clock = const SystemClock(),
    this.batchSize = 200,
    this.timeout = const Duration(seconds: 30),
    this.retrySkippedAfter = const Duration(minutes: 15),
  }) : _households = households,
       _mailbox = mailbox,
       _log = log,
       _applier = applier,
       _cipher = cipher,
       _clock = clock;

  /// Registros por petición.
  final int batchSize;

  /// Espera máxima de cada petición.
  final Duration timeout;

  /// Cada cuánto se vuelven a pedir los registros que no se pudieron aplicar.
  /// Entre tanto se saltan, para no descargar lo mismo en cada sincronización.
  final Duration retrySkippedAfter;

  final HouseholdService _households;
  final HouseholdMailbox _mailbox;
  final ChangeLog _log;
  final RecordApplier _applier;
  final SyncCipher _cipher;
  final Clock _clock;

  final Set<Completer<void>> _runs = <Completer<void>>{};
  final Map<String, _Skipped> _skipped = <String, _Skipped>{};

  /// Dirección del buzón del hogar; `null` sin buzón o sin adaptador.
  Future<String?> address() async =>
      _mailbox.isSupported ? await _mailbox.address() : null;

  /// Ver [HouseholdMailbox.watchAddress].
  Stream<String?> watchAddress() => _mailbox.isSupported
      ? _mailbox.watchAddress()
      : const Stream<String?>.empty();

  /// Corta lo que esté en curso sin esperar a la red: termina con
  /// [SyncTransportException] tras acabar el lote que esté aplicando.
  void cancel() {
    for (final Completer<void> run in _runs) {
      if (!run.isCompleted) {
        run.complete();
      }
    }
  }

  /// Sincroniza con el buzón de [address]; lo crea si no existe.
  ///
  /// Un registro que no se puede leer o aplicar no impide recibir los demás.
  ///
  /// Lanza [NotInHouseholdException] sin hogar,
  /// [InvalidMailboxAddressException] si la dirección no sirve y
  /// [SyncMailboxException] si el buzón falla.
  Future<MailboxSyncResult> sync(String address) => _run((
    Completer<void> run,
  ) async {
    final HouseholdKeys? keys = await _households.keys();
    if (keys == null) {
      throw const NotInHouseholdException();
    }
    final SyncMailbox mailbox = _connect(address);
    final MailboxAccess access = await keys.mailboxAccess();
    final Uint8List key = await keys.recordsKey();
    final RecordSealer sealer = RecordSealer(keys, _cipher);

    final VersionVector remote = await _vector(mailbox, access, run);
    // Primero sube: si la app pasa a segundo plano, es lo que no puede esperar.
    VersionVector delivered = remote;
    int sent = 0;
    while (true) {
      final List<ChangeRecord> missing = await _log.missingFor(
        delivered,
        limit: batchSize,
      );
      if (missing.isEmpty) {
        break;
      }
      final List<MailboxRecord> sealed = <MailboxRecord>[
        for (final ChangeRecord record in missing)
          MailboxRecord(
            deviceId: record.deviceId,
            seq: record.seq,
            ciphertext: await sealer.seal(record, key),
          ),
      ];
      await _request(run, () => mailbox.push(access, sealed));
      for (final ChangeRecord record in missing) {
        delivered = delivered.advance(record.deviceId, record.seq);
      }
      sent += missing.length;
    }

    final _Skipped? skipped = _recentlySkipped(access.mailboxId);
    VersionVector cursor = await _log.vector();
    if (skipped != null) {
      cursor = cursor.merge(skipped.cursor);
    }
    int unreadable = 0;
    ApplyOutcome outcome = ApplyOutcome.none;
    while (!cursor.covers(remote)) {
      final VersionVector known = cursor;
      final List<MailboxRecord> received = await _request(
        run,
        () => mailbox.pull(access, known, limit: batchSize),
      );
      if (received.isEmpty) {
        break;
      }
      final List<ChangeRecord> records = <ChangeRecord>[];
      for (final MailboxRecord record in received) {
        cursor = cursor.advance(record.deviceId, record.seq);
        try {
          records.add(
            await sealer.open(
              record.ciphertext,
              key,
              deviceId: record.deviceId,
              seq: record.seq,
            ),
          );
        } on SyncProtocolException {
          unreadable++;
        }
      }
      outcome += await _applier.apply(records);
    }
    final int totalUnreadable = unreadable + (skipped?.unreadable ?? 0);
    if (skipped != null || unreadable > 0 || outcome.rejected > 0) {
      _skipped[access.mailboxId] = _Skipped(
        cursor: cursor,
        unreadable: totalUnreadable,
        since: skipped?.since ?? _clock.nowUtc(),
      );
    }
    return MailboxSyncResult(
      delivered: delivered,
      sent: sent,
      unreadable: totalUnreadable,
      outcome: outcome,
    );
  });

  /// Comprueba que el hogar podría sincronizar con el servidor de [address],
  /// sin elegirlo: responde, acepta la clave y está preparado. Termina sin más
  /// si todo está bien.
  ///
  /// Para saberlo crea el buzón del hogar, vacío, si no existe: es la única
  /// forma de distinguir un servidor nuevo de uno sin preparar. No sube nada.
  ///
  /// Lanza [NotInHouseholdException] sin hogar,
  /// [InvalidMailboxAddressException] si la dirección no sirve y
  /// [SyncMailboxException] si el servidor falla. Con
  /// [MailboxFailure.notFound], al servidor le falta la preparación.
  Future<void> check(String address) => _run((Completer<void> run) async {
    final HouseholdKeys? keys = await _households.keys();
    if (keys == null) {
      throw const NotInHouseholdException();
    }
    await _vector(_connect(address), await keys.mailboxAccess(), run);
  });

  /// Cierra los buzones de épocas anteriores. Los que no responden quedan
  /// pendientes para la próxima vez.
  Future<void> closePending() => _run((Completer<void> run) async {
    final HouseholdKeys? keys = await _households.keys();
    if (keys == null) {
      return;
    }
    final String householdId = keys.household.id;
    final String current = (await keys.mailboxAccess()).mailboxId;
    final MailboxStore store = _households.mailboxes;
    for (final MailboxClosing closing in await store.closings(householdId)) {
      // Si la expulsión no llegó a guardarse, sigue siendo el buzón en uso.
      if (closing.access.mailboxId != current) {
        try {
          final SyncMailbox mailbox = _connect(closing.address);
          await _request(run, () => mailbox.close(closing.access));
        } on SyncMailboxException catch (error) {
          if (!_isFinal(error.failure)) {
            continue;
          }
        } on InvalidMailboxAddressException {
          // No hay servidor al que llamar: se descarta.
        }
      }
      await store.removeClosing(householdId, closing);
    }
  });

  /// Si repetir el cierre no cambiaría nada.
  static bool _isFinal(MailboxFailure failure) => switch (failure) {
    MailboxFailure.notFound ||
    MailboxFailure.denied ||
    MailboxFailure.closed => true,
    MailboxFailure.unreachable ||
    MailboxFailure.paused ||
    MailboxFailure.full => false,
  };

  SyncMailbox _connect(String address) {
    try {
      return _mailbox.connect(address);
    } on FormatException catch (error) {
      throw InvalidMailboxAddressException(error.message);
    }
  }

  Future<VersionVector> _vector(
    SyncMailbox mailbox,
    MailboxAccess access,
    Completer<void> run,
  ) async {
    try {
      return await _request(run, () => mailbox.vector(access));
    } on SyncMailboxException catch (error) {
      if (error.failure != MailboxFailure.notFound) {
        rethrow;
      }
      await _request(run, () => mailbox.create(access));
      return VersionVector.empty;
    }
  }

  _Skipped? _recentlySkipped(String mailboxId) {
    final _Skipped? skipped = _skipped[mailboxId];
    if (skipped != null &&
        _clock.nowUtc().difference(skipped.since) >= retrySkippedAfter) {
      _skipped.remove(mailboxId);
      return null;
    }
    return skipped;
  }

  Future<T> _run<T>(Future<T> Function(Completer<void> run) body) async {
    final Completer<void> run = Completer<void>();
    _runs.add(run);
    try {
      return await body(run);
    } finally {
      _runs.remove(run);
    }
  }

  /// Hace una petición con límite de tiempo. Si se cancela, no la espera.
  Future<T> _request<T>(Completer<void> run, Future<T> Function() request) {
    const SyncTransportException cancelled = SyncTransportException(
      'La sincronización se detuvo',
    );
    if (run.isCompleted) {
      return Future<T>.error(cancelled);
    }
    return Future.any(<Future<T>>[
      request().timeout(
        timeout,
        onTimeout: () => throw const SyncMailboxException(
          MailboxFailure.unreachable,
          'El servidor no responde',
        ),
      ),
      run.future.then<T>((_) => throw cancelled),
    ]);
  }
}

/// Hasta dónde se recogió un buzón pese a los registros que no se aplicaron.
class _Skipped {
  const _Skipped({
    required this.cursor,
    required this.unreadable,
    required this.since,
  });

  final VersionVector cursor;
  final int unreadable;
  final DateTime since;
}

/// Resultado de [MailboxSync.sync].
class MailboxSyncResult extends Equatable {
  const MailboxSyncResult({
    required this.delivered,
    required this.sent,
    required this.unreadable,
    required this.outcome,
  });

  /// Lo que tiene el buzón al terminar.
  final VersionVector delivered;

  /// Registros subidos.
  final int sent;

  /// Registros del buzón que no se pueden descifrar.
  final int unreadable;

  /// Lo que se aplicó de lo recogido.
  final ApplyOutcome outcome;

  @override
  List<Object?> get props => <Object?>[delivered, sent, unreadable, outcome];
}
