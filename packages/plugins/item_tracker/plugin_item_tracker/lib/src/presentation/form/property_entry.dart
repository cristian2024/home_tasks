import 'package:equatable/equatable.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../common/property_l10n.dart';

/// Clases de propiedad que se pueden añadir, en el orden en que se ofrecen.
enum PropertyKind { size, dimensions, capacity, color, purchaseDate, custom }

enum CustomValueType { text, number, boolean }

/// Los campos de texto de una tarjeta de propiedad.
enum PropertyField { name, value, height, width, depth }

enum PropertyError { nameEmpty, nameDuplicated, tooLong, invalidNumber, outOfRange }

/// Tarjeta de propiedad del formulario, con los textos tal como se escriben.
/// [id] es local y estable para la UI; [propertyId], el de la propiedad.
class PropertyEntry extends Equatable {
  const PropertyEntry({
    required this.id,
    required this.kind,
    this.propertyId = '',
    this.originalName,
    this.type = CustomValueType.text,
    this.texts = const <PropertyField, String>{},
    this.flag = false,
    this.size,
    this.day,
  });

  factory PropertyEntry.of(int id, ItemProperty property) => switch (property) {
        SizeProperty(:final ItemSize size) => PropertyEntry(id: id, kind: PropertyKind.size, size: size),
        DimensionsProperty(:final num? height, :final num? width, :final num? depth) => PropertyEntry(
            id: id,
            kind: PropertyKind.dimensions,
            texts: <PropertyField, String>{
              PropertyField.height: _numberText(height),
              PropertyField.width: _numberText(width),
              PropertyField.depth: _numberText(depth),
            },
          ),
        CapacityProperty(:final num liters) => PropertyEntry(
            id: id,
            kind: PropertyKind.capacity,
            texts: <PropertyField, String>{PropertyField.value: _numberText(liters)},
          ),
        ColorNameProperty(:final String color) => PropertyEntry(
            id: id,
            kind: PropertyKind.color,
            texts: <PropertyField, String>{PropertyField.value: color},
          ),
        PurchaseDateProperty(:final DateTime day) => PropertyEntry(id: id, kind: PropertyKind.purchaseDate, day: day),
        CustomProperty(:final String name, :final Object value) => PropertyEntry(
            id: id,
            kind: PropertyKind.custom,
            propertyId: property.id,
            originalName: name,
            type: switch (value) {
              bool() => CustomValueType.boolean,
              num() => CustomValueType.number,
              _ => CustomValueType.text,
            },
            texts: <PropertyField, String>{
              PropertyField.name: name,
              PropertyField.value: switch (value) {
                bool() => '',
                final num number => _numberText(number),
                _ => '$value',
              },
            },
            flag: value == true,
          ),
      };

  final int id;
  final PropertyKind kind;
  final String propertyId;

  /// Nombre con el que se cargó una personalizada.
  final String? originalName;
  final CustomValueType type;
  final Map<PropertyField, String> texts;
  final bool flag;
  final ItemSize? size;
  final DateTime? day;

  String text(PropertyField field) => texts[field] ?? '';

  String get name => text(PropertyField.name).trim();

  PropertyEntry copyWith({CustomValueType? type, bool? flag, ItemSize? size, DateTime? day}) => PropertyEntry(
        id: id,
        kind: kind,
        propertyId: propertyId,
        originalName: originalName,
        type: type ?? this.type,
        texts: texts,
        flag: flag ?? this.flag,
        size: size ?? this.size,
        day: day ?? this.day,
      );

  PropertyEntry withText(PropertyField field, String text) => PropertyEntry(
        id: id,
        kind: kind,
        propertyId: propertyId,
        originalName: originalName,
        type: type,
        texts: <PropertyField, String>{...texts, field: text},
        flag: flag,
        size: size,
        day: day,
      );

