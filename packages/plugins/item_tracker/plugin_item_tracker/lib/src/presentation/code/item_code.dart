import 'dart:convert';

import 'package:ean13/ean13.dart';
import 'package:equatable/equatable.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

/// Un identificador que se puede volver a dibujar: cualquier QR y los códigos
/// de barras EAN-13 (y UPC-A, que es un EAN-13 que empieza por 0).
class ItemCode extends Equatable {
  const ItemCode._(this.type, this.value, this.ean13);

  /// El código de un identificador, o `null` si no se puede dibujar.
  static ItemCode? of({required String rawValue, required IdentifierType type}) {
    switch (type) {
      case IdentifierType.nfc:
        return null;
      case IdentifierType.qr:
        return utf8.encode(rawValue).length > _maxQrBytes ? null : ItemCode._(type, rawValue, null);
      case IdentifierType.barcode:
        final Ean13? ean13 = Ean13.tryParse(rawValue) ?? Ean13.tryParse('0$rawValue');
        return ean13 == null ? null : ItemCode._(type, rawValue, ean13);
    }
  }

  /// Lo que cabe en un QR con la corrección de errores por defecto.
  static const int _maxQrBytes = 2331;

  final IdentifierType type;
  final String value;

  /// Las barras; `null` en un QR.
  final Ean13? ean13;

  /// [value] como se lee: los EAN-13, agrupados.
  String get caption => formatIdentifierValue(value);

  @override
  List<Object?> get props => <Object?>[type, value];
}

/// Agrupa los EAN-13 como se imprimen (`2 034819 273650`). El resto de
/// valores queda igual.
String formatIdentifierValue(String value) => Ean13.tryParse(value)?.grouped ?? value;

/// Lo que alguien escribió en un campo, sin los espacios de alrededor. Un
/// EAN-13 puede ir agrupado, tal como se lee en su etiqueta.
String parseIdentifierValue(String typed) => Ean13.tryParse(typed.replaceAll(' ', ''))?.digits ?? typed.trim();
