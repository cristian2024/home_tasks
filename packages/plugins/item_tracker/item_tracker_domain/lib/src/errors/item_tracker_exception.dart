import '../entities/physical_identifier.dart';

/// Errores de negocio de item_tracker. Es `sealed` para que la presentación
/// los trate todos de forma exhaustiva.
sealed class ItemTrackerException implements Exception {
  const ItemTrackerException();
}

final class ItemNotFoundException extends ItemTrackerException {
  final String itemId;

  const ItemNotFoundException(this.itemId);

  @override
  String toString() => 'ItemNotFoundException($itemId)';
}

/// El objeto no tiene un identificador activo con [identifierId] (no existe,
/// ya se quitó o pertenece a otro objeto).
final class IdentifierNotFoundException extends ItemTrackerException {
  final String identifierId;

  const IdentifierNotFoundException(this.identifierId);

  @override
  String toString() => 'IdentifierNotFoundException($identifierId)';
}

/// El identificador ya está ligado a un objeto ([boundItemId], que puede ser
/// el mismo al que se intentaba asociar). Un identificador nunca se mueve
/// directamente de un objeto a otro: primero hay que quitarlo.
final class IdentifierAlreadyBoundException extends ItemTrackerException {
  final String rawValue;
  final IdentifierType type;
  final String boundItemId;

  const IdentifierAlreadyBoundException({
    required this.rawValue,
    required this.type,
    required this.boundItemId,
  });

  @override
  String toString() => 'IdentifierAlreadyBoundException(${type.name}:$rawValue -> $boundItemId)';
}

/// [parentId] es el propio objeto [itemId] o uno de sus descendientes.
final class ItemContainmentCycleException extends ItemTrackerException {
  final String itemId;
  final String parentId;

  const ItemContainmentCycleException({required this.itemId, required this.parentId});

  @override
  String toString() => 'ItemContainmentCycleException($itemId -> $parentId)';
}

/// Colocar el objeto (con todo lo que contiene) dentro del contenedor
/// superaría [maxDepth] niveles.
final class ItemContainmentTooDeepException extends ItemTrackerException {
  final int maxDepth;

  const ItemContainmentTooDeepException(this.maxDepth);

  @override
  String toString() => 'ItemContainmentTooDeepException($maxDepth)';
}

enum ValidationField { name, description, properties, identifierValue, eventTitle, eventDescription, quantity, unit }

enum ValidationReason {
  /// Vacío (tras recortar espacios cuando aplica).
  empty,

  /// Supera la longitud máxima.
  tooLong,

  /// Supera el número máximo de entradas (propiedades).
  tooManyEntries,

  /// Ya hay otra con ese nombre (propiedades).
  duplicated,

  /// Número fuera de los límites admitidos.
  outOfRange,

  /// Formato no válido (caracteres de control, cantidad que no es un número
  /// entero).
  invalidFormat,

  /// Tipo de valor de una propiedad no admitido.
  unsupportedValue,
}

final class ItemValidationException extends ItemTrackerException {
  final ValidationField field;
  final ValidationReason reason;

  /// Dato concreto que falló, p. ej. el id de la propiedad.
  final String? detail;

  const ItemValidationException(this.field, this.reason, {this.detail});

  @override
  String toString() =>
      'ItemValidationException(${field.name}, ${reason.name}${detail == null ? '' : ', $detail'})';
}
