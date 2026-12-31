import 'package:core_utils/core_utils.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

/// Cambios de contenedor que comparten los casos de uso, con los eventos
/// técnicos que registran. Todos llevan la fecha [now].
class ContainmentChanges {
  const ContainmentChanges(this._ids, this.now);

  final IdGenerator _ids;
  final DateTime now;

  /// Evento técnico de [itemId] sobre [subject] (el contenedor o el contenido).
  ItemEvent event(String itemId, ItemEventKind kind, HouseholdItem? subject) => ItemEvent(
        id: _ids.newId(),
        itemId: itemId,
        kind: kind,
        title: subject?.name ?? '',
        description: subject?.id ?? '',
        timestamp: now,
      );

  /// Saca el contenido directo de [container], con todo lo que contiene, a
  /// [destination] (`null`: queda suelto).
  ({List<HouseholdItem> moved, List<ItemEvent> events}) takeOut(
    ItemTree tree,
    String container, {
    required HouseholdItem? destination,
  }) {
    final List<HouseholdItem> moved = <HouseholdItem>[];
    final List<ItemEvent> events = <ItemEvent>[];
    for (final HouseholdItem child in tree.childrenOf(container)) {
      moved.add(child.copyWith(parentId: () => destination?.id, updatedAt: now));
      events.add(event(child.id, ItemEventKind.moved, destination));
      if (destination != null) {
        events.add(event(destination.id, ItemEventKind.childAdded, child));
      }
    }
    return (moved: moved, events: events);
  }

  /// [container] marcado como contenedor, si algo sale de él y no lo estaba:
  /// los creados antes de la marca solo lo eran por lo que tenían dentro, y
  /// al vaciarse dejarían de serlo. Vacío si no hay nada que cambiar.
  static List<HouseholdItem> keepAsContainer(HouseholdItem? container) => <HouseholdItem>[
        if (container != null && !container.isContainer) container.copyWith(isContainer: true),
      ];
}
