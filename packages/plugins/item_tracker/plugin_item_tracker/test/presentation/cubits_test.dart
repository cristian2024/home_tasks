import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_item_tracker/plugin_item_tracker.dart';
import 'package:plugin_item_tracker/src/presentation/add_event/add_event_cubit.dart';
import 'package:plugin_item_tracker/src/presentation/associate/associate_cubit.dart';
import 'package:plugin_item_tracker/src/presentation/detail/item_detail_cubit.dart';
import 'package:plugin_item_tracker/src/presentation/form/item_form_cubit.dart';
import 'package:plugin_item_tracker/src/presentation/form/property_entry.dart';
import 'package:plugin_item_tracker/src/presentation/list/item_list_cubit.dart';
import 'package:plugin_item_tracker/src/presentation/move/move_item_cubit.dart';
import 'package:plugin_item_tracker/testing.dart';

import '../helpers/presentation_fixtures.dart';

void main() {
  late TestUseCases useCases;

  setUp(() => useCases = TestUseCases());

  group('ItemListCubit', () {
    test('lista los objetos y filtra por nombre sin distinguir mayúsculas', () async {
      await useCases.createItem(name: 'Caja de herramientas');
      await useCases.createItem(name: 'Cama');
      final ItemListCubit cubit = ItemListCubit(useCases.watchItemTree);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.loading, isFalse);
      expect(cubit.state.visible, hasLength(2));

      cubit.search('  CAJA ');
      expect(cubit.state.visible.map((HouseholdItem i) => i.name), <String>['Caja de herramientas']);
    });

    test('incluye los objetos que están dentro de otros con su jerarquía', () async {
      final HouseholdItem furniture = await useCases.createItem(name: 'Mueble');
      final HouseholdItem drawer = await useCases.createItem(name: 'Cajón', parentId: furniture.id);
      final ItemListCubit cubit = ItemListCubit(useCases.watchItemTree);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.all.map((HouseholdItem i) => i.name), unorderedEquals(<dynamic>['Cajón', 'Mueble']));
      expect(cubit.state.tree.pathOf(drawer.id), <HouseholdItem>[furniture]);
    });
  });

  group('ItemDetailCubit', () {
    ItemDetailCubit build(String id) => ItemDetailCubit(
          id,
          watchItem: WatchItem(useCases.repository),
          watchItemIdentifiers: WatchItemIdentifiers(useCases.repository),
          watchItemEvents: WatchItemEvents(useCases.repository),
          watchItemTree: useCases.watchItemTree,
          unbindIdentifier: useCases.unbindIdentifier,
          moveItem: useCases.moveItem,
          deleteItem: useCases.deleteItem,
          changeQuantity: useCases.changeQuantity,
          containmentPolicy: useCases.policy,
        );

    group('cantidad', () {
      Future<List<String>> history(String id) async => <String>[
            for (final ItemEvent event in await useCases.repository.watchEvents(id).first)
              if (event.kind == ItemEventKind.quantityChanged) event.title,
          ];

      test('varios toques seguidos se ven al momento y se guardan una vez', () async {
        final HouseholdItem item = await useCases.createItem(name: 'Pilas', quantity: 12);
        final ItemDetailCubit cubit = build(item.id);
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        cubit
          ..setQuantity(11)
          ..setQuantity(10)
          ..setQuantity(9);
        expect(cubit.state.item?.quantity, 9);
        expect((await useCases.repository.getById(item.id))?.quantity, 12);

        await Future<void>.delayed(ItemDetailCubit.quantityDelay + const Duration(milliseconds: 100));
        expect((await useCases.repository.getById(item.id))?.quantity, 9);
        expect(cubit.state.item?.quantity, 9);
        expect(await history(item.id), <String>['9']);
      });

      test('salir antes de que se guarde no pierde el ajuste', () async {
        final HouseholdItem item = await useCases.createItem(name: 'Pilas', quantity: 12);
        final ItemDetailCubit cubit = build(item.id);
        await Future<void>.delayed(Duration.zero);

        cubit.setQuantity(11);
        await cubit.close();

        expect((await useCases.repository.getById(item.id))?.quantity, 11);
      });

      test('un toque mientras se guarda no se pierde', () async {
        final HouseholdItem item = await useCases.createItem(name: 'Pilas', quantity: 12);
        final ItemDetailCubit cubit = build(item.id);
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        cubit.setQuantity(11);
        final Future<void> saving = cubit.saveQuantity();
        await Future<void>.value(); // La escritura ya empezó.
        cubit.setQuantity(10);
        await saving;
        expect(cubit.state.item?.quantity, 10);

        await cubit.saveQuantity();
        expect((await useCases.repository.getById(item.id))?.quantity, 10);
      });

      test('sacarlo del contenedor conserva el ajuste pendiente', () async {
        final HouseholdItem box = await useCases.createItem(name: 'Caja');
        final HouseholdItem item = await useCases.createItem(name: 'Pilas', quantity: 12, parentId: box.id);
        final ItemDetailCubit cubit = build(item.id);
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        cubit.setQuantity(11);
        expect(await cubit.moveOut(), isNull);

        final HouseholdItem stored = (await useCases.repository.getById(item.id))!;
        expect((stored.quantity, stored.parentId), (11, null));
      });

      test('no sale de los límites', () async {
        final HouseholdItem item = await useCases.createItem(name: 'Pilas', quantity: 0);
        final ItemDetailCubit cubit = build(item.id);
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        cubit
          ..setQuantity(-1)
          ..setQuantity(ItemValidator.maxQuantity + 1);

        expect(cubit.state.item?.quantity, 0);
      });

      test('si no se puede guardar vuelve la anterior y dice por qué', () async {
        final HouseholdItem item = await useCases.createItem(name: 'Pilas', quantity: 12);
        final ItemDetailCubit cubit = ItemDetailCubit(
          item.id,
          watchItem: WatchItem(useCases.repository),
          watchItemIdentifiers: WatchItemIdentifiers(useCases.repository),
          watchItemEvents: WatchItemEvents(useCases.repository),
          watchItemTree: useCases.watchItemTree,
          unbindIdentifier: useCases.unbindIdentifier,
          moveItem: useCases.moveItem,
          deleteItem: useCases.deleteItem,
          changeQuantity: ChangeQuantity(InMemoryHouseholdItemRepository(), useCases.ids, useCases.clock),
          containmentPolicy: useCases.policy,
        );
        addTearDown(cubit.close);
        await Future<void>.delayed(Duration.zero);

        cubit.setQuantity(11);
        await cubit.saveQuantity();

        expect(cubit.state.item?.quantity, 12);
        expect(cubit.state.quantityError, isA<ItemNotFoundException>());
        cubit.setQuantity(11);
        expect(cubit.state.quantityError, isNull);
      });
    });

    test('combina objeto, identificadores e historial y reacciona a cambios', () async {
      final HouseholdItem item =
          await useCases.createItem(name: 'Cama', identifiers: <IdentifierInput>[(rawValue: 'QR-BED', type: IdentifierType.qr)]);
      final ItemDetailCubit cubit = build(item.id);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, ItemDetailStatus.loaded);
      expect(cubit.state.item, item);
      expect(cubit.state.identifiers.single.rawValue, 'QR-BED');
      expect(cubit.state.events, hasLength(2));

      await useCases.bindIdentifier(item.id, rawValue: 'NFC-BED', type: IdentifierType.nfc);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.identifiers, hasLength(2));
      expect(cubit.state.events, hasLength(3));
    });

    test('quita un identificador y el detalle se actualiza; un segundo intento devuelve el error', () async {
      final HouseholdItem item =
          await useCases.createItem(name: 'Cama', identifiers: <IdentifierInput>[(rawValue: 'QR-BED', type: IdentifierType.qr)]);
      final ItemDetailCubit cubit = build(item.id);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);
      final PhysicalIdentifier identifier = cubit.state.identifiers.single;

      expect(await cubit.removeIdentifier(identifier), isNull);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.identifiers, isEmpty);
      // El reloj fijo da a todos los eventos el mismo instante: no se compara el orden.
      expect(cubit.state.events.map((ItemEvent event) => event.kind), contains(ItemEventKind.identifierUnbound));
      expect(await cubit.removeIdentifier(identifier), isA<IdentifierNotFoundException>());
    });

    test('cuenta todo lo que contiene y lo borra; un segundo intento devuelve el error', () async {
      final HouseholdItem furniture = await useCases.createItem(name: 'Mueble');
      final HouseholdItem organizer = await useCases.createItem(name: 'Organizador', parentId: furniture.id);
      await useCases.createItem(name: 'Cajón', parentId: organizer.id);
      final ItemDetailCubit cubit = build(furniture.id);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.children, <HouseholdItem>[organizer]);
      expect(cubit.state.descendantCount, 2);

      expect(await cubit.delete(DeletedContents.moveToParent), isNull);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, ItemDetailStatus.missing);
      expect((await useCases.repository.getById(organizer.id))?.parentId, isNull);
      expect(await cubit.delete(DeletedContents.deleteAll), isA<ItemNotFoundException>());
    });

    test('informa missing si el objeto no existe', () async {
      final ItemDetailCubit cubit = build('missing');
      addTearDown(cubit.close);
      expect(cubit.state.status, ItemDetailStatus.loading);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, ItemDetailStatus.missing);
    });

    test('muestra la ruta y el contenido, y saca el objeto de su contenedor', () async {
      final HouseholdItem furniture = await useCases.createItem(name: 'Mueble');
      final HouseholdItem organizer = await useCases.createItem(name: 'Organizador', parentId: furniture.id);
      final HouseholdItem drawer = await useCases.createItem(name: 'Cajón', parentId: organizer.id);
      final ItemDetailCubit cubit = build(organizer.id);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.path, <HouseholdItem>[furniture]);
      expect(cubit.state.children, <HouseholdItem>[drawer]);
      expect(cubit.state.depth, 2);
      expect(cubit.state.canHoldMore, isTrue);
      expect(cubit.state.isOverflowing, isFalse);

      expect(await cubit.moveOut(), isNull);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.path, isEmpty);
      expect(cubit.state.depth, 1);
      expect(cubit.state.item?.parentId, isNull);
    });

    test('señala el contenedor lleno y el desbordado cuando se bajó el límite', () async {
      useCases = TestUseCases(policy: const ContainmentPolicy(maxDepth: 2));
      final HouseholdItem furniture = await useCases.createItem(name: 'Mueble');
      final HouseholdItem organizer = await useCases.createItem(name: 'Organizador', parentId: furniture.id);
      // El cajón quedó en el nivel 3 antes de bajar el límite.
      final HouseholdItem drawer = await useCases.createItem(name: 'Cajón');
      await useCases.repository.moveItem(drawer.copyWith(parentId: () => organizer.id), const <ItemEvent>[]);

      final ItemDetailCubit full = build(furniture.id);
      final ItemDetailCubit overflowing = build(organizer.id);
      final ItemDetailCubit leaf = build(drawer.id);
      addTearDown(full.close);
      addTearDown(overflowing.close);
      addTearDown(leaf.close);
      await Future<void>.delayed(Duration.zero);

      expect(full.state.canHoldMore, isTrue);
      expect(overflowing.state.canHoldMore, isFalse);
      expect(overflowing.state.isOverflowing, isTrue);
      expect(leaf.state.isOverflowing, isFalse);
      expect(leaf.state.maxDepth, 2);
    });

    test('sacar un objeto que ya no existe devuelve el error', () async {
      final ItemDetailCubit cubit = build('missing');
      addTearDown(cubit.close);

      expect(await cubit.moveOut(), isA<ItemNotFoundException>());
    });
  });

  group('ItemFormCubit', () {
    ItemFormCubit create({({String rawValue, IdentifierType type})? identifier}) =>
        ItemFormCubit.create(createItem: useCases.createItem, ids: useCases.ids, identifier: identifier);

    /// Añade una propiedad y escribe en ella.
    PropertyEntry add(ItemFormCubit cubit, PropertyKind kind, [Map<PropertyField, String> texts = const <PropertyField, String>{}]) {
      final int id = cubit.addProperty(kind);
      for (final MapEntry<PropertyField, String>(:PropertyField key, :String value) in texts.entries) {
        cubit.updateProperty(
          cubit.state.properties.firstWhere((PropertyEntry entry) => entry.id == id).withText(key, value),
        );
      }
      return cubit.state.properties.firstWhere((PropertyEntry entry) => entry.id == id);
    }

    test('crea el objeto con todas las propiedades y el identificador inicial', () async {
      final ItemFormCubit cubit = create(identifier: (rawValue: 'UNKNOWN-99', type: IdentifierType.qr));
      addTearDown(cubit.close);
      expect(cubit.state.availableKinds, PropertyKind.values);
      cubit.updateProperty(add(cubit, PropertyKind.size).copyWith(size: ItemSize.large));
      add(cubit, PropertyKind.dimensions, const <PropertyField, String>{PropertyField.height: '20', PropertyField.depth: '10,5'});
      add(cubit, PropertyKind.capacity, const <PropertyField, String>{PropertyField.value: '1.5'});
      add(cubit, PropertyKind.color, const <PropertyField, String>{PropertyField.value: ' Rojo '});
      cubit.setPropertyDay(add(cubit, PropertyKind.purchaseDate).id, DateTime(2026, 3, 3));
      add(cubit, PropertyKind.custom, const <PropertyField, String>{
        PropertyField.name: ' Garantía hasta ',
        PropertyField.value: 'Marzo',
      });
      cubit.updateProperty(
        add(cubit, PropertyKind.custom, const <PropertyField, String>{PropertyField.name: 'Frágil'})
            .copyWith(type: CustomValueType.boolean, flag: true),
      );
      add(cubit, PropertyKind.custom); // En blanco: se ignora.
      expect(cubit.state.availableKinds, <PropertyKind>[PropertyKind.custom]);

      await cubit.submit(name: 'Caja A', description: '');

      expect(cubit.state.status, ItemFormStatus.saved);
      final HouseholdItem saved = (await useCases.repository.getById(cubit.state.savedItemId!))!;
      final List<ItemProperty> properties = saved.properties.values;
      expect(properties.take(5), <ItemProperty>[
        const SizeProperty(ItemSize.large),
        const DimensionsProperty(height: 20, depth: 10.5),
        const CapacityProperty(1.5),
        const ColorNameProperty('Rojo'),
        PurchaseDateProperty(DateTime.utc(2026, 3, 3)),
      ]);
      expect(
        properties.skip(5).cast<CustomProperty>().map((CustomProperty property) => (property.name, property.value)),
        <(String, Object)>[('Frágil', true), ('Garantía hasta', 'Marzo')],
      );
      expect(await useCases.findItemByIdentifier(rawValue: 'UNKNOWN-99', type: IdentifierType.qr), saved);
    });

    test('sugeridas en blanco no se guardan', () async {
      final ItemFormCubit cubit = create();
      addTearDown(cubit.close);
      PropertyKind.values.forEach(cubit.addProperty);

      await cubit.submit(name: 'Caja', description: '');

      expect((await useCases.repository.getById(cubit.state.savedItemId!))!.properties.isEmpty, isTrue);
    });

    test('con un error en una tarjeta no guarda, y al corregirlo sí', () async {
      final ItemFormCubit cubit = create();
      addTearDown(cubit.close);
      final PropertyEntry capacity = add(cubit, PropertyKind.capacity, const <PropertyField, String>{PropertyField.value: 'x'});

      await cubit.submit(name: 'X', description: '');
      expect(
        cubit.state.error,
        ItemFormPropertyError(capacity.id, PropertyField.value, PropertyError.invalidNumber),
      );
      expect(cubit.state.status, ItemFormStatus.editing);

      cubit.removeProperty(capacity.id);
      expect(cubit.state.error, isNull);
      await cubit.submit(name: 'X', description: '');
      expect(cubit.state.status, ItemFormStatus.saved);
    });

    test('un nombre vacío es un error de su campo', () async {
      final ItemFormCubit cubit = create();
      addTearDown(cubit.close);
      await cubit.submit(name: ' ', description: '');
      expect(
        cubit.state.error,
        const ItemFormValidationError(ItemValidationException(ValidationField.name, ValidationReason.empty)),
      );
    });

    test('un identificador ya asociado es un error general', () async {
      await useCases.createItem(name: 'Otro', identifiers: <IdentifierInput>[(rawValue: 'QR', type: IdentifierType.qr)]);
      final ItemFormCubit cubit = create(identifier: (rawValue: 'QR', type: IdentifierType.qr));
      addTearDown(cubit.close);

      await cubit.submit(name: 'Caja', description: '');

      expect((cubit.state.error! as ItemFormGeneralError).error, isA<IdentifierAlreadyBoundException>());
    });

    test('edición: los metadatos de antes se cargan, y solo el que cambia de nombre pasa a ser nuevo', () async {
      final HouseholdItem item = await useCases.createItem(
        name: 'Caja',
        properties: ItemProperties(<ItemProperty>[
          const DimensionsProperty(width: 30.5),
          CustomProperty.legacy('peso_kg', 3.5),
          CustomProperty.legacy('fragil', false),
        ]),
      );
      final ItemFormCubit cubit = ItemFormCubit.edit(
        item.id,
        getItem: GetItem(useCases.repository),
        updateItem: UpdateItem(useCases.repository, useCases.ids, useCases.clock),
        ids: useCases.ids,
        watchItemTree: useCases.watchItemTree,
      );
      addTearDown(cubit.close);
      expect(cubit.state.status, ItemFormStatus.loading);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.isEditing, isTrue);
      final [PropertyEntry dimensions, PropertyEntry fragile, PropertyEntry weight] = cubit.state.properties;
      expect(dimensions.text(PropertyField.width), '30,5');
      expect(dimensions.text(PropertyField.height), '');
      expect((fragile.name, fragile.type, fragile.flag), ('Fragil', CustomValueType.boolean, false));
      expect((weight.name, weight.type, weight.text(PropertyField.value)), ('Peso kg', CustomValueType.number, '3,5'));

      cubit
        ..updateProperty(fragile.withText(PropertyField.name, 'Frágil'))
        ..updateProperty(weight.withText(PropertyField.value, '4'));
      await cubit.submit(name: 'Caja grande', description: 'Garaje');

      expect(cubit.state.status, ItemFormStatus.saved);
      final HouseholdItem saved = (await useCases.repository.getById(item.id))!;
      expect(saved.name, 'Caja grande');
      final [ItemProperty _, ItemProperty savedFragile, ItemProperty savedWeight] = saved.properties.values;
      expect((savedFragile as CustomProperty).legacyKey, isNull);
      expect(savedFragile.name, 'Frágil');
      expect(savedWeight, CustomProperty.legacy('peso_kg', 4));
    });

    test('edición: sin tocar las propiedades no pisa las que llegaron con el formulario abierto', () async {
      final HouseholdItem item = await useCases.createItem(name: 'Caja');
      final ItemFormCubit cubit = ItemFormCubit.edit(
        item.id,
        getItem: GetItem(useCases.repository),
        updateItem: useCases.updateItem,
        ids: useCases.ids,
        watchItemTree: useCases.watchItemTree,
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);
      final ItemProperties received = ItemProperties(const <ItemProperty>[ColorNameProperty('Rojo')]);
      await useCases.updateItem(item.id, properties: received);

      await cubit.submit(name: 'Caja grande', description: '');

      expect((await useCases.repository.getById(item.id))!.properties, received);
    });

    test('edición de un objeto inexistente muestra un error general', () async {
      final ItemFormCubit cubit = ItemFormCubit.edit(
        'missing',
        getItem: GetItem(useCases.repository),
        updateItem: UpdateItem(useCases.repository, useCases.ids, useCases.clock),
        ids: useCases.ids,
        watchItemTree: useCases.watchItemTree,
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect((cubit.state.error! as ItemFormGeneralError).error, isA<ItemNotFoundException>());
    });

    test('guardar sin tocar la cantidad no pisa un ajuste llegado mientras se editaba', () async {
      final HouseholdItem item = await useCases.createItem(name: 'Pilas', quantity: 12, unit: 'pilas');
      final ItemFormCubit cubit = ItemFormCubit.edit(
        item.id,
        getItem: GetItem(useCases.repository),
        ids: useCases.ids,
        updateItem: useCases.updateItem,
        watchItemTree: useCases.watchItemTree,
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);
      expect((cubit.state.quantity, cubit.state.unit), (12, 'pilas'));

      await useCases.changeQuantity(item.id, 10);
      await cubit.submit(name: 'Pilas AA', description: '', quantity: '12', unit: 'pilas');

      final HouseholdItem stored = (await useCases.repository.getById(item.id))!;
      expect((stored.name, stored.quantity), ('Pilas AA', 10));
    });

    test('una cantidad que no es un número entero no se guarda', () async {
      final ItemFormCubit cubit = ItemFormCubit.create(ids: useCases.ids, createItem: useCases.createItem);
      addTearDown(cubit.close);

      await cubit.submit(name: 'Pilas', description: '', quantity: '1,5');

      expect(cubit.state.status, ItemFormStatus.editing);
      expect((cubit.state.error! as ItemFormValidationError).error.field, ValidationField.quantity);
      expect(await useCases.repository.getAll(), isEmpty);
    });

    test('dejar de ser contenedor saca el contenido al guardar, no antes', () async {
      final HouseholdItem shelf = await useCases.createItem(name: 'Estante');
      final HouseholdItem box = await useCases.createItem(name: 'Caja', parentId: shelf.id);
      final HouseholdItem pen = await useCases.createItem(name: 'Boli', parentId: box.id);
      final ItemFormCubit cubit = ItemFormCubit.edit(
        box.id,
        getItem: GetItem(useCases.repository),
        ids: useCases.ids,
        updateItem: useCases.updateItem,
        watchItemTree: useCases.watchItemTree,
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.isContainer, isTrue);
      expect(cubit.state.contentsCount, 1);
      expect(cubit.state.container?.id, shelf.id);

      cubit.setContainer(false, takeOutContents: true);
      expect((await useCases.repository.getById(pen.id))!.parentId, box.id);

      // Volver a activarlo antes de guardar deja todo como estaba.
      cubit.setContainer(true);
      expect(cubit.state.takeOutContents, isFalse);

      cubit.setContainer(false, takeOutContents: true);
      await cubit.submit(name: 'Caja', description: '');

      expect((await useCases.repository.getById(pen.id))!.parentId, shelf.id);
      expect((await useCases.repository.getById(box.id))!.isContainer, isFalse);
    });

    test('crea el objeto dentro del contenedor indicado y muestra su ruta', () async {
      final HouseholdItem furniture = await useCases.createItem(name: 'Mueble');
      final HouseholdItem organizer = await useCases.createItem(name: 'Organizador', parentId: furniture.id);
      final ItemFormCubit cubit = ItemFormCubit.create(
        ids: useCases.ids, createItem: useCases.createItem,
        parentId: organizer.id,
        watchItemTree: useCases.watchItemTree,
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.parentPath, <HouseholdItem>[furniture, organizer]);

      await cubit.submit(name: 'Cajón', description: '');

      expect(cubit.state.status, ItemFormStatus.saved);
      expect((await useCases.repository.getById(cubit.state.savedItemId!))!.parentId, organizer.id);
    });

    test('si el contenedor ya no existe, no muestra ruta y el error llega al guardar', () async {
      final ItemFormCubit cubit = ItemFormCubit.create(
        ids: useCases.ids, createItem: useCases.createItem,
        parentId: 'missing',
        watchItemTree: useCases.watchItemTree,
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.parentPath, isEmpty);

      await cubit.submit(name: 'Cajón', description: '');

      expect((cubit.state.error! as ItemFormGeneralError).error, isA<ItemNotFoundException>());
    });
  });

  group('MoveItemCubit', () {
    late HouseholdItem furniture;
    late HouseholdItem organizer;
    late HouseholdItem drawer;
    late HouseholdItem scissors;

    // Mueble › Organizador › Cajón, Tijeras (contenedor vacío) y Lámpara, que
    // no es contenedor y por eso nunca es un destino.
    setUp(() async {
      furniture = await useCases.createItem(name: 'Mueble');
      organizer = await useCases.createItem(name: 'Organizador', parentId: furniture.id);
      drawer = await useCases.createItem(name: 'Cajón', parentId: organizer.id);
      scissors = await useCases.createItem(name: 'Tijeras', isContainer: true);
      await useCases.createItem(name: 'Lámpara');
    });

    MoveItemCubit build(String id) => MoveItemCubit(
          id,
          watchItemTree: useCases.watchItemTree,
          moveItem: useCases.moveItem,
          containmentPolicy: useCases.policy,
        );

    test('excluye el objeto y su contenido, y marca el contenedor actual', () async {
      final MoveItemCubit cubit = build(organizer.id);
      addTearDown(cubit.close);
      expect(cubit.state.status, MoveItemStatus.loading);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, MoveItemStatus.ready);
      expect(cubit.state.item, organizer);
      expect(cubit.state.candidates, <MoveCandidate>[
        MoveCandidate(item: furniture, path: const <HouseholdItem>[], block: MoveBlock.current),
        MoveCandidate(item: scissors, path: const <HouseholdItem>[]),
      ]);

      cubit.search(' TIJ ');
      expect(cubit.state.visible.map((MoveCandidate c) => c.item), <HouseholdItem>[scissors]);
    });

    test('bloquea los destinos que superarían el máximo de niveles', () async {
      final MoveItemCubit cubit = MoveItemCubit(
        furniture.id,
        watchItemTree: useCases.watchItemTree,
        moveItem: useCases.moveItem,
        containmentPolicy: const ContainmentPolicy(maxDepth: 3),
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      // El mueble ocupa 3 niveles: solo cabe sin contenedor.
      expect(
        cubit.state.candidates.single,
        MoveCandidate(item: scissors, path: const <HouseholdItem>[], block: MoveBlock.tooDeep),
      );
      expect(cubit.maxDepth, 3);
    });

    test('mueve el objeto al contenedor elegido', () async {
      final MoveItemCubit cubit = build(drawer.id);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      await cubit.moveTo(scissors);

      expect(cubit.state.status, MoveItemStatus.moved);
      expect(cubit.state.destination, scissors);
      expect((await useCases.repository.getById(drawer.id))!.parentId, scissors.id);

      await cubit.moveTo(furniture); // Ya terminó: se ignora.
      expect((await useCases.repository.getById(drawer.id))!.parentId, scissors.id);
    });

    test('muestra el error si el destino dejó de ser válido', () async {
      final MoveItemCubit cubit = build(furniture.id);
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      await cubit.moveTo(drawer); // Está dentro del mueble.

      expect(cubit.state.status, MoveItemStatus.ready);
      expect(cubit.state.error, isA<ItemContainmentCycleException>());
    });

    test('informa missing si el objeto no existe', () async {
      final MoveItemCubit cubit = build('missing');
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.status, MoveItemStatus.missing);
    });
  });

  group('AssociateCubit', () {
    AssociateCubit build() => AssociateCubit(
          identifier: (rawValue: 'NFC-BED', type: IdentifierType.nfc),
          searchItems: SearchItems(useCases.repository),
          bindIdentifier: useCases.bindIdentifier,
        );

    test('AC-05: asocia el identificador al objeto elegido', () async {
      final HouseholdItem bed =
          await useCases.createItem(name: 'Cama', identifiers: <IdentifierInput>[(rawValue: 'QR-BED', type: IdentifierType.qr)]);
      await useCases.createItem(name: 'Mesa');
      final AssociateCubit cubit = build();
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.results, hasLength(2));

      await cubit.search('cam');
      expect(cubit.state.results.single, bed);

      await cubit.bind(bed);

      expect(cubit.state.status, AssociateStatus.bound);
      expect(cubit.state.boundItem, bed);
      expect(await useCases.findItemByIdentifier(rawValue: 'NFC-BED', type: IdentifierType.nfc), bed);
      expect(await useCases.findItemByIdentifier(rawValue: 'QR-BED', type: IdentifierType.qr), bed);
    });

    test('rechaza un identificador ya asociado', () async {
      final HouseholdItem other =
          await useCases.createItem(name: 'Otro', identifiers: <IdentifierInput>[(rawValue: 'NFC-BED', type: IdentifierType.nfc)]);
      final HouseholdItem bed = await useCases.createItem(name: 'Cama');
      final AssociateCubit cubit = build();
      addTearDown(cubit.close);

      await cubit.bind(bed);

      expect(cubit.state.status, AssociateStatus.ready);
      expect(
        cubit.state.error,
        isA<IdentifierAlreadyBoundException>()
            .having((IdentifierAlreadyBoundException e) => e.boundItemId, 'boundItemId', other.id),
      );
    });
  });

  group('AddEventCubit', () {
    blocTest<AddEventCubit, AddEventState>(
      'guarda la nota',
      setUp: () async => useCases.createItem(name: 'Caja'),
      build: () => AddEventCubit('id-1', addItemEvent: AddItemEvent(useCases.repository, useCases.ids, useCases.clock)),
      act: (AddEventCubit cubit) => cubit.submit(title: 'Mudanza', description: 'Al altillo'),
      expect: () => <AddEventState>[
        const AddEventState(status: AddEventStatus.submitting),
        const AddEventState(status: AddEventStatus.saved),
      ],
    );

    blocTest<AddEventCubit, AddEventState>(
      'sin título vuelve a edición con el error',
      build: () => AddEventCubit('id-1', addItemEvent: AddItemEvent(useCases.repository, useCases.ids, useCases.clock)),
      act: (AddEventCubit cubit) => cubit.submit(title: '', description: ''),
      expect: () => <Object>[
        const AddEventState(status: AddEventStatus.submitting),
        isA<AddEventState>().having((AddEventState s) => s.error, 'error', isA<ItemValidationException>()),
      ],
    );
  });
}
