import 'package:core_utils/core_utils.dart';
import 'package:plugin_item_tracker/plugin_item_tracker.dart';
import 'package:plugin_shopping_list/plugin_shopping_list.dart';
import 'package:plugin_task_list/plugin_task_list.dart';

import 'mock_defaults.dart';
import 'mock_space_data.dart';

/// Una casa de ejemplo, siempre la misma: un taladro con código dentro de una
/// caja, pilas agotadas, compras y tareas en distintos estados.
Future<void> addSampleData(MockSpaceData data, {required Clock clock}) async {
  final DateTime now = clock.nowUtc();
  final DateTime yesterday = now.subtract(MockDefaults.day);
  final DateTime lastWeek = now.subtract(MockDefaults.week);
  final IdGenerator ids = data.ids;

  Future<String> addItem(
    String name, {
    String? parentId,
    bool isContainer = false,
    int? quantity,
    String unit = '',
    String? code,
  }) async {
    final String id = ids.newId();
    await data.items.createItem(
      HouseholdItem(
        id: id,
        name: name,
        description: '',
        createdAt: lastWeek,
        updatedAt: lastWeek,
        parentId: parentId,
        isContainer: isContainer,
        quantity: quantity,
        unit: unit,
      ),
      identifiers: <PhysicalIdentifier>[
        if (code != null)
          PhysicalIdentifier(
            id: ids.newId(),
            rawValue: code,
            type: IdentifierType.qr,
            itemId: id,
            boundAt: lastWeek,
          ),
      ],
      events: <ItemEvent>[
        ItemEvent(
          id: ids.newId(),
          itemId: id,
          kind: ItemEventKind.created,
          title: name,
          description: '',
          timestamp: lastWeek,
        ),
      ],
    );
    return id;
  }

  Future<void> addShopping(
    String name, {
    Urgency urgency = Urgency.normal,
    Recurrence? recurrence,
    DateTime? lastPurchasedAt,
  }) => data.shopping.saveItem(
    ShoppingItem(
      id: ids.newId(),
      name: name,
      urgency: urgency,
      status: ShoppingItemStatus.pending,
      createdAt: lastWeek,
      updatedAt: lastWeek,
      recurrence: recurrence,
      lastPurchasedAt: lastPurchasedAt,
    ),
  );

  Future<void> addTask(
    String title, {
    DateTime? dueDate,
    Recurrence? recurrence,
    DateTime? lastDoneAt,
  }) => data.tasks.saveTask(
    HouseholdTask(
      id: ids.newId(),
      title: title,
      urgency: Urgency.normal,
      status: TaskStatus.pending,
      createdAt: lastWeek,
      updatedAt: lastWeek,
      dueDate: dueDate,
      recurrence: recurrence,
      lastDoneAt: lastDoneAt,
    ),
  );

  final Recurrence weekly = Recurrence.between(
    MockDefaults.week.inDays,
    MockDefaults.week.inDays,
  );
  final DateTime today = clock.today();

  final String boxId = await addItem('Caja de herramientas', isContainer: true);
  await addItem('Taladro', parentId: boxId, code: MockDefaults.sampleCode);
  await addItem('Pilas AA', quantity: 0, unit: 'pilas');

  await addShopping('Leche', urgency: Urgency.high);
  await addShopping('Café', recurrence: weekly, lastPurchasedAt: yesterday);

  await addTask('Pagar la luz', dueDate: today.subtract(MockDefaults.day));
  await addTask('Sacar la basura', dueDate: today);
  await addTask('Regar las plantas', recurrence: weekly, lastDoneAt: yesterday);
}
