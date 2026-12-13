import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:shopping_list_domain/shopping_list_domain.dart';

import '../../domain/use_cases/item_use_cases.dart';
import '../../domain/use_cases/list_queries.dart';

enum ShoppingItemFormStatus { loading, editing, submitting, saved, deleted }

enum RecurrenceMode { none, fixed, range }

/// Campos de texto del formulario.
enum ShoppingItemFormField { name, quantity, notes, everyDays, minDays, maxDays }

sealed class ShoppingItemFormError extends Equatable {
  const ShoppingItemFormError();
}

final class ShoppingItemFormValidationError extends ShoppingItemFormError {
  const ShoppingItemFormValidationError(this.error);

  final ShoppingValidationException error;

  @override
  List<Object?> get props => <Object?>[error.field, error.reason];
}

/// Un número de días que no se puede leer o fuera de 1..365.
final class ShoppingItemFormInvalidDays extends ShoppingItemFormError {
  const ShoppingItemFormInvalidDays();

  @override
  List<Object?> get props => <Object?>[];
}

/// El mínimo es mayor que el máximo. Se muestra en el mínimo.
final class ShoppingItemFormInvalidRange extends ShoppingItemFormError {
  const ShoppingItemFormInvalidRange();

  @override
  List<Object?> get props => <Object?>[];
}

/// Error no ligado a un campo (item borrado, categoría que ya no existe…).
final class ShoppingItemFormGeneralError extends ShoppingItemFormError {
  const ShoppingItemFormGeneralError(this.error);

  final Object error;

  @override
  List<Object?> get props => <Object?>[error];
}

/// Resultado de [ShoppingItemFormCubit.validate]: los errores de los campos
/// a la vista del modo de recurrencia y, si no hay, la recurrencia a guardar.
typedef ShoppingItemFormCheck = ({Map<ShoppingItemFormField, ShoppingItemFormError> errors, Recurrence? recurrence});

class ShoppingItemFormState extends Equatable {
  const ShoppingItemFormState({
    this.status = ShoppingItemFormStatus.loading,
    this.name = '',
    this.quantity = '',
    this.notes = '',
    this.urgency = Urgency.normal,
    this.categoryIds = const <String>{},
    this.recurrenceMode = RecurrenceMode.none,
    this.everyDays = '',
    this.minDays = '',
    this.maxDays = '',
    this.categories = const <ShoppingCategory>[],
    this.touched = const <ShoppingItemFormField>{},
    this.fieldErrors = const <ShoppingItemFormField, ShoppingItemFormError>{},
    this.error,
    this.savedItemId,
    this.deletedItem,
  });

  final ShoppingItemFormStatus status;

  /// Valores de los campos de texto (al editar, empiezan con los del item).
  final String name;
  final String quantity;
  final String notes;
  final String everyDays;
  final String minDays;
  final String maxDays;

  final Urgency urgency;
  final Set<String> categoryIds;
  final RecurrenceMode recurrenceMode;
  final List<ShoppingCategory> categories;

  /// Campos que ya muestran sus errores: los que se dejaron o los que había
  /// a la vista al pulsar Guardar. Uno sin tocar no muestra ninguno.
  final Set<ShoppingItemFormField> touched;

  /// Errores a la vista de los campos tocados.
  final Map<ShoppingItemFormField, ShoppingItemFormError> fieldErrors;

  /// Error no ligado a un campo. Se quita al editar.
  final ShoppingItemFormGeneralError? error;
  final String? savedItemId;

  /// El item como estaba antes de borrarlo, para ofrecer deshacerlo.
  final ShoppingItem? deletedItem;

  /// Valor del campo [field].
  String valueOf(ShoppingItemFormField field) => switch (field) {
        ShoppingItemFormField.name => name,
        ShoppingItemFormField.quantity => quantity,
        ShoppingItemFormField.notes => notes,
        ShoppingItemFormField.everyDays => everyDays,
        ShoppingItemFormField.minDays => minDays,
        ShoppingItemFormField.maxDays => maxDays,
      };

