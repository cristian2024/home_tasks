import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../domain/use_cases/create_item.dart';
import '../../domain/use_cases/item_queries.dart';
import '../../domain/use_cases/update_item.dart';

enum MetadataValueType { text, number, boolean }

/// Fila del editor de metadatos. [id] es local y estable para la UI.
class MetadataEntry extends Equatable {
  const MetadataEntry({
    required this.id,
    this.key = '',
    this.type = MetadataValueType.text,
    this.text = '',
    this.flag = false,
  });

  final int id;
  final String key;
  final MetadataValueType type;
  final String text;
  final bool flag;

  MetadataEntry copyWith({String? key, MetadataValueType? type, String? text, bool? flag}) => MetadataEntry(
        id: id,
        key: key ?? this.key,
        type: type ?? this.type,
        text: text ?? this.text,
        flag: flag ?? this.flag,
      );

  @override
  List<Object?> get props => <Object?>[id, key, type, text, flag];
}

enum ItemFormStatus { loading, editing, submitting, saved }

/// Error asociado a un campo o a una fila de metadatos.
sealed class ItemFormError extends Equatable {
  const ItemFormError();
}

final class ItemFormValidationError extends ItemFormError {
  const ItemFormValidationError(this.error, {this.entryId});

  final ItemValidationException error;

  /// Fila de metadatos afectada, si se pudo identificar.
  final int? entryId;

  @override
  List<Object?> get props => <Object?>[error.field, error.reason, error.detail, entryId];
}

/// Clave repetida en dos filas.
final class ItemFormDuplicatedKey extends ItemFormError {
  const ItemFormDuplicatedKey(this.key, this.entryId);

  final String key;
  final int entryId;

  @override
  List<Object?> get props => <Object?>[key, entryId];
}

/// Número que no se puede interpretar.
final class ItemFormInvalidNumber extends ItemFormError {
  const ItemFormInvalidNumber(this.entryId);

  final int entryId;

  @override
  List<Object?> get props => <Object?>[entryId];
}

/// Error no ligado a un campo (identificador ya asociado, objeto borrado…).
final class ItemFormGeneralError extends ItemFormError {
  const ItemFormGeneralError(this.error);

  final Object error;

  @override
  List<Object?> get props => <Object?>[error];
}

class ItemFormState extends Equatable {
  const ItemFormState({
    required this.status,
    this.name = '',
    this.description = '',
    this.entries = const <MetadataEntry>[],
    this.initialIdentifier,
    this.parentId,
    this.parentPath = const <HouseholdItem>[],
    this.touched = const <ValidationField>{},
    this.touchedEntries = const <int>{},
    this.errors = const <ItemFormError>[],
    this.submitAttempts = 0,
    this.savedItemId,
  });

  final ItemFormStatus status;

  /// Valores del formulario (al editar, empiezan con los del objeto cargado).
  final String name;
  final String description;
  final List<MetadataEntry> entries;

  /// Identificador que se asociará al crear (desde "Crear nuevo objeto").
  final ({String rawValue, IdentifierType type})? initialIdentifier;

  /// Contenedor en el que se creará el objeto ("Añadir objeto aquí") y su
  /// ruta completa, incluido él mismo, cuando ya se ha cargado.
  final String? parentId;
  final List<HouseholdItem> parentPath;

  /// Campos y filas de metadatos que ya muestran sus errores: los que se
  /// dejaron o todos al pulsar Guardar. Uno sin tocar no muestra ninguno.
  final Set<ValidationField> touched;
  final Set<int> touchedEntries;

  /// Errores a la vista: los de los campos tocados y, como mucho, un error
  /// general ([ItemFormGeneralError]) que se quita al editar.
  final List<ItemFormError> errors;

  /// Veces que Guardar se encontró errores, para llevar el foco al primero.
  final int submitAttempts;
  final String? savedItemId;

  /// Error de [field] (nombre, descripción o metadatos sin fila) a la vista.
  ItemValidationException? fieldError(ValidationField field) => errors
      .whereType<ItemFormValidationError>()
      .where((ItemFormValidationError error) => error.entryId == null && error.error.field == field)
      .firstOrNull
      ?.error;

  ItemFormGeneralError? get generalError => errors.whereType<ItemFormGeneralError>().firstOrNull;

