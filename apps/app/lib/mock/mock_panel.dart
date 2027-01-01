import 'package:core_hardware/core_hardware.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'mock_cubit.dart';
import 'mock_defaults.dart';
import 'mock_world.dart';

/// [time] en la hora local, p. ej. «vie, 6 nov 9:00».
String formatMockTime(BuildContext context, DateTime time) {
  final MaterialLocalizations texts = MaterialLocalizations.of(context);
  final DateTime local = time.toLocal();
  final String hour = texts.formatTimeOfDay(TimeOfDay.fromDateTime(local));
  return '${texts.formatMediumDate(local)} $hour';
}

/// Abre los mandos del ambiente mock.
Future<void> showMockPanel(BuildContext context) {
  final MockCubit cubit = context.read<MockCubit>();
  return showAppBottomSheet<void>(
    context,
    builder: (_) =>
        BlocProvider<MockCubit>.value(value: cubit, child: const _MockPanel()),
  );
}

class _MockPanel extends StatelessWidget {
  const _MockPanel();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.md,
    children: <Widget>[
      _ClockControls(),
      _ScanControls(),
      _HardwareControls(),
      _SharedContent(),
      _RestartControls(),
    ],
  );
}

/// Un grupo de mandos con su título.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.sm,
    children: <Widget>[
      Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.titleSmall),
      ),
      child,
    ],
  );
}

class _ClockControls extends StatelessWidget {
  const _ClockControls();

  static const Map<String, Duration> _steps = <String, Duration>{
    MockTexts.addHour: MockDefaults.hour,
    MockTexts.addDay: MockDefaults.day,
    MockTexts.addWeek: MockDefaults.week,
  };

  @override
  Widget build(BuildContext context) {
    final MockCubit cubit = context.read<MockCubit>();
    final DateTime now = context.select((MockCubit cubit) => cubit.state.now);
    return _Section(
      title: '${MockTexts.clock}: ${formatMockTime(context, now)}',
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: <Widget>[
          for (final MapEntry<String, Duration> step in _steps.entries)
            AppButton(
              label: step.key,
              variant: AppButtonVariant.outline,
              onPressed: () => cubit.advance(step.value),
            ),
        ],
      ),
    );
  }
}

class _ScanControls extends StatefulWidget {
  const _ScanControls();

  @override
  State<_ScanControls> createState() => _ScanControlsState();
}

class _ScanControlsState extends State<_ScanControls> {
  static const Map<String, ScanType> _types = <String, ScanType>{
    MockTexts.scanQr: ScanType.qr,
    MockTexts.scanBarcode: ScanType.barcode,
    MockTexts.scanNfc: ScanType.nfc,
  };

  final TextEditingController _value = TextEditingController(
    text: MockDefaults.sampleCode,
  );
  String? _error;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _scan(ScanType type) {
    if (context.read<MockCubit>().scan(_value.text, type)) {
      Navigator.of(context).pop();
    } else {
      setState(() => _error = MockTexts.scannerClosed);
    }
  }

  @override
  Widget build(BuildContext context) => _Section(
    title: MockTexts.scan,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: <Widget>[
        AppTextField(
          label: MockTexts.scanValue,
          controller: _value,
          helperText: MockTexts.scanHelp,
          errorText: _error,
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            for (final MapEntry<String, ScanType> type in _types.entries)
              AppButton(
                label: type.key,
                variant: AppButtonVariant.outline,
                onPressed: () => _scan(type.value),
              ),
          ],
        ),
      ],
    ),
  );
}

class _HardwareControls extends StatelessWidget {
  const _HardwareControls();

  @override
  Widget build(BuildContext context) {
    final MockCubit cubit = context.read<MockCubit>();
    final MockState state = context.watch<MockCubit>().state;
    return _Section(
      title: MockTexts.hardware,
      child: Column(
        children: <Widget>[
          AppSwitchTile(
            title: MockTexts.cameraPermission,
            value: state.cameraGranted,
            onChanged: (bool granted) =>
                cubit.setCameraGranted(granted: granted),
          ),
          AppSwitchTile(
            title: MockTexts.nfcAvailable,
            value: state.nfcAvailable,
            onChanged: (bool available) =>
                cubit.setNfcAvailable(available: available),
          ),
        ],
      ),
    );
  }
}

/// Lo último que la app quiso compartir, que aquí no sale a ningún sitio.
class _SharedContent extends StatelessWidget {
  const _SharedContent();

  @override
  Widget build(BuildContext context) {
    final List<String> shared = context
        .watch<MockCubit>()
        .world
        .sharedDescriptions;
    return _Section(
      title: MockTexts.shared,
      child: Text(shared.isEmpty ? MockTexts.nothingShared : shared.join('\n')),
    );
  }
}

class _RestartControls extends StatelessWidget {
  const _RestartControls();

  static const Map<String, MockScenario> _scenarios = <String, MockScenario>{
    MockTexts.restartEmpty: MockScenario.empty,
    MockTexts.restartSample: MockScenario.sample,
  };

  @override
  Widget build(BuildContext context) {
    final MockCubit cubit = context.read<MockCubit>();
    return _Section(
      title: MockTexts.restart,
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: <Widget>[
          for (final MapEntry<String, MockScenario> scenario
              in _scenarios.entries)
            AppButton(
              label: scenario.key,
              variant: AppButtonVariant.outline,
              onPressed: () {
                Navigator.of(context).pop();
                cubit.restart(scenario.value);
              },
            ),
        ],
      ),
    );
  }
}
