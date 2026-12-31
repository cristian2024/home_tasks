import 'package:bloc/bloc.dart';
import 'package:core_utils/core_utils.dart';
import 'package:equatable/equatable.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../domain/use_cases/create_item.dart';
import '../../domain/use_cases/item_queries.dart';
import '../../domain/use_cases/update_item.dart';
import 'property_entry.dart';

enum ItemFormStatus { loading, editing, submitting, saved }

sealed class ItemFormError extends Equatable {
  const ItemFormError();
}

/// Error de un campo del objeto.
final class ItemFormValidationError extends ItemFormError {
  const ItemFormValidationError(this.error);

  final ItemValidationException error;

  @override
  List<Object?> get props => <Object?>[error.field, error.reason, error.detail];
}

/// Error de un campo de una tarjeta de propiedad.
final class ItemFormPropertyError extends ItemFormError {
  const ItemFormPropertyError(this.entryId, this.field, this.error);

  final int entryId;
  final PropertyField field;
  final PropertyError error;

  @override
  List<Object?> get props => <Object?>[entryId, field, error];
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
    this.properties = const <PropertyEntry>[],
    this.identifiers = const <IdentifierInput>[],
    this.parentId,
    this.parentPath = const <HouseholdItem>[],
    this.isContainer = false,
    this.contentsCount = 0,
    this.container,
    this.takeOutContents = false,
    this.quantity,
    this.unit = '',
    this.error,
    this.savedItemId,
  });

  final ItemFormStatus status;

  /// Valores iniciales (al editar, los del objeto cargado).
  final String name;
  final String description;
  final List<PropertyEntry> properties;

  /// Identificador que se asociará al crear (desde "Crear nuevo objeto").
  final List<IdentifierInput> identifiers;

  /// Contenedor en el que se creará el objeto ("Añadir objeto aquí") y su
  /// ruta completa, incluido él mismo, cuando ya se ha cargado.
  final String? parentId;
  final List<HouseholdItem> parentPath;

  /// Si puede contener objetos.
  final bool isContainer;

  /// Al editar, cuántos objetos tiene dentro directamente y en qué contenedor
  /// está él (`null`: suelto), que es adonde pasaría su contenido.
  final int contentsCount;
  final HouseholdItem? container;

  /// Al guardar se saca el contenido, porque deja de ser contenedor.
  final bool takeOutContents;

  /// Valores iniciales de la cantidad y su unidad.
  final int? quantity;
  final String unit;
  final ItemFormError? error;
  final String? savedItemId;

  /// Las sugeridas que aún no tiene, y las personalizadas, que siempre se
  /// pueden añadir.
  List<PropertyKind> get availableKinds => <PropertyKind>[
        for (final PropertyKind kind in PropertyKind.values)
          if (kind == PropertyKind.custom || properties.every((PropertyEntry entry) => entry.kind != kind)) kind,
      ];

  bool get canAddProperty => properties.length < ItemValidator.maxProperties;

  ItemFormState copyWith({
    ItemFormStatus? status,
    String? name,
    String? description,
    List<PropertyEntry>? properties,
    List<IdentifierInput>? identifiers,
    List<HouseholdItem>? parentPath,
    bool? isContainer,
    int? contentsCount,
    HouseholdItem? container,
    bool? takeOutContents,
    int? quantity,
    String? unit,
    ItemFormError? Function()? error,
    String? savedItemId,
  }) {
    return ItemFormState(
      status: status ?? this.status,
      name: name ?? this.name,
      description: description ?? this.description,
      properties: properties ?? this.properties,
      identifiers: identifiers ?? this.identifiers,
      parentId: parentId,
      parentPath: parentPath ?? this.parentPath,
      isContainer: isContainer ?? this.isContainer,
      contentsCount: contentsCount ?? this.contentsCount,
      container: container ?? this.container,
      takeOutContents: takeOutContents ?? this.takeOutContents,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      error: error == null ? this.error : error(),
      savedItemId: savedItemId ?? this.savedItemId,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        status,
        name,
        description,
        properties,
        identifiers,
        parentId,
        parentPath,
        isContainer,
        contentsCount,
        container,
        takeOutContents,
        quantity,
        unit,
        error,
        savedItemId,
      ];
}

