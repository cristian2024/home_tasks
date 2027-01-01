import 'package:core_ui/core_ui.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../spaces/space_root.dart';
import '../spaces/space_switcher.dart';
import 'mock_cubit.dart';
import 'mock_defaults.dart';
import 'mock_panel.dart';

/// La app real con una barra debajo que recuerda que es el ambiente mock y
/// abre sus mandos. La barra no tapa nada de la app.
class MockApp extends StatelessWidget {
  const MockApp({super.key, required this.cubit});

  final MockCubit cubit;

  @override
  Widget build(BuildContext context) => BlocProvider<MockCubit>.value(
    value: cubit,
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      debugShowCheckedModeBanner: false,
      supportedLocales: LocalizationCoordinator.supportedLocales,
      localizationsDelegates: LocalizationCoordinator.localizationsDelegates,
      home: Scaffold(
        body: Column(
          children: <Widget>[
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: const _SimulatedApp(),
              ),
            ),
            const _MockBar(),
          ],
        ),
      ),
    ),
  );
}

class _SimulatedApp extends StatelessWidget {
  const _SimulatedApp();

  @override
  Widget build(BuildContext context) {
    final SpaceSwitcher? app = context.select(
      (MockCubit cubit) => cubit.state.app,
    );
    return app == null
        ? const Center(child: Text(MockTexts.restarting))
        : SpaceRoot(key: ObjectKey(app), switcher: app);
  }
}

class _MockBar extends StatelessWidget {
  const _MockBar();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final DateTime now = context.select((MockCubit cubit) => cubit.state.now);
    return Material(
      color: colors.tertiaryContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${MockTexts.bar} · ${formatMockTime(context, now)}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onTertiaryContainer,
                  ),
                ),
              ),
              AppButton(
                label: MockTexts.controls,
                icon: AppIcons.slidersVertical,
                variant: AppButtonVariant.text,
                onPressed: () => showMockPanel(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