  /// Campos a la vista con el modo de recurrencia actual.
  Set<ShoppingItemFormField> get activeFields => <ShoppingItemFormField>{
        ShoppingItemFormField.name,
        ShoppingItemFormField.quantity,
        ShoppingItemFormField.notes,
        ...switch (recurrenceMode) {
          RecurrenceMode.none => <ShoppingItemFormField>[],
          RecurrenceMode.fixed => <ShoppingItemFormField>[ShoppingItemFormField.everyDays],
          RecurrenceMode.range => <ShoppingItemFormField>[ShoppingItemFormField.minDays, ShoppingItemFormField.maxDays],
        },
      };

  ShoppingItemFormState copyWith({
    ShoppingItemFormStatus? status,
    String? name,
    String? quantity,
    String? notes,
    Urgency? urgency,
    Set<String>? categoryIds,
    RecurrenceMode? recurrenceMode,
    String? everyDays,
    String? minDays,
    String? maxDays,
    List<ShoppingCategory>? categories,
    Set<ShoppingItemFormField>? touched,
    Map<ShoppingItemFormField, ShoppingItemFormError>? fieldErrors,
    ShoppingItemFormGeneralError? Function()? error,
    String? savedItemId,
    ShoppingItem? deletedItem,
  }) =>
      ShoppingItemFormState(
        status: status ?? this.status,
        name: name ?? this.name,
        quantity: quantity ?? this.quantity,
        notes: notes ?? this.notes,
        urgency: urgency ?? this.urgency,
        categoryIds: categoryIds ?? this.categoryIds,
        recurrenceMode: recurrenceMode ?? this.recurrenceMode,
        everyDays: everyDays ?? this.everyDays,
        minDays: minDays ?? this.minDays,
        maxDays: maxDays ?? this.maxDays,
        categories: categories ?? this.categories,
        touched: touched ?? this.touched,
        fieldErrors: fieldErrors ?? this.fieldErrors,
        error: error == null ? this.error : error(),
        savedItemId: savedItemId ?? this.savedItemId,
        deletedItem: deletedItem ?? this.deletedItem,
      );

  @override
  List<Object?> get props => <Object?>[
        status,
        name,
        quantity,
        notes,
        urgency,
        categoryIds,
        recurrenceMode,
        everyDays,
        minDays,
        maxDays,
        categories,
        touched,
        fieldErrors,
        error,
        savedItemId,
        deletedItem,
      ];
}

/// Crear o editar un item.
///
/// Valida mientras se escribe: un campo muestra su error desde que se deja o
/// se pulsa Guardar, y desde ahí se revalida con cada cambio. Guardar usa la
/// misma validación ([validate]), así que nunca discrepan.
class ShoppingItemFormCubit extends Cubit<ShoppingItemFormState> {
  ShoppingItemFormCubit({
    required this.itemId,
    required GetShoppingItem getItem,
    required WatchShoppingCategories watchCategories,
    required CreateShoppingItem createItem,
    required UpdateShoppingItem updateItem,
    required DeleteShoppingItems deleteItems,
  })  : _getItem = getItem,
        _createItem = createItem,
        _updateItem = updateItem,
        _deleteItems = deleteItems,
        super(const ShoppingItemFormState()) {
    _categories = watchCategories().listen(
      (List<ShoppingCategory> categories) => emit(state.copyWith(categories: categories)),
    );
    unawaited(_load());
  }

  /// `null` al crear.
  final String? itemId;
  final GetShoppingItem _getItem;
  final CreateShoppingItem _createItem;
  final UpdateShoppingItem _updateItem;
  final DeleteShoppingItems _deleteItems;
  late final StreamSubscription<List<ShoppingCategory>> _categories;

  bool get isEditing => itemId != null;

