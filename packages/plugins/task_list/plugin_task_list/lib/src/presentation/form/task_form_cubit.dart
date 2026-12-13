import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:task_list_domain/task_list_domain.dart';

import '../../domain/use_cases/list_queries.dart';
import '../../domain/use_cases/task_use_cases.dart';

enum TaskFormStatus { loading, editing, submitting, saved, deleted }

enum RecurrenceMode { none, fixed, range }

/// Campos de texto del formulario.
enum TaskFormField { title, everyDays, minDays, maxDays }

sealed class TaskFormError extends Equatable {
  const TaskFormError();
}

final class TaskFormValidationError extends TaskFormError {
  const TaskFormValidationError(this.error);

  final TaskValidationException error;

  @override
  List<Object?> get props => <Object?>[error.field, error.reason];
}

/// Un número de días que no se puede leer o fuera de 1..365.
final class TaskFormInvalidDays extends TaskFormError {
  const TaskFormInvalidDays();

  @override
  List<Object?> get props => <Object?>[];
}

/// El mínimo es mayor que el máximo. Se muestra en el mínimo.
final class TaskFormInvalidRange extends TaskFormError {
  const TaskFormInvalidRange();

  @override
  List<Object?> get props => <Object?>[];
}

/// Error no ligado a un campo (tarea borrada, categoría que ya no existe…).
final class TaskFormGeneralError extends TaskFormError {
  const TaskFormGeneralError(this.error);

  final Object error;

  @override
  List<Object?> get props => <Object?>[error];
}

/// Resultado de [TaskFormCubit.validate]: los errores de los campos a la vista
/// del modo de recurrencia y, si no hay, la recurrencia a guardar.
typedef TaskFormCheck = ({Map<TaskFormField, TaskFormError> errors, Recurrence? recurrence});

class TaskFormState extends Equatable {
  const TaskFormState({
    this.status = TaskFormStatus.loading,
    this.title = '',
    this.dueDate,
    this.urgency = Urgency.normal,
    this.categoryIds = const <String>{},
    this.recurrenceMode = RecurrenceMode.none,
    this.everyDays = '',
    this.minDays = '',
    this.maxDays = '',
    this.lastDoneAt,
    this.categories = const <TaskCategory>[],
    this.touched = const <TaskFormField>{},
    this.fieldErrors = const <TaskFormField, TaskFormError>{},
    this.submitAttempts = 0,
    this.error,
    this.savedTaskId,
  });

  final TaskFormStatus status;

  /// Valores de los campos de texto (al editar, empiezan con los de la tarea).
  final String title;
  final String everyDays;
  final String minDays;
  final String maxDays;

  /// Día límite elegido; `null` si no tiene.
  final DateTime? dueDate;
  final Urgency urgency;
  final Set<String> categoryIds;
  final RecurrenceMode recurrenceMode;

  /// Última vez que se hizo, al editar.
  final DateTime? lastDoneAt;
  final List<TaskCategory> categories;

  /// Campos que ya muestran sus errores: los que se dejaron o los que había
  /// a la vista al pulsar Guardar. Uno sin tocar no muestra ninguno.
  final Set<TaskFormField> touched;

  /// Errores a la vista de los campos tocados.
  final Map<TaskFormField, TaskFormError> fieldErrors;

  /// Veces que Guardar se encontró errores, para llevar el foco al título.
  final int submitAttempts;

  /// Error no ligado a un campo. Se quita al editar.
  final TaskFormGeneralError? error;
  final String? savedTaskId;

  /// Valor del campo [field].
  String valueOf(TaskFormField field) => switch (field) {
        TaskFormField.title => title,
        TaskFormField.everyDays => everyDays,
        TaskFormField.minDays => minDays,
        TaskFormField.maxDays => maxDays,
      };

  /// Campos a la vista con el modo de recurrencia actual.
  Set<TaskFormField> get activeFields => <TaskFormField>{
        TaskFormField.title,
        ...switch (recurrenceMode) {
          RecurrenceMode.none => <TaskFormField>[],
          RecurrenceMode.fixed => <TaskFormField>[TaskFormField.everyDays],
          RecurrenceMode.range => <TaskFormField>[TaskFormField.minDays, TaskFormField.maxDays],
        },
      };

