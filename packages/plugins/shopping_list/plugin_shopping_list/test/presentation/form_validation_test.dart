import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_shopping_list/plugin_shopping_list.dart';
import 'package:plugin_shopping_list/src/presentation/form/shopping_item_form_cubit.dart';

import '../helpers/presentation_fixtures.dart';

/// Reglas del formulario de ítem. Cuándo se muestra cada error (sin tocar, al
/// salir del campo, al guardar) lo prueba `AppTextField` en design_system;
/// aquí, que el formulario usa esas reglas.
void main() {
  group('reglas de días', () {
    test('parseDays acepta 1..365 y rechaza lo demás', () {
      expect(ShoppingItemFormCubit.parseDays(' 7 ', RecurrenceField.every), 7);
      for (final String text in <String>['', '0', '366', 'a']) {
        expect(
          () => ShoppingItemFormCubit.parseDays(text, RecurrenceField.min),
          throwsA(const ShoppingItemFormInvalidDays(RecurrenceField.min)),
          reason: text,
        );
      }
    });

    test('isInvertedRange solo con los dos números leídos y el mínimo mayor', () {
      expect(ShoppingItemFormCubit.isInvertedRange('15', '8'), isTrue);
      expect(ShoppingItemFormCubit.isInvertedRange('8', '15'), isFalse);
      expect(ShoppingItemFormCubit.isInvertedRange('15', ''), isFalse);
    });
  });

  group('formulario', () {
    late PluginHarness harness;

    setUp(() => harness = PluginHarness());
    tearDown(() => harness.dispose());

    Finder field(String label) => find.widgetWithText(AppTextField, label);

    const String invalidRange = 'El mínimo no puede ser mayor que el máximo.';

    Future<void> openForm(WidgetTester tester) async {
      await harness.pump(tester);
      unawaited(harness.router.push<String>(ShoppingListRoutes.create));
      await tester.pumpAndSettle();
    }

    Future<void> save(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
    }

    testWidgets('tras guardar, corregir el nombre quita el error sin pulsar nada', (WidgetTester tester) async {
      await openForm(tester);
      final String required = commonStrings.common.requiredField;

      await save(tester);
      expect(find.text(required), findsOneWidget);

      await tester.enterText(field('Nombre'), 'Leche');
      await tester.pump();
      expect(find.text(required), findsNothing);
      expect(await harness.repository.getItems(), isEmpty);
    });

    testWidgets('mínimo mayor que el máximo: el error va en el máximo y se va al corregir', (WidgetTester tester) async {
      await openForm(tester);
      await tester.enterText(field('Nombre'), 'Huevos');
      await tester.ensureVisible(find.widgetWithText(AppChoiceSegment, 'Entre X e Y'));
      await tester.tap(find.widgetWithText(AppChoiceSegment, 'Entre X e Y'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(field('Máximo de días'));
      await tester.enterText(field('Mínimo de días'), '15');
      await tester.enterText(field('Máximo de días'), '1');
      await tester.pump();
      expect(find.text(invalidRange), findsNothing, reason: 'el máximo aún no está tocado');

      await save(tester);
      expect(find.text(invalidRange), findsOneWidget);

      await tester.enterText(field('Mínimo de días'), '1');
      await tester.pump();
      expect(find.text(invalidRange), findsNothing, reason: 'cambiar el mínimo revalida el máximo');
      expect(await harness.repository.getItems(), isEmpty);
    });
  });
}