  Future<void> _load() async {
    final String? itemId = this.itemId;
    if (itemId == null) {
      emit(state.copyWith(status: ShoppingItemFormStatus.editing));
      return;
    }
    try {
      final ShoppingItem item = await _getItem(itemId);
      final Recurrence? recurrence = item.recurrence;
      emit(state.copyWith(
        status: ShoppingItemFormStatus.editing,
        name: item.name,
        quantity: item.quantity,
        notes: item.notes,
        urgency: item.urgency,
        categoryIds: item.categoryIds.toSet(),
        recurrenceMode: recurrence == null
            ? RecurrenceMode.none
            : (recurrence.isFixed ? RecurrenceMode.fixed : RecurrenceMode.range),
        everyDays: recurrence == null ? '' : '${recurrence.minDays}',
        minDays: recurrence == null ? '' : '${recurrence.minDays}',
        maxDays: recurrence == null ? '' : '${recurrence.maxDays}',
      ));
    } on Object catch (error) {
      emit(state.copyWith(status: ShoppingItemFormStatus.editing, error: () => ShoppingItemFormGeneralError(error)));
    }
  }

  void fieldChanged(ShoppingItemFormField field, String value) => _edit(switch (field) {
        ShoppingItemFormField.name => state.copyWith(name: value),
        ShoppingItemFormField.quantity => state.copyWith(quantity: value),
        ShoppingItemFormField.notes => state.copyWith(notes: value),
        ShoppingItemFormField.everyDays => state.copyWith(everyDays: value),
        ShoppingItemFormField.minDays => state.copyWith(minDays: value),
        ShoppingItemFormField.maxDays => state.copyWith(maxDays: value),
      });

  /// El usuario dejó [field]: desde ahora muestra su error.
  void fieldLeft(ShoppingItemFormField field) {
    if (!isClosed && state.status == ShoppingItemFormStatus.editing) {
      _edit(state.copyWith(touched: <ShoppingItemFormField>{...state.touched, field}), keepGeneralError: true);
    }
  }

  void setUrgency(Urgency urgency) => _edit(state.copyWith(urgency: urgency));

  void setCategories(Set<String> categoryIds) => _edit(state.copyWith(categoryIds: categoryIds));

  void setRecurrenceMode(RecurrenceMode mode) => _edit(state.copyWith(recurrenceMode: mode));

  Future<void> submit() async {
    final ShoppingItemFormCheck check = validate(state);
    final ShoppingItemFormState touched =
        state.copyWith(touched: <ShoppingItemFormField>{...state.touched, ...state.activeFields});
    if (check.errors.isNotEmpty) {
      emit(touched.copyWith(fieldErrors: check.errors));
      return;
    }
    final Recurrence? recurrence = check.recurrence;
    emit(touched.copyWith(status: ShoppingItemFormStatus.submitting, error: () => null));
    try {
      final String? itemId = this.itemId;
      final List<String> categoryIds = <String>[
        for (final ShoppingCategory category in state.categories)
          if (state.categoryIds.contains(category.id)) category.id,
      ];
      final ShoppingItem item = itemId == null
          ? await _createItem(
              name: state.name,
              quantity: state.quantity,
              notes: state.notes,
              urgency: state.urgency,
              categoryIds: categoryIds,
              recurrence: recurrence,
            )
          : await _updateItem(
              itemId,
              name: state.name,
              quantity: state.quantity,
              notes: state.notes,
              urgency: state.urgency,
              categoryIds: categoryIds,
              recurrence: () => recurrence,
            );
      emit(state.copyWith(status: ShoppingItemFormStatus.saved, savedItemId: item.id));
    } on ShoppingValidationException catch (error) {
      // No debería llegar: [validate] aplica las mismas reglas.
      emit(state.copyWith(
        status: ShoppingItemFormStatus.editing,
        fieldErrors: <ShoppingItemFormField, ShoppingItemFormError>{
          ?_fieldOf(error.field): ShoppingItemFormValidationError(error),
        },
      ));
    } on Object catch (error) {
      emit(state.copyWith(status: ShoppingItemFormStatus.editing, error: () => ShoppingItemFormGeneralError(error)));
    }
  }

