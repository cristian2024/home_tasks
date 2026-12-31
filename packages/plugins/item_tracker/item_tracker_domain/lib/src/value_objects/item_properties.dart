import 'package:equatable/equatable.dart';

import 'item_property.dart';

/// Las propiedades de un objeto, como mucho una por id y siempre en el mismo
/// orden en todos los dispositivos: las sugeridas (tamaño, medidas, capacidad,
/// color y fecha de compra) y luego las personalizadas por nombre.
///
/// No valida: lo que llega de otro dispositivo se muestra. Para guardar lo que
/// escribe el usuario, `ItemValidator.properties`.
class ItemProperties extends Equatable {
  const ItemProperties.empty() : values = const <ItemProperty>[];

  const ItemProperties._(this.values);

  /// Con un id repetido se queda la última.
  factory ItemProperties(Iterable<ItemProperty> properties) {
    final Map<String, ItemProperty> byId = <String, ItemProperty>{
      for (final ItemProperty property in properties) property.id: property,
    };
    return ItemProperties._(List<ItemProperty>.unmodifiable(byId.values.toList()..sort(_compare)));
  }

  final List<ItemProperty> values;

  bool get isEmpty => values.isEmpty;

  static final RegExp _spaces = RegExp(r'\s+');
  static final RegExp _combiningMarks = RegExp('[\u0300-\u036f]');
  static const String _accented = 'áàâäãåéèêëíìîïóòôöõúùûüñç';
  static const String _plain = 'aaaaaaeeeeiiiiooooouuuunc';

  /// Para comparar nombres sin distinguir mayúsculas, tildes ni espacios de más.
  static String nameKey(String name) {
    final StringBuffer key = StringBuffer();
    for (final String character
        in name.trim().replaceAll(_spaces, ' ').toLowerCase().replaceAll(_combiningMarks, '').split('')) {
      final int index = _accented.indexOf(character);
      key.write(index < 0 ? character : _plain[index]);
    }
    return key.toString();
  }

  static int _compare(ItemProperty a, ItemProperty b) {
    if (a is CustomProperty && b is CustomProperty) {
      final int byName = nameKey(a.name).compareTo(nameKey(b.name));
      return byName == 0 ? a.id.compareTo(b.id) : byName;
    }
    return _position(a) - _position(b);
  }

  static int _position(ItemProperty property) => switch (property) {
        SizeProperty() => 0,
        DimensionsProperty() => 1,
        CapacityProperty() => 2,
        ColorNameProperty() => 3,
        PurchaseDateProperty() => 4,
        CustomProperty() => 5,
      };

  @override
  List<Object?> get props => <Object?>[values];

  @override
  bool get stringify => true;
}
