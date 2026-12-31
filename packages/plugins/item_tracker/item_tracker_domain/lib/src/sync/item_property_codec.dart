import 'package:core_utils/core_utils.dart';

import '../value_objects/item_properties.dart';
import '../value_objects/item_property.dart';

/// Conversión de las propiedades de un objeto a valores JSON, para guardarlas
/// y sincronizarlas.
///
/// Las que vienen de un metadato van aparte ([encodeLegacy]), con su clave y su
/// valor de siempre: así los metadatos ya guardados no se reescriben. Al leer
/// se ignora lo que no se entiende (p. ej. de una versión posterior).
abstract final class ItemPropertyCodec {
  /// Valor de cada propiedad por su id, sin las que vienen de un metadato.
  static Map<String, Object?> encode(ItemProperties properties) => <String, Object?>{
        for (final ItemProperty property in properties.values)
          if (property is! CustomProperty || property.legacyKey == null) property.id: _encodeOne(property),
      };

  /// Los metadatos (clave y valor) de los que vienen algunas propiedades.
  static Map<String, Object?> encodeLegacy(ItemProperties properties) => <String, Object?>{
        for (final CustomProperty property in properties.values.whereType<CustomProperty>())
          ?property.legacyKey: property.value,
      };

  /// Las propiedades de [values], lo que devolvió [encode], y [legacy], los
  /// metadatos.
  static ItemProperties decode(Map<String, Object?> values, {Object? legacy}) => ItemProperties(<ItemProperty>[
        for (final MapEntry<String, Object?>(:String key, :Object? value) in values.entries) ?_decodeOne(key, value),
        if (legacy is Map)
          for (final MapEntry<Object?, Object?>(:Object? key, :Object? value) in legacy.entries)
            if (key is String && value != null && _isScalar(value)) CustomProperty.legacy(key, value),
      ]);

  static Object _encodeOne(ItemProperty property) => switch (property) {
        SizeProperty(:final ItemSize size) => size.name,
        DimensionsProperty(:final num? height, :final num? width, :final num? depth) => <String, Object?>{
            'height': ?height,
            'width': ?width,
            'depth': ?depth,
          },
        CapacityProperty(:final num liters) => liters,
        ColorNameProperty(:final String color) => color,
        PurchaseDateProperty(:final DateTime day) => day.toIso8601String().split('T').first,
        CustomProperty(:final String name, :final Object value) => <String, Object?>{'name': name, 'value': value},
      };

  static ItemProperty? _decodeOne(String id, Object? value) {
    switch (id) {
      case SizeProperty.propertyId:
        final ItemSize? size = ItemSize.values.asNameMap()[value];
        return size == null ? null : SizeProperty(size);
      case DimensionsProperty.propertyId:
        final DimensionsProperty? dimensions = value is Map
            ? DimensionsProperty(
                height: _number(value['height']),
                width: _number(value['width']),
                depth: _number(value['depth']),
              )
            : null;
        return dimensions == null || dimensions.given.isEmpty ? null : dimensions;
      case CapacityProperty.propertyId:
        final num? liters = _number(value);
        return liters == null ? null : CapacityProperty(liters);
      case ColorNameProperty.propertyId:
        return value is String ? ColorNameProperty(value) : null;
      case PurchaseDateProperty.propertyId:
        final DateTime? day = value is String ? DateTime.tryParse(value) : null;
        return day == null ? null : PurchaseDateProperty(CalendarDay.of(day));
    }
    if (value is! Map) {
      return null;
    }
    final Object? name = value['name'];
    final Object? content = value['value'];
    return name is String && content != null && _isScalar(content)
        ? CustomProperty(id: id, name: name, value: content)
        : null;
  }

  static num? _number(Object? value) => value is num ? value : null;

  static bool _isScalar(Object value) => value is String || value is num || value is bool;
}
