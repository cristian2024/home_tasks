import 'package:storage_isar/adapter.dart';

part 'isar_item_tracker_synced.g.dart';

/// Copia sincronizada de un objeto o un identificador (`SyncedEntity`). La
/// fila con [collection] igual a [migrationMarker] marca que la migración ya
/// se hizo, y la de [rowFieldsMarker], con qué versión de los campos se
/// completaron las filas.
@collection
class IsarItemTrackerSynced {
  static const String migrationMarker = 'item_tracker.migrated';
  static const String rowFieldsMarker = 'item_tracker.rowFields';

  /// Versión de los campos de `IsarHouseholdItem` que se sincronizan. Subirla
  /// al añadir uno, y copiarlo en `SyncedEntityMapper.copyAddedFields`.
  static const int rowFieldsVersion = 3;

  Id isarId = Isar.autoIncrement;

  @Index(unique: true, replace: true, composite: <CompositeIndex>[CompositeIndex('entityId')])
  late String collection;

  late String entityId;

  /// Campos en JSON.
  late String fieldsJson;

  /// `SyncMetadata.toJson` en JSON.
  late String metadataJson;
}
