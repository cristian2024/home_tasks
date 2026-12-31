import 'package:item_tracker_domain/item_tracker_domain.dart';
import 'package:test/test.dart';

import 'helpers/domain_fixtures.dart';

void main() {
  const CustomProperty warranty = CustomProperty(id: 'uuid-1', name: 'Garantía hasta', value: 'Marzo');
  final PurchaseDateProperty bought = PurchaseDateProperty(DateTime.utc(2026, 3, 3));
  final List<ItemProperty> all = <ItemProperty>[
    const SizeProperty(ItemSize.medium),
    const DimensionsProperty(height: 20, width: 30, depth: 10),
    const CapacityProperty(1.5),
    const ColorNameProperty('Rojo'),
    bought,
    const CustomProperty(id: 'uuid-2', name: 'Ángulo', value: 45),
    warranty,
  ];

  group('ItemProperties', () {
    test('siempre en el mismo orden: sugeridas y luego personalizadas por nombre', () {
      final ItemProperties properties = ItemProperties(all.reversed);

      expect(properties.values, all);
      expect(properties, ItemProperties(all));
      expect(properties.toString(), contains('Garantía hasta'));
      expect(properties.isEmpty, isFalse);
      expect(ItemProperties(const <ItemProperty>[]), const ItemProperties.empty());
      expect(() => properties.values.clear(), throwsUnsupportedError);
    });

    test('con el mismo nombre, por id; con el mismo id, se queda la última', () {
      const CustomProperty twin = CustomProperty(id: 'uuid-0', name: 'garantia  HASTA', value: 'x');

      expect(ItemProperties(const <ItemProperty>[warranty, twin]).values, <ItemProperty>[twin, warranty]);
      expect(
        ItemProperties(const <ItemProperty>[ColorNameProperty('Rojo'), ColorNameProperty('Azul')]).values,
        const <ItemProperty>[ColorNameProperty('Azul')],
      );
    });

    test('nameKey no distingue mayúsculas, tildes ni espacios de más', () {
      expect(ItemProperties.nameKey('  TAMAÑO  del  cajón '), 'tamano del cajon');
      expect(ItemProperties.nameKey('Garanti\u0301a'), ItemProperties.nameKey('garantía'));
      expect(ItemProperties.nameKey('Ancho'), isNot(ItemProperties.nameKey('Alto')));
    });
  });

  group('CustomProperty de un metadato', () {
    test('su nombre sale de la clave', () {
      final CustomProperty label = CustomProperty.legacy('color_etiqueta', 'Azul');

      expect(label.name, 'Color etiqueta');
      expect(label.legacyKey, 'color_etiqueta');
      expect(CustomProperty.legacyName('_'), '_');
      expect(warranty.legacyKey, isNull);
    });

    test('al cambiarle el nombre pasa a ser nueva; las demás conservan su id', () {
      final CustomProperty label = CustomProperty.legacy('color_etiqueta', 'Azul');
      String newId() => 'uuid-9';

      expect(label.withName('Color etiqueta', newId: newId), label);
      expect(
        label.withName('Etiqueta', newId: newId),
        const CustomProperty(id: 'uuid-9', name: 'Etiqueta', value: 'Azul'),
      );
      expect(warranty.withName('Garantía', newId: newId).id, 'uuid-1');
    });
  });

  group('ItemPropertyCodec', () {
    test('ida y vuelta de todas, con los metadatos aparte', () {
      final ItemProperties properties = ItemProperties(<ItemProperty>[...all, CustomProperty.legacy('fragil', false)]);
      final Map<String, Object?> values = ItemPropertyCodec.encode(properties);
      final Map<String, Object?> legacy = ItemPropertyCodec.encodeLegacy(properties);

      expect(values, <String, Object?>{
        'size': 'medium',
        'dimensions': <String, Object?>{'height': 20, 'width': 30, 'depth': 10},
        'capacity': 1.5,
        'color': 'Rojo',
        'purchaseDate': '2026-03-03',
        'uuid-2': <String, Object?>{'name': 'Ángulo', 'value': 45},
        'uuid-1': <String, Object?>{'name': 'Garantía hasta', 'value': 'Marzo'},
      });
      expect(legacy, <String, Object?>{'fragil': false});
      expect(ItemPropertyCodec.decode(values, legacy: legacy), properties);
    });

    test('ignora lo que no se entiende', () {
      expect(
        ItemPropertyCodec.decode(<String, Object?>{
          'size': 'enorme',
          'dimensions': <String, Object?>{'height': 'alto'},
          'capacity': 'mucha',
          'color': 3,
          'purchaseDate': 'ayer',
          'future': 'x',
          'uuid-1': <String, Object?>{'name': 'Lista', 'value': <int>[1]},
          'uuid-2': <String, Object?>{'value': 1},
        }, legacy: <String, Object?>{'nulo': null, 'lista': <int>[]}),
        const ItemProperties.empty(),
      );
      expect(ItemPropertyCodec.decode(const <String, Object?>{'dimensions': 3, 'purchaseDate': 3}).isEmpty, isTrue);
    });
  });

  group('ItemValidator.properties', () {
    ItemProperties validate(ItemProperty property) => ItemValidator.properties(ItemProperties(<ItemProperty>[property]));
    Matcher fails(ValidationReason reason) => throwsValidation(ValidationField.properties, reason);

    test('acepta las válidas y quita espacios sobrantes', () {
      expect(ItemValidator.properties(ItemProperties(all)), ItemProperties(all));
      expect(validate(const ColorNameProperty(' Rojo ')).values, const <ItemProperty>[ColorNameProperty('Rojo')]);
      expect(
        validate(const CustomProperty(id: 'a', name: ' Frágil ', value: true)).values,
        const <ItemProperty>[CustomProperty(id: 'a', name: 'Frágil', value: true)],
      );
    });

    test('medidas y capacidad: mayores que 0 y al menos una medida', () {
      expect(() => validate(const DimensionsProperty()), fails(ValidationReason.empty));
      for (final num value in <num>[0, -1, ItemValidator.maxMeasure + 1, double.nan]) {
        expect(() => validate(DimensionsProperty(width: value)), fails(ValidationReason.outOfRange));
        expect(() => validate(CapacityProperty(value)), fails(ValidationReason.outOfRange));
      }
    });

    test('textos obligatorios, con límite, y valores admitidos', () {
      final String longText = 'x' * (ItemValidator.maxPropertyTextLength + 1);

      expect(() => validate(const ColorNameProperty(' ')), fails(ValidationReason.empty));
      expect(() => validate(ColorNameProperty(longText)), fails(ValidationReason.tooLong));
      expect(() => validate(const CustomProperty(id: 'a', name: ' ', value: 1)), fails(ValidationReason.empty));
      expect(() => validate(CustomProperty(id: 'a', name: longText, value: 1)), fails(ValidationReason.tooLong));
      expect(() => validate(CustomProperty(id: 'a', name: 'A', value: longText)), fails(ValidationReason.tooLong));
      for (final Object value in <Object>[double.infinity, DateTime.utc(2026), <int>[]]) {
        expect(() => validate(CustomProperty(id: 'a', name: 'A', value: value)), fails(ValidationReason.unsupportedValue));
      }
    });

    test('dos personalizadas no pueden llamarse igual; el error dice cuál', () {
      expect(
        () => ItemValidator.properties(
          ItemProperties(const <ItemProperty>[warranty, CustomProperty(id: 'uuid-9', name: 'GARANTIA hasta', value: 1)]),
        ),
        throwsA(
          isA<ItemValidationException>()
              .having((ItemValidationException e) => e.reason, 'reason', ValidationReason.duplicated)
              .having((ItemValidationException e) => e.detail, 'detail', 'uuid-9'),
        ),
      );
    });

    test('como mucho ${ItemValidator.maxProperties}', () {
      ItemProperties custom(int count) => ItemProperties(<ItemProperty>[
            for (int i = 0; i < count; i++) CustomProperty(id: '$i', name: 'Dato $i', value: i),
          ]);

      expect(ItemValidator.properties(custom(ItemValidator.maxProperties)).values, hasLength(50));
      expect(() => ItemValidator.properties(custom(51)), fails(ValidationReason.tooManyEntries));
    });
  });
}
