import 'package:core_contracts/core_contracts.dart';
import 'package:core_contracts/testing.dart';
import 'package:core_di/core_di.dart';
import 'package:core_sync/core_sync.dart';
import 'package:core_sync/testing.dart';
import 'package:core_utils/core_utils.dart';
import 'package:plugin_item_tracker/plugin_item_tracker.dart';
import 'package:plugin_item_tracker/testing.dart';
import 'package:plugin_shopping_list/plugin_shopping_list.dart';
import 'package:plugin_shopping_list/testing.dart';
import 'package:plugin_task_list/plugin_task_list.dart';
import 'package:plugin_task_list/testing.dart';

/// La «base de datos» en memoria de un espacio. Hace lo que `IsarStorage` con
/// sus funcionalidades, y se conserva al cerrar y reabrir la app simulada.
class MockSpaceData implements DependencyModule {
  MockSpaceData._({
    required this.state,
    required this.hlcClock,
    required this.log,
    required this.ids,
  });

  static Future<MockSpaceData> create({
    required String deviceName,
    required Clock clock,
    required IdGenerator ids,
  }) async {
    final DeviceIdentity device = DeviceIdentity(
      deviceId: ids.newId(),
      name: deviceName,
    );
    final InMemorySyncStateRepository state = InMemorySyncStateRepository();
    await state.saveDevice(device);
    return MockSpaceData._(
      state: state,
      hlcClock: HlcClock(deviceId: device.deviceId, clock: clock),
      log: InMemoryChangeLog(),
      ids: ids,
    );
  }

  final InMemorySyncStateRepository state;
  final HlcClock hlcClock;
  final InMemoryChangeLog log;
  final IdGenerator ids;
  final InMemoryConflictRepository conflicts = InMemoryConflictRepository();
  final InMemoryPluginPreferenceRepository plugins =
      InMemoryPluginPreferenceRepository();
  late final InMemoryHouseholdItemRepository items =
      InMemoryHouseholdItemRepository(
        hlcClock: hlcClock,
        changeLog: log,
        ids: ids,
      );
  late final InMemoryShoppingListRepository shopping =
      InMemoryShoppingListRepository(
        hlcClock: hlcClock,
        changeLog: log,
        ids: ids,
      );
  late final InMemoryTaskListRepository tasks = InMemoryTaskListRepository(
    hlcClock: hlcClock,
    changeLog: log,
    ids: ids,
  );

  @override
  Future<void> register(ServiceLocator services) async {
    services
      ..registerSingleton<PluginPreferenceRepository>(plugins)
      ..registerSingleton<HouseholdItemRepository>(items)
      ..registerSingleton<ShoppingListRepository>(shopping)
      ..registerSingleton<TaskListRepository>(tasks)
      ..registerSingleton<HlcClock>(hlcClock)
      ..registerSingleton<ChangeLog>(log)
      ..registerSingleton<SyncStateRepository>(state)
      ..registerSingleton<ConflictRepository>(conflicts);
    SyncParticipants.of(services)
      ..add(ItemTrackerSyncParticipant(store: items, repository: items))
      ..add(ShoppingListSyncParticipant(store: shopping, repository: shopping))
      ..add(TaskListSyncParticipant(store: tasks));
  }
}
