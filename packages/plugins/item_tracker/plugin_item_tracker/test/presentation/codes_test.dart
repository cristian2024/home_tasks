import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:barcode_display/barcode_display.dart';
import 'package:core_share/core_share.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_item_tracker/plugin_item_tracker.dart';
import 'package:plugin_item_tracker/src/presentation/code/item_code.dart';
import 'package:plugin_item_tracker/src/presentation/code/item_code_image.dart';
import 'package:qr_display/qr_display.dart';

import '../helpers/presentation_fixtures.dart';

/// Generar un código para un objeto, verlo en grande y compartirlo.
void main() {
  late PluginHarness harness;

  setUp(() => harness = PluginHarness());
  tearDown(() => harness.dispose());

  /// El número que se ve bajo los códigos.
  String shownNumber(WidgetTester tester) => tester.widget<AppCodeView>(find.byType(AppCodeView).first).caption;

  Iterable<String> announcements(WidgetTester tester) =>
      tester.takeAnnouncements().map((CapturedAccessibilityAnnouncement announcement) => announcement.message);

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.pumpAndSettle(); // enterText deja un desplazamiento pendiente.
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> openGenerate(WidgetTester tester, HouseholdItem item) async {
    await harness.pump(tester, initialLocation: ItemTrackerRoutes.detail(item.id));
    await tapText(tester, 'Añadir identificador');
    await tapText(tester, 'Generar un código');
  }

  Future<List<PhysicalIdentifier>> identifiersOf(String itemId) async =>
      (await harness.repository.watchIdentifiers(itemId).first).toList();

  group('ItemCode', () {
    test('dibuja cualquier QR y los EAN-13 y UPC-A; el resto, no', () {
      ItemCode? of(String value, IdentifierType type) => ItemCode.of(rawValue: value, type: type);

      expect(of('https://ejemplo.com', IdentifierType.qr)?.caption, 'https://ejemplo.com');
      expect(of('x' * ItemValidator.maxIdentifierLength, IdentifierType.qr), isNotNull);
      expect(of('ñ' * ItemValidator.maxIdentifierLength, IdentifierType.qr), isNull);
      expect(of('2034819273650', IdentifierType.barcode)?.caption, '2 034819 273650');
      expect(of('049000000443', IdentifierType.barcode)?.ean13?.digits, '0049000000443');
      expect(of('ABC-1', IdentifierType.barcode), isNull);
      expect(of('2034819273650', IdentifierType.nfc), isNull);
    });

    testWidgets('la imagen mide 840 px de ancho, es opaca y crece con cada código', (WidgetTester tester) async {
      final List<ItemCode> codes = <ItemCode>[
        ItemCode.of(rawValue: '2034819273650', type: IdentifierType.qr)!,
        ItemCode.of(rawValue: '2034819273650', type: IdentifierType.barcode)!,
      ];
      await tester.runAsync(() async {
        Future<ui.Image> render(List<ItemCode> codes) async {
          final Uint8List png = await itemCodeImage(codes, captionStyle: const TextStyle(fontSize: 18));
          return (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
        }

        final ui.Image one = await render(codes.take(1).toList());
        final ui.Image both = await render(codes);
        expect((one.width, both.width), (840, 840));
        expect(both.height, greaterThan(one.height));
        final ByteData pixels = (await both.toByteData())!;
        expect(pixels.getUint32(0), 0xFFFFFFFF);
      });
    });
  });

  testWidgets('«Los dos» guarda dos identificadores con el mismo número y los muestra', (WidgetTester tester) async {
    final HouseholdItem item = await harness.createItem('Pilas AA');
    await openGenerate(tester, item);

    expect(find.text('Para «Pilas AA»'), findsOneWidget);
    expect(find.byType(AppQrCode), findsOneWidget);
    expect(find.byType(AppBarcode), findsNothing);
    final String first = shownNumber(tester);
    await tapText(tester, 'Otro número');
    final String number = shownNumber(tester);
    expect(number, isNot(first));
    expect(announcements(tester), contains('Número nuevo: $number'));

    await tapText(tester, 'Los dos');
    expect(find.byType(AppCodeView), findsNWidgets(2));
    expect(shownNumber(tester), number);
    await tapText(tester, 'Guardar');

    expect(find.widgetWithText(AppBar, 'Código guardado'), findsOneWidget);
    expect(announcements(tester), contains('Código guardado'));
    expect(find.text('Pilas AA · QR y código de barras'), findsOneWidget);
    final String digits = number.replaceAll(' ', '');
    expect(
      (await identifiersOf(item.id)).map((PhysicalIdentifier identifier) => (identifier.rawValue, identifier.type)),
      unorderedEquals(<(String, IdentifierType)>[(digits, IdentifierType.qr), (digits, IdentifierType.barcode)]),
    );

    await tapText(tester, 'Listo');
    expect(find.widgetWithText(AppBar, 'Pilas AA'), findsOneWidget);
    expect(find.text(number), findsNWidgets(2));
  });

  testWidgets('si el número se ocupa antes de guardar, avisa y no asocia ninguno', (WidgetTester tester) async {
    final HouseholdItem item = await harness.createItem('Pilas AA');
    await openGenerate(tester, item);
    await tapText(tester, 'Los dos');
    final HouseholdItem other = await harness.createItem('Mesa');
    await harness.locator.get<ItemTrackerDependencies>().bindIdentifier(
          other.id,
          rawValue: shownNumber(tester).replaceAll(' ', ''),
          type: IdentifierType.barcode,
        );

    await tapText(tester, 'Guardar');

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Generar código'), findsOneWidget);
    expect(await identifiersOf(item.id), isEmpty);
  });

  testWidgets('«Ver en grande» abre el código y comparte su imagen', (WidgetTester tester) async {
    final HouseholdItem item = await harness.createItem('Caja A', qr: '2034819273650', nfc: '04:A2:19');
    await harness.pump(tester, initialLocation: ItemTrackerRoutes.detail(item.id));

    // NFC no se puede dibujar.
    expect(find.byIcon(AppIcons.maximize2), findsOneWidget);
    await tester.tap(find.byTooltip('Ver en grande: QR 2 034819 273650'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Código QR'), findsOneWidget);
    expect(find.text('Caja A'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Compartir imagen'));
      for (int attempt = 0; attempt < 100 && harness.share.sharedFiles.isEmpty; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    final ShareFile file = harness.share.sharedFiles.single;
    expect((file.fileName, file.mimeType), ('codigo.png', 'image/png'));

    await tapText(tester, 'Listo');
    expect(find.widgetWithText(AppBar, 'Caja A'), findsOneWidget);
  });

  testWidgets('un número escrito como se lee en la etiqueta encuentra su objeto', (WidgetTester tester) async {
    await harness.createItem('Caja A', qr: '2034819273650');
    await harness.pump(tester, initialLocation: ItemTrackerRoutes.scan);
    await tapText(tester, 'Código');
    await tester.enterText(find.widgetWithText(AppTextField, 'Código'), ' 2 034819 273650 ');
    await tapText(tester, 'Buscar');

    expect(find.widgetWithText(AppBar, 'Caja A'), findsOneWidget);
    expect(find.text('QR asociado: 2 034819 273650'), findsOneWidget);
  });

  testWidgets('sin ShareService no ofrece compartir', (WidgetTester tester) async {
    harness = PluginHarness(canShare: false);
    final HouseholdItem item = await harness.createItem('Caja A');
    await harness.pump(
      tester,
      initialLocation: ItemTrackerRoutes.code(item.id, (rawValue: 'QR-1', type: IdentifierType.qr)),
    );

    expect(find.byType(AppQrCode), findsOneWidget);
    expect(find.text('Compartir imagen'), findsNothing);
    expect(find.text('Listo'), findsOneWidget);
  });

  testWidgets('una ruta con un código que no se puede dibujar lleva al detalle', (WidgetTester tester) async {
    final HouseholdItem item = await harness.createItem('Caja A');
    await harness.pump(
      tester,
      initialLocation: ItemTrackerRoutes.code(item.id, (rawValue: '04:A2', type: IdentifierType.nfc)),
    );

    expect(find.widgetWithText(AppBar, 'Caja A'), findsOneWidget);
  });

  testWidgets('al crear, los códigos generados y escaneados se asocian al guardar', (WidgetTester tester) async {
    await harness.createItem('Mesa', qr: 'QR-MESA');
    await harness.pump(tester);
    unawaited(harness.router.push(ItemTrackerRoutes.create));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(AppTextField, 'Nombre'), 'Caja nueva');

    await tapText(tester, 'Generar un código');
    expect(find.text('Para «Caja nueva»'), findsOneWidget);
    final String number = shownNumber(tester);
    await tapText(tester, 'Usar este código');
    expect(find.text(number), findsOneWidget);

    await tapText(tester, 'Escanear un código');
    harness.hardware.camera.emit('QR-MESA');
    await tester.pumpAndSettle();
    expect(find.text('Este identificador ya está asociado a «Mesa».'), findsOneWidget);
    harness.hardware.camera.emit('QR-LIBRE');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Nuevo objeto'), findsOneWidget);
    expect(find.text('QR-LIBRE'), findsOneWidget);
    // Nada se asocia hasta guardar.
    expect(await harness.repository.findIdentifier('QR-LIBRE', IdentifierType.qr), isNull);

    await tester.ensureVisible(find.byTooltip('Quitar QR $number'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quitar QR $number'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Guardar');

    final HouseholdItem created =
        (await harness.repository.getAll()).firstWhere((HouseholdItem item) => item.name == 'Caja nueva');
    expect((await identifiersOf(created.id)).map((PhysicalIdentifier identifier) => identifier.rawValue), <String>[
      'QR-LIBRE',
    ]);
  });

  testWidgets('las pantallas cumplen las guías, y al 200 % no desbordan', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final HouseholdItem item = await harness.createItem('Pilas AA');
    await openGenerate(tester, item);

    expect(find.bySemanticsLabel('Código QR, ${shownNumber(tester)}'), findsOneWidget);
    expect(find.bySemanticsLabel('Código de barras'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await tapText(tester, 'Guardar');
    expect(find.widgetWithText(AppBar, 'Código guardado'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
