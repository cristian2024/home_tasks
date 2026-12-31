import 'errors/item_tracker_exception.dart';
import 'value_objects/item_properties.dart';
import 'value_objects/item_property.dart';

/// Reglas de validación de los campos del plugin. Devuelven el valor
/// normalizado o lanzan [ItemValidationException].
abstract final class ItemValidator {
  static const int maxNameLength = 120;
  static const int maxDescriptionLength = 2000;
  static const int maxEventTitleLength = 120;
  static const int maxQuantity = 999999;
  static const int maxUnitLength = 30;
  static const int maxProperties = 50;
  static const int maxPropertyNameLength = 64;
  static const int maxPropertyTextLength = 500;

  /// De una medida (cm) o una capacidad (litros).
  static const int maxMeasure = 999999;

  /// Igual que el límite del §8.2 para valores escaneados.
  static const int maxIdentifierLength = 2048;

  static final RegExp _digits = RegExp(r'^\d+$');
  static final RegExp _controlCharacters = RegExp(r'[\x00-\x1F\x7F]');

  /// Nombre obligatorio, sin espacios sobrantes.
  static String name(String value) =>
      _required(value.trim(), ValidationField.name, maxNameLength);

  static String description(String value) =>
      _optional(value.trim(), ValidationField.description, maxDescriptionLength);

  static String eventTitle(String value) =>
      _required(value.trim(), ValidationField.eventTitle, maxEventTitleLength);

  static String eventDescription(String value) =>
      _optional(value.trim(), ValidationField.eventDescription, maxDescriptionLength);

  /// Cantidad opcional (`null`: no se lleva la cuenta), de 0 a [maxQuantity].
  static int? quantity(int? value) {
    if (value != null && (value < 0 || value > maxQuantity)) {
      throw const ItemValidationException(ValidationField.quantity, ValidationReason.outOfRange);
    }
    return value;
  }

  /// La cantidad escrita en un campo de texto; vacío es sin cantidad.
  static int? parseQuantity(String value) {
    final String digits = value.trim();
    if (digits.isEmpty) {
      return null;
    }
    if (!_digits.hasMatch(digits)) {
      throw const ItemValidationException(ValidationField.quantity, ValidationReason.invalidFormat);
    }
    // Un número demasiado grande para un `int` también se sale del límite.
    return quantity(int.tryParse(digits) ?? maxQuantity + 1);
  }

  static String unit(String value) => _optional(value.trim(), ValidationField.unit, maxUnitLength);

  /// Propiedades sin espacios sobrantes. El `detail` del error es el id de la
  /// que falló.
  static ItemProperties properties(ItemProperties properties) {
    if (properties.values.length > maxProperties) {
      throw const ItemValidationException(ValidationField.properties, ValidationReason.tooManyEntries);
    }
    final Set<String> names = <String>{};
    final List<ItemProperty> validated = <ItemProperty>[];
    for (final ItemProperty property in properties.values) {
      final ItemProperty valid = _property(property);
      if (valid is CustomProperty && !names.add(ItemProperties.nameKey(valid.name))) {
        throw _propertyError(property, ValidationReason.duplicated);
      }
      validated.add(valid);
    }
    return ItemProperties(validated);
  }

  static ItemProperty _property(ItemProperty property) {
    switch (property) {
      case SizeProperty() || PurchaseDateProperty():
        return property;
      case DimensionsProperty(:final List<num> given):
        if (given.isEmpty) {
          throw _propertyError(property, ValidationReason.empty);
        }
        for (final num value in given) {
          _checkMeasure(property, value);
        }
        return property;
      case CapacityProperty(:final num liters):
        _checkMeasure(property, liters);
        return property;
      case ColorNameProperty(:final String color):
        final String trimmed = color.trim();
        if (trimmed.isEmpty) {
          throw _propertyError(property, ValidationReason.empty);
        }
        return ColorNameProperty(_propertyText(property, trimmed, maxPropertyTextLength));
      case CustomProperty(:final String name, :final Object value):
        final String trimmed = name.trim();
        if (trimmed.isEmpty) {
          throw _propertyError(property, ValidationReason.empty);
        }
        return CustomProperty(
          id: property.id,
          name: _propertyText(property, trimmed, maxPropertyNameLength),
          value: switch (value) {
            final String text => _propertyText(property, text.trim(), maxPropertyTextLength),
            final num number when number.isFinite => number,
            final bool flag => flag,
            _ => throw _propertyError(property, ValidationReason.unsupportedValue),
          },
        );
    }
  }

  static void _checkMeasure(ItemProperty property, num value) {
    if (!value.isFinite || value <= 0 || value > maxMeasure) {
      throw _propertyError(property, ValidationReason.outOfRange);
    }
  }

  static String _propertyText(ItemProperty property, String value, int maxLength) =>
      value.length > maxLength ? throw _propertyError(property, ValidationReason.tooLong) : value;

  static ItemValidationException _propertyError(ItemProperty property, ValidationReason reason) =>
      ItemValidationException(ValidationField.properties, reason, detail: property.id);

  /// El valor de un identificador no se recorta: los espacios pueden formar
  /// parte del código. Se rechazan los caracteres de control.
  static String identifierValue(String value) {
    if (value.isEmpty) {
      throw const ItemValidationException(ValidationField.identifierValue, ValidationReason.empty);
    }
    if (value.length > maxIdentifierLength) {
      throw const ItemValidationException(ValidationField.identifierValue, ValidationReason.tooLong);
    }
    if (_controlCharacters.hasMatch(value)) {
      throw const ItemValidationException(ValidationField.identifierValue, ValidationReason.invalidFormat);
    }
    return value;
  }

  static String _required(String value, ValidationField field, int maxLength) {
    if (value.isEmpty) {
      throw ItemValidationException(field, ValidationReason.empty);
    }
    return _optional(value, field, maxLength);
  }

  static String _optional(String value, ValidationField field, int maxLength) {
    if (value.length > maxLength) {
      throw ItemValidationException(field, ValidationReason.tooLong);
    }
    return value;
  }
}
