import 'package:equatable/equatable.dart';

import '../value_objects/item_metadata.dart';

class HouseholdItem extends Equatable {
  final String id; // UUID v4, inmutable
  final String name;
  final String description;
  final ItemMetadata metadata;
  final DateTime createdAt; // UTC, inmutable
  final DateTime updatedAt; // UTC, se actualiza en cada escritura (LWW futuro)

  /// Objeto que lo contiene (p. ej. el organizador de un cajón); `null` si no
  /// está dentro de ningún otro.
  final String? parentId;

  /// Si se marcó como contenedor. Un objeto que ya tiene algo dentro también
  /// lo es aunque no esté marcado (p. ej. los creados antes de esta marca):
  /// para decidirlo, `ItemTree.isContainer`.
  final bool isContainer;

  const HouseholdItem({
    required this.id,
    required this.name,
    required this.description,
    required this.metadata,
    required this.createdAt,
    required this.updatedAt,
    this.parentId,
    this.isContainer = false,
  });

  HouseholdItem copyWith({
    String? name,
    String? description,
    ItemMetadata? metadata,
    DateTime? updatedAt,
    String? Function()? parentId,
    bool? isContainer,
  }) {
    return HouseholdItem(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      metadata: metadata ?? this.metadata,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      parentId: parentId == null ? this.parentId : parentId(),
      isContainer: isContainer ?? this.isContainer,
    );
  }

  @override
  List<Object?> get props => <Object?>[id, name, description, metadata, createdAt, updatedAt, parentId, isContainer];

  @override
  bool get stringify => true;
}
