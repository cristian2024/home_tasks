import 'package:core_hardware/core_hardware.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../spaces/space_switcher.dart';
import 'mock_world.dart';

/// La app simulada y cómo está el teléfono que la ejecuta.
class MockState extends Equatable {
  const MockState({
    required this.now,
    required this.cameraGranted,
    required this.nfcAvailable,
    this.app,
  });

  /// La app abierta, o `null` mientras se cierra y se vuelve a abrir.
  final SpaceSwitcher? app;
  final DateTime now;
  final bool cameraGranted;
  final bool nfcAvailable;

  @override
  List<Object?> get props => <Object?>[app, now, cameraGranted, nfcAvailable];
}

/// Los mandos del ambiente mock.
class MockCubit extends Cubit<MockState> {
  MockCubit._(this._world, this._systemLanguageCode, SpaceSwitcher app)
    : super(_stateOf(_world, app));

  /// Crea el mundo de [scenario] y abre la app en él.
  static Future<MockCubit> start({
    required MockScenario scenario,
    required String systemLanguageCode,
  }) async {
    final MockWorld world = await MockWorld.create(scenario);
    return MockCubit._(
      world,
      systemLanguageCode,
      await world.launch(systemLanguageCode: systemLanguageCode),
    );
  }

  final String _systemLanguageCode;
  MockWorld _world;

  MockWorld get world => _world;

  static MockState _stateOf(MockWorld world, SpaceSwitcher? app) => MockState(
    app: app,
    now: world.clock.nowUtc(),
    cameraGranted: world.hardware.cameraGranted,
    nfcAvailable: world.hardware.nfcAvailable,
  );

  /// Adelanta el reloj y reabre la app, como quien la cierra y vuelve más
  /// tarde. Los datos se conservan.
  Future<void> advance(Duration duration) => _reopen(() async {
    _world.clock.advance(duration);
    return _world;
  });

  /// Tira todo y empieza otra vez con los datos de [scenario].
  Future<void> restart(MockScenario scenario) =>
      _reopen(() => MockWorld.create(scenario));

  void setCameraGranted({required bool granted}) {
    _world.hardware.cameraGranted = granted;
    emit(_stateOf(_world, state.app));
  }

  /// Vale para el próximo escáner que se abra.
  void setNfcAvailable({required bool available}) {
    _world.hardware.nfcAvailable = available;
    emit(_stateOf(_world, state.app));
  }

  /// Lee un código en el escáner abierto. Devuelve `false` si no hay ninguno.
  bool scan(String value, ScanType type) => _world.hardware.scan(value, type);

  Future<void> _reopen(Future<MockWorld> Function() prepare) async {
    final SpaceSwitcher? app = state.app;
    if (app == null || app.state.switching) {
      return;
    }
    emit(_stateOf(_world, null));
    await app.state.environment.dispose();
    await app.close();
    _world = await prepare();
    emit(
      _stateOf(
        _world,
        await _world.launch(systemLanguageCode: _systemLanguageCode),
      ),
    );
  }

  @override
  Future<void> close() async {
    await state.app?.state.environment.dispose();
    await state.app?.close();
    return super.close();
  }
}
