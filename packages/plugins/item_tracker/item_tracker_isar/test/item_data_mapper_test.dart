import 'package:flutter_test/flutter_test.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';
import 'package:item_tracker_isar/src/mappers/item_data_mapper.dart';
import 'package:item_tracker_isar/src/models/isar_household_item.dart';
import 'package:item_tracker_isar/src/models/isar_item_event.dart';
import 'package:item_tracker_isar/src/models/isar_physical_identifier.dart';

import 'helpers/isar_fixtures.dart';

void main() {
  test('HouseholdItem ida y vuelta, con sus propiedades y los metadatos de antes en su sitio', () {
    final HouseholdItem original = item(
      description: 'Ubicada en el estante superior.',
      properties: ItemProperties(<ItemProperty>[
        const SizeProperty(ItemSize.large),
        PurchaseDateProperty(DateTime.utc(2026, 3, 3)),
        CustomProperty.legacy('color_etiqueta', 'Azul'),
        CustomProperty.legacy('peso_kg', 12.5),
      ]),
      updatedAt: t0.add(const Duration(minutes: 30)),
    );

    final IsarHouseholdItem model = ItemDataMapper.toIsarItem(original);

    expect(model.metadataJson, '{"color_etiqueta":"Azul","peso_kg":12.5}');
    expect(model.propertiesJson, '{"size":"large","purchaseDate":"2026-03-03"}');
    expect(ItemDataMapper.fromIsarItem(model), original);
    expect(ItemDataMapper.toIsarItem(item()).propertiesJson, isNull);
  });

  test('un registro anterior a las propiedades conserva sus metadatos', () {
    final IsarHouseholdItem model = ItemDataMapper.toIsarItem(item())..metadataJson = '{"fragil":false}';

    expect(
      ItemDataMapper.fromIsarItem(model).properties,
      ItemProperties(<ItemProperty>[CustomProperty.legacy('fragil', false)]),
    );
  });

  test('HouseholdItem conserva el contenedor (parentId) en ambos sentidos', () {
    final HouseholdItem original = item(parentId: 'organizer');

    final IsarHouseholdItem model = ItemDataMapper.toIsarItem(original);

    expect(model.parentId, 'organizer');
    expect(ItemDataMapper.fromIsarItem(model), original);
    expect(ItemDataMapper.fromIsarItem(ItemDataMapper.toIsarItem(item())).parentId, isNull);
  });

  test('HouseholdItem conserva la marca de contenedor; sin el campo se lee sin marcar', () {
    final HouseholdItem box = item(isContainer: true);

    expect(ItemDataMapper.fromIsarItem(ItemDataMapper.toIsarItem(box)), box);
    expect(ItemDataMapper.fromIsarItem(ItemDataMapper.toIsarItem(item())..isContainer = null).isContainer, isFalse);
  });

  test('HouseholdItem conserva la cantidad y la unidad, también en 0; sin los campos se lee sin ellas', () {
    for (final HouseholdItem original in <HouseholdItem>[
      item(quantity: 12, unit: 'pilas'),
      item(quantity: 0),
      item(),
    ]) {
      expect(ItemDataMapper.fromIsarItem(ItemDataMapper.toIsarItem(original)), original);
    }
    expect(ItemDataMapper.toIsarItem(item()).quantity, isNull);
    expect(ItemDataMapper.toIsarItem(item()).unit, isNull);
  });

  test('PhysicalIdentifier ida y vuelta', () {
    final PhysicalIdentifier original = identifier(type: IdentifierType.barcode, rawValue: '049000000443');

    expect(ItemDataMapper.fromIsarIdentifier(ItemDataMapper.toIsarIdentifier(original)), original);
  });

  test('ItemEvent ida y vuelta', () {
    final ItemEvent original = ItemEvent(
      id: 'e1',
      itemId: 'item-1',
      kind: ItemEventKind.identifierBound,
      title: 'nfc',
      description: 'NFC-BED',
      timestamp: t0,
    );

    expect(ItemDataMapper.fromIsarEvent(ItemDataMapper.toIsarEvent(original)), original);
  });

  test('las fechas leídas en hora local se convierten a UTC', () {
    final DateTime local = t0.toLocal();
    final IsarHouseholdItem itemModel = ItemDataMapper.toIsarItem(item())
      ..createdAt = local
      ..updatedAt = local;
    final IsarPhysicalIdentifier identifierModel = ItemDataMapper.toIsarIdentifier(identifier())..boundAt = local;
    final IsarItemEvent eventModel = ItemDataMapper.toIsarEvent(
      ItemEvent(id: 'e', itemId: 'i', kind: ItemEventKind.note, title: 't', description: '', timestamp: t0),
    )..timestamp = local;

    final HouseholdItem mappedItem = ItemDataMapper.fromIsarItem(itemModel);
    expect(mappedItem.createdAt.isUtc && mappedItem.updatedAt.isUtc, isTrue);
    expect(mappedItem.createdAt, t0);
    expect(ItemDataMapper.fromIsarIdentifier(identifierModel).boundAt.isUtc, isTrue);
    expect(ItemDataMapper.fromIsarEvent(eventModel).timestamp.isUtc, isTrue);
  });

  test('las fechas se escriben en UTC aunque lleguen en hora local', () {
    final IsarHouseholdItem model = ItemDataMapper.toIsarItem(item(updatedAt: t0.toLocal()));

    expect(model.updatedAt.isUtc, isTrue);
  });
}
