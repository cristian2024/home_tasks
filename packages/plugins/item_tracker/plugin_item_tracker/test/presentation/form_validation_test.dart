import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_item_tracker/plugin_item_tracker.dart';
import 'package:plugin_item_tracker/src/presentation/form/property_entry.dart';

import '../helpers/presentation_fixtures.dart';
import '../helpers/property_actions.dart';

/// Reglas de los formularios del plugin. Cuándo se muestra cada error (sin
/// tocar, al salir del campo, al guardar) lo prueba `AppTextField` en
/// design_system; aquí, que los formularios usan esas reglas.
void main() {
  group('reglas de las propiedades', () {
    PropertyEntry custom(int id, String name, {String value = 'x', CustomValueType type = CustomValueType.text}) =>
        PropertyEntry(
          id: id,
          kind: PropertyKind.custom,
          type: type,
          texts: <PropertyField, String>{PropertyField.name: name, PropertyField.value: value},
        );
    final PropertyEntry color = custom(1, 'Color de la tapa');

    test('una tarjeta en blanco no tiene errores', () {
      final PropertyEntry blank = custom(2, ' ', value: '');
      for (final PropertyField field in PropertyField.values) {
        expect(blank.errorOf(field, <PropertyEntry>[color, blank]), isNull);
      }
    });

    test('el nombre es obligatorio y tiene límite', () {
      expect(custom(2, ' ').errorOf(PropertyField.name, const <PropertyEntry>[]), PropertyError.nameEmpty);
      expect(
        const PropertyEntry(id: 2, kind: PropertyKind.custom, type: CustomValueType.boolean)
            .errorOf(PropertyField.name, const <PropertyEntry>[]),
        PropertyError.nameEmpty,
      );
      final PropertyEntry long = custom(2, 'x' * (ItemValidator.maxPropertyNameLength + 1));
      expect(long.errorOf(PropertyField.name, <PropertyEntry>[long]), PropertyError.tooLong);
    });

    test('el nombre repetido se marca en la segunda, sin distinguir mayúsculas ni tildes', () {
      final PropertyEntry again = custom(2, 'COLOR de la tápa');
      final List<PropertyEntry> entries = <PropertyEntry>[color, again];

      expect(color.errorOf(PropertyField.name, entries), isNull);
      expect(again.errorOf(PropertyField.name, entries), PropertyError.nameDuplicated);
    });

    test('el de una sugerida solo está ocupado si el objeto la tiene', () {
      final PropertyEntry size = custom(1, 'tamano');
      const PropertyEntry suggested = PropertyEntry(id: 2, kind: PropertyKind.size);

      expect(size.errorOf(PropertyField.name, <PropertyEntry>[size]), isNull);
      expect(size.errorOf(PropertyField.name, <PropertyEntry>[size, suggested]), PropertyError.nameDuplicated);
    });

    test('números, medidas y textos demasiado largos', () {
      PropertyError? number(String text) => custom(3, 'Peso', value: text, type: CustomValueType.number)
          .errorOf(PropertyField.value, const <PropertyEntry>[]);
      PropertyError? height(String text) => PropertyEntry(
            id: 4,
            kind: PropertyKind.dimensions,
            texts: <PropertyField, String>{PropertyField.height: text, PropertyField.width: '1'},
          ).errorOf(PropertyField.height, const <PropertyEntry>[]);

      expect(number('-1,5'), isNull);
      expect(number('mucho'), PropertyError.invalidNumber);
      expect(number('Infinity'), PropertyError.invalidNumber);
      expect(height(''), isNull);
      expect(height('20,5'), isNull);
      expect(height('alto'), PropertyError.invalidNumber);
      expect(height('0'), PropertyError.outOfRange);
      expect(height('${ItemValidator.maxMeasure + 1}'), PropertyError.outOfRange);
      expect(
        custom(5, 'Nota', value: 'x' * (ItemValidator.maxPropertyTextLength + 1))
            .errorOf(PropertyField.value, const <PropertyEntry>[]),
        PropertyError.tooLong,
      );
    });
  });

  group('pantallas', () {
    late PluginHarness harness;

    setUp(() => harness = PluginHarness());
    tearDown(() => harness.dispose());

    Finder field(String label) => find.widgetWithText(AppTextField, label);
    const String required = 'Este campo es obligatorio.';

    testWidgets('objeto: tras guardar, corregir el nombre quita el error sin pulsar nada', (WidgetTester tester) async {
      await harness.pump(tester, initialLocation: ItemTrackerRoutes.create);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text(required), findsOneWidget);

      await tester.enterText(field('Nombre'), 'Caja de cables');
      await tester.pump();
      expect(find.text(required), findsNothing);
      expect(await harness.repository.getAll(), isEmpty);
    });

    testWidgets('objeto: el nombre repetido de una propiedad se marca, recibe el foco y se corrige', (
      WidgetTester tester,
    ) async {
      await harness.pump(tester, initialLocation: ItemTrackerRoutes.create);
      await tester.enterText(field('Nombre'), 'Caja');
      await addProperty(tester, 'Tamaño');
      await addProperty(tester, 'Personalizada');
      await tester.enterText(field('Nombre').last, 'TAMANO');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      const String duplicated = 'Ya hay una propiedad «TAMANO». Usa otro nombre.';
      expect(find.text(duplicated), findsOneWidget);
      final EditableText name = tester.widget(find.descendant(of: field('Nombre').last, matching: find.byType(EditableText)));
      expect(name.focusNode.hasFocus, isTrue);
      expect(await harness.repository.getAll(), isEmpty);

      // Al quitar «Tamaño», el nombre deja de estar repetido.
      await tester.ensureVisible(find.byTooltip('Quitar Tamaño'));
      await tester.tap(find.byTooltip('Quitar Tamaño'));
      await tester.pumpAndSettle();
      expect(find.text(duplicated), findsNothing);
    });

    testWidgets('código escrito: los caracteres de control se marcan en el campo', (WidgetTester tester) async {
      await harness.pump(tester);
      await tester.tap(find.text('Escanear'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Código'));
      await tester.pumpAndSettle();

      await tester.enterText(field('Código'), 'QR\u0007');
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();
      expect(find.text('El código contiene caracteres no válidos.'), findsOneWidget);

      await tester.enterText(field('Código'), 'QR-1');
      await tester.pump();
      expect(find.text('El código contiene caracteres no válidos.'), findsNothing);
    });
  });
}
