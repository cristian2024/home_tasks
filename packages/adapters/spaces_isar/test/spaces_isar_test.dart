import 'dart:io';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_di/core_di.dart';
import 'package:core_spaces/core_spaces.dart';
import 'package:core_spaces/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spaces_isar/spaces_isar.dart';
import 'package:storage_isar/storage_isar.dart';
import 'package:storage_isar/testing.dart';

const List<UserPluginPreference> _preferences = <UserPluginPreference>[
  UserPluginPreference(pluginId: 'a', isEnabled: true, sortOrder: 0),
];

/// Abre la base [name] de [directory] con `IsarStorage`, como la app.
Future<ServiceLocator> _open(String directory, String name) async {
  final ServiceLocator services = ServiceLocator();
  await IsarStorage(directory: directory, name: name).register(services);
  return services;
}

void main() {
  late Directory directory;

  setUpAll(initializeIsarForTests);

  setUp(() => directory = Directory.systemTemp.createTempSync('spaces_isar_test'));
  tearDown(() => directory.deleteSync(recursive: true));

  dataSpaceStorageContract('IsarSpaceStorage', create: () {
    final Directory folder = Directory.systemTemp.createTempSync('isar_space_storage_test');
    final Map<String, ServiceLocator> open = <String, ServiceLocator>{};
    addTearDown(() async {
      for (final ServiceLocator services in open.values) {
        await services.reset();
      }
      folder.deleteSync(recursive: true);
    });
    return DataSpaceStorageHarness(
      storage: IsarSpaceStorage(directory: folder.path),
      create: (String name) async {
        final ServiceLocator services = await _open(folder.path, name);
        await services.get<PluginPreferenceRepository>().saveAll(_preferences);
        await services.reset();
      },
      open: (String name) async => open[name] = await _open(folder.path, name),
      close: (String name) async => open.remove(name)!.reset(),
    );
  });

  test('databaseNames de una carpeta que no existe está vacío', () async {
    expect(await IsarSpaceStorage(directory: '${directory.path}/nada').databaseNames(), isEmpty);
  });

  test('una base borrada se vuelve a abrir vacía', () async {
    final IsarSpaceStorage storage = IsarSpaceStorage(directory: directory.path);
    final ServiceLocator first = await _open(directory.path, 'space_a');
    await first.get<PluginPreferenceRepository>().saveAll(_preferences);
    await first.reset();

    await storage.delete('space_a');
    final ServiceLocator reopened = await _open(directory.path, 'space_a');
    addTearDown(reopened.reset);

    expect(await reopened.get<PluginPreferenceRepository>().getAll(), isEmpty);
  });

  test('dos espacios (bases con otro nombre) no comparten datos ni preferencias', () async {
    final ServiceLocator first = await _open(directory.path, DataSpace.databaseNameFor('casa'));
    final ServiceLocator second = await _open(directory.path, DataSpace.databaseNameFor('oficina'));

    await first.get<PluginPreferenceRepository>().saveAll(_preferences);

    expect(await second.get<PluginPreferenceRepository>().getAll(), isEmpty);
    expect(await first.get<PluginPreferenceRepository>().getAll(), hasLength(1));
    await first.reset();
    await second.reset();
  });
}
