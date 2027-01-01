import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_item_tracker/plugin_item_tracker.dart';

import '../helpers/presentation_fixtures.dart';

void main() {
  const String longName = 'Juego de destornilladores de precisión';
  late PluginHarness harness;

  setUp(() => harness = PluginHarness());
  tearDown(() => harness.dispose());

  testWidgets('con el texto grande el nombre se ve entero, fuera de la barra', (
    WidgetTester tester,
  ) async {
    final HouseholdItem item = await harness.createItem(longName);
    await harness.pump(
      tester,
      initialLocation: ItemTrackerRoutes.detail(item.id),
    );
    expect(find.text(longName), findsOneWidget);

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(ListView), matching: find.text(longName)),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(longName), findsOneWidget);
    semantics.dispose();
  });

  testWidgets(
    'el contenedor se lee como un botón, sin mezclarse con el título',
    (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final HouseholdItem garage = await harness.createItem('Garaje');
      final HouseholdItem box = await harness.createItem(
        'Caja',
        parentId: garage.id,
      );
      await harness.pump(
        tester,
        initialLocation: ItemTrackerRoutes.detail(box.id),
      );

      expect(
        tester.getSemantics(find.text('Garaje')),
        isSemantics(label: 'Garaje', isButton: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.text('Ubicación')),
        isSemantics(label: 'Ubicación', tooltip: '', isHeader: true),
      );
      semantics.dispose();
    },
  );
}