/// Formulario de creación y edición de objetos (Cubit, §11.1).
class ItemFormCubit extends Cubit<ItemFormState> {
  /// Formulario de creación, opcionalmente con el identificador escaneado o
  /// dentro de un contenedor ([parentId], cuya ruta se lee de [watchItemTree]).
  /// [isContainer] es el valor inicial de «Puede contener objetos».
  ItemFormCubit.create({
    required CreateItem createItem,
    required IdGenerator ids,
    ({String rawValue, IdentifierType type})? identifier,
    String? parentId,
    bool isContainer = false,
    WatchItemTree? watchItemTree,
  })  : _createItem = createItem,
        _ids = ids,
        _updateItem = null,
        _itemId = null,
        super(
          ItemFormState(
            status: ItemFormStatus.editing,
            identifiers: <IdentifierInput>[?identifier],
            parentId: parentId,
            isContainer: isContainer,
          ),
        ) {
    if (parentId != null && watchItemTree != null) {
      _loadParentPath(parentId, watchItemTree);
    }
  }

  /// Formulario de edición: carga el objeto con [getItem] y lo que contiene de
  /// [watchItemTree].
  ItemFormCubit.edit(
    String itemId, {
    required GetItem getItem,
    required UpdateItem updateItem,
    required IdGenerator ids,
    required WatchItemTree watchItemTree,
  })  : _createItem = null,
        _ids = ids,
        _updateItem = updateItem,
        _itemId = itemId,
        super(const ItemFormState(status: ItemFormStatus.loading)) {
    _load(getItem, watchItemTree);
  }

  final CreateItem? _createItem;
  final UpdateItem? _updateItem;
  final String? _itemId;

  /// Para las propiedades personalizadas nuevas.
  final IdGenerator _ids;
  ItemProperties _loadedProperties = const ItemProperties.empty();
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

  Future<void> _load(GetItem getItem, WatchItemTree watchItemTree) async {
    try {
      final HouseholdItem item = await getItem(_itemId!);
      final ItemTree tree = await watchItemTree().first;
      if (isClosed) {
        return;
      }
      _loadedProperties = item.properties;
      emit(
        state.copyWith(
          status: ItemFormStatus.editing,
          name: item.name,
          description: item.description,
          isContainer: tree.isContainer(item.id),
          contentsCount: tree.childrenOf(item.id).length,
          container: tree.pathOf(item.id).lastOrNull,
          quantity: item.quantity,
          unit: item.unit,
          properties: <PropertyEntry>[
            for (final ItemProperty property in item.properties.values) PropertyEntry.of(_nextEntryId++, property),
          ],
        ),
      );
    } catch (error) {
      emit(state.copyWith(status: ItemFormStatus.editing, error: () => ItemFormGeneralError(error)));
    }
  }

  /// Al editar, el error del último guardado deja de valer.
  void edited() {
    if (state.error != null) {
      emit(state.copyWith(error: () => null));
    }
  }

  /// Activa o desactiva «Puede contener objetos». Para desactivarlo con
  /// contenido, la pantalla pregunta antes y pasa [takeOutContents]; nada
  /// cambia hasta guardar.
  void setContainer(bool value, {bool takeOutContents = false}) =>
      emit(state.copyWith(isContainer: value, takeOutContents: takeOutContents, error: () => null));

  /// Identificadores para asociar al crear el objeto. Los repetidos se ignoran.
  void addIdentifiers(List<IdentifierInput> identifiers) => emit(
        state.copyWith(
          identifiers: <IdentifierInput>{...state.identifiers, ...identifiers}.toList(),
          error: () => null,
        ),
      );

