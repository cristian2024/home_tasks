import 'package:core_sync/core_sync.dart';

import '../entities/household_item.dart';
import '../entities/item_event.dart';
import '../entities/physical_identifier.dart';
import '../errors/item_tracker_exception.dart';
import '../value_objects/item_metadata.dart';

/// Colecciones de item_tracker en la sincronización.
abstract final class ItemTrackerCollections {
  static const String items = 'item_tracker.items';
  static const String identifiers = 'item_tracker.identifiers';
  static const String events = 'item_tracker.events';

  static const Set<String> all = <String>{items, identifiers, events};
}

/// Conversión entre las entidades de item_tracker y sus campos sincronizados.
///
/// Las fechas viajan en ISO 8601 (UTC) y los enums por su nombre.
abstract final class ItemTrackerCodec {
  static const String deletedAt = 'deletedAt';
  static const String parentId = 'parentId';

  /// Solo se escribe si el objeto está marcado. Sin marca va `null`, que para
  /// la sincronización es lo mismo que no tener el campo: así un dispositivo
  /// recién actualizado no apaga con cualquier edición la marca que otro puso.
  static const String isContainer = 'isContainer';

  /// Sin cantidad o sin unidad va `null`, por el mismo motivo. El 0 sí se
  /// escribe: es un objeto agotado.
  static const String quantity = 'quantity';
  static const String unit = 'unit';

  static Map<String, Object?> itemFields(HouseholdItem item, {DateTime? deletedAt}) => <String, Object?>{
        'name': item.name,
        'description': item.description,
        'metadata': item.metadata.values,
        'createdAt': _date(item.createdAt),
        'updatedAt': _date(item.updatedAt),
        parentId: item.parentId,
        isContainer: item.isContainer ? true : null,
        quantity: item.quantity,
        unit: item.unit.isEmpty ? null : item.unit,
        ItemTrackerCodec.deletedAt: _dateOrNull(deletedAt),
      };

  /// El objeto, o `null` si a [entity] aún le faltan el nombre o la fecha de
  /// creación. Unos metadatos inválidos se leen vacíos.
  static HouseholdItem? itemOf(SyncedEntity entity) {
    final Map<String, Object?> fields = entity.fields;
    final Object? name = fields['name'];
    final Object? createdAt = fields['createdAt'];
    if (name is! String || createdAt is! String) {
      return null;
    }
    final Object? updatedAt = fields['updatedAt'];
    final Object? storedQuantity = fields[quantity];
    final Object? storedUnit = fields[unit];
    return HouseholdItem(
      id: entity.id,
      name: name,
      description: fields['description'] as String? ?? '',
      metadata: _metadataOf(fields['metadata']),
      createdAt: DateTime.parse(createdAt),
      updatedAt: updatedAt is String ? DateTime.parse(updatedAt) : DateTime.parse(createdAt),
      parentId: fields[parentId] as String?,
      isContainer: fields[isContainer] == true,
      quantity: storedQuantity is int && storedQuantity >= 0 ? storedQuantity : null,
      unit: storedUnit is String ? storedUnit : '',
    );
  }

  static Map<String, Object?> identifierFields(PhysicalIdentifier identifier, {DateTime? deletedAt}) =>
      <String, Object?>{
        'rawValue': identifier.rawValue,
        'type': identifier.type.name,
        'itemId': identifier.itemId,
        'boundAt': _date(identifier.boundAt),
        ItemTrackerCodec.deletedAt: _dateOrNull(deletedAt),
      };

  /// El identificador, o `null` si a [entity] aún le falta algún campo.
  static PhysicalIdentifier? identifierOf(SyncedEntity entity) {
    final Map<String, Object?> fields = entity.fields;
    final Object? rawValue = fields['rawValue'];
    final IdentifierType? type = _enumOf(IdentifierType.values, fields['type']);
    final Object? itemId = fields['itemId'];
    final Object? boundAt = fields['boundAt'];
    if (rawValue is! String || type == null || itemId is! String || boundAt is! String) {
      return null;
    }
    return PhysicalIdentifier(
      id: entity.id,
      rawValue: rawValue,
      type: type,
      itemId: itemId,
      boundAt: DateTime.parse(boundAt),
    );
  }

  static Map<String, Object?> eventFields(ItemEvent event) => <String, Object?>{
        'itemId': event.itemId,
        'kind': event.kind.name,
        'title': event.title,
        'description': event.description,
        'timestamp': _date(event.timestamp),
      };

  /// El evento, o `null` si a [entity] le falta algún campo.
  static ItemEvent? eventOf(SyncedEntity entity) {
    final Map<String, Object?> fields = entity.fields;
    final Object? itemId = fields['itemId'];
    final ItemEventKind? kind = _enumOf(ItemEventKind.values, fields['kind']);
    final Object? title = fields['title'];
    final Object? description = fields['description'];
    final Object? timestamp = fields['timestamp'];
    if (itemId is! String || kind == null || title is! String || description is! String || timestamp is! String) {
      return null;
    }
    return ItemEvent(
      id: entity.id,
      itemId: itemId,
      kind: kind,
      title: title,
      description: description,
      timestamp: DateTime.parse(timestamp),
    );
  }

  /// Momento del borrado guardado en [entity], o `null` si no está borrada.
  static DateTime? deletedAtOf(SyncedEntity entity) {
    final Object? value = entity.fields[deletedAt];
    return value is String ? DateTime.parse(value) : null;
  }

  static String _date(DateTime value) => value.toUtc().toIso8601String();

  static String? _dateOrNull(DateTime? value) => value == null ? null : _date(value);

  static T? _enumOf<T extends Enum>(List<T> values, Object? name) =>
      values.where((T value) => value.name == name).firstOrNull;

  static ItemMetadata _metadataOf(Object? value) {
    if (value is! Map) {
      return const ItemMetadata.empty();
    }
    try {
      return ItemMetadata(Map<String, Object?>.from(value));
    } on ItemValidationException {
      return const ItemMetadata.empty();
    }
  }
}
