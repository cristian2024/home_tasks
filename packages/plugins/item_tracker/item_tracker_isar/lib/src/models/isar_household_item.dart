import 'package:storage_isar/adapter.dart';

part 'isar_household_item.g.dart';

@collection
class IsarHouseholdItem {
  Id isarId = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String id; // UUID v4

  @Index(caseSensitive: false)
  late String name;

  late String description;

  /// Metadatos anteriores a las propiedades, en JSON
  /// (`ItemPropertyCodec.encodeLegacy`).
  late String metadataJson;

  @Index()
  late DateTime createdAt;

  @Index()
  late DateTime updatedAt;

  /// `HouseholdItem.parentId`. Los registros anteriores a este campo se leen
  /// como `null` (sin contenedor).
  @Index()
  String? parentId;

  /// `HouseholdItem.isContainer`. Los registros anteriores a este campo se
  /// leen como `null` (sin marcar).
  bool? isContainer;

  /// `HouseholdItem.quantity` y `HouseholdItem.unit`. Los registros anteriores
  /// a estos campos se leen como `null` (sin cantidad ni unidad).
  int? quantity;
  String? unit;

  /// Propiedades por id, en JSON (`ItemPropertyCodec.encode`). Los registros
  /// anteriores a este campo se leen como `null` (solo los metadatos).
  String? propertiesJson;

  /// Borrado lógico (spec §10.3): momento en que se borró (UTC), o `null` si
  /// está activo. Los registros anteriores a este campo se leen como activos.
  DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;
}
