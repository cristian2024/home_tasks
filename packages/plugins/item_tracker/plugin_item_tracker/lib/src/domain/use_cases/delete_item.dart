import 'package:core_utils/core_utils.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import 'containment_changes.dart';

/// Qué pasa con lo que contiene un objeto al borrarlo.
enum DeletedContents {
  /// Su contenido directo sale al contenedor del objeto borrado (o queda
  /// suelto si no estaba dentro de ninguno), con todo lo que contiene.
  moveToParent,

  /// Se borra con él, a cualquier profundidad.
  deleteAll,
}

/// Borra un objeto con borrado lógico (spec §10.3). Sus identificadores, y
/// los de lo que se borre con él, quedan libres.
///
/// Registra `childRemoved` en su contenedor. Con
/// [DeletedContents.moveToParent], cada objeto que sale registra `moved` y el
/// contenedor que lo recibe, `childAdded`. Su contenedor sigue siéndolo aunque
/// quede vacío.
class DeleteItem {
  const DeleteItem(this._repository, this._ids, this._clock);

  final HouseholdItemRepository _repository;
  final IdGenerator _ids;
  final Clock _clock;

  Future<void> call(String itemId, {required DeletedContents contents}) async {
    final ItemTree tree = ItemTree(await _repository.getAll());
    final HouseholdItem item = tree[itemId] ?? (throw ItemNotFoundException(itemId));
    final HouseholdItem? parent = item.parentId == null ? null : tree[item.parentId!];
    final DateTime now = _clock.nowUtc();
    final ContainmentChanges changes = ContainmentChanges(_ids, now);
    final List<String> deleted = <String>[itemId];
    final List<HouseholdItem> moved = <HouseholdItem>[];
    final List<ItemEvent> events = <ItemEvent>[
      if (parent != null) changes.event(parent.id, ItemEventKind.childRemoved, item),
    ];
    switch (contents) {
      case DeletedContents.deleteAll:
        deleted.addAll(tree.descendantsOf(itemId).map((HouseholdItem descendant) => descendant.id));
      case DeletedContents.moveToParent:
        final ({List<HouseholdItem> moved, List<ItemEvent> events}) released =
            changes.takeOut(tree, itemId, destination: parent);
        moved.addAll(released.moved);
        events.addAll(released.events);
    }
    moved.addAll(ContainmentChanges.keepAsContainer(parent));

    await _repository.deleteItems(deleted, deletedAt: now, moved: moved, events: events);
  }
}
