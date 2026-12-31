import 'package:core_utils/core_utils.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import 'create_item.dart';

/// Asocia un identificador físico a un objeto existente (AC-05). Un
/// identificador ya ligado a cualquier objeto se rechaza: nunca se mueve.
class BindIdentifier {
  const BindIdentifier(this._repository, this._ids, this._clock);

  final HouseholdItemRepository _repository;
  final IdGenerator _ids;
  final Clock _clock;

  Future<PhysicalIdentifier> call(String itemId, {required String rawValue, required IdentifierType type}) async =>
      (await all(itemId, <IdentifierInput>[(rawValue: rawValue, type: type)])).single;

  /// Asocia [inputs] a la vez: si alguno ya está ligado, no asocia ninguno.
  Future<List<PhysicalIdentifier>> all(String itemId, List<IdentifierInput> inputs) async {
    final List<IdentifierInput> valid = <IdentifierInput>[
      for (final IdentifierInput input in inputs)
        (rawValue: ItemValidator.identifierValue(input.rawValue), type: input.type),
    ];
    if (await _repository.getById(itemId) == null) {
      throw ItemNotFoundException(itemId);
    }
    final DateTime now = _clock.nowUtc();
    final List<PhysicalIdentifier> identifiers = <PhysicalIdentifier>[];
    for (final (rawValue: String value, :IdentifierType type) in valid) {
      final PhysicalIdentifier? existing = await _repository.findIdentifier(value, type);
      if (existing != null) {
        throw IdentifierAlreadyBoundException(rawValue: value, type: type, boundItemId: existing.itemId);
      }
      identifiers.add(
        PhysicalIdentifier(id: _ids.newId(), rawValue: value, type: type, itemId: itemId, boundAt: now),
      );
    }
    await _repository.bindIdentifiers(identifiers, <ItemEvent>[
      for (final PhysicalIdentifier identifier in identifiers)
        ItemEvent(
          id: _ids.newId(),
          itemId: itemId,
          kind: ItemEventKind.identifierBound,
          title: identifier.type.name,
          description: identifier.rawValue,
          timestamp: now,
        ),
    ]);
    return identifiers;
  }
}
