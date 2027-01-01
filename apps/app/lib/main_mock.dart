import 'dart:ui';

import 'package:core_ui/core_ui.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';

import 'i18n/strings.g.dart';
import 'mock/mock_app.dart';
import 'mock/mock_cubit.dart';
import 'mock/mock_world.dart';

/// La app en el ambiente mock: `flutter run -t lib/main_mock.dart`. Empieza
/// con los datos de ejemplo; `--dart-define=MOCK_SCENARIO=empty`, sin ellos.
///
/// `main.dart` no importa nada de `mock/`: no va en la app que se publica.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerDesignSystemLicenses();
  final String languageCode = LocalizationCoordinator.resolveLanguage(
    PlatformDispatcher.instance.locales,
  );
  LocaleSettings.setLocaleRawSync(languageCode);
  const String scenarioName = String.fromEnvironment('MOCK_SCENARIO');
  final MockCubit cubit = await MockCubit.start(
    scenario: scenarioName == MockScenario.empty.name
        ? MockScenario.empty
        : MockScenario.sample,
    systemLanguageCode: languageCode,
  );
  runApp(MockApp(cubit: cubit));
}
