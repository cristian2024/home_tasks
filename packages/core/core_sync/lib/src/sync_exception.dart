/// Errores de la sincronización que las implementaciones de los contratos
/// lanzan.
sealed class SyncException implements Exception {
  const SyncException(this.message);

  final String message;
}

/// No se pudo conectar, se cerró el canal o falló la red.
final class SyncTransportException extends SyncException {
  const SyncTransportException(super.message);

  @override
  String toString() => 'SyncTransportException: $message';
}

/// Un mensaje no se pudo descifrar: clave o datos asociados distintos, o
/// mensaje alterado.
final class SyncCipherException extends SyncException {
  const SyncCipherException(super.message);

  @override
  String toString() => 'SyncCipherException: $message';
}

/// Falló una operación con el buzón remoto.
final class SyncMailboxException extends SyncException {
  const SyncMailboxException(this.failure, super.message);

  final MailboxFailure failure;

  @override
  String toString() => 'SyncMailboxException(${failure.name}): $message';
}

/// Por qué falló una operación con el buzón remoto.
enum MailboxFailure {
  /// Sin red, o el servidor no responde. Se puede reintentar.
  unreachable,

  /// El servidor está pausado: alguien tiene que reactivarlo.
  paused,

  /// No queda espacio o se superó el uso permitido.
  full,

  /// El buzón no existe: no se creó o el servidor se vació.
  notFound,

  /// El token no es el del buzón.
  denied,

  /// El buzón se cerró para siempre (p. ej. al expulsar un dispositivo).
  closed,
}
