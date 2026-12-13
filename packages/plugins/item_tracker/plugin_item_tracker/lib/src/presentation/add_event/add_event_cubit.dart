import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../domain/use_cases/add_item_event.dart';

enum AddEventStatus { editing, submitting, saved }

class AddEventState extends Equatable {
  const AddEventState({
    this.status = AddEventStatus.editing,
    this.title = '',
    this.description = '',
    this.touched = const <ValidationField>{},
    this.fieldErrors = const <ValidationField, ItemValidationException>{},
    this.error,
  });

  final AddEventStatus status;
  final String title;
  final String description;

  /// Campos que ya muestran sus errores: los que se dejaron o todos al pulsar
  /// Guardar. Uno sin tocar no muestra ninguno.
  final Set<ValidationField> touched;

  /// Errores a la vista de los campos tocados.
  final Map<ValidationField, ItemValidationException> fieldErrors;

  /// Error al guardar no ligado a un campo. Se quita al editar.
  final Object? error;

  AddEventState copyWith({
    AddEventStatus? status,
    String? title,
    String? description,
    Set<ValidationField>? touched,
    Map<ValidationField, ItemValidationException>? fieldErrors,
    Object? Function()? error,
  }) =>
      AddEventState(
        status: status ?? this.status,
        title: title ?? this.title,
        description: description ?? this.description,
        touched: touched ?? this.touched,
        fieldErrors: fieldErrors ?? this.fieldErrors,
        error: error == null ? this.error : error(),
      );

  @override
  List<Object?> get props => <Object?>[
        status,
        title,
        description,
        touched,
        // ItemValidationException no se compara por valor.
        <(ValidationField, ValidationReason, String?)>[
          for (final MapEntry<ValidationField, ItemValidationException>(:ValidationField key, :ItemValidationException value)
              in fieldErrors.entries)
            (key, value.reason, value.detail),
        ],
        error,
      ];
}

/// Añade una nota al historial de un objeto.
///
/// Valida mientras se escribe: un campo muestra su error desde que se deja o
/// se pulsa Guardar, y desde ahí se revalida con cada cambio. Guardar usa la
/// misma validación ([validate]).
class AddEventCubit extends Cubit<AddEventState> {
  AddEventCubit(this.itemId, {required AddItemEvent addItemEvent})
      : _addItemEvent = addItemEvent,
        super(const AddEventState());

  static const Set<ValidationField> _formFields = <ValidationField>{
    ValidationField.eventTitle,
    ValidationField.eventDescription,
  };

  final String itemId;
  final AddItemEvent _addItemEvent;

  void titleChanged(String title) => _edit(state.copyWith(title: title, error: () => null));

  void descriptionChanged(String description) => _edit(state.copyWith(description: description, error: () => null));

  /// El usuario dejó [field]: desde ahora muestra su error.
  void fieldLeft(ValidationField field) {
    if (!isClosed && state.status == AddEventStatus.editing) {
      _edit(state.copyWith(touched: <ValidationField>{...state.touched, field}));
    }
  }

  Future<void> submit() async {
    if (state.status != AddEventStatus.editing) {
      return;
    }
    final Map<ValidationField, ItemValidationException> errors = validate(state);
    if (errors.isNotEmpty) {
      emit(state.copyWith(touched: _formFields, fieldErrors: errors));
      return;
    }
    emit(state.copyWith(status: AddEventStatus.submitting, touched: _formFields, error: () => null));
    try {
      await _addItemEvent(itemId, title: state.title, description: state.description);
      emit(state.copyWith(status: AddEventStatus.saved));
    } on ItemValidationException catch (error) {
      // No debería llegar: [validate] aplica las mismas reglas.
      emit(state.copyWith(
        status: AddEventStatus.editing,
        fieldErrors: <ValidationField, ItemValidationException>{error.field: error},
      ));
    } catch (error) {
      emit(state.copyWith(status: AddEventStatus.editing, error: () => error));
    }
  }

  void _edit(AddEventState next) {
    final Map<ValidationField, ItemValidationException> errors = validate(next);
    emit(next.copyWith(
      fieldErrors: <ValidationField, ItemValidationException>{
        for (final ValidationField field in next.touched) field: ?errors[field],
      },
    ));
  }

  /// Errores de todos los campos de [state], con las reglas del caso de uso
  /// ([ItemValidator]). Guardar y la validación al escribir usan esta función.
  static Map<ValidationField, ItemValidationException> validate(AddEventState state) {
    final Map<ValidationField, ItemValidationException> errors = <ValidationField, ItemValidationException>{};
    for (final void Function() rule in <void Function()>[
      () => ItemValidator.eventTitle(state.title),
      () => ItemValidator.eventDescription(state.description),
    ]) {
      try {
        rule();
      } on ItemValidationException catch (error) {
        errors[error.field] = error;
      }
    }
    return errors;
  }
}
