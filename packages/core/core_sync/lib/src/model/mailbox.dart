import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import 'json.dart';

/// Lo que hace falta para usar un buzón: cuál es y la prueba de que se puede
/// entrar. Los dos salen de la clave del hogar en una época, así que solo los
/// conocen sus dispositivos.
class MailboxAccess extends Equatable {
  /// Lanza [ArgumentError] si [mailboxId] o [token] están vacíos.
  MailboxAccess({required this.mailboxId, required this.token}) {
    checkNotEmpty(mailboxId, 'mailboxId');
    checkNotEmpty(token, 'token');
  }

  /// Identificador opaco del buzón. Nunca es el id del hogar.
  final String mailboxId;

  /// Secreto que da acceso. No descifra los registros.
  final String token;

  @override
  List<Object?> get props => <Object?>[mailboxId, token];

  /// Sin el [token], para que no acabe en un registro de errores.
  @override
  String toString() => 'MailboxAccess($mailboxId)';
}

/// Un registro de cambio cifrado, tal como se guarda en un buzón. El servidor
/// solo ve de qué dispositivo es y su posición.
class MailboxRecord extends Equatable {
  /// Lanza [ArgumentError] si [deviceId] está vacío o [seq] es menor que 1.
  MailboxRecord({
    required this.deviceId,
    required this.seq,
    required Uint8List ciphertext,
  }) : ciphertext = Uint8List.fromList(ciphertext) {
    checkNotEmpty(deviceId, 'deviceId');
    if (seq < 1) {
      throw ArgumentError.value(seq, 'seq', 'Empieza en 1');
    }
  }

  final String deviceId;
  final int seq;
  final Uint8List ciphertext;

  @override
  List<Object?> get props => <Object?>[deviceId, seq, ciphertext];
}
