import 'dart:convert';

import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../models/isar_household_item.dart';
import '../models/isar_item_event.dart';
import '../models/isar_physical_identifier.dart';

/// Conversión bidireccional entre entidades de dominio y colecciones Isar.
///
/// Isar devuelve las fechas en hora local: al leer se convierten siempre a
/// UTC (spec §20).
abstract final class ItemDataMapper {
  static IsarHouseholdItem toIsarItem(HouseholdItem item) => IsarHouseholdItem()
    ..id = item.id
    ..name = item.name
    ..description = item.description
    ..metadataJson = jsonEncode(ItemPropertyCodec.encodeLegacy(item.properties))
    ..propertiesJson = encodeProperties(item.properties)
    ..createdAt = item.createdAt.toUtc()
    ..updatedAt = item.updatedAt.toUtc()
    ..parentId = item.parentId
    ..isContainer = item.isContainer
    ..quantity = item.quantity
    ..unit = item.unit.isEmpty ? null : item.unit;

  static HouseholdItem fromIsarItem(IsarHouseholdItem model) => HouseholdItem(
        id: model.id,
        name: model.name,
        description: model.description,
        properties: ItemPropertyCodec.decode(
          jsonDecode(model.propertiesJson ?? '{}') as Map<String, Object?>,
          legacy: jsonDecode(model.metadataJson),
        ),
        createdAt: model.createdAt.toUtc(),
        updatedAt: model.updatedAt.toUtc(),
        parentId: model.parentId,
        isContainer: model.isContainer ?? false,
        quantity: model.quantity,
        unit: model.unit ?? '',
      );

  static IsarPhysicalIdentifier toIsarIdentifier(PhysicalIdentifier identifier) => IsarPhysicalIdentifier()
    ..id = identifier.id
    ..rawValue = identifier.rawValue
    ..type = identifier.type
    ..itemId = identifier.itemId
    ..boundAt = identifier.boundAt.toUtc();

  /// Las propiedades en JSON, o `null` si no hay ninguna que guardar.
  static String? encodeProperties(ItemProperties properties) {
    final Map<String, Object?> values = ItemPropertyCodec.encode(properties);
    return values.isEmpty ? null : jsonEncode(values);
  }

  static PhysicalIdentifier fromIsarIdentifier(IsarPhysicalIdentifier model) => PhysicalIdentifier(
        id: model.id,
        rawValue: model.rawValue,
        type: model.type,
        itemId: model.itemId,
        boundAt: model.boundAt.toUtc(),
      );

  static IsarItemEvent toIsarEvent(ItemEvent event) => IsarItemEvent()
    ..id = event.id
    ..itemId = event.itemId
    ..kind = event.kind
    ..title = event.title
    ..description = event.description
    ..timestamp = event.timestamp.toUtc();

  static ItemEvent fromIsarEvent(IsarItemEvent model) => ItemEvent(
        id: model.id,
        itemId: model.itemId,
        kind: model.kind,
        title: model.title,
        description: model.description,
        timestamp: model.timestamp.toUtc(),
      );
}
