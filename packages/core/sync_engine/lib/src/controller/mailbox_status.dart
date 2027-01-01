import 'package:core_sync/core_sync.dart';
import 'package:equatable/equatable.dart';

/// Por qué no funciona el buzón remoto, para explicarlo en la UI.
enum MailboxProblem {
  /// Sin internet, o el servidor no responde.
  unreachable,

  /// El servidor está pausado: alguien tiene que reactivarlo.
  paused,

  /// El servidor no tiene espacio o superó su uso permitido.
  full,

  /// El buzón desapareció a mitad; se vuelve a crear en el siguiente intento.
  notFound,

  /// El servidor no acepta la clave de este hogar.
  denied,

  /// El creador expulsó a un dispositivo: hay que volver a escanear el QR.
  closed,

  /// La dirección no es válida.
  invalidAddress,

  /// Hay cambios que no se pueden descifrar; los demás sí se recibieron.
  unreadable,

  /// Cualquier otro.
  unknown;

  factory MailboxProblem.of(MailboxFailure failure) => switch (failure) {
    MailboxFailure.unreachable => MailboxProblem.unreachable,
    MailboxFailure.paused => MailboxProblem.paused,
    MailboxFailure.full => MailboxProblem.full,
    MailboxFailure.notFound => MailboxProblem.notFound,
    MailboxFailure.denied => MailboxProblem.denied,
    MailboxFailure.closed => MailboxProblem.closed,
  };
}

/// Estado visible de la sincronización con el buzón remoto.
class MailboxStatus extends Equatable {
  MailboxStatus({
    required this.address,
    this.syncing = false,
    DateTime? lastSyncAt,
    this.problem,
  }) : lastSyncAt = lastSyncAt?.toUtc();

  /// Dirección del servidor.
  final String address;

  final bool syncing;

  /// Última vez que terminó bien desde que arrancó la app, en UTC.
  final DateTime? lastSyncAt;

  /// Problema del último intento, o `null` si terminó bien.
  final MailboxProblem? problem;

  MailboxStatus copyWith({
    bool? syncing,
    DateTime? lastSyncAt,
    MailboxProblem? Function()? problem,
  }) => MailboxStatus(
    address: address,
    syncing: syncing ?? this.syncing,
    lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    problem: problem == null ? this.problem : problem(),
  );

  @override
  List<Object?> get props => <Object?>[address, syncing, lastSyncAt, problem];
}
