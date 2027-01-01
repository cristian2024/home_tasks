import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_item_tracker/plugin_item_tracker.dart';

import '../helpers/presentation_fixtures.dart';
import '../helpers/property_actions.dart';

/// Propiedades de un objeto en sus pantallas: añadirlas, quitarlas y verlas.
void main() {
  late PluginHarness harness;

  setUp(() => harness = PluginHarness());
  tearDown(() => harness.dispose());

  Finder field(String label) => find.widgetWithText(AppTextField, label);

  Future<HouseholdItem> createItem(List<ItemProperty> properties) async {
    final HouseholdItem item = await harness.createItem('Caja A');
    return harness.locator.get<ItemTrackerDependencies>().updateItem(
      item.id,
      properties: ItemProperties(properties),
    );
  }

  /// Encima del inicio, para que al guardar haya adónde volver.
  Future<void> openForm(WidgetTester tester, String location) async {
    await harness.pump(tester);
    unawaited(harness.router.push(location));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'se añaden desde la hoja y se ven en el detalle en el formato del idioma',
    (WidgetTester tester) async {
      final HouseholdItem item = await harness.createItem('Caja A');
      await harness.pump(
        tester,
        initialLocation: ItemTrackerRoutes.detail(item.id),
      );
      expect(find.text('Propiedades'), findsNothing);
      await tester.tap(find.byTooltip('Editar objeto'));
      await tester.pumpAndSettle();
      expect(
        find.text('Tamaño, medidas, color… Añade solo lo que te sirva.'),
        findsOneWidget,
      );

      await addProperty(tester, 'Tamaño');
      expect(
        find.text('Tamaño, medidas, color… Añade solo lo que te sirva.'),
        findsNothing,
      );
      await tester.tap(find.text('P'));
      await addProperty(tester, 'Medidas');
      await tester.enterText(field('Alto'), '20');
      await tester.enterText(field('Ancho'), '30');
      await tester.enterText(field('Fondo'), '10,5');
      await addProperty(tester, 'Capacidad');
      await tester.enterText(field('Valor'), '1.5');
      await addProperty(tester, 'Fecha de compra');
      await tester.tap(find.byType(AppPickerField));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ayer'));
      await tester.pump();
      await tester.tap(find.text('Guardar').last);
      await tester.pumpAndSettle();

      // Las que ya tiene no se vuelven a ofrecer.
      await tester.ensureVisible(find.text('Añadir dato'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Añadir dato'));
      await tester.pumpAndSettle();
      final Finder sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.text('Tamaño')),
        findsNothing,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('Color')),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      for (final String text in <String>[
        'Pequeño',
        '20 × 30 × 10,5 cm',
        '1,5 L',
        '20 oct 2026',
      ]) {
        await tester.scrollUntilVisible(
          find.text(text),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(text), findsOneWidget);
      }
    },
  );

  testWidgets(
    'valores personalizados, medidas sueltas y metadatos de antes en el detalle',
    (WidgetTester tester) async {
      final HouseholdItem item = await createItem(<ItemProperty>[
        const DimensionsProperty(height: 20, depth: 10),
        const ColorNameProperty('Rojo'),
        const CustomProperty(id: 'a', name: 'Prestado', value: true),
        CustomProperty.legacy('peso_kg', 12.5),
        CustomProperty.legacy('fragil', false),
      ]);
      await harness.pump(
        tester,
        initialLocation: ItemTrackerRoutes.detail(item.id),
      );

      for (final (String name, String value) in <(String, String)>[
        ('Medidas', 'Alto 20 cm · Fondo 10 cm'),
        ('Color', 'Rojo'),
        ('Fragil', 'No'),
        ('Peso kg', '12,5'),
        ('Prestado', 'Sí'),
      ]) {
        await tester.scrollUntilVisible(
          find.text(name),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.descendant(
            of: find.widgetWithText(ListTile, name),
            matching: find.text(value),
          ),
          findsOneWidget,
        );
      }
      expect(find.text('peso_kg'), findsNothing);
    },
  );

  testWidgets('al añadir una, el foco no vuelve al campo en que se escribía', (
    WidgetTester tester,
  ) async {
    await openForm(tester, ItemTrackerRoutes.create);
    await tester.enterText(
      find.widgetWithText(AppTextField, 'Cantidad (opcional)'),
      '2',
    );
    expect(tester.testTextInput.hasAnyClients, isTrue);

    await addProperty(tester, 'Medidas');

    expect(tester.testTextInput.hasAnyClients, isFalse);
    expect(
      Focus.of(tester.element(find.text('Añadir dato'))).hasPrimaryFocus,
      isTrue,
    );
  });

  testWidgets(
    'al quitar una, el foco pasa a la siguiente y luego a «Añadir dato»',
    (WidgetTester tester) async {
      final HouseholdItem item = await createItem(const <ItemProperty>[
        SizeProperty(ItemSize.medium),
        CustomProperty(id: 'a', name: 'Garantía', value: 'Marzo'),
      ]);
      await openForm(tester, ItemTrackerRoutes.edit(item.id));
      bool hasFocus(Finder finder) =>
          Focus.of(tester.element(finder)).hasPrimaryFocus;

      await tester.ensureVisible(find.byTooltip('Quitar Tamaño'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quitar Tamaño'));
      await tester.pumpAndSettle();
      expect(
        tester.takeAnnouncements().map(
          (CapturedAccessibilityAnnouncement announcement) =>
              announcement.message,
        ),
        contains('Se quitó Tamaño.'),
      );
      expect(
        hasFocus(
          find.descendant(
            of: find.byTooltip('Quitar Garantía'),
            matching: find.byIcon(AppIcons.trash),
          ),
        ),
        isTrue,
      );

      await tester.ensureVisible(find.byTooltip('Quitar Garantía'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Quitar Garantía'));
      await tester.pumpAndSettle();
      expect(hasFocus(find.text('Añadir dato')), isTrue);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(
        (await harness.repository.getById(item.id))!.properties.isEmpty,
        isTrue,
      );
    },
  );

  testWidgets('cambiar una personalizada a Sí/no y a número', (
    WidgetTester tester,
  ) async {
    await openForm(tester, ItemTrackerRoutes.create);
    await tester.enterText(field('Nombre'), 'Caja');
    await addProperty(tester, 'Personalizada');
    await tester.enterText(field('Nombre').last, 'Pisos');
    await tester.enterText(field('Valor'), 'dos');
    await tester.ensureVisible(find.text('Número'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Número'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un número válido.'), findsOneWidget);

    await tester.ensureVisible(find.text('Sí/no'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sí/no'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppSwitchTile, 'Valor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(
      (await harness.repository.getAll()).single.properties.values.single.props
          .skip(1),
      <Object?>['Pisos', true],
    );
  });

  testWidgets(
    'las tarjetas cumplen las guías y sus abreviaturas se leen completas; al 200 % no desbordan',
    (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final HouseholdItem item = await createItem(const <ItemProperty>[
        SizeProperty(ItemSize.medium),
        DimensionsProperty(height: 20, width: 30, depth: 10),
      ]);
      await openForm(tester, ItemTrackerRoutes.edit(item.id));
      await tester.ensureVisible(field('Alto'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Mediano'), findsOneWidget);
      expect(find.bySemanticsLabel('Alto, en centímetros'), findsOneWidget);
      expect(find.text('cm'), findsNWidgets(3));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );
}
