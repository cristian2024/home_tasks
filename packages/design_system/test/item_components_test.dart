import 'dart:ui' show Tristate;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/gallery.dart';

Widget stepper(int value, {ValueChanged<int>? onChanged}) => Center(
      child: AppQuantityStepper(
        value: value,
        onChanged: onChanged,
        semanticLabel: 'Cantidad',
        decreaseTooltip: 'Quitar una',
        increaseTooltip: 'Añadir una',
        format: (int count) => '$count pilas',
        semanticFormat: (int count) => count == 0 ? '0 pilas, agotado' : '$count pilas',
      ),
    );

void main() {
  for (final (String name, ThemeData theme) in <(String, ThemeData)>[
    ('claro', AppTheme.light),
    ('oscuro', AppTheme.dark),
  ]) {
    testWidgets('tema $name: cumplen las guías de accesibilidad', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          Column(
            children: <Widget>[
              stepper(12, onChanged: (int _) {}),
              AppSwitchTile(title: 'Puede contener', subtitle: 'Cajas', value: false, onChanged: (bool _) {}),
              AppSwitchTile(title: 'Activado', value: true, onChanged: (bool _) {}),
              const AppCodeView(caption: '2 034819 273650', child: SizedBox(height: 93)),
            ],
          ),
          theme: theme,
        ),
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }

  group('AppQuantityStepper', () {
    testWidgets('los botones dan el valor siguiente y el anterior', (WidgetTester tester) async {
      final List<int> changes = <int>[];
      await tester.pumpWidget(host(stepper(12, onChanged: changes.add)));

      expect(find.text('12 pilas'), findsOneWidget);
      await tester.tap(find.byTooltip('Añadir una'));
      await tester.tap(find.byTooltip('Quitar una'));

      expect(changes, <int>[13, 11]);
    });

    testWidgets('en el mínimo no baja', (WidgetTester tester) async {
      final List<int> changes = <int>[];
      await tester.pumpWidget(host(stepper(0, onChanged: changes.add)));

      await tester.tap(find.byTooltip('Quitar una'));
      await tester.tap(find.byTooltip('Añadir una'));

      expect(changes, <int>[1]);
    });

    testWidgets('sin onChanged no responde', (WidgetTester tester) async {
      await tester.pumpWidget(host(stepper(3)));

      for (final IconButton button in tester.widgetList<IconButton>(find.byType(IconButton))) {
        expect(button.onPressed, isNull);
      }
    });

    testWidgets('el lector de pantalla lo ajusta', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final List<int> changes = <int>[];
      await tester.pumpWidget(host(stepper(1, onChanged: changes.add)));

      final SemanticsNode node = tester.getSemantics(find.bySemanticsLabel('Cantidad'));
      final SemanticsData data = node.getSemanticsData();
      expect(data.value, '1 pilas');
      expect(data.increasedValue, '2 pilas');
      expect(data.decreasedValue, '0 pilas, agotado');
      expect(data.flagsCollection.isLiveRegion, isTrue);
      tester.semantics.increase(find.semantics.byLabel('Cantidad'));
      tester.semantics.decrease(find.semantics.byLabel('Cantidad'));
      expect(changes, <int>[2, 0]);

      await tester.pumpWidget(host(stepper(0, onChanged: changes.add)));
      final SemanticsData empty = tester.getSemantics(find.bySemanticsLabel('Cantidad')).getSemanticsData();
      expect(empty.value, '0 pilas, agotado');
      expect(empty.hasAction(SemanticsAction.decrease), isFalse);
      expect(empty.hasAction(SemanticsAction.increase), isTrue);
      semantics.dispose();
    });

    testWidgets('sin formato muestra el número', (WidgetTester tester) async {
      await tester.pumpWidget(
        host(
          AppQuantityStepper(
            value: 4,
            onChanged: (int _) {},
            semanticLabel: 'Cantidad',
            decreaseTooltip: 'Quitar una',
            increaseTooltip: 'Añadir una',
          ),
        ),
      );

      expect(find.text('4'), findsOneWidget);
    });

    testWidgets('al 200 % los botones siguen en 48 y no desborda', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        host(
          Center(
            child: AppQuantityStepper(
              value: 120,
              onChanged: (int _) {},
              semanticLabel: 'Cantidad',
              decreaseTooltip: 'Quitar una',
              increaseTooltip: 'Añadir una',
              format: (int count) => '$count cajas de tornillos largos',
            ),
          ),
          textScale: 2,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(IconButton).first), const Size.square(AppSizes.minTouchTarget));
      expect(tester.getSize(find.byType(IconButton).last), const Size.square(AppSizes.minTouchTarget));
    });
  });

  group('AppSwitchTile', () {
    testWidgets('responde en toda la fila', (WidgetTester tester) async {
      final List<bool> changes = <bool>[];
      await tester.pumpWidget(
        host(AppSwitchTile(title: 'Puede contener', subtitle: 'Cajas', value: false, onChanged: changes.add)),
      );

      await tester.tap(find.text('Cajas'));
      await tester.tap(find.byType(Switch));

      expect(changes, <bool>[true, true]);
    });

    testWidgets('se lee como un solo interruptor', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(AppSwitchTile(title: 'Puede contener', subtitle: 'Cajas', value: true, onChanged: (bool _) {})),
      );

      final SemanticsData data = tester.getSemantics(find.bySemanticsLabel(RegExp('Puede contener'))).getSemanticsData();
      expect(data.label, 'Puede contener\nCajas');
      expect(data.flagsCollection.isToggled, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
    });

    testWidgets('sin onChanged no responde y conserva la ayuda legible', (WidgetTester tester) async {
      await tester.pumpWidget(
        host(const AppSwitchTile(title: 'Puede contener', subtitle: 'Cajas', value: false, onChanged: null)),
      );

      expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
      Color? colorOf(String text) => tester.renderObject<RenderParagraph>(find.text(text)).text.style?.color;
      expect(colorOf('Puede contener'), AppThemeColors.light.textDisabled);
      expect(colorOf('Cajas'), AppThemeColors.light.textSecondary);
    });

    testWidgets('con el teclado se marca y se cambia', (WidgetTester tester) async {
      final List<bool> changes = <bool>[];
      await tester.pumpWidget(host(AppSwitchTile(title: 'Puede contener', value: false, onChanged: changes.add)));

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(tester.widget<AppFocusRing>(find.byType(AppFocusRing)).focused, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(changes, <bool>[true]);
    });
  });

  group('AppCodeView', () {
    const Widget view = AppCodeView(
      caption: '2 034819 273650',
      child: SizedBox.square(key: Key('code'), dimension: AppCodeView.contentWidth),
    );

    for (final (String name, ThemeData theme) in <(String, ThemeData)>[
      ('claro', AppTheme.light),
      ('oscuro', AppTheme.dark),
    ]) {
      testWidgets('es oscuro sobre blanco en el tema $name', (WidgetTester tester) async {
        await tester.pumpWidget(host(view, theme: theme));

        final BoxDecoration decoration = tester
            .widget<DecoratedBox>(find.descendant(of: find.byType(AppCodeView), matching: find.byType(DecoratedBox)).first)
            .decoration as BoxDecoration;
        expect(decoration.color, AppColors.neutral0);
        expect(tester.widget<SelectableText>(find.byType(SelectableText)).style?.color, AppColors.neutral900);
      });
    }

    testWidgets('no cambia de ancho con el texto ampliado ni en una columna estirada', (WidgetTester tester) async {
      await tester.pumpWidget(
        host(
          const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: <Widget>[view]),
          textScale: 2,
        ),
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const Key('code'))), const Size.square(AppCodeView.contentWidth));
      expect(tester.getCenter(find.byKey(const Key('code'))).dx, tester.getCenter(find.byType(Scaffold)).dx);
    });
  });
}
