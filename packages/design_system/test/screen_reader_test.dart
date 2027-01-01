import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/gallery.dart';

void main() {
  testWidgets('AppChoiceSelector dice su nombre una sola vez', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        AppChoiceSelector<String>(
          label: 'Tema',
          options: const <AppChoice<String>>[
            AppChoice<String>(value: 'light', label: 'Claro'),
            AppChoice<String>(value: 'dark', label: 'Oscuro'),
          ],
          selected: 'light',
          onChanged: (String _) {},
        ),
      ),
    );

    expect(find.text('Tema'), findsOneWidget);
    expect(find.bySemanticsLabel('Tema'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('la hoja con título a la vista lo dice una sola vez', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        Builder(
          builder: (BuildContext context) => TextButton(
            onPressed: () => showAppActionSheet<int>(
              context,
              label: 'Añadir dato',
              showLabel: true,
              actions: const <AppSheetAction<int>>[
                AppSheetAction<int>(
                  value: 1,
                  label: 'Color',
                  icon: AppIcons.palette,
                ),
              ],
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Añadir dato'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Añadir dato')),
      isSemantics(label: 'Añadir dato', isHeader: true, namesRoute: true),
    );
    semantics.dispose();
  });

  testWidgets('AppCheckTile sin semanticLabel se anuncia como botón', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        AppCheckTile(
          title: 'Pagar el gas',
          value: false,
          checkboxLabel: 'Marcar como hecha',
          onChanged: (bool _) {},
          onTap: () {},
        ),
      ),
    );

    expect(
      tester.getSemantics(find.text('Pagar el gas')),
      isSemantics(label: 'Pagar el gas', isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.byType(Checkbox)),
      isSemantics(
        label: 'Marcar como hecha',
        hasCheckedState: true,
        isButton: false,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('la opción aplicada de AppConflictCard es un botón', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        AppConflictCard<int>(
          title: 'Contenedor borrado',
          message: 'Se borró la caja.',
          options: const <AppConflictOption<int>>[
            AppConflictOption<int>(value: 1, label: 'Conservar'),
          ],
          applied: 1,
          appliedLabel: 'Aplicada ahora',
          onSelected: (int _) {},
        ),
      ),
    );

    expect(
      tester.getSemantics(find.text('Conservar')),
      isSemantics(
        label: 'Conservar\nAplicada ahora',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('el número de AppCodeView se lee como texto', (
    WidgetTester tester,
  ) async {
    const String number = '2 034819 273650';
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      host(const AppCodeView(caption: number, child: SizedBox(height: 40))),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel(number)),
      isSemantics(label: number, isTextField: false),
    );
    semantics.dispose();
  });
}