  ItemFormState copyWith({
    ItemFormStatus? status,
    String? name,
    String? description,
    List<MetadataEntry>? entries,
    List<HouseholdItem>? parentPath,
    Set<ValidationField>? touched,
    Set<int>? touchedEntries,
    List<ItemFormError>? errors,
    int? submitAttempts,
    String? savedItemId,
  }) {
    return ItemFormState(
      status: status ?? this.status,
      name: name ?? this.name,
      description: description ?? this.description,
      entries: entries ?? this.entries,
      initialIdentifier: initialIdentifier,
      parentId: parentId,
      parentPath: parentPath ?? this.parentPath,
      touched: touched ?? this.touched,
      touchedEntries: touchedEntries ?? this.touchedEntries,
      errors: errors ?? this.errors,
      submitAttempts: submitAttempts ?? this.submitAttempts,
      savedItemId: savedItemId ?? this.savedItemId,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        status,
        name,
        description,
        entries,
        initialIdentifier,
        parentId,
        parentPath,
        touched,
        touchedEntries,
        errors,
        submitAttempts,
        savedItemId,
      ];
}

/// Resultado de [ItemFormCubit.validate]: los errores de todos los campos y,
/// si no hay, los metadatos listos para guardar.
typedef ItemFormCheck = ({List<ItemFormError> errors, Map<String, Object?> metadata});

/// Formulario de creación y edición de objetos (Cubit, §11.1).
///
/// Valida mientras se escribe: un campo muestra sus errores desde que se deja
/// o se pulsa Guardar, y desde ahí se revalida con cada cambio. Guardar usa la
/// misma validación ([validate]), así que nunca discrepan.
class ItemFormCubit extends Cubit<ItemFormState> {
  /// Formulario de creación, opcionalmente con el identificador escaneado o
  /// dentro de un contenedor ([parentId], cuya ruta se lee de [watchItemTree]).
  ItemFormCubit.create({
    required CreateItem createItem,
    ({String rawValue, IdentifierType type})? identifier,
    String? parentId,
    WatchItemTree? watchItemTree,
  })  : _createItem = createItem,
        _updateItem = null,
        _itemId = null,
        super(ItemFormState(status: ItemFormStatus.editing, initialIdentifier: identifier, parentId: parentId)) {
    if (parentId != null && watchItemTree != null) {
      _loadParentPath(parentId, watchItemTree);
    }
  }

  /// Formulario de edición: carga el objeto con [getItem].
  ItemFormCubit.edit(
    String itemId, {
    required GetItem getItem,
    required UpdateItem updateItem,
  })  : _createItem = null,
        _updateItem = updateItem,
        _itemId = itemId,
        super(const ItemFormState(status: ItemFormStatus.loading)) {
    _load(getItem);
  }

  /// Campos que Guardar marca como tocados.
  static const Set<ValidationField> _formFields = <ValidationField>{
    ValidationField.name,
    ValidationField.description,
    ValidationField.metadata,
  };

  final CreateItem? _createItem;
  final UpdateItem? _updateItem;
  final String? _itemId;
  int _nextEntryId = 0;

  bool get isEditing => _itemId != null;

  /// Objeto que se edita; `null` al crear.
  String? get itemId => _itemId;

  /// Si el contenedor ya no existe, la ruta queda vacía y el error llega al
  /// guardar.
  Future<void> _loadParentPath(String parentId, WatchItemTree watchItemTree) async {
    final ItemTree tree = await watchItemTree().first;
    final HouseholdItem? parent = tree[parentId];
    if (parent != null && !isClosed) {
      emit(state.copyWith(parentPath: <HouseholdItem>[...tree.pathOf(parentId), parent]));
    }
  }

  Future<void> _load(GetItem getItem) async {
    try {
      final HouseholdItem item = await getItem(_itemId!);
      emit(
        state.copyWith(
          status: ItemFormStatus.editing,
          name: item.name,
          description: item.description,
          entries: <MetadataEntry>[
            for (final MapEntry<String, Object>(:String key, :Object value) in item.metadata.values.entries)
              MetadataEntry(
                id: _nextEntryId++,
                key: key,
                type: switch (value) {
                  bool() => MetadataValueType.boolean,
                  num() => MetadataValueType.number,
                  _ => MetadataValueType.text,
                },
                text: value is bool ? '' : '$value',
                flag: value is bool && value,
              ),
          ],
        ),
      );
    } catch (error) {
      emit(state.copyWith(status: ItemFormStatus.editing, errors: <ItemFormError>[ItemFormGeneralError(error)]));
    }
  }

  void nameChanged(String name) => _edit(state.copyWith(name: name));

  void descriptionChanged(String description) => _edit(state.copyWith(description: description));

  /// El usuario dejó [field]: desde ahora muestra sus errores.
  void fieldLeft(ValidationField field) {
    if (!isClosed && state.status == ItemFormStatus.editing) {
      _edit(state.copyWith(touched: <ValidationField>{...state.touched, field}), keepGeneralError: true);
    }
  }

  /// El usuario dejó un campo de la fila [entryId]: desde ahora muestra sus
  /// errores.
  void entryLeft(int entryId) {
    if (!isClosed && state.status == ItemFormStatus.editing) {
      _edit(state.copyWith(touchedEntries: <int>{...state.touchedEntries, entryId}), keepGeneralError: true);
    }
  }

  void addEntry() =>
      _edit(state.copyWith(entries: <MetadataEntry>[...state.entries, MetadataEntry(id: _nextEntryId++)]));

