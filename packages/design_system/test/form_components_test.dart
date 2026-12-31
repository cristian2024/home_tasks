import 'dart:ui' show Tristate;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/gallery.dart';

void main() {
  group('AppTextField', () {
    testWidgets('la unidad se ve con el campo vacío y se lee en la etiqueta', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(const AppTextField(label: 'Alto', suffixText: 'cm', semanticLabel: 'Alto, en centímetros')),
      );

      expect(find.text('Alto'), findsOneWidget);
      expect(find.text('cm').hitTestable(), findsOneWidget);
      expect(find.bySemanticsLabel('Alto, en centímetros'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('cm')), findsNothing);
      expect(tester.getSize(find.byType(TextField)).height, AppSizes.controlLarge);
      semantics.dispose();
    });

    testWidgets('focus() lleva el foco y deja a la vista un campo que no se ve', (WidgetTester tester) async {
      final GlobalKey<AppTextFieldState> field = GlobalKey<AppTextFieldState>();
      await tester.pumpWidget(
        host(
          SingleChildScrollView(
            child: Column(children: <Widget>[const SizedBox(height: 2000), AppTextField(key: field, label: 'Nombre')]),
          ),
        ),
      );
      expect(find.byType(TextField).hitTestable(), findsNothing);

      field.currentState!.focus();
      await tester.pumpAndSettle();

      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      expect(tester.testTextInput.isVisible, isTrue);
    });
  });

  group('AppChoiceSelector', () {
    testWidgets('lee completa una opción abreviada, y sin elegida no marca ninguna', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final List<String?> chosen = <String?>[];
      await tester.pumpWidget(
        host(
          AppChoiceSelector<String?>(
            label: 'Tamaño',
            options: const <AppChoice<String?>>[
              AppChoice<String?>(value: 's', label: 'P', semanticLabel: 'Pequeño'),
              AppChoice<String?>(value: 'm', label: 'M', semanticLabel: 'Mediano'),
            ],
            selected: null,
            onChanged: chosen.add,
          ),
        ),
      );

      expect(tester.getSemantics(find.text('P')).label, 'Pequeño');
      expect(tester.getSemantics(find.text('P')).flagsCollection.isSelected, Tristate.isFalse);
      await tester.tap(find.text('M'));
      expect(chosen, <String?>['m']);
      semantics.dispose();
    });
  });

  group('showAppActionSheet', () {
    Future<void> open(WidgetTester tester, {ThemeData? theme}) async {
      await tester.pumpWidget(
        host(
          Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => showAppActionSheet<String>(
                context,
                label: 'Añadir dato',
                showLabel: true,
                actions: const <AppSheetAction<String>>[
                  AppSheetAction<String>(value: 'capacity', label: 'Capacidad', icon: AppIcons.beaker, subtitle: 'En litros'),
                  AppSheetAction<String>(value: 'scan', label: 'Escanear', icon: AppIcons.scanLine, opensScreen: true),
                ],
              ),
              child: const Text('abrir'),
            ),
          ),
          theme: theme,
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('cada acción se anuncia como un botón, con su ayuda', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await open(tester);

      expect(
        tester.getSemantics(find.text('Capacidad')),
        isSemantics(label: 'Capacidad\nEn litros', isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });

    testWidgets('con título, ayuda y flecha; el foco va a la primera acción', (WidgetTester tester) async {
      await open(tester);

      expect(find.text('Añadir dato'), findsOneWidget);
      expect(find.byIcon(AppIcons.chevronRight), findsOneWidget);
      expect(Focus.of(tester.element(find.text('Capacidad'))).hasPrimaryFocus, isTrue);
    });

    for (final (String name, ThemeData theme) in <(String, ThemeData)>[
      ('claro', AppTheme.light),
      ('oscuro', AppTheme.dark),
    ]) {
      testWidgets('tema $name: cumple las guías y cada acción se lee con su ayuda', (WidgetTester tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        await open(tester, theme: theme);

        expect(find.bySemanticsLabel(RegExp(r'^Capacidad\nEn litros$')), findsOneWidget);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }
  });
}
