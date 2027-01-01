import 'dart:io';

import 'package:core_sync/testing.dart';
import 'package:core_utils/core_utils.dart';
import 'package:http/http.dart' as http;
import 'package:sync_supabase/sync_supabase.dart';
import 'package:test/test.dart';

/// Tests de contrato contra un servidor de verdad. Ver el README.
void main() {
  final String? restUrl = Platform.environment['SYNC_SUPABASE_REST_URL'];
  final String key = Platform.environment['SYNC_SUPABASE_KEY'] ?? '';
  if (restUrl == null) {
    test(
      'contra un servidor real',
      () {},
      skip: 'Falta SYNC_SUPABASE_REST_URL: usar tool/test_server.sh',
    );
    return;
  }
  final http.Client client = http.Client();
  tearDownAll(client.close);

  syncMailboxContract(
    'SupabaseMailbox',
    create: () => SupabaseMailbox(
      restUrl: Uri.parse(restUrl),
      apiKey: key,
      client: client,
    ),
    newMailboxId: const UuidV4Generator().newId,
  );
}