  void removeIdentifier(IdentifierInput identifier) => emit(
        state.copyWith(
          identifiers: state.identifiers.where((IdentifierInput other) => other != identifier).toList(),
          error: () => null,
        ),
      );

  /// Añade una tarjeta vacía de [kind] y devuelve su id local.
  int addProperty(PropertyKind kind) {
    final PropertyEntry entry = PropertyEntry(
      id: _nextEntryId++,
      kind: kind,
      propertyId: kind == PropertyKind.custom ? _ids.newId() : '',
    );
    _setProperties(<PropertyEntry>[...state.properties, entry]);
    return entry.id;
  }

  void removeProperty(int entryId) =>
      _setProperties(state.properties.where((PropertyEntry entry) => entry.id != entryId).toList());

  void updateProperty(PropertyEntry entry) => _setProperties(
        <PropertyEntry>[for (final PropertyEntry other in state.properties) other.id == entry.id ? entry : other],
      );

  /// El día elegido para la tarjeta [entryId], que pudo cambiar o quitarse
  /// mientras se elegía.
  void setPropertyDay(int entryId, DateTime date) => _setProperties(<PropertyEntry>[
        for (final PropertyEntry entry in state.properties)
          entry.id == entryId ? entry.copyWith(day: CalendarDay.of(date)) : entry,
      ]);

  void _setProperties(List<PropertyEntry> properties) =>
      emit(state.copyWith(properties: properties, error: () => null));

  /// [quantity] es el texto de su campo; vacío es sin cantidad.
  Future<void> submit({
    required String name,
    required String description,
    String quantity = '',
    String unit = '',
  }) async {
    if (state.status != ItemFormStatus.editing) {
      return;
    }
    final ItemFormPropertyError? propertyError = _propertyError();
    if (propertyError != null) {
      emit(state.copyWith(error: () => propertyError));
      return;
    }

    emit(state.copyWith(status: ItemFormStatus.submitting, error: () => null));
    try {
      final int? parsedQuantity = ItemValidator.parseQuantity(quantity);
      final ItemProperties properties = ItemProperties(<ItemProperty>[
        for (final PropertyEntry entry in state.properties)
          if (!entry.isBlank) entry.toProperty(newId: _ids.newId),
      ]);
      final String itemId = isEditing
          ? (await _updateItem!(
              _itemId!,
              name: name,
              description: description,
              // Sin tocarlas no pisa las que llegaron con el formulario abierto.
              properties: properties == _loadedProperties ? null : properties,
              isContainer: state.isContainer,
              takeOutContents: state.takeOutContents,
              // Si no se tocó, no pisa un ajuste llegado con el formulario
              // abierto.
              quantity: parsedQuantity == state.quantity ? null : () => parsedQuantity,
              unit: unit,
            ))
              .id
          : (await _createItem!(
              name: name,
              description: description,
              properties: properties,
              identifiers: state.identifiers,
              parentId: state.parentId,
              isContainer: state.isContainer,
              quantity: parsedQuantity,
              unit: unit,
            ))
              .id;
      emit(state.copyWith(status: ItemFormStatus.saved, savedItemId: itemId));
    } on ItemValidationException catch (error) {
      emit(state.copyWith(status: ItemFormStatus.editing, error: () => ItemFormValidationError(error)));
    } catch (error) {
      emit(state.copyWith(status: ItemFormStatus.editing, error: () => ItemFormGeneralError(error)));
    }
  }

  /// El primer problema de las tarjetas, o `null`.
  ItemFormPropertyError? _propertyError() {
    for (final PropertyEntry entry in state.properties) {
      for (final PropertyField field in PropertyField.values) {
        final PropertyError? error = entry.errorOf(field, state.properties);
        if (error != null) {
          return ItemFormPropertyError(entry.id, field, error);
        }
      }
    }
    return null;
  }
}