  TaskFormState copyWith({
    TaskFormStatus? status,
    String? title,
    DateTime? Function()? dueDate,
    Urgency? urgency,
    Set<String>? categoryIds,
    RecurrenceMode? recurrenceMode,
    String? everyDays,
    String? minDays,
    String? maxDays,
    DateTime? lastDoneAt,
    List<TaskCategory>? categories,
    Set<TaskFormField>? touched,
    Map<TaskFormField, TaskFormError>? fieldErrors,
    int? submitAttempts,
    TaskFormGeneralError? Function()? error,
    String? savedTaskId,
  }) =>
      TaskFormState(
        status: status ?? this.status,
        title: title ?? this.title,
        dueDate: dueDate == null ? this.dueDate : dueDate(),
        urgency: urgency ?? this.urgency,
        categoryIds: categoryIds ?? this.categoryIds,
        recurrenceMode: recurrenceMode ?? this.recurrenceMode,
        everyDays: everyDays ?? this.everyDays,
        minDays: minDays ?? this.minDays,
        maxDays: maxDays ?? this.maxDays,
        lastDoneAt: lastDoneAt ?? this.lastDoneAt,
        categories: categories ?? this.categories,
        touched: touched ?? this.touched,
        fieldErrors: fieldErrors ?? this.fieldErrors,
        submitAttempts: submitAttempts ?? this.submitAttempts,
        error: error == null ? this.error : error(),
        savedTaskId: savedTaskId ?? this.savedTaskId,
      );

  @override
  List<Object?> get props => <Object?>[
        status,
        title,
        dueDate,
        urgency,
        categoryIds,
        recurrenceMode,
        everyDays,
        minDays,
        maxDays,
        lastDoneAt,
        categories,
        touched,
        fieldErrors,
        submitAttempts,
        error,
        savedTaskId,
      ];
}

/// Crear o editar una tarea.
///
/// Valida mientras se escribe: un campo muestra su error desde que se deja o
/// se pulsa Guardar, y desde ahí se revalida con cada cambio. Guardar usa la
/// misma validación ([validate]), así que nunca discrepan.
class TaskFormCubit extends Cubit<TaskFormState> {
  TaskFormCubit({
    required this.taskId,
    required GetTask getTask,
    required WatchTaskCategories watchCategories,
    required CreateTask createTask,
    required UpdateTask updateTask,
    required DeleteTasks deleteTasks,
  })  : _getTask = getTask,
        _createTask = createTask,
        _updateTask = updateTask,
        _deleteTasks = deleteTasks,
        super(const TaskFormState()) {
    _categories = watchCategories().listen(
      (List<TaskCategory> categories) => emit(state.copyWith(categories: categories)),
    );
    unawaited(_load());
  }

  /// `null` al crear.
  final String? taskId;
  final GetTask _getTask;
  final CreateTask _createTask;
  final UpdateTask _updateTask;
  final DeleteTasks _deleteTasks;
  late final StreamSubscription<List<TaskCategory>> _categories;

  bool get isEditing => taskId != null;

  Future<void> _load() async {
    final String? taskId = this.taskId;
    if (taskId == null) {
      emit(state.copyWith(status: TaskFormStatus.editing));
      return;
    }
    try {
      final HouseholdTask task = await _getTask(taskId);
      final Recurrence? recurrence = task.recurrence;
      emit(state.copyWith(
        status: TaskFormStatus.editing,
        title: task.title,
        dueDate: () => task.dueDate,
        urgency: task.urgency,
        categoryIds: task.categoryIds.toSet(),
        recurrenceMode: recurrence == null
            ? RecurrenceMode.none
            : (recurrence.isFixed ? RecurrenceMode.fixed : RecurrenceMode.range),
        everyDays: recurrence == null ? '' : '${recurrence.minDays}',
        minDays: recurrence == null ? '' : '${recurrence.minDays}',
        maxDays: recurrence == null ? '' : '${recurrence.maxDays}',
        lastDoneAt: task.lastDoneAt,
      ));
    } on Object catch (error) {
      emit(state.copyWith(status: TaskFormStatus.editing, error: () => TaskFormGeneralError(error)));
    }
  }

  void fieldChanged(TaskFormField field, String value) => _edit(switch (field) {
        TaskFormField.title => state.copyWith(title: value),
        TaskFormField.everyDays => state.copyWith(everyDays: value),
        TaskFormField.minDays => state.copyWith(minDays: value),
        TaskFormField.maxDays => state.copyWith(maxDays: value),
      });

  /// El usuario dejó [field]: desde ahora muestra su error.
  void fieldLeft(TaskFormField field) {
    if (!isClosed && state.status == TaskFormStatus.editing) {
      _edit(state.copyWith(touched: <TaskFormField>{...state.touched, field}), keepGeneralError: true);
    }
  }

  void setDueDate(DateTime? dueDate) => _edit(state.copyWith(dueDate: () => dueDate));

  void setUrgency(Urgency urgency) => _edit(state.copyWith(urgency: urgency));

  void setCategories(Set<String> categoryIds) => _edit(state.copyWith(categoryIds: categoryIds));

  /// Elegir que se repita oculta la fecha: se excluyen.
  void setRecurrenceMode(RecurrenceMode mode) => _edit(state.copyWith(recurrenceMode: mode));

