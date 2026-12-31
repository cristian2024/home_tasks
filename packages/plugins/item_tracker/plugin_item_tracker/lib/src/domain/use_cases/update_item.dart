import 'package:core_utils/core_utils.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import 'containment_changes.dart';

/// Edita un objeto. Si algo cambia, actualiza `updatedAt` y registra un
/// evento técnico con los campos modificados; si no, no escribe nada.
///
/// [call] recibe `quantity` como función para distinguir quitar la cantidad
/// (`() => null`) de no tocarla (`null`).
///
/// Al dejar de ser contenedor (`isContainer: false`), `takeOutContents` saca
/// su contenido al contenedor del objeto (o lo deja suelto) en la misma
/// escritura. Sin él, un objeto con contenido sigue siendo contenedor: así no
/// se saca nada que el usuario no haya visto.
class UpdateItem {
  const UpdateItem(this._repository, this._ids, this._clock);

  final HouseholdItemRepository _repository;
  final IdGenerator _ids;
  final Clock _clock;

  Future<HouseholdItem> call(
    String itemId, {
    String? name,
    String? description,
    Map<String, Object?>? metadata,
    bool? isContainer,
    bool takeOutContents = false,
    int? Function()? quantity,
    String? unit,
  }) async {
    final HouseholdItem? current = await _repository.getById(itemId);
    if (current == null) {
      throw ItemNotFoundException(itemId);
    }

    final String newName = name == null ? current.name : ItemValidator.name(name);
    final String newDescription = description == null ? current.description : ItemValidator.description(description);
    final ItemMetadata newMetadata = metadata == null ? current.metadata : ItemMetadata(metadata);
    final int? newQuantity = quantity == null ? current.quantity : ItemValidator.quantity(quantity());
    final String newUnit = unit == null ? current.unit : ItemValidator.unit(unit);

    // Solo hace falta saber qué contiene si se decide si es contenedor.
    final ItemTree? tree = isContainer == null ? null : ItemTree(await _repository.getAll());
    final bool wasContainer = tree?.isContainer(itemId) ?? current.isContainer;
    final bool newIsContainer = switch (isContainer) {
      null => current.isContainer,
      true => true,
      false => !takeOutContents && tree!.childrenOf(itemId).isNotEmpty,
    };

    final List<String> changedFields = <String>[
      if (newName != current.name) 'name',
      if (newDescription != current.description) 'description',
      if (newMetadata != current.metadata) 'metadata',
      if (isContainer != null && newIsContainer != wasContainer) 'container',
      if (newQuantity != current.quantity) 'quantity',
      if (newUnit != current.unit) 'unit',
    ];
    if (changedFields.isEmpty) {
      return current;
    }

    final DateTime now = _clock.nowUtc();
    final HouseholdItem updated = current.copyWith(
      name: newName,
      description: newDescription,
      metadata: newMetadata,
      isContainer: newIsContainer,
      quantity: () => newQuantity,
      unit: newUnit,
      updatedAt: now,
    );
    final ItemEvent updatedEvent = ItemEvent(
      id: _ids.newId(),
      itemId: itemId,
      kind: ItemEventKind.updated,
      title: '',
      description: changedFields.join(','),
      timestamp: now,
    );
    final List<HouseholdItem> contents = tree?.childrenOf(itemId) ?? const <HouseholdItem>[];
    if (newIsContainer || contents.isEmpty) {
      await _repository.updateItem(updated, updatedEvent);
      return updated;
    }

    final ContainmentChanges changes = ContainmentChanges(_ids, now);
    final ({List<HouseholdItem> moved, List<ItemEvent> events}) released =
        changes.takeOut(tree!, itemId, destination: current.parentId == null ? null : tree[current.parentId!]);
    await _repository.moveItem(
      updated,
      <ItemEvent>[
        updatedEvent,
        for (final HouseholdItem child in contents) changes.event(itemId, ItemEventKind.childRemoved, child),
        ...released.events,
      ],
      others: released.moved,
    );
    return updated;
  }
}
