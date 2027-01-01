import 'dart:io';

import 'package:core_hardware/core_hardware.dart';
import 'package:core_sync/core_sync.dart';
import 'package:core_ui/core_ui.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_utility_app/bootstrap.dart';
import 'package:home_utility_app/mock/mock_app.dart';
import 'package:home_utility_app/mock/mock_cubit.dart';
import 'package:home_utility_app/mock/mock_defaults.dart';
import 'package:home_utility_app/mock/mock_world.dart';
import 'package:home_utility_app/spaces/space_defaults.dart';
import 'package:plugin_shopping_list/plugin_shopping_list.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<MockCubit> start(MockScenario scenario) =>
      MockCubit.start(scenario: scenario, systemLanguageCode: 'es');

  AppEnvironment appOf(MockCubit cubit) => cubit.state.app!.state.environment;

  Future<List<ChangeRecord>> recordsOf(MockCubit cubit) async =>
      (await cubit.world.dataOf(SpaceDefaults.legacyDatabaseName)).log.records;

  Future<List<String>> shoppingOf(MockCubit cubit) async => <String>[
    for (final ShoppingItem item in await appOf(
      cubit,
    ).locator.get<ShoppingListRepository>().getItems())
      item.name,
  ];

  test('dos arranques iguales dan exactamente lo mismo', () async {
    final MockCubit first = await start(MockScenario.sample);
    final List<ChangeRecord> records = await recordsOf(first);
    final DateTime now = first.state.now;
    await first.close();

    final MockCubit second = await start(MockScenario.sample);

    expect(records, isNotEmpty);
    expect(await recordsOf(second), records);
    expect(second.state.now, now);
    await second.close();
  });

  test('adelantar el reloj reabre la app y conserva los datos', () async {
    final MockCubit cubit = await start(MockScenario.sample);
    final AppEnvironment before = appOf(cubit);

    await cubit.advance(MockDefaults.week);

    expect(cubit.state.now, MockDefaults.startAt.add(MockDefaults.week));
    expect(appOf(cubit), isNot(same(before)));
    expect(await shoppingOf(cubit), <String>['Leche', 'Café']);
    await cubit.close();
  });

  test('empezar de nuevo tira los datos y vuelve a la hora inicial', () async {
    final MockCubit cubit = await start(MockScenario.sample);
    await cubit.advance(MockDefaults.day);

    await cubit.restart(MockScenario.empty);

    expect(cubit.state.now, MockDefaults.startAt);
    expect(await shoppingOf(cubit), isEmpty);
    await cubit.close();
  });

  test('lee códigos solo en un escáner abierto, con su tipo', () async {
    final MockCubit cubit = await start(MockScenario.empty);
    expect(cubit.scan('123', ScanType.qr), isFalse);
    final CameraIdentifierScanner camera = appOf(
      cubit,
    ).locator.get<CameraIdentifierScanner>();
    await camera.startScanning();
    final Future<List<PhysicalScanResult>> results = camera.scanStream
        .take(2)
        .toList();

    expect(cubit.scan('123', ScanType.nfc), isFalse);
    expect(cubit.scan('123', ScanType.barcode), isTrue);
    await pumpEventQueue();
    expect(cubit.scan('456', ScanType.qr), isTrue);

    expect(
      <(String, ScanType)>[
        for (final PhysicalScanResult result in await results)
          (result.rawValue, result.type),
      ],
      <(String, ScanType)>[('123', ScanType.barcode), ('456', ScanType.qr)],
    );
    await camera.dispose();
    await cubit.close();
  });

  test('sin permiso ni NFC, la app lo ve así', () async {
    final MockCubit cubit = await start(MockScenario.empty);

    cubit
      ..setCameraGranted(granted: false)
      ..setNfcAvailable(available: false);

    final AppEnvironment app = appOf(cubit);
    expect(
      await app.locator.get<HardwarePermissions>().cameraStatus(),
      HardwarePermissionStatus.denied,
    );
    final NfcIdentifierScanner nfc = app.locator.get<NfcIdentifierScanner>();
    expect(await nfc.checkHardware(), HardwareStatus.unsupported);
    expect(cubit.state.cameraGranted, isFalse);
    expect(cubit.state.nfcAvailable, isFalse);
    await nfc.dispose();
    await cubit.close();
  });

  testWidgets('la barra abre los mandos y estos cambian la app', (
    WidgetTester tester,
  ) async {
    final MockCubit cubit = (await tester.runAsync(
      () => start(MockScenario.sample),
    ))!;
    await tester.pumpWidget(MockApp(cubit: cubit));
    await tester.pumpAndSettle();
    expect(find.textContaining(MockTexts.bar), findsOneWidget);

    await tester.tap(find.text(MockTexts.controls));
    await tester.pumpAndSettle();
    expect(find.text(MockTexts.nothingShared), findsOneWidget);

    await tester.tap(find.widgetWithText(AppButton, MockTexts.scanQr));
    await tester.pumpAndSettle();
    expect(find.text(MockTexts.scannerClosed), findsOneWidget);

    await tester.ensureVisible(find.text(MockTexts.cameraPermission));
    await tester.tap(find.text(MockTexts.cameraPermission));
    await tester.pumpAndSettle();
    expect(cubit.state.cameraGranted, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(cubit.close);
  });

  testWidgets('leer el código de ejemplo abre su objeto', (
    WidgetTester tester,
  ) async {
    final MockCubit cubit = (await tester.runAsync(
      () => start(MockScenario.sample),
    ))!;
    await tester.pumpWidget(MockApp(cubit: cubit));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Escanear'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(MockTexts.controls));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, MockTexts.scanQr));
    await tester.pumpAndSettle();

    expect(find.text('Taladro'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(cubit.close);
  });

  test('la app que se publica no importa nada del ambiente mock', () {
    final List<String> offenders = <String>[
      for (final File file in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') &&
            !file.path.startsWith('lib/mock/') &&
            file.path != 'lib/main_mock.dart' &&
            RegExp("import '[^']*mock").hasMatch(file.readAsStringSync()))
          file.path,
    ];

    expect(offenders, isEmpty);
  });

  tearDown(() => LocalizationCoordinator.instance.setLanguage('es'));
}
