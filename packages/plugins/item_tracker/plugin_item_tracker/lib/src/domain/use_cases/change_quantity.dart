import 'package:core_utils/core_utils.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

/// Ajusta la cantidad de un objeto sin pasar por el formulario y registra un
/// evento técnico con la nueva. Si ya era esa, no escribe nada.
class ChangeQuantity {
  const ChangeQuantity(this._repository, this._ids, this._clock);

  final HouseholdItemRepository _repository;
  final IdGenerator _ids;
  final Clock _clock;

  Future<HouseholdItem> call(String itemId, int quantity) async {
    final int? newQuantity = ItemValidator.quantity(quantity);
    final HouseholdItem? current = await _repository.getById(itemId);
    if (current == null) {
      throw ItemNotFoundException(itemId);
    }
    if (newQuantity == current.quantity) {
      return current;
    }
    final DateTime now = _clock.nowUtc();
    final HouseholdItem updated = current.copyWith(quantity: () => newQuantity, updatedAt: now);
    await _repository.updateItem(
      updated,
      ItemEvent(
        id: _ids.newId(),
        itemId: itemId,
        kind: ItemEventKind.quantityChanged,
        title: '$newQuantity',
        description: '',
        timestamp: now,
      ),
    );
    return updated;
  }
}
