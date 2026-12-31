import 'package:core_events/core_events.dart';
import 'package:core_utils/core_utils.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

/// Identificador físico que se asocia al crear un objeto.
typedef IdentifierInput = ({String rawValue, IdentifierType type});

/// Crea un objeto, opcionalmente con su primer identificador y dentro de un
/// contenedor ([parentId]), registra los eventos técnicos y publica
/// [ItemCreatedCrossEvent].
class CreateItem {
  const CreateItem(this._repository, this._ids, this._clock, this._eventBus, [this._policy = const ContainmentPolicy()]);

  final HouseholdItemRepository _repository;
  final IdGenerator _ids;
  final Clock _clock;
  final EventBus _eventBus;
  final ContainmentPolicy _policy;

  Future<HouseholdItem> call({
    required String name,
    String description = '',
    ItemProperties properties = const ItemProperties.empty(),
    IdentifierInput? identifier,
    String? parentId,
    bool isContainer = false,
    int? quantity,
    String unit = '',
  }) async {
    HouseholdItem? parent;
    if (parentId != null) {
      final ItemTree tree = ItemTree(await _repository.getAll());
      parent = tree[parentId] ?? (throw ItemNotFoundException(parentId));
      if (!_policy.allows(parentDepth: tree.depthOf(parentId), subtreeHeight: 1)) {
        throw ItemContainmentTooDeepException(_policy.maxDepth);
      }
    }

    final HouseholdItem item = HouseholdItem(
      id: _ids.newId(),
      name: ItemValidator.name(name),
      description: ItemValidator.description(description),
      properties: ItemValidator.properties(properties),
      createdAt: _clock.nowUtc(),
      updatedAt: _clock.nowUtc(),
      parentId: parent?.id,
      isContainer: isContainer,
      quantity: ItemValidator.quantity(quantity),
      unit: ItemValidator.unit(unit),
    );

    PhysicalIdentifier? bound;
    if (identifier != null) {
      final String rawValue = ItemValidator.identifierValue(identifier.rawValue);
      final PhysicalIdentifier? existing = await _repository.findIdentifier(rawValue, identifier.type);
      if (existing != null) {
        throw IdentifierAlreadyBoundException(
          rawValue: rawValue,
          type: identifier.type,
          boundItemId: existing.itemId,
        );
      }
      bound = PhysicalIdentifier(
        id: _ids.newId(),
        rawValue: rawValue,
        type: identifier.type,
        itemId: item.id,
        boundAt: item.createdAt,
      );
    }

    await _repository.createItem(
      item,
      identifier: bound,
      events: <ItemEvent>[
        ItemEvent(
          id: _ids.newId(),
          itemId: item.id,
          kind: ItemEventKind.created,
          title: item.name,
          description: '',
          timestamp: item.createdAt,
        ),
        if (bound != null)
          ItemEvent(
            id: _ids.newId(),
            itemId: item.id,
            kind: ItemEventKind.identifierBound,
            title: bound.type.name,
            description: bound.rawValue,
            timestamp: item.createdAt,
          ),
        if (parent != null)
          ItemEvent(
            id: _ids.newId(),
            itemId: parent.id,
            kind: ItemEventKind.childAdded,
            title: item.name,
            description: item.id,
            timestamp: item.createdAt,
          ),
      ],
    );
    _eventBus.publish(ItemCreatedCrossEvent(itemId: item.id, itemName: item.name, emittedAt: item.createdAt));
    return item;
  }
}
