import 'dart:math';

import 'package:core_app_shortcuts/core_app_shortcuts.dart';
import 'package:core_app_shortcuts/testing.dart';
import 'package:core_di/core_di.dart';
import 'package:core_secrets/core_secrets.dart';
import 'package:core_secrets/testing.dart';
import 'package:core_share/core_share.dart';
import 'package:core_share/testing.dart';
import 'package:core_spaces/core_spaces.dart';
import 'package:core_spaces/testing.dart';
import 'package:core_sync/core_sync.dart';
import 'package:core_sync/testing.dart';
import 'package:core_utils/core_utils.dart';
import 'package:sync_engine/sync_engine.dart';

import '../bootstrap.dart';
import '../i18n/strings.g.dart';
import '../spaces/device_environment.dart';
import '../spaces/space_bootstrap.dart';
import '../spaces/space_defaults.dart';
import '../spaces/space_switcher.dart';
import 'in_memory_app_settings_repository.dart';
import 'mock_defaults.dart';
import 'mock_hardware.dart';
import 'mock_sample_data.dart';
import 'mock_space_data.dart';
import 'sequential_id_generator.dart';

/// Con qué datos empieza el ambiente mock.
enum MockScenario { empty, sample }

/// El teléfono simulado donde corre la app real: todo lo que queda fuera de
/// ella (datos, reloj, ids, cámara, NFC, compartir, almacén de claves y red)
/// está en memoria y se controla desde fuera. No lee ni escribe nada del
/// teléfono de verdad.
///
/// Dos mundos con el mismo escenario y los mismos pasos dan lo mismo.
class MockWorld {
  MockWorld._();

  static Future<MockWorld> create(MockScenario scenario) async {
    final MockWorld world = MockWorld._();
    if (scenario == MockScenario.sample) {
      await addSampleData(
        await world.dataOf(SpaceDefaults.legacyDatabaseName),
        clock: world.clock,
      );
    }
    return world;
  }

  final FixedClock clock = FixedClock(MockDefaults.startAt);
  final IdGenerator ids = SequentialIdGenerator();
  final MockHardware hardware = MockHardware();
  final FakeShareService share = FakeShareService();
  final InMemorySyncNetwork network = InMemorySyncNetwork();
  final InMemoryMailboxServer server = InMemoryMailboxServer();

  final InMemorySecretStore _secrets = InMemorySecretStore();
  final SyncCipher _cipher = FakeSyncCipher(
    random: Random(MockDefaults.cipherSeed),
  );
  final InMemoryAppSettingsRepository _settings =
      InMemoryAppSettingsRepository();
  final InMemoryDataSpaceStorage _storage = InMemoryDataSpaceStorage();
  final Map<String, MockSpaceData> _databases = <String, MockSpaceData>{};
  late final DeviceEnvironment _device = DeviceEnvironment(
    locator: ServiceLocator()
      ..registerSingleton<DataSpaceDirectory>(InMemoryDataSpaceDirectory())
      ..registerSingleton<AppShortcutService>(FakeAppShortcutService()),
    spaceStorage: _storage,
  );

  /// Lo que la app compartió o guardó, que aquí no sale a ningún sitio.
  List<String> get sharedDescriptions => <String>[
    ...share.sharedTexts,
    ...share.whatsAppMessages,
    for (final ShareFile file in <ShareFile>[
      ...share.sharedFiles,
      ...share.savedFiles,
    ])
      file.fileName,
  ];

  /// Los datos de la base [databaseName]; vacíos si aún no existía.
  Future<MockSpaceData> dataOf(
    String databaseName, {
    String deviceName = MockDefaults.deviceName,
  }) async {
    _storage.createDatabase(databaseName);
    return _databases[databaseName] ??= await MockSpaceData.create(
      deviceName: deviceName,
      clock: clock,
      ids: ids,
    );
  }

  /// Abre la app, como `main`, con lo que hubiera guardado. Antes de volver a
  /// abrirla hay que liberar el entorno anterior.
  Future<SpaceSwitcher> launch({required String systemLanguageCode}) =>
      bootstrapSpaces(
        device: _device,
        open: (DataSpace space, {String? deviceName}) =>
            _open(space, systemLanguageCode, deviceName),
        defaultName: appStrings.app.spaces.defaultName,
        newSpaceName: (int number) =>
            appStrings.app.spaces.newSpaceName(n: number),
        ids: ids,
        clock: clock,
      );

  Future<AppEnvironment> _open(
    DataSpace space,
    String systemLanguageCode,
    String? deviceName,
  ) async => bootstrapApp(
    systemLanguageCode: systemLanguageCode,
    device: _device,
    space: space,
    settingsRepository: _settings,
    clock: clock,
    ids: ids,
    adapters: <DependencyModule>[
      await dataOf(
        space.databaseName,
        deviceName: deviceName ?? MockDefaults.deviceName,
      ),
      hardware,
      _MockPlatform(this),
      SyncModule(clock: clock, ids: ids),
    ],
  );
}

/// Compartir, el almacén de claves, el cifrado, la red y el servidor del hogar
/// (en [MockDefaults.serverAddress]), en memoria.
class _MockPlatform implements DependencyModule {
  const _MockPlatform(this._world);

  final MockWorld _world;

  @override
  Future<void> register(ServiceLocator services) async {
    services
      ..registerSingleton<ShareService>(_world.share)
      ..registerSingleton<SecretStore>(_world._secrets)
      ..registerSingleton<SyncCipher>(_world._cipher)
      ..registerSingleton<SyncMailboxConnector>(
        InMemoryMailboxConnector(<String, InMemoryMailboxServer>{
          MockDefaults.serverAddress: _world.server,
        }),
      );
    SyncTransports.of(services).add(_world.network.transport());
  }
}
