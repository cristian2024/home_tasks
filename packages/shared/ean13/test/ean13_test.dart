import 'dart:math';

import 'package:ean13/ean13.dart';
import 'package:test/test.dart';

String patternOf(String digits) =>
    Ean13.parse(digits).modules.map((bool bar) => bar ? '1' : '0').join();

void main() {
  group('dígito de control', () {
    test('coincide con el de códigos conocidos', () {
      expect(Ean13.checkDigitOf('590123412345'), 7);
      expect(Ean13.checkDigitOf('400638133393'), 1);
      expect(Ean13.checkDigitOf('203481927365'), 0);
    });

    test('exige 12 dígitos', () {
      for (final String payload in <String>['', '20348192736', '2034819273650', '20348192736a', '20348192736 ']) {
        expect(() => Ean13.checkDigitOf(payload), throwsFormatException, reason: '«$payload»');
      }
    });
  });

  group('parse', () {
    test('acepta un número válido', () {
      final Ean13 code = Ean13.parse('5901234123457');

      expect(code.digits, '5901234123457');
      expect(code.toString(), '5901234123457');
      expect(code, Ean13.fromPayload('590123412345'));
    });

    test('rechaza lo que no es un EAN-13', () {
      const List<String> invalid = <String>['', '590123412345', '59012341234570', '5901234123458', '590123412345x'];
      for (final String value in invalid) {
        expect(() => Ean13.parse(value), throwsFormatException, reason: '«$value»');
        expect(Ean13.tryParse(value), isNull, reason: '«$value»');
      }
      expect(Ean13.tryParse('5901234123457'), isNotNull);
    });

    test('detecta cualquier dígito mal copiado', () {
      const String valid = '2034819273650';
      for (int index = 0; index < valid.length; index++) {
        for (int digit = 0; digit < 10; digit++) {
          final String changed = valid.replaceRange(index, index + 1, '$digit');
          expect(Ean13.tryParse(changed), changed == valid ? isNotNull : isNull, reason: changed);
        }
      }
    });
  });

  group('generate', () {
    test('siempre da un número válido que empieza por el prefijo interno', () {
      final Random random = Random(7);
      for (int count = 0; count < 1000; count++) {
        final Ean13 code = Ean13.generate(random: random);
        expect(code.digits, startsWith(Ean13.internalPrefix));
        expect(Ean13.tryParse(code.digits), code);
      }
    });

    test('usa el azar en los 11 dígitos que quedan', () {
      final Random random = Random(7);
      final List<Ean13> codes = <Ean13>[for (int count = 0; count < 500; count++) Ean13.generate(random: random)];

      expect(codes.toSet(), hasLength(codes.length));
      for (int index = 1; index < Ean13.payloadLength; index++) {
        expect(codes.map((Ean13 code) => code.digits[index]).toSet(), hasLength(10), reason: 'dígito $index');
      }
    });

    test('admite otro prefijo y rechaza uno inválido', () {
      expect(Ean13.generate(random: Random(1), prefix: '299').digits, startsWith('299'));
      expect(Ean13.generate(random: Random(1), prefix: '590123412345').digits, '5901234123457');
      expect(() => Ean13.generate(random: Random(1), prefix: 'x'), throwsFormatException);
      expect(() => Ean13.generate(random: Random(1), prefix: '5901234123457'), throwsFormatException);
    });
  });

  test('grouped agrupa como el texto impreso bajo las barras', () {
    expect(Ean13.parse('2034819273650').grouped, '2 034819 273650');
  });

  group('modules', () {
    test('codifica un código conocido', () {
      expect(
        patternOf('5901234123457'),
        '101'
        '0001011' '0100111' '0110011' '0010011' '0111101' '0011101'
        '01010'
        '1100110' '1101100' '1000010' '1011100' '1001110' '1000100'
        '101',
      );
    });

    test('con cualquier primer dígito mide 95 y lleva las guardas', () {
      final Set<String> leftHalves = <String>{};
      for (int first = 0; first < 10; first++) {
        final String pattern = patternOf(Ean13.fromPayload('${first}11111111111').digits);
        expect(pattern, hasLength(Ean13Layout.moduleCount));
        expect(pattern, allOf(startsWith('101'), endsWith('101')));
        expect(pattern.substring(45, 50), '01010');
        leftHalves.add(pattern.substring(3, 45));
      }
      expect(leftHalves, hasLength(10), reason: 'la mitad izquierda dice cuál es el primer dígito');
    });
  });

  test('el ancho total incluye las zonas en blanco', () {
    expect(Ean13Layout.totalModules, 113);
  });
}