  /// Nada que guardar: al guardar se ignora.
  bool get isBlank => switch (kind) {
        PropertyKind.size => size == null,
        PropertyKind.purchaseDate => day == null,
        PropertyKind.custom when type == CustomValueType.boolean => false,
        _ => texts.values.every((String text) => text.trim().isEmpty),
      };

  /// Problema de lo escrito en [field], entre todas las tarjetas [entries], o
  /// `null`. Los campos y Guardar usan esta misma regla.
  PropertyError? errorOf(PropertyField field, List<PropertyEntry> entries) {
    if (isBlank) {
      return null;
    }
    final String value = text(field).trim();
    switch ((kind, field)) {
      case (PropertyKind.custom, PropertyField.name):
        return _nameError(entries);
      case (PropertyKind.custom, PropertyField.value):
        return switch (type) {
          CustomValueType.boolean => null,
          CustomValueType.number => parseNumber(value) == null ? PropertyError.invalidNumber : null,
          CustomValueType.text => _lengthError(value, ItemValidator.maxPropertyTextLength),
        };
      case (PropertyKind.color, _):
        return _lengthError(value, ItemValidator.maxPropertyTextLength);
      default:
        return value.isEmpty ? null : _measureError(value);
    }
  }

  PropertyError? _nameError(List<PropertyEntry> entries) {
    if (name.isEmpty) {
      return PropertyError.nameEmpty;
    }
    final String key = ItemProperties.nameKey(name);
    bool isBefore = true;
    for (final PropertyEntry other in entries) {
      if (other.id == id) {
        isBefore = false;
      } else if (other.kind == PropertyKind.custom
          // Entre dos personalizadas se marca la segunda.
          ? isBefore && !other.isBlank && ItemProperties.nameKey(other.name) == key
          : ItemProperties.nameKey(propertyKindName(other.kind)) == key) {
        return PropertyError.nameDuplicated;
      }
    }
    return _lengthError(name, ItemValidator.maxPropertyNameLength);
  }

  static PropertyError? _lengthError(String value, int maxLength) =>
      value.length > maxLength ? PropertyError.tooLong : null;

  static PropertyError? _measureError(String value) {
    final num? number = parseNumber(value);
    if (number == null) {
      return PropertyError.invalidNumber;
    }
    return number <= 0 || number > ItemValidator.maxMeasure ? PropertyError.outOfRange : null;
  }

  /// La propiedad escrita, sin errores ni en blanco. [newId] da el id de una
  /// que venía de un metadato y cambió de nombre.
  ItemProperty toProperty({required String Function() newId}) => switch (kind) {
        PropertyKind.size => SizeProperty(size!),
        PropertyKind.dimensions => DimensionsProperty(
            height: parseNumber(text(PropertyField.height)),
            width: parseNumber(text(PropertyField.width)),
            depth: parseNumber(text(PropertyField.depth)),
          ),
        PropertyKind.capacity => CapacityProperty(parseNumber(text(PropertyField.value))!),
        PropertyKind.color => ColorNameProperty(text(PropertyField.value).trim()),
        PropertyKind.purchaseDate => PurchaseDateProperty(day!),
        PropertyKind.custom => CustomProperty(
            id: propertyId,
            name: originalName ?? name,
            value: switch (type) {
              CustomValueType.boolean => flag,
              CustomValueType.number => parseNumber(text(PropertyField.value))!,
              CustomValueType.text => text(PropertyField.value).trim(),
            },
          ).withName(name, newId: newId),
      };

  static String _numberText(num? value) => value == null ? '' : formatNumber(value);

  /// Acepta coma o punto decimal. Sin decimales devuelve un `int`.
  static num? parseNumber(String text) {
    final String normalized = text.trim().replaceAll(',', '.');
    final num? number = int.tryParse(normalized) ?? double.tryParse(normalized);
    return number != null && number.isFinite ? number : null;
  }

  @override
  List<Object?> get props => <Object?>[id, kind, propertyId, originalName, type, texts, flag, size, day];
}
