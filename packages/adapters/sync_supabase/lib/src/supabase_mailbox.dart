import 'dart:convert';

import 'package:core_sync/core_sync.dart';
import 'package:http/http.dart' as http;

/// [SyncMailbox] sobre las funciones de `server/home_tasks_mailbox.sql`,
/// llamadas por la API de datos de Supabase (PostgREST).
class SupabaseMailbox implements SyncMailbox {
  SupabaseMailbox({
    required Uri restUrl,
    required String apiKey,
    required http.Client client,
  }) : _restUrl = restUrl,
       _apiKey = apiKey,
       _client = client;

  static const String _functionPrefix = 'home_tasks_mailbox_';

  final Uri _restUrl;
  final String _apiKey;
  final http.Client _client;

  @override
  Future<void> create(MailboxAccess access) => _call('create', access);

  @override
  Future<VersionVector> vector(MailboxAccess access) async {
    final Object? response = await _call('vector', access);
    return _read(() => VersionVector.fromJson(response));
  }

  @override
  Future<void> push(MailboxAccess access, List<MailboxRecord> records) =>
      _call('push', access, <String, Object?>{
        'p_records': <Object?>[
          for (final MailboxRecord record in records)
            <String, Object?>{
              'device_id': record.deviceId,
              'seq': record.seq,
              'ciphertext': base64.encode(record.ciphertext),
            },
        ],
      });

  @override
  Future<List<MailboxRecord>> pull(
    MailboxAccess access,
    VersionVector known, {
    required int limit,
  }) async {
    final Object? response = await _call('pull', access, <String, Object?>{
      'p_known': known.toJson(),
      'p_limit': limit,
    });
    return _read(
      () => <MailboxRecord>[
        for (final Object? item in response! as List<Object?>)
          _recordFrom(item! as Map<String, Object?>),
      ],
    );
  }

  @override
  Future<void> close(MailboxAccess access) => _call('close', access);

  static MailboxRecord _recordFrom(Map<String, Object?> json) => MailboxRecord(
    deviceId: json['device_id']! as String,
    seq: json['seq']! as int,
    ciphertext: base64.decode(json['ciphertext']! as String),
  );

  /// Llama a la función y devuelve su respuesta. Lanza
  /// [SyncMailboxException] si falla.
  Future<Object?> _call(
    String function,
    MailboxAccess access, [
    Map<String, Object?> arguments = const <String, Object?>{},
  ]) async {
    final http.Response response;
    try {
      response = await _client.post(
        Uri.parse('$_restUrl/rpc/$_functionPrefix$function'),
        headers: <String, String>{
          'apikey': _apiKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode(<String, Object?>{
          'p_mailbox_id': access.mailboxId,
          'p_token': access.token,
          ...arguments,
        }),
      );
    } on Exception catch (error) {
      // Sin red, DNS, TLS…: nunca hubo respuesta.
      throw SyncMailboxException(
        MailboxFailure.unreachable,
        'No se pudo conectar: ${error.runtimeType}',
      );
    }
    final int status = response.statusCode;
    if (status < 200 || status >= 300) {
      throw SyncMailboxException(
        _failureOf(status, _errorCode(response)),
        'El servidor respondió $status (${_errorCode(response)})',
      );
    }
    return response.bodyBytes.isEmpty
        ? null
        : _read(() => jsonDecode(utf8.decode(response.bodyBytes)));
  }

  /// Una respuesta correcta que no es la esperada no viene de este servidor:
  /// p. ej. la página de acceso de una WiFi pública.
  static T _read<T>(T Function() parse) {
    try {
      return parse();
    } on Object {
      throw const SyncMailboxException(
        MailboxFailure.unreachable,
        'La respuesta no es la de un buzón',
      );
    }
  }

  /// Código de error de Postgres o de PostgREST, si la respuesta lo trae.
  static String? _errorCode(http.Response response) {
    try {
      final Object? body = jsonDecode(utf8.decode(response.bodyBytes));
      final Object? code = body is Map<String, Object?> ? body['code'] : null;
      return code is String ? code : null;
    } on FormatException {
      return null;
    }
  }

  static MailboxFailure _failureOf(int status, String? code) => switch (code) {
    'HT001' => MailboxFailure.notFound,
    'HT002' => MailboxFailure.denied,
    'HT003' => MailboxFailure.closed,
    // La función no existe: falta ejecutar el SQL en el proyecto.
    'PGRST202' => MailboxFailure.notFound,
    // Solo lectura por falta de espacio, y disco lleno.
    '25006' || '53100' => MailboxFailure.full,
    _ => switch (status) {
      401 || 403 => MailboxFailure.denied,
      // Superó el uso permitido del plan.
      402 => MailboxFailure.full,
      // Código propio de Supabase para un proyecto pausado.
      540 => MailboxFailure.paused,
      _ => MailboxFailure.unreachable,
    },
  };
}
