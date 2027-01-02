import 'package:core_di/core_di.dart';
import 'package:core_sync/core_sync.dart';
import 'package:http/http.dart' as http;

import 'supabase_address.dart';
import 'supabase_mailbox.dart';

/// Elige Supabase para el buzón remoto: registra un [SyncMailboxConnector].
/// Va antes de `SyncModule`.
class SupabaseSyncMailbox implements DependencyModule {
  const SupabaseSyncMailbox({http.Client Function()? clientFactory})
    : _clientFactory = clientFactory ?? http.Client.new;

  final http.Client Function() _clientFactory;

  @override
  Future<void> register(ServiceLocator services) async {
    final SupabaseMailboxConnector connector = SupabaseMailboxConnector(
      _clientFactory(),
    );
    services.registerSingleton<SyncMailboxConnector>(
      connector,
      dispose: (_) => connector.dispose(),
    );
  }
}

/// Da el buzón de una [SupabaseAddress] escrita como texto.
class SupabaseMailboxConnector implements SyncMailboxConnector {
  SupabaseMailboxConnector(this._client);

  final http.Client _client;

  @override
  SyncMailbox connect(String address) {
    final SupabaseAddress parsed = SupabaseAddress.parse(address);
    return SupabaseMailbox(
      restUrl: parsed.restUrl,
      apiKey: parsed.publishableKey,
      client: _client,
    );
  }

  /// Cierra las conexiones abiertas.
  void dispose() => _client.close();
}
