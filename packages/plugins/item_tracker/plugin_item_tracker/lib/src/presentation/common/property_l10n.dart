import 'package:flutter/material.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../i18n/strings.g.dart';
import '../form/property_entry.dart';

ItemTrackerTranslations$itemTracker$properties$es get _strings => itemTrackerStrings.itemTracker.properties;

/// Nombre de una clase de propiedad (p. ej. «Fecha de compra»).
String propertyKindName(PropertyKind kind) => switch (kind) {
      PropertyKind.size => _strings.size,
      PropertyKind.dimensions => _strings.dimensions,
      PropertyKind.capacity => _strings.capacity,
      PropertyKind.color => _strings.color,
      PropertyKind.purchaseDate => _strings.purchaseDate,
      PropertyKind.custom => _strings.custom,
    };

String sizeName(ItemSize size) => switch (size) {
      ItemSize.small => _strings.sizeSmall,
      ItemSize.medium => _strings.sizeMedium,
      ItemSize.large => _strings.sizeLarge,
    };

String propertyName(ItemProperty property) => switch (property) {
      SizeProperty() => _strings.size,
      DimensionsProperty() => _strings.dimensions,
      CapacityProperty() => _strings.capacity,
      ColorNameProperty() => _strings.color,
      PurchaseDateProperty() => _strings.purchaseDate,
      CustomProperty(:final String name) => name,
    };

/// Valor de una propiedad para leerlo: «Pequeño», «20 × 30 × 10 cm», «1,5 L»,
/// «3 mar 2026».
String propertyValue(BuildContext context, ItemProperty property) => switch (property) {
      SizeProperty(:final ItemSize size) => sizeName(size),
      DimensionsProperty() => _dimensions(property),
      CapacityProperty(:final num liters) => '${formatNumber(liters)} L',
      ColorNameProperty(:final String color) => color,
      PurchaseDateProperty(:final DateTime day) => MaterialLocalizations.of(context).formatShortDate(day),
      CustomProperty(value: true) => _strings.yes,
      CustomProperty(value: false) => _strings.no,
      CustomProperty(value: final num number) => formatNumber(number),
      CustomProperty(:final Object value) => '$value',
    };

/// Con las tres medidas, «20 × 30 × 10 cm». Si falta alguna, cada una dice cuál
/// es: «Alto 20 cm · Fondo 10 cm».
String _dimensions(DimensionsProperty dimensions) {
  final List<num> given = dimensions.given;
  if (given.length == 3) {
    return '${given.map(formatNumber).join(' × ')} cm';
  }
  return <String>[
    for (final (String label, num? value) in <(String, num?)>[
      (_strings.height, dimensions.height),
      (_strings.width, dimensions.width),
      (_strings.depth, dimensions.depth),
    ])
      if (value != null) '$label ${formatNumber(value)} cm',
  ].join(' · ');
}

/// Número con el separador decimal del idioma y sin decimales de más.
String formatNumber(num value) {
  final String text = '$value';
  final String trimmed = text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  return trimmed.replaceAll('.', _strings.decimalSeparator);
}

/// Mensaje de un error de [entry].
String propertyErrorMessage(PropertyError error, PropertyEntry entry) => switch (error) {
      PropertyError.nameEmpty => _strings.nameEmpty,
      PropertyError.nameDuplicated => _strings.nameDuplicated(name: entry.name),
      PropertyError.tooLong => itemTrackerStrings.itemTracker.errors.tooLong,
      PropertyError.invalidNumber => itemTrackerStrings.itemTracker.errors.numberInvalid,
      PropertyError.outOfRange => _strings.measureOutOfRange(max: ItemValidator.maxMeasure),
    };