  Future<void> delete() async {
    final String? itemId = this.itemId;
    if (itemId == null) {
      return;
    }
    try {
      final ShoppingItem item = await _getItem(itemId);
      await _deleteItems(<String>[itemId]);
      emit(state.copyWith(status: ShoppingItemFormStatus.deleted, deletedItem: item));
    } on Object catch (error) {
      emit(state.copyWith(error: () => ShoppingItemFormGeneralError(error)));
    }
  }

  /// Aplica [next] y deja a la vista los errores de sus campos tocados.
  /// Editar quita el error general; dejar un campo, no.
  void _edit(ShoppingItemFormState next, {bool keepGeneralError = false}) {
    final Map<ShoppingItemFormField, ShoppingItemFormError> errors = validate(next).errors;
    final Set<ShoppingItemFormField> touched = next.touched;
    final Map<ShoppingItemFormField, ShoppingItemFormError> visible = <ShoppingItemFormField, ShoppingItemFormError>{};
    for (final MapEntry<ShoppingItemFormField, ShoppingItemFormError>(
          key: ShoppingItemFormField field,
          value: ShoppingItemFormError error,
        ) in errors.entries) {
      // El rango es de los dos campos: se muestra cuando se tocaron ambos.
      final bool shown = error is ShoppingItemFormInvalidRange
          ? touched.containsAll(<ShoppingItemFormField>[ShoppingItemFormField.minDays, ShoppingItemFormField.maxDays])
          : touched.contains(field);
      if (shown) {
        visible[field] = error;
      }
    }
    emit(next.copyWith(fieldErrors: visible, error: keepGeneralError ? null : () => null));
  }

  static ShoppingItemFormField? _fieldOf(ShoppingValidationField field) => switch (field) {
        ShoppingValidationField.name => ShoppingItemFormField.name,
        ShoppingValidationField.quantity => ShoppingItemFormField.quantity,
        ShoppingValidationField.notes => ShoppingItemFormField.notes,
        _ => null,
      };

  /// Valida los campos de [state] a la vista con las reglas de los casos de
  /// uso ([ShoppingValidator], [Recurrence]). Guardar y la validación al
  /// escribir usan esta función.
  static ShoppingItemFormCheck validate(ShoppingItemFormState state) {
    final Map<ShoppingItemFormField, ShoppingItemFormError> errors = <ShoppingItemFormField, ShoppingItemFormError>{};
    for (final void Function() rule in <void Function()>[
      () => ShoppingValidator.name(state.name),
      () => ShoppingValidator.quantity(state.quantity),
      () => ShoppingValidator.notes(state.notes),
    ]) {
      try {
        rule();
      } on ShoppingValidationException catch (error) {
        if (_fieldOf(error.field) case final ShoppingItemFormField field?) {
          errors[field] = ShoppingItemFormValidationError(error);
        }
      }
    }

    int? days(ShoppingItemFormField field) {
      final int? value = int.tryParse(state.valueOf(field).trim());
      if (value == null || value < 1 || value > Recurrence.maxAllowedDays) {
        errors[field] = const ShoppingItemFormInvalidDays();
        return null;
      }
      return value;
    }

    Recurrence? recurrence;
    switch (state.recurrenceMode) {
      case RecurrenceMode.none:
        break;
      case RecurrenceMode.fixed:
        final int? every = days(ShoppingItemFormField.everyDays);
        recurrence = every == null ? null : Recurrence.fixed(every);
      case RecurrenceMode.range:
        final int? minDays = days(ShoppingItemFormField.minDays);
        final int? maxDays = days(ShoppingItemFormField.maxDays);
        if (minDays != null && maxDays != null) {
          if (minDays > maxDays) {
            errors[ShoppingItemFormField.minDays] = const ShoppingItemFormInvalidRange();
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
