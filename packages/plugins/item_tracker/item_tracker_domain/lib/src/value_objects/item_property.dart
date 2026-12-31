import 'package:equatable/equatable.dart';

/// Tamaño aproximado de un objeto.
enum ItemSize { small, medium, large }

/// Un dato de un objeto (su tamaño, su color, cuándo se compró…).
///
/// Las sugeridas tienen un [id] fijo, así que hay como mucho una de cada en un
/// objeto. Las [CustomProperty] llevan un UUID y el nombre que escribió el
/// usuario. Los nombres de las sugeridas los pone la presentación.
sealed class ItemProperty extends Equatable {
  const ItemProperty();

  /// Identifica la propiedad dentro del objeto.
  String get id;

  @override
  bool get stringify => true;
}

final class SizeProperty extends ItemProperty {
  const SizeProperty(this.size);

  static const String propertyId = 'size';

  final ItemSize size;

  @override
  String get id => propertyId;

  @override
  List<Object?> get props => <Object?>[size];
}

/// Medidas en centímetros. Cada una es opcional, pero al menos hay una.
final class DimensionsProperty extends ItemProperty {
  const DimensionsProperty({this.height, this.width, this.depth});

  static const String propertyId = 'dimensions';

  final num? height;
  final num? width;
  final num? depth;

  /// Las que se dieron, en orden: alto, ancho y fondo.
  List<num> get given => <num>[?height, ?width, ?depth];

  @override
  String get id => propertyId;

  @override
  List<Object?> get props => <Object?>[height, width, depth];
}

/// Capacidad en litros.
final class CapacityProperty extends ItemProperty {
  const CapacityProperty(this.liters);

  static const String propertyId = 'capacity';

  final num liters;

  @override
  String get id => propertyId;

  @override
  List<Object?> get props => <Object?>[liters];
}

final class ColorNameProperty extends ItemProperty {
  const ColorNameProperty(this.color);

  static const String propertyId = 'color';

  final String color;

  @override
  String get id => propertyId;

  @override
  List<Object?> get props => <Object?>[color];
}

final class PurchaseDateProperty extends ItemProperty {
  const PurchaseDateProperty(this.day);

  static const String propertyId = 'purchaseDate';

  /// Día de calendario (`CalendarDay`): medianoche UTC de esa fecha.
  final DateTime day;

  @override
  String get id => propertyId;

  @override
  List<Object?> get props => <Object?>[day];
}

/// Propiedad con el nombre que escribió el usuario. [value] es un `String`, un
/// número finito o un `bool`.
///
/// Las que se guardaron como metadatos, antes de que hubiera propiedades, se
/// leen como personalizadas con [legacyId] y un nombre legible sacado de su
/// clave (`color_etiqueta` → «Color etiqueta»). Se siguen guardando donde
/// estaban mientras conserven ese nombre ([withName]).
final class CustomProperty extends ItemProperty {
  const CustomProperty({required this.id, required this.name, required this.value});

  /// La del metadato [key].
  CustomProperty.legacy(String key, this.value)
      : id = legacyId(key),
        name = legacyName(key);

  static const String _legacyPrefix = 'legacy:';

  @override
  final String id;
  final String name;
  final Object value;

  static String legacyId(String key) => '$_legacyPrefix$key';

  static String legacyName(String key) {
    final String words = key.replaceAll('_', ' ').trim();
    return words.isEmpty ? key : '${words[0].toUpperCase()}${words.substring(1)}';
  }

  /// Clave del metadato del que viene, o `null` si no viene de uno.
  String? get legacyKey => id.startsWith(_legacyPrefix) ? id.substring(_legacyPrefix.length) : null;

  /// Con otro nombre. Una que venía de un metadato pasa a ser nueva, con un id
  /// de [newId]: en su sitio de antes no cabe un nombre libre.
  CustomProperty withName(String name, {required String Function() newId}) {
    if (name == this.name) {
      return this;
    }
    return CustomProperty(id: legacyKey == null ? id : newId(), name: name, value: value);
  }

  @override
  List<Object?> get props => <Object?>[id, name, value];
}
