import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/gallery.dart';
import 'helpers/inter_font.dart';

/// Ampliación con la que se prueba: el 200 % que piden las WCAG.
const double _largeScale = 2;

/// Ancho de un teléfono normal.
const Size _phone = Size(AppLayout.frameMobile, 844);

void _usePhone(WidgetTester tester) {
  tester.view
    ..physicalSize = _phone
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Líneas que ocupa [word], que sin partirse es una.
int _linesOf(WidgetTester tester, String text, String word) {
  final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.text(text), matching: find.byType(RichText)),
  );
  final int start = text.indexOf(word);
  return paragraph
      .getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + word.length),
      )
      .map((TextBox box) => box.top.round())
      .toSet()
      .length;
}

void main() {
  setUpAll(loadInterFont);

  group('AppTextScale', () {
    for (final (double scale, bool large) in <(double, bool)>[
      (1, false),
      (1.2, false),
      (AppTextScale.largeThreshold, true),
      (_largeScale, true),
    ]) {
      testWidgets('con $scale, grande es $large', (WidgetTester tester) async {
        late BuildContext context;
        await tester.pumpWidget(
          host(
            Builder(
              builder: (BuildContext inner) {
                context = inner;
                return const SizedBox();
              },
            ),
            textScale: scale,
          ),
        );

        expect(AppTextScale.of(context), closeTo(scale, 0.001));
        expect(AppTextScale.isLarge(context), large);
      });
    }
  });

  group('AppModuleCard', () {
    Widget card(double textScale) => host(
      Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: AppModuleCard(
          icon: AppIcons.scanLine,
          title: 'Objetos',
          actions: <Widget>[
            AppButton(
              label: 'Escanear',
              icon: AppIcons.scanLine,
              onPressed: () {},
            ),
            AppButton(
              label: 'Ver objetos',
              icon: AppIcons.box,
              onPressed: () {},
            ),
          ],
        ),
      ),
      textScale: textScale,
    );

    testWidgets('pone las acciones en fila', (WidgetTester tester) async {
      _usePhone(tester);
      await tester.pumpWidget(card(1));

      expect(
        tester.getTopLeft(find.byType(AppButton).first).dy,
        tester.getTopLeft(find.byType(AppButton).last).dy,
      );
    });

    testWidgets('con el texto grande las apila y no parte las palabras', (
      WidgetTester tester,
    ) async {
      _usePhone(tester);
      await tester.pumpWidget(card(_largeScale));

      expect(
        tester.getBottomLeft(find.byType(AppButton).first).dy,
        lessThan(tester.getTopLeft(find.byType(AppButton).last).dy),
      );
      expect(_linesOf(tester, 'Escanear', 'Escanear'), 1);
    });
  });

  testWidgets('la grilla enseña entero el título con el texto grande', (
    WidgetTester tester,
  ) async {
    const String label = 'Seguimiento de Objetos';
    _usePhone(tester);
    await tester.pumpWidget(
      host(
        AppShortcutGrid(
          children: <Widget>[
            AppShortcutTile(
              icon: AppIcons.scanLine,
              label: label,
              onTap: () {},
            ),
          ],
        ),
        textScale: _largeScale,
      ),
    );

    final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(label), matching: find.byType(RichText)),
    );
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(_linesOf(tester, label, 'Seguimiento'), 1);
  });

  group('AppActionsTile', () {
    const String title = 'Reparaciones';
    Widget tile(double textScale) => host(
      Column(
        children: <Widget>[
          AppActionsTile(
            title: title,
            actions: <Widget>[
              for (final String tooltip in <String>[
                'Subir',
                'Bajar',
                'Renombrar',
                'Borrar',
              ])
                AppIconButton(
                  icon: AppIcons.pencil,
                  tooltip: tooltip,
                  onPressed: () {},
                ),
            ],
          ),
        ],
      ),
      textScale: textScale,
    );

    testWidgets('lleva las acciones al final de la fila', (
      WidgetTester tester,
    ) async {
      _usePhone(tester);
      await tester.pumpWidget(tile(1));

      expect(
        tester.getCenter(find.text(title)).dy,
        tester.getCenter(find.byTooltip('Subir')).dy,
      );
      expect(
        tester.getSize(find.byType(AppActionsTile)).height,
        AppActionsTile.minHeight,
      );
    });

    testWidgets('con el texto grande van debajo y el nombre no se parte', (
      WidgetTester tester,
    ) async {
      _usePhone(tester);
      await tester.pumpWidget(tile(_largeScale));

      expect(
        tester.getBottomLeft(find.text(title)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byTooltip('Subir')).dy),
      );
      expect(_linesOf(tester, title, title), 1);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('el ejemplo de un campo se ve entero con el texto grande', (
    WidgetTester tester,
  ) async {
    const String hint = 'Escribe el código tal como aparece';
    _usePhone(tester);
    await tester.pumpWidget(
      host(
        const AppTextField(label: 'Código', hint: hint),
        textScale: _largeScale,
      ),
    );

    final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(hint), matching: find.byType(RichText)),
    );
    expect(paragraph.didExceedMaxLines, isFalse);
  });
}
