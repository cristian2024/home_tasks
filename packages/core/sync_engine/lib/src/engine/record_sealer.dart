import 'dart:convert';
import 'dart:typed_data';

import 'package:core_sync/core_sync.dart';

import '../household/household_keys.dart';
import '../sync_engine_exception.dart';

/// Cifra y descifra registros con la clave del hogar. Cada uno queda ligado a
/// su hogar, su época y su posición.
class RecordSealer {
  RecordSealer(this._keys, this._cipher);

  final HouseholdKeys _keys;
  final SyncCipher _cipher;

  /// [record] cifrado con [key], la de [HouseholdKeys.recordsKey].
  Future<Uint8List> seal(ChangeRecord record, Uint8List key) => _cipher.encrypt(
    Uint8List.fromList(utf8.encode(jsonEncode(record.toJson()))),
    key: key,
    associatedData: _keys.recordAssociatedData(record.deviceId, record.seq),
  );

  /// Lanza [SyncProtocolException] si no se puede leer o no es el registro
  /// [seq] de [deviceId].
  Future<ChangeRecord> open(
    Uint8List ciphertext,
    Uint8List key, {
    required String deviceId,
    required int seq,
  }) async {
    try {
      final Uint8List plain = await _cipher.decrypt(
        ciphertext,
        key: key,
        associatedData: _keys.recordAssociatedData(deviceId, seq),
      );
      final ChangeRecord record = ChangeRecord.fromJson(
        jsonDecode(utf8.decode(plain)),
      );
      if (record.deviceId != deviceId || record.seq != seq) {
        throw const FormatException('No coincide con sus datos asociados');
      }
      return record;
    } on SyncCipherException catch (error) {
      throw SyncProtocolException('Registro ilegible: ${error.message}');
    } on FormatException catch (error) {
      throw SyncProtocolException('Registro inválido: ${error.message}');
    }
  }
}
