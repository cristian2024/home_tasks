/// Codificación en barras de un EAN-13 (ISO/IEC 15420).
///
/// El primer dígito no tiene barras propias: lo dice qué juego (L o G) usa
/// cada uno de los seis dígitos siguientes. Los seis últimos usan el juego R.
abstract final class Ean13Encoding {
  static const String _guard = '101';
  static const String _centerGuard = '01010';

  /// Dígitos de cada mitad del símbolo.
  static const int _half = 6;

  /// Juego L de cada dígito. El R es su complemento y el G, el R al revés.
  static const List<String> _left = <String>[
    '0001101',
    '0011001',
    '0010011',
    '0111101',
    '0100011',
    '0110001',
    '0101111',
    '0111011',
    '0110111',
    '0001011',
  ];

  /// Juego de cada dígito de la mitad izquierda, según el primer dígito.
  static const List<String> _parity = <String>[
    'LLLLLL',
    'LLGLGG',
    'LLGGLG',
    'LLGGGL',
    'LGLLGG',
    'LGGLLG',
    'LGGGLL',
    'LGLGLG',
    'LGLGGL',
    'LGGLGL',
  ];

  /// Módulos de [digits], que debe ser un EAN-13 válido.
  static List<bool> modulesOf(String digits) {
    final List<int> values = <int>[for (final String digit in digits.split('')) int.parse(digit)];
    final String parity = _parity[values.first];
    final StringBuffer pattern = StringBuffer(_guard);
    for (int index = 0; index < _half; index++) {
      final int digit = values[index + 1];
      pattern.write(parity[index] == 'L' ? _left[digit] : _reversed(_right(digit)));
    }
    pattern.write(_centerGuard);
    for (final int digit in values.skip(_half + 1)) {
      pattern.write(_right(digit));
    }
    pattern.write(_guard);
    return List<bool>.unmodifiable(pattern.toString().split('').map((String module) => module == '1'));
  }

  static String _right(int digit) =>
      _left[digit].split('').map((String module) => module == '1' ? '0' : '1').join();

  static String _reversed(String pattern) => pattern.split('').reversed.join();
}
