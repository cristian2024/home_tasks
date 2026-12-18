import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_task_list/plugin_task_list.dart';
import 'package:plugin_task_list/src/presentation/form/task_form_cubit.dart';

import '../helpers/presentation_fixtures.dart';

/// Reglas del formulario de tareas. Cuándo se muestra cada error (sin tocar,
/// al salir del campo, al guardar) lo prueba `AppTextField` en design_system;
/// aquí, que el formulario usa esas reglas.
void main() {
  group('reglas de días', () {
    test('parseDays acepta 1..365 y rechaza lo demás', () {
      expect(TaskFormCubit.parseDays(' 7 ', RecurrenceField.every), 7);
      for (final String text in <String>['', '0', '366', 'a']) {
        expect(
          () => TaskFormCubit.parseDays(text, RecurrenceField.min),
          throwsA(const TaskFormInvalidDays(RecurrenceField.min)),
          reason: text,
        );
      }
    });

    test('isInvertedRange solo con los dos números leídos y el mínimo mayor', () {
      expect(TaskFormCubit.isInvertedRange('14', '10'), isTrue);
      expect(TaskFormCubit.isInvertedRange('10', '14'), isFalse);
      expect(TaskFormCubit.isInvertedRange('14', ''), isFalse);
    });
  });

  group('formulario', () {
    late PluginHarness harness;

    setUp(() => harness = PluginHarness());
    tearDown(() => harness.dispose());

    Finder field(String label) => find.widgetWithText(AppTextField, label);

    const String titleRequired = 'Escribe un título para guardar la tarea.';
    const String invalidRange = 'El mínimo no puede ser mayor que el máximo.';

    Future<void> openForm(WidgetTester tester) async {
      await harness.pump(tester);
      unawaited(harness.router.push<String>(TaskListRoutes.create));
      await tester.pumpAndSettle();
    }

    Future<void> save(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(AppButton, 'Guardar').last);
      await tester.pumpAndSettle();
    }

    testWidgets('tras guardar, corregir el título quita el error sin pulsar nada', (WidgetTester tester) async {
      await openForm(tester);

      await save(tester);
      expect(find.text(titleRequired), findsOneWidget);

      await tester.enterText(field('Título'), 'Pagar la luz');
      await tester.pump();
      expect(find.text(titleRequired), findsNothing);
      expect(await harness.repository.getTasks(), isEmpty);
    });

    testWidgets('mínimo mayor que el máximo: el error va en el máximo y se va al corregir', (WidgetTester tester) async {
      await openForm(tester);
      await tester.enterText(field('Título'), 'Limpiar la nevera');
      await tester.tap(find.widgetWithText(AppChoiceSegment, 'Entre X e Y'));
      await tester.pumpAndSettle();

      await tester.enterText(field('Mínimo de días'), '14');
      await tester.enterText(field('Máximo de días'), '1');
      await tester.pump();
      expect(find.text(invalidRange), findsNothing, reason: 'el máximo aún no está tocado');

      await save(tester);
      expect(find.text(invalidRange), findsOneWidget);

      await tester.enterText(field('Mínimo de días'), '1');
      await tester.pump();
      expect(find.text(invalidRange), findsNothing, reason: 'cambiar el mínimo revalida el máximo');
      expect(await harness.repository.getTasks(), isEmpty);
    });
  });
}
