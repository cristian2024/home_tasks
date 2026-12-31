import 'dart:math';

import 'package:equatable/equatable.dart';

import 'ean13_encoding.dart';

/// Un número EAN-13 válido: 13 dígitos, el último de control.
class Ean13 extends Equatable {
  const Ean13._(this.digits);

  /// Valida [value]. Lanza [FormatException] si no son 13 dígitos o el de
  /// control no corresponde.
  factory Ean13.parse(String value) {
    if (!_isDigits(value, length)) {
      throw FormatException('Un EAN-13 tiene $length dígitos', value);
    }
    final String payload = value.substring(0, payloadLength);
    if (value != '$payload${checkDigitOf(payload)}') {
      throw FormatException('El dígito de control no corresponde', value, payloadLength);
    }
    return Ean13._(value);
  }

  /// Añade el dígito de control a los 12 dígitos de [payload]. Lanza
  /// [FormatException] si no son 12 dígitos.
  factory Ean13.fromPayload(String payload) => Ean13._('$payload${checkDigitOf(payload)}');

  /// Un número al azar que empieza por [prefix], con el resto de los dígitos
  /// de [random] y el de control. Lanza [FormatException] si [prefix] no son
  /// dígitos o pasa de [payloadLength].
  ///
  /// Con [internalPrefix] (por defecto), no coincide con el código de un
  /// producto comercial. Que no se repita entre los propios lo comprueba quien
  /// los guarda.
  factory Ean13.generate({required Random random, String prefix = internalPrefix}) {
    final StringBuffer payload = StringBuffer(prefix);
    while (payload.length < payloadLength) {
      payload.write(random.nextInt(10));
    }
    return Ean13.fromPayload(payload.toString());
  }

  /// [value] validado, o `null` si no es un EAN-13.
  static Ean13? tryParse(String value) {
    try {
      return Ean13.parse(value);
    } on FormatException {
      return null;
    }
  }

  /// Dígitos de un EAN-13, con el de control.
  static const int length = 13;

  /// Dígitos sin el de control.
  static const int payloadLength = length - 1;

  /// Prefijo que GS1 reserva para uso interno (20 a 29): ningún producto
  /// comercial lo lleva.
  static const String internalPrefix = '2';

  /// Primer dígito del segundo grupo de [grouped].
  static const int _secondGroupStart = 7;

  static final RegExp _digits = RegExp(r'^[0-9]+$');

  /// Dígito de control de los 12 dígitos de [payload]. Lanza
  /// [FormatException] si no son 12 dígitos.
  static int checkDigitOf(String payload) {
    if (!_isDigits(payload, payloadLength)) {
      throw FormatException('Se esperaban $payloadLength dígitos', payload);
    }
    int sum = 0;
    for (int index = 0; index < payloadLength; index++) {
      sum += int.parse(payload[index]) * (index.isEven ? 1 : 3);
    }
    return (10 - sum % 10) % 10;
  }

  static bool _isDigits(String value, int expected) => value.length == expected && _digits.hasMatch(value);

  /// Los 13 dígitos seguidos. Es lo que devuelve un lector.
  final String digits;

  /// Los dígitos como se imprimen bajo las barras: `2 034819 273650`.
  String get grouped =>
      '${digits[0]} ${digits.substring(1, _secondGroupStart)} ${digits.substring(_secondGroupStart)}';

  /// Los 95 módulos del código, de izquierda a derecha: `true` es barra y
  /// `false`, espacio. No incluye las zonas en blanco de los lados
  /// ([Ean13Layout]).
  List<bool> get modules => Ean13Encoding.modulesOf(digits);

  @override
  List<Object?> get props => <Object?>[digits];

  @override
  String toString() => digits;
}

/// Medidas del símbolo EAN-13, en módulos (el ancho de la barra más fina).
abstract final class Ean13Layout {
  /// Ancho de las barras.
  static const int moduleCount = 95;

  /// Espacio en blanco mínimo a la izquierda.
  static const int leadingQuietZone = 11;

  /// Espacio en blanco mínimo a la derecha.
  static const int trailingQuietZone = 7;

  /// Ancho total, con las zonas en blanco.
  static const int totalModules = leadingQuietZone + moduleCount + trailingQuietZone;
}
