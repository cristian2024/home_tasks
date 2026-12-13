import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_task_list/plugin_task_list.dart';
import 'package:plugin_task_list/src/presentation/form/task_form_cubit.dart';

import '../helpers/presentation_fixtures.dart';

/// Validación mientras se escribe: un campo sin tocar no muestra error; desde
/// que se pulsa Guardar o se deja, se revalida con cada cambio.
void main() {
  late PluginHarness harness;

  setUp(() async {
    harness = PluginHarness();
    await harness.initialize();
  });
  tearDown(() => harness.dispose());

  Future<TaskFormCubit> create({String? taskId}) async {
    final TaskListDependencies deps = harness.deps;
    final TaskFormCubit cubit = TaskFormCubit(
      taskId: taskId,
      getTask: deps.getTask,
      watchCategories: deps.watchCategories,
      createTask: deps.createTask,
      updateTask: deps.updateTask,
      deleteTasks: deps.deleteTasks,
    );
    addTearDown(cubit.close);
    await Future<void>.delayed(Duration.zero);
    return cubit;
  }

  const TaskFormError titleEmpty = TaskFormValidationError(
    TaskValidationException(TaskValidationField.title, TaskValidationReason.empty),
  );

  test('un campo sin tocar no muestra error al escribir', () async {
    final TaskFormCubit cubit = await create();
    cubit
      ..fieldChanged(TaskFormField.title, 'P')
      ..fieldChanged(TaskFormField.title, '')
      ..setRecurrenceMode(RecurrenceMode.fixed)
      ..fieldChanged(TaskFormField.everyDays, '0');

    expect(cubit.state.fieldErrors, isEmpty);
  });

  test('tras Guardar, corregir el título quita el error sin pulsar nada', () async {
    final TaskFormCubit cubit = await create();
    await cubit.submit();
    expect(cubit.state.fieldErrors, <TaskFormField, TaskFormError>{TaskFormField.title: titleEmpty});
    expect(cubit.state.submitAttempts, 1);

    cubit.fieldChanged(TaskFormField.title, 'Pagar la luz');
    expect(cubit.state.fieldErrors, isEmpty);

    cubit.fieldChanged(TaskFormField.title, ' ');
    expect(cubit.state.fieldErrors[TaskFormField.title], titleEmpty);
    expect(await harness.repository.getTasks(), isEmpty);
  });

  test('al dejar un campo se valida desde ese momento', () async {
    final TaskFormCubit cubit = await create();
    cubit.fieldLeft(TaskFormField.title);
    expect(cubit.state.fieldErrors[TaskFormField.title], titleEmpty);

    cubit
      ..fieldChanged(TaskFormField.title, 'Regar')
      ..setRecurrenceMode(RecurrenceMode.fixed)
      ..fieldChanged(TaskFormField.everyDays, '0')
      ..fieldLeft(TaskFormField.everyDays);
    expect(cubit.state.fieldErrors, <TaskFormField, TaskFormError>{
      TaskFormField.everyDays: const TaskFormInvalidDays(),
    });

    cubit.fieldChanged(TaskFormField.everyDays, '3');
    expect(cubit.state.fieldErrors, isEmpty);
  });

  test('el rango sale cuando se tocaron los dos días y se va al corregirlo', () async {
    final TaskFormCubit cubit = await create();
    cubit
      ..fieldChanged(TaskFormField.title, 'Limpiar la nevera')
      ..setRecurrenceMode(RecurrenceMode.range)
      ..fieldChanged(TaskFormField.minDays, '14')
      ..fieldLeft(TaskFormField.minDays)
      ..fieldChanged(TaskFormField.maxDays, '1');
    expect(cubit.state.fieldErrors, isEmpty);

    cubit.fieldLeft(TaskFormField.maxDays);
    expect(cubit.state.fieldErrors[TaskFormField.minDays], const TaskFormInvalidRange());

    cubit.fieldChanged(TaskFormField.maxDays, '20');
    expect(cubit.state.fieldErrors, isEmpty);
    await cubit.submit();
    expect((await harness.repository.getTasks()).single.recurrence, Recurrence.between(14, 20));
  });

  test('un modo de recurrencia elegido tras Guardar empieza sin error', () async {
    final TaskFormCubit cubit = await create();
    await cubit.submit();
    cubit
      ..fieldChanged(TaskFormField.title, 'Regar')
      ..setRecurrenceMode(RecurrenceMode.fixed);

    expect(cubit.state.fieldErrors, isEmpty);
  });

  test('un error general se quita al editar', () async {
    final TaskFormCubit cubit = await create(taskId: 'missing');
    expect(cubit.state.error, isNotNull);

    cubit.fieldChanged(TaskFormField.title, 'Regar');
    expect(cubit.state.error, isNull);
  });
}
