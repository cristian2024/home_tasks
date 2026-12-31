import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_item_tracker/plugin_item_tracker.dart';
import 'package:plugin_item_tracker/src/presentation/form/item_form_cubit.dart';

import '../helpers/presentation_fixtures.dart';

/// Reglas de los formularios del plugin. Cuándo se muestra cada error (sin
/// tocar, al salir del campo, al guardar) lo prueba `AppTextField` en
/// design_system; aquí, que los formularios usan esas reglas.
void main() {
  group('reglas de los datos adicionales', () {
    const MetadataEntry color = MetadataEntry(id: 1, key: 'color', text: 'Rojo');

    test('una fila vacía no tiene errores', () {
      const MetadataEntry blank = MetadataEntry(id: 2);
      expect(ItemFormCubit.keyError(blank, const <MetadataEntry>[color, blank]), isNull);
      expect(ItemFormCubit.valueError(blank), isNull);
    });

    test('la clave repetida se marca en la segunda fila', () {
      const MetadataEntry again = MetadataEntry(id: 2, key: ' color ', text: 'Azul');
      const List<MetadataEntry> entries = <MetadataEntry>[color, again];

      expect(ItemFormCubit.keyError(color, entries), isNull);
      expect(ItemFormCubit.keyError(again, entries), const ItemFormDuplicatedKey('color', 2));
    });

    test('la clave sigue las reglas de ItemMetadata', () {
      const MetadataEntry invalid = MetadataEntry(id: 2, key: 'Color Etiqueta', text: 'Azul');
      expect(ItemFormCubit.keyError(invalid, const <MetadataEntry>[invalid]), isA<ItemFormValidationError>());
    });

    test('un número que no se puede leer y un texto demasiado largo', () {
      expect(
        ItemFormCubit.valueError(const MetadataEntry(id: 3, key: 'peso', type: MetadataValueType.number, text: '1,5')),
        isNull,
      );
      expect(
        ItemFormCubit.valueError(const MetadataEntry(id: 3, key: 'peso', type: MetadataValueType.number, text: 'mucho')),
        const ItemFormInvalidNumber(3),
      );
      expect(
        ItemFormCubit.valueError(MetadataEntry(id: 4, key: 'nota', text: 'x' * (ItemMetadata.maxStringLength + 1))),
        isA<ItemFormValidationError>(),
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

    testWidgets('objeto: la clave repetida se marca y se va al cambiar la otra fila', (WidgetTester tester) async {
      await harness.pump(tester, initialLocation: ItemTrackerRoutes.create);
      await tester.enterText(field('Nombre'), 'Caja');
      for (int row = 0; row < 2; row++) {
        await tester.ensureVisible(find.text('Añadir dato'));
        await tester.tap(find.text('Añadir dato'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(field('Valor').at(row));
        await tester.enterText(field('Clave').at(row), 'color');
        await tester.enterText(field('Valor').at(row), 'Rojo');
      }

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('La clave «color» está repetida.'), findsOneWidget);

      await tester.ensureVisible(field('Clave').first);
      await tester.enterText(field('Clave').first, 'color_tapa');
      await tester.pumpAndSettle();
      expect(find.text('La clave «color» está repetida.'), findsNothing);
      expect(await harness.repository.getAll(), isEmpty);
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
