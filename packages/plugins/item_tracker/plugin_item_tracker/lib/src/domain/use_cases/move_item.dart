import 'package:core_utils/core_utils.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import 'containment_changes.dart';

/// Mete un objeto dentro de otro, o lo saca de su contenedor con
/// `parentId: null`. Lo que contiene el objeto se mueve con él.
///
/// Registra `moved` en el objeto, `childRemoved` en el contenedor anterior y
/// `childAdded` en el nuevo. El anterior sigue siendo contenedor aunque quede
/// vacío. Si el contenedor no cambia, no escribe nada.
class MoveItem {
  const MoveItem(this._repository, this._ids, this._clock, this._policy);

  final HouseholdItemRepository _repository;
  final IdGenerator _ids;
  final Clock _clock;
  final ContainmentPolicy _policy;

  Future<HouseholdItem> call(String itemId, {required String? parentId}) async {
    final ItemTree tree = ItemTree(await _repository.getAll());
    final HouseholdItem item = tree[itemId] ?? (throw ItemNotFoundException(itemId));
    if (item.parentId == parentId) {
      return item;
    }

    HouseholdItem? newParent;
    if (parentId != null) {
      newParent = tree[parentId] ?? (throw ItemNotFoundException(parentId));
      if (parentId == itemId || tree.isInside(parentId, ancestorId: itemId)) {
        throw ItemContainmentCycleException(itemId: itemId, parentId: parentId);
      }
      if (!_policy.allows(parentDepth: tree.depthOf(parentId), subtreeHeight: tree.heightOf(itemId))) {
        throw ItemContainmentTooDeepException(_policy.maxDepth);
      }
    }
    final HouseholdItem? oldParent = item.parentId == null ? null : tree[item.parentId!];

    final DateTime now = _clock.nowUtc();
    final HouseholdItem moved = item.copyWith(parentId: () => parentId, updatedAt: now);
    final ContainmentChanges changes = ContainmentChanges(_ids, now);
    await _repository.moveItem(
      moved,
      <ItemEvent>[
        changes.event(itemId, ItemEventKind.moved, newParent),
        if (oldParent != null) changes.event(oldParent.id, ItemEventKind.childRemoved, item),
        if (newParent != null) changes.event(newParent.id, ItemEventKind.childAdded, item),
      ],
      others: ContainmentChanges.keepAsContainer(oldParent),
    );
    return moved;
  }
}
