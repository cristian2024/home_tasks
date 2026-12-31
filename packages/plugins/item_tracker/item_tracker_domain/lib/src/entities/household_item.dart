import 'package:equatable/equatable.dart';

import '../value_objects/item_properties.dart';

class HouseholdItem extends Equatable {
  final String id; // UUID v4, inmutable
  final String name;
  final String description;

  /// Sus datos: tamaño, medidas, color, los que añada el usuario…
  final ItemProperties properties;
  final DateTime createdAt; // UTC, inmutable
  final DateTime updatedAt; // UTC, se actualiza en cada escritura (LWW futuro)

  /// Objeto que lo contiene (p. ej. el organizador de un cajón); `null` si no
  /// está dentro de ningún otro.
  final String? parentId;

  /// Si se marcó como contenedor. Un objeto que ya tiene algo dentro también
  /// lo es aunque no esté marcado (p. ej. los creados antes de esta marca):
  /// para decidirlo, `ItemTree.isContainer`.
  final bool isContainer;

  /// Cuántas unidades hay, de 0 a `ItemValidator.maxQuantity`; `null` si no se
  /// lleva la cuenta. Con 0 el objeto sigue existiendo y está agotado
  /// ([isOutOfStock]).
  final int? quantity;

  /// Qué se cuenta (p. ej. «pilas»). Vacío si no se dijo.
  final String unit;

  const HouseholdItem({
    required this.id,
    required this.name,
    required this.description,
    required this.createdAt,
    required this.updatedAt,
    this.properties = const ItemProperties.empty(),
    this.parentId,
    this.isContainer = false,
    this.quantity,
    this.unit = '',
  });

  bool get isOutOfStock => quantity == 0;

  HouseholdItem copyWith({
    String? name,
    String? description,
    ItemProperties? properties,
    DateTime? updatedAt,
    String? Function()? parentId,
    bool? isContainer,
    int? Function()? quantity,
    String? unit,
  }) {
    return HouseholdItem(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      properties: properties ?? this.properties,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      parentId: parentId == null ? this.parentId : parentId(),
      isContainer: isContainer ?? this.isContainer,
      quantity: quantity == null ? this.quantity : quantity(),
      unit: unit ?? this.unit,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        id,
        name,
        description,
        properties,
        createdAt,
        updatedAt,
        parentId,
        isContainer,
        quantity,
        unit,
      ];

  @override
  bool get stringify => true;
}