  Future<void> submit() async {
    final TaskFormCheck check = validate(state);
    final TaskFormState touched = state.copyWith(touched: <TaskFormField>{...state.touched, ...state.activeFields});
    if (check.errors.isNotEmpty) {
      emit(touched.copyWith(fieldErrors: check.errors, submitAttempts: state.submitAttempts + 1));
      return;
    }
    final Recurrence? recurrence = check.recurrence;
    emit(touched.copyWith(status: TaskFormStatus.submitting, error: () => null));
    try {
      final String? taskId = this.taskId;
      final List<String> categoryIds = <String>[
        for (final TaskCategory category in state.categories)
          if (state.categoryIds.contains(category.id)) category.id,
      ];
      final DateTime? dueDate = recurrence == null ? state.dueDate : null;
      final HouseholdTask task = taskId == null
          ? await _createTask(
              title: state.title,
              urgency: state.urgency,
              categoryIds: categoryIds,
              dueDate: dueDate,
              recurrence: recurrence,
            )
          : await _updateTask(
              taskId,
              title: state.title,
              urgency: state.urgency,
              categoryIds: categoryIds,
              dueDate: () => dueDate,
              recurrence: () => recurrence,
            );
      emit(state.copyWith(status: TaskFormStatus.saved, savedTaskId: task.id));
    } on TaskValidationException catch (error) {
      // No debería llegar: [validate] aplica las mismas reglas.
      emit(state.copyWith(
        status: TaskFormStatus.editing,
        fieldErrors: <TaskFormField, TaskFormError>{TaskFormField.title: TaskFormValidationError(error)},
        submitAttempts: state.submitAttempts + 1,
      ));
    } on Object catch (error) {
      emit(state.copyWith(status: TaskFormStatus.editing, error: () => TaskFormGeneralError(error)));
    }
  }

  Future<void> delete() async {
    final String? taskId = this.taskId;
    if (taskId == null) {
      return;
    }
    try {
      await _deleteTasks(<String>[taskId]);
      emit(state.copyWith(status: TaskFormStatus.deleted));
    } on Object catch (error) {
      emit(state.copyWith(error: () => TaskFormGeneralError(error)));
    }
  }

  /// Aplica [next] y deja a la vista los errores de sus campos tocados.
  /// Editar quita el error general; dejar un campo, no.
  void _edit(TaskFormState next, {bool keepGeneralError = false}) {
    final Map<TaskFormField, TaskFormError> errors = validate(next).errors;
    final Set<TaskFormField> touched = next.touched;
    final Map<TaskFormField, TaskFormError> visible = <TaskFormField, TaskFormError>{};
    for (final MapEntry<TaskFormField, TaskFormError>(key: TaskFormField field, value: TaskFormError error)
        in errors.entries) {
      // El rango es de los dos campos: se muestra cuando se tocaron ambos.
      final bool shown = error is TaskFormInvalidRange
          ? touched.containsAll(<TaskFormField>[TaskFormField.minDays, TaskFormField.maxDays])
          : touched.contains(field);
      if (shown) {
        visible[field] = error;
      }
    }
    emit(next.copyWith(fieldErrors: visible, error: keepGeneralError ? null : () => null));
  }

  /// Valida los campos de [state] a la vista con las reglas de los casos de
  /// uso ([TaskValidator], [Recurrence]). Guardar y la validación al escribir
  /// usan esta función.
  static TaskFormCheck validate(TaskFormState state) {
    final Map<TaskFormField, TaskFormError> errors = <TaskFormField, TaskFormError>{};
    try {
      TaskValidator.title(state.title);
    } on TaskValidationException catch (error) {
      errors[TaskFormField.title] = TaskFormValidationError(error);
    }

    int? days(TaskFormField field) {
      final int? value = int.tryParse(state.valueOf(field).trim());
      if (value == null || value < 1 || value > Recurrence.maxAllowedDays) {
        errors[field] = const TaskFormInvalidDays();
        return null;
      }
      return value;
    }

    Recurrence? recurrence;
    switch (state.recurrenceMode) {
      case RecurrenceMode.none:
        break;
      case RecurrenceMode.fixed:
        final int? every = days(TaskFormField.everyDays);
        recurrence = every == null ? null : Recurrence.fixed(every);
      case RecurrenceMode.range:
        final int? minDays = days(TaskFormField.minDays);
        final int? maxDays = days(TaskFormField.maxDays);
        if (minDays != null && maxDays != null) {
          if (minDays > maxDays) {
            errors[TaskFormField.minDays] = const TaskFormInvalidRange();
          } else {
            recurrence = Recurrence.between(minDays, maxDays);
          }
        }
    }
    return (errors: errors, recurrence: recurrence);
  }

  @override
  Future<void> close() {
    unawaited(_categories.cancel());
    return super.close();
  }
}
