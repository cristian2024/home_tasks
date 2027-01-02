import 'package:app_shortcuts_quick_actions/app_shortcuts_quick_actions.dart';
import 'package:core_contracts/src/home_plugin.dart';
import 'package:core_contracts/src/plugin_registry.dart';
import 'package:core_di/core_di.dart';
import 'package:core_spaces/core_spaces.dart';
import 'package:core_hardware/core_hardware.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hardware_mobile_scanner/hardware_mobile_scanner.dart';
import 'package:hardware_nfc_manager/hardware_nfc_manager.dart';
import 'package:hardware_permission_handler/hardware_permission_handler.dart';
import 'package:home_utility_app/app_module_registrar.dart';
import 'package:home_utility_app/spaces/space_defaults.dart';
import 'package:plugin_shopping_list/plugin_shopping_list.dart';
import 'package:secret_store_secure_storage/secret_store_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopping_list_shared_preferences/shopping_list_shared_preferences.dart';
import 'package:spaces_shared_preferences/spaces_shared_preferences.dart';
import 'package:storage_isar/storage_isar.dart';
import 'package:sync_crypto_cryptography/sync_crypto_cryptography.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:sync_isar/sync_isar.dart';
import 'package:sync_lan/sync_lan.dart';
import 'package:sync_supabase/sync_supabase.dart';

void main() {
  test(
    'AC-01: el registro de la app incluye item_tracker y las listas de compras y de tareas con sus traducciones',
    () {
      final LocalizationCoordinator localization = LocalizationCoordinator();
      final PluginRegistry registry = createPluginRegistry(
        locator: ServiceLocator(),
        localization: localization,
      );

      final HomePlugin? plugin = registry.getPlugin('item_tracker');
      expect(plugin, isNotNull);
      expect(registry.allPlugins.map((HomePlugin p) => p.id), <String>[
        'item_tracker',
        'shopping_list',
        'task_list',
      ]);
      // Sin inicializar los plugins, el catálogo ya puede mostrar su nombre.
      expect(localization.translate(plugin!.nameKey), 'Seguimiento de Objetos');
      expect(
        localization.translate(registry.getPlugin('shopping_list')!.nameKey),
        'Lista de compras',
      );
      expect(
        localization.translate(registry.getPlugin('task_list')!.nameKey),
        'Lista de tareas',
      );
    },
  );

  test(
    'los adaptadores de hardware registran la cámara, el NFC y los permisos',
    () async {
      final ServiceLocator locator = ServiceLocator();
      addTearDown(locator.reset);
      // Sin IsarStorage: abriría la base de datos.
      final List<DependencyModule> hardware = appAdaptersFor()
          .where(
            (DependencyModule adapter) =>
                adapter is MobileScannerHardware ||
                adapter is NfcManagerHardware ||
                adapter is PermissionHandlerHardware,
          )
          .toList();
      expect(hardware, hasLength(3));
      for (final DependencyModule adapter in hardware) {
        await adapter.register(locator);
      }

      expect(locator.isRegistered<CameraIdentifierScanner>(), isTrue);
      expect(locator.isRegistered<NfcIdentifierScanner>(), isTrue);
      expect(locator.isRegistered<HardwarePermissions>(), isTrue);
    },
  );

  test(
    'los adaptadores del dispositivo: la lista de espacios y los accesos rápidos del icono',
    () {
      expect(deviceAdapters.whereType<SharedPreferencesSpaces>(), hasLength(1));
      expect(deviceAdapters.whereType<QuickActionsShortcuts>(), hasLength(1));
      expect(
        appAdaptersFor().whereType<QuickActionsShortcuts>(),
        isEmpty,
        reason: 'sobreviven al cambio de espacio',
      );
    },
  );

  test(
    'las preferencias de la lista de compras se guardan en el dispositivo',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final ServiceLocator locator = ServiceLocator();
      addTearDown(locator.reset);
      await appAdaptersFor()
          .whereType<SharedPreferencesShoppingList>()
          .single
          .register(locator);

      expect(
        locator.get<ShoppingListPreferences>(),
        isA<SharedPreferencesShoppingListPreferences>(),
      );
    },
  );

  test(
    'la sincronización usa Isar, el almacén seguro, el cifrado, la WiFi y Supabase, y SyncModule va al final',
    () {
      final List<DependencyModule> adapters = appAdaptersFor();
      final IsarStorage storage = adapters.whereType<IsarStorage>().single;
      expect(storage.features.whereType<SyncIsar>(), hasLength(1));
      expect(adapters.whereType<SecureStorageSecrets>(), hasLength(1));
      expect(adapters.whereType<CryptographySyncCipher>(), hasLength(1));
      expect(adapters.whereType<LanSyncTransport>(), hasLength(1));
      expect(adapters.whereType<SupabaseSyncMailbox>(), hasLength(1));
      expect(
        adapters.last,
        isA<SyncModule>(),
        reason: 'compone el motor con lo que registraron los demás',
      );
    },
  );

  test(
    'cada espacio abre su base; sin espacio, la de siempre (la de IsarStorage sin nombre)',
    () {
      final DataSpace space = DataSpace.create(
        id: 'casa',
        name: 'Casa',
        createdAt: DateTime.utc(2026),
      );

      expect(
        appAdaptersFor(space: space).whereType<IsarStorage>().single.name,
        'space_casa',
      );
      expect(
        appAdaptersFor().whereType<IsarStorage>().single.name,
        const IsarStorage().name,
      );
      expect(SpaceDefaults.legacyDatabaseName, const IsarStorage().name);
    },
  );
}