  void removeEntry(int entryId) => _edit(
        state.copyWith(
          entries: state.entries.where((MetadataEntry entry) => entry.id != entryId).toList(),
          touchedEntries: <int>{...state.touchedEntries}..remove(entryId),
        ),
      );

  void updateEntry(MetadataEntry entry) => _edit(
        state.copyWith(
          entries: <MetadataEntry>[
            for (final MetadataEntry current in state.entries) current.id == entry.id ? entry : current,
          ],
        ),
      );

  Future<void> submit() async {
    if (state.status != ItemFormStatus.editing) {
      return;
    }
    final ItemFormCheck check = validate(state);
    final ItemFormState touched = state.copyWith(
      touched: _formFields,
      touchedEntries: <int>{for (final MetadataEntry entry in state.entries) entry.id},
    );
    if (check.errors.isNotEmpty) {
      emit(touched.copyWith(errors: check.errors, submitAttempts: state.submitAttempts + 1));
      return;
    }

    emit(touched.copyWith(status: ItemFormStatus.submitting, errors: const <ItemFormError>[]));
    try {
      final String itemId = isEditing
          ? (await _updateItem!(_itemId!, name: state.name, description: state.description, metadata: check.metadata))
              .id
          : (await _createItem!(
              name: state.name,
              description: state.description,
              metadata: check.metadata,
              identifier: state.initialIdentifier,
              parentId: state.parentId,
            ))
              .id;
      emit(state.copyWith(status: ItemFormStatus.saved, savedItemId: itemId));
    } on ItemValidationException catch (error) {
      // No debería llegar: [validate] aplica las mismas reglas.
      emit(state.copyWith(status: ItemFormStatus.editing, errors: <ItemFormError>[ItemFormValidationError(error)]));
    } catch (error) {
      emit(state.copyWith(status: ItemFormStatus.editing, errors: <ItemFormError>[ItemFormGeneralError(error)]));
    }
  }

  /// Aplica [next] y recalcula los errores a la vista. Editar quita el error
  /// general; dejar un campo, no.
  void _edit(ItemFormState next, {bool keepGeneralError = false}) {
    final ItemFormGeneralError? general = keepGeneralError ? next.generalError : null;
    final List<ItemFormError> visible = <ItemFormError>[?general];
    for (final ItemFormError error in validate(next).errors) {
      final bool shown = switch (error) {
        ItemFormValidationError(:final int entryId?) ||
        ItemFormDuplicatedKey(:final int entryId) ||
        ItemFormInvalidNumber(:final int entryId) =>
          next.touchedEntries.contains(entryId),
        ItemFormValidationError(:final ItemValidationException error) => next.touched.contains(error.field),
        ItemFormGeneralError() => true,
      };
      if (shown) {
        visible.add(error);
      }
    }
    emit(next.copyWith(errors: visible));
  }

  /// Valida todos los campos de [state] con las reglas de los casos de uso
  /// ([ItemValidator], [ItemMetadata]). Guardar y la validación al escribir
  /// usan esta función.
  static ItemFormCheck validate(ItemFormState state) {
    final List<ItemFormError> errors = <ItemFormError>[];
    void check(void Function() rule, {int? entryId}) {
      try {
        rule();
      } on ItemValidationException catch (error) {
        errors.add(ItemFormValidationError(error, entryId: entryId));
      }
    }

    check(() => ItemValidator.name(state.name));
    check(() => ItemValidator.description(state.description));

    final Map<String, Object?> metadata = <String, Object?>{};
    final int entryErrors = errors.length;
    for (final MetadataEntry entry in state.entries) {
      final String key = entry.key.trim();
      if (key.isEmpty && entry.text.trim().isEmpty && entry.type != MetadataValueType.boolean) {
        continue; // Fila vacía: se ignora.
      }
      if (metadata.containsKey(key)) {
        errors.add(ItemFormDuplicatedKey(key, entry.id));
        continue;
      }
      final Object? value = switch (entry.type) {
        MetadataValueType.text => entry.text,
        MetadataValueType.boolean => entry.flag,
        MetadataValueType.number => _parseNumber(entry.text),
      };
      if (value == null) {
        errors.add(ItemFormInvalidNumber(entry.id));
        continue;
      }
      check(() => ItemMetadata(<String, Object?>{key: value}), entryId: entry.id);
      metadata[key] = value;
    }
    if (errors.length == entryErrors) {
      // Reglas del conjunto (número de entradas).
      check(() => ItemMetadata(metadata));
    }
    return (errors: errors, metadata: metadata);
  }

  /// Acepta coma o punto decimal. Sin decimales devuelve un `int`.
  static num? _parseNumber(String text) {
    final String normalized = text.trim().replaceAll(',', '.');
    return int.tryParse(normalized) ?? double.tryParse(normalized);
  }
}
