import '../model/mailbox.dart';
import '../model/version_vector.dart';

/// Buzón remoto de un hogar: un dispositivo deja sus cambios cifrados y los
/// demás los recogen después, sin coincidir encendidos.
///
/// No es un `SyncTransport`: aquel une a dos dispositivos que hablan a la vez
/// y se autentican entre ellos. Un buzón solo guarda y devuelve.
///
/// Todas las operaciones lanzan `SyncMailboxException` si fallan. Repetir
/// cualquiera es seguro: si se pierde la respuesta, basta con reintentar.
abstract interface class SyncMailbox {
  /// Crea el buzón de [access], vacío. No hace nada si ya existe con el mismo
  /// token. Falla con `denied` si existe con otro y con `closed` si se cerró.
  Future<void> create(MailboxAccess access);

  /// Por dispositivo, el mayor `seq` hasta el que el buzón tiene todos sus
  /// registros desde el 1. Falla con `notFound` si el buzón no existe.
  Future<VersionVector> vector(MailboxAccess access);

  /// Guarda [records], todos o ninguno. De una posición ya ocupada conserva
  /// el primero que llegó.
  Future<void> push(MailboxAccess access, List<MailboxRecord> records);

  /// Registros que [known] no incluye, ordenados por `deviceId` y `seq`; como
  /// mucho [limit].
  Future<List<MailboxRecord>> pull(
    MailboxAccess access,
    VersionVector known, {
    required int limit,
  });

  /// Borra los registros y cierra el buzón para siempre: a partir de ahí todo
  /// falla con `closed`. No hace nada si ya estaba cerrado.
  Future<void> close(MailboxAccess access);
}

/// Da el buzón que hay en una dirección. Lo registra el adaptador; la
/// dirección la escribe el usuario, así que puede cambiar con la app abierta.
abstract interface class SyncMailboxConnector {
  /// No usa la red. Lanza [FormatException] si [address] no es una dirección
  /// que este adaptador entienda.
  SyncMailbox connect(String address);
}
