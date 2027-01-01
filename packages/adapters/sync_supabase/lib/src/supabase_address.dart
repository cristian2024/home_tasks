import 'dart:convert';

import 'package:equatable/equatable.dart';

/// Dirección de un proyecto de Supabase con su clave pública, en un solo
/// texto: `https://<proyecto>.supabase.co#sb_publishable_…`.
///
/// La clave va tras `#`, la parte de una URL que nunca se envía por la red.
class SupabaseAddress extends Equatable {
  const SupabaseAddress._(this.url, this.publishableKey);

  /// Con la dirección y la clave por separado, como las muestra Supabase.
  ///
  /// Lanza [FormatException] si la dirección no es `https` (o `http` a este
  /// mismo equipo), si falta la clave o si es una clave secreta: se
  /// compartiría con todo el hogar y da acceso a todo el proyecto.
  factory SupabaseAddress({
    required String url,
    required String publishableKey,
  }) => SupabaseAddress._(_checkUrl(url), _checkKey(publishableKey));

  /// Lee el texto de [encode]. Lanza [FormatException] en los mismos casos
  /// que el constructor. Los errores nunca incluyen la clave.
  factory SupabaseAddress.parse(String text) {
    final int separator = text.indexOf('#');
    return SupabaseAddress(
      url: separator < 0 ? text : text.substring(0, separator),
      publishableKey: separator < 0 ? '' : text.substring(separator + 1),
    );
  }

  static const String _restPath = '/rest/v1';
  static const String _secretPrefix = 'sb_secret_';
  static const String _serviceRole = 'service_role';
  static const Set<String> _localHosts = <String>{'localhost', '127.0.0.1'};
  static final RegExp _keyCharacters = RegExp(r'^[A-Za-z0-9._-]+$');
  static final RegExp _trailingSlashes = RegExp(r'/+$');

  /// Dirección del proyecto, sin barra final.
  final Uri url;

  final String publishableKey;

  /// Dirección de su API de datos.
  Uri get restUrl => Uri.parse('$url$_restPath');

  String encode() => '$url#$publishableKey';

  static Uri _checkUrl(String text) {
    final Uri? url = Uri.tryParse(text.trim());
    final bool isSecure =
        url != null &&
        (url.isScheme('https') ||
            (url.isScheme('http') && _localHosts.contains(url.host)));
    if (!isSecure ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty ||
        url.hasQuery ||
        url.hasFragment) {
      throw const FormatException(
        'Se esperaba la dirección https de un proyecto de Supabase',
      );
    }
    String path = url.path.replaceFirst(_trailingSlashes, '');
    if (path.endsWith(_restPath)) {
      path = path.substring(0, path.length - _restPath.length);
    }
    return url.replace(path: path);
  }

  static String _checkKey(String text) {
    final String key = text.trim();
    if (!_keyCharacters.hasMatch(key)) {
      throw const FormatException('Falta la clave pública del proyecto');
    }
    if (key.startsWith(_secretPrefix) || _legacyRole(key) == _serviceRole) {
      throw const FormatException(
        'Es la clave secreta del proyecto: hay que usar la pública',
      );
    }
    return key;
  }

  /// Rol de una clave antigua (un JWT), o `null` si no lo es.
  static String? _legacyRole(String key) {
    final List<String> parts = key.split('.');
    if (parts.length != 3) {
      return null;
    }
    try {
      final Object? claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final Object? role = claims is Map<String, Object?>
          ? claims['role']
          : null;
      return role is String ? role : null;
    } on FormatException {
      return null;
    }
  }

  @override
  List<Object?> get props => <Object?>[url, publishableKey];

  /// Sin la clave, para que no acabe en un registro de errores.
  @override
  String toString() => 'SupabaseAddress($url)';
}
