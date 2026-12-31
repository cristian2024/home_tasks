import 'package:item_tracker_domain/item_tracker_domain.dart';

/// Rutas del plugin. Son absolutas y planas para que la app las añada tal
/// cual a su `GoRouter`. El identificador escaneado viaja en query params
/// (`value`, `type`) para que también funcionen como deep link.
abstract final class ItemTrackerRoutes {
  static const String base = '/item-tracker';
  static const String scan = '$base/scan';
  static const String items = '$base/items';
  static const String notFound = '$base/not-found';
  static const String create = '$base/item/create';
  static const String associate = '$base/item/associate';
  static const String detailPattern = '$base/item/:id';
  static const String editPattern = '$base/item/:id/edit';
  static const String addEventPattern = '$base/item/:id/event/add';
  static const String addIdentifierPattern = '$base/item/:id/identifier/add';
  static const String generateCodePattern = '$base/item/:id/code/new';
  static const String codePattern = '$base/item/:id/code';

  /// Elegir un código escaneado para un objeto que aún se está creando. No lo
  /// asocia: hace `pop` con él (`List<IdentifierInput>`).
  static const String pickScanned = '$base/pick/scan';
  static const String pickGeneratedPattern = '$base/pick/code';
  static const String movePattern = '$base/item/:id/move';

  static String detail(String itemId) => '$base/item/${Uri.encodeComponent(itemId)}';
  static String edit(String itemId) => '${detail(itemId)}/edit';
  static String addEvent(String itemId) => '${detail(itemId)}/event/add';

  /// Elegir el contenedor al que se mueve [itemId]. Al terminar hace `pop` con
  /// el ID del contenedor.
  static String move(String itemId) => '${detail(itemId)}/move';

  /// Crear un objeto dentro de [parentId]. Al guardar hace `pop` con su ID.
  static String createInside(String parentId) =>
      Uri(path: create, queryParameters: <String, dynamic>{'parent': parentId}).toString();

  /// Crear un objeto con «Puede contener objetos» ya activado. Al guardar hace
  /// `pop` con su ID.
  static final String createContainer =
      Uri(path: create, queryParameters: <String, dynamic>{'container': 'true'}).toString();

  /// Escaneo en modo asociar: lo leído se asocia a [itemId]. Al terminar hace
  /// `pop` con el ID del objeto.
  static String addIdentifier(String itemId) => '${detail(itemId)}/identifier/add';

  /// Generar un código y asociarlo a [itemId]. [name] es solo para mostrarlo.
  static String generateCode(String itemId, {String name = ''}) => _withName('${detail(itemId)}/code/new', name);

  /// Generar un código para un objeto que aún se está creando. No lo asocia:
  /// hace `pop` con los identificadores (`List<IdentifierInput>`).
  static String pickGenerated({String name = ''}) => _withName(pickGeneratedPattern, name);

  /// Un identificador de [itemId] en grande.
  static String code(String itemId, ({String rawValue, IdentifierType type}) identifier, {String name = ''}) => Uri(
        path: '${detail(itemId)}/code',
        queryParameters: <String, dynamic>{
          'value': identifier.rawValue,
          'type': identifier.type.name,
          if (name.isNotEmpty) 'name': name,
        },
      ).toString();

  static String _withName(String path, String name) =>
      Uri(path: path, queryParameters: name.isEmpty ? null : <String, dynamic>{'name': name}).toString();

  static String nameFrom(Map<String, String> query) => query['name'] ?? '';

  /// [path] con el identificador en los query params.
  static String withIdentifier(String path, ({String rawValue, IdentifierType type}) identifier) =>
      Uri(
        path: path,
        queryParameters: <String, dynamic>{'value': identifier.rawValue, 'type': identifier.type.name},
      ).toString();

  /// Lee el identificador de los query params; `null` si falta o es inválido.
  static ({String rawValue, IdentifierType type})? identifierFrom(Map<String, String> query) {
    final String? value = query['value'];
    final IdentifierType? type = IdentifierType.values.asNameMap()[query['type']];
    if (value == null || value.isEmpty || type == null) {
      return null;
    }
    return (rawValue: value, type: type);
  }
}
