import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/gallery.dart';
import 'helpers/inter_font.dart';

const String _label = 'Dirección del proyecto';
const double _largeScale = 2;

Widget _field({
  TextEditingController? controller,
  bool locked = false,
  VoidCallback? onPaste,
  double textScale = 1,
  String? errorText,
}) => host(
  SingleChildScrollView(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: AppTextField(
      label: _label,
      controller: controller,
      locked: locked,
      literal: true,
      minLines: 1,
      maxLines: null,
      errorText: errorText,
      labelAction: AppFieldAction(
        label: 'Pegar',
        semanticLabel: 'Pegar en $_label',
        icon: AppIcons.clipboardPaste,
        onPressed: onPaste ?? () {},
      ),
    ),
  ),
  textScale: textScale,
);

void main() {
  setUpAll(loadInterFont);

  group('AppTextField para datos que se copian', () {
    testWidgets('la acción de la etiqueta responde y dice a qué campo afecta', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      int pasted = 0;
      await tester.pumpWidget(_field(onPaste: () => pasted++));

      await tester.tap(find.text('Pegar'));

      expect(pasted, 1);
      expect(find.bySemanticsLabel('Pegar en $_label'), findsOneWidget);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
    });

    testWidgets('literal quita los espacios y los saltos de línea', (
      WidgetTester tester,
    ) async {
      final TextEditingController controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_field(controller: controller));

      await tester.enterText(find.byType(TextField), ' https://a\n.b c ');

      expect(controller.text, 'https://a.bc');
      final TextField field = tester.widget(find.byType(TextField));
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
    });

    testWidgets('crece hasta mostrar el valor entero', (
      WidgetTester tester,
    ) async {
      final TextEditingController controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_field(controller: controller));
      final double oneLine = tester.getSize(find.byType(TextField)).height;
      expect(oneLine, AppSizes.controlLarge);

      controller.text = 'https://${'proyecto' * 20}.example';
      await tester.pump();

      expect(
        tester.getSize(find.byType(TextField)).height,
        greaterThan(oneLine),
      );
      expect(tester.takeException(), isNull);
    });

    for (final double scale in <double>[1, _largeScale]) {
      testWidgets('bloqueado no se mueve, con el texto a $scale', (
        WidgetTester tester,
      ) async {
        final TextEditingController controller = TextEditingController(
          text: 'https://abcd.example',
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _field(controller: controller, textScale: scale),
        );
        final Rect before = tester.getRect(find.byType(TextField));
        final Rect textBefore = tester.getRect(find.byType(EditableText));

        await tester.pumpWidget(
          _field(controller: controller, textScale: scale, locked: true),
        );

        expect(tester.getRect(find.byType(TextField)), before);
        expect(tester.getRect(find.byType(EditableText)), textBefore);
        expect(find.byIcon(AppIcons.lock), findsOneWidget);
      });
    }

    testWidgets('bloqueado es de solo lectura, no desactivado, y no ofrece la '
        'acción', (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await tester.pumpWidget(_field(locked: true));

      expect(
        tester.getSemantics(find.byType(EditableText)),
        isSemantics(label: _label, isTextField: true, isReadOnly: true),
      );
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
      expect(find.bySemanticsLabel('Pegar en $_label'), findsNothing);
      semantics.dispose();
    });

    testWidgets('bloqueado sin acción muestra el candado', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(const AppTextField(label: 'Clave', locked: true)),
      );

      expect(find.byIcon(AppIcons.lock), findsOneWidget);
    });

    testWidgets('con el texto grande, la acción pasa debajo de la etiqueta', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_field(textScale: _largeScale));

      expect(
        tester.getTopLeft(find.text('Pegar')).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text(_label)).dy),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('AppNote', () {
    Widget note({double textScale = 1, VoidCallback? onAction}) => host(
      Align(
        alignment: Alignment.topCenter,
        child: AppNote(
          icon: AppIcons.triangleAlert,
          tone: AppNoteTone.warning,
          text: 'El servidor no acepta los datos guardados.',
          actionLabel: 'Revisar los datos',
          onAction: onAction ?? () {},
        ),
      ),
      textScale: textScale,
    );

    testWidgets('como aviso usa el color de aviso y su acción responde', (
      WidgetTester tester,
    ) async {
      int reviewed = 0;
      await tester.pumpWidget(note(onAction: () => reviewed++));

      await tester.tap(find.text('Revisar los datos'));

      expect(reviewed, 1);
      final AppThemeColors colors = AppThemeColors.of(
        tester.element(find.byType(AppNote)),
      );
      expect(
        tester.widget<Icon>(find.byIcon(AppIcons.triangleAlert)).color,
        colors.textWarning,
      );
      expect(
        tester.getTopLeft(find.byType(OutlinedButton)).dx,
        tester.getTopLeft(find.textContaining('El servidor')).dx,
      );
    });

    testWidgets('con el texto grande, la acción ocupa todo el ancho', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(note(textScale: _largeScale));

      expect(
        tester.getSize(find.byType(OutlinedButton)).width,
        tester.getSize(find.byType(AppNote)).width - AppSpacing.s300 * 2,
      );
    });
  });

  group('AppStepsCard', () {
    Widget card({double textScale = 1, VoidCallback? onSecondary}) => host(
      SingleChildScrollView(
        child: AppStepsCard(
          icon: AppIcons.monitor,
          title: 'Primero, en un ordenador',
          steps: const <String>['Crea el servidor.', 'Copia la clave.'],
          actionLabel: 'Enviarme la guía',
          onAction: () {},
          secondaryLabel: onSecondary == null ? null : 'Abrirla aquí',
          onSecondary: onSecondary,
        ),
      ),
      textScale: textScale,
    );

    testWidgets('lee cada paso con su número y el título como encabezado', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await tester.pumpWidget(card());

      expect(find.bySemanticsLabel('1\nCrea el servidor.'), findsOneWidget);
      expect(find.bySemanticsLabel('2\nCopia la clave.'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Primero, en un ordenador')),
        isSemantics(isHeader: true),
      );
      expect(find.byType(TextButton), findsNothing);
      semantics.dispose();
    });

    testWidgets('las acciones van en fila y, con el texto grande, apiladas', (
      WidgetTester tester,
    ) async {
      int opened = 0;
      await tester.pumpWidget(card(onSecondary: () => opened++));
      await tester.tap(find.text('Abrirla aquí'));
      expect(opened, 1);
      expect(
        tester.getCenter(find.byType(TextButton)).dy,
        tester.getCenter(find.text('Enviarme la guía')).dy,
      );

      await tester.pumpWidget(card(onSecondary: () {}, textScale: _largeScale));
      expect(
        tester.getTopLeft(find.byType(TextButton)).dy,
        greaterThan(tester.getBottomLeft(find.text('Enviarme la guía')).dy),
      );
      expect(tester.takeException(), isNull);
    });
  });

  for (final (AppButtonVariant variant, Color Function(AppThemeColors) fill)
      in <(AppButtonVariant, Color Function(AppThemeColors))>[
        (
          AppButtonVariant.primary,
          (AppThemeColors colors) => colors.actionPrimaryDefault,
        ),
        (
          AppButtonVariant.danger,
          (AppThemeColors colors) => colors.actionDangerDefault,
        ),
      ]) {
    testWidgets('AppButton ${variant.name} cargando conserva su color', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(
          AppButton(
            label: 'Comprobando…',
            variant: variant,
            isLoading: true,
            onPressed: () {},
          ),
        ),
      );

      final BuildContext context = tester.element(find.byType(AppButton));
      final Material material = tester.widget<Material>(
        find.descendant(
          of: find.byType(FilledButton),
          matching: find.byType(Material),
        ),
      );
      expect(material.color, fill(AppThemeColors.of(context)));
      expect(
        tester
            .widget<CircularProgressIndicator>(
              find.byType(CircularProgressIndicator),
            )
            .color,
        material.textStyle?.color,
      );
    });
  }

  testWidgets('AppSyncStatusCard anuncia los cambios de estado, no la hora', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    Future<void> show(AppSyncTone tone, String title) =>
        tester.pumpWidget(host(AppSyncStatusCard(tone: tone, title: title)));
    bool announces(String title) =>
        tester.getSemantics(find.text(title)).flagsCollection.isLiveRegion;

    await show(AppSyncTone.idle, 'Hoy, 18:10');
    expect(announces('Hoy, 18:10'), isFalse);

    await show(AppSyncTone.error, 'No se pudo sincronizar');
    expect(announces('No se pudo sincronizar'), isTrue);

    await show(AppSyncTone.idle, 'Hoy, 18:12');
    expect(announces('Hoy, 18:12'), isTrue);

    await show(AppSyncTone.idle, 'Hoy, 18:13');
    expect(announces('Hoy, 18:13'), isFalse);
    semantics.dispose();
  });
}
