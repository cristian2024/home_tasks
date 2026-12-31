import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../domain/use_cases/create_item.dart';
import '../../i18n/strings.g.dart';
import '../../item_tracker_dependencies.dart';
import '../common/announce.dart';
import '../common/item_tracker_l10n.dart';
import 'code_screen.dart';
import 'generate_code_cubit.dart';
import 'item_code.dart';
import 'item_code_view.dart';

/// Genera un código para un objeto que no tiene. Al guardarlo lo muestra en
/// grande para compartirlo.
///
/// Si el objeto aún se está creando, no guarda nada: hace `pop` con los
/// identificadores elegidos (`List<IdentifierInput>`).
class GenerateCodeScreen extends StatelessWidget {
  const GenerateCodeScreen({super.key, required this.itemName, required this.shareService});

  /// Vacío si aún no tiene nombre.
  final String itemName;
  final ShareServiceLookup shareService;

  void _onStateChanged(BuildContext context, GenerateCodeState previous, GenerateCodeState state) {
    final ItemTrackerTranslations$itemTracker$code$es strings = itemTrackerStrings.itemTracker.code;
    if (state.status == GenerateCodeStatus.saved) {
      announce(context, strings.saved);
    } else if (previous.number != null && previous.number != state.number) {
      announce(context, strings.newNumber(number: state.number!.grouped));
    }
    if (state.error case final Object error?) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$code$es strings = itemTrackerStrings.itemTracker.code;
    final GenerateCodeCubit cubit = context.read<GenerateCodeCubit>();
    GenerateCodeState previous = cubit.state;
    return BlocConsumer<GenerateCodeCubit, GenerateCodeState>(
      listener: (BuildContext context, GenerateCodeState state) {
        final GenerateCodeState before = previous;
        previous = state;
        _onStateChanged(context, before, state);
      },
      builder: (BuildContext context, GenerateCodeState state) {
        if (state.status == GenerateCodeStatus.saved) {
          return CodeScreen(
            title: strings.saved,
            subtitle: state.format == CodeFormat.both ? strings.savedBoth(name: itemName) : itemName,
            codes: state.codes,
            shareService: shareService,
          );
        }
        final bool hasNumber = state.number != null;
        final bool isSaving = state.status == GenerateCodeStatus.saving;
        final bool isNewItem = cubit.itemId == null;
        return Scaffold(
          appBar: AppTopBar(title: Text(strings.title)),
          body: _GenerateBody(itemName: itemName, state: state),
          bottomNavigationBar: AppFooterActions(
            children: <Widget>[
              AppButton(
                label: strings.another,
                icon: AppIcons.refreshCw,
                variant: AppButtonVariant.outline,
                expand: true,
                onPressed: hasNumber && !isSaving ? () => unawaited(cubit.draw()) : null,
              ),
              AppButton(
                label: isNewItem ? strings.use : itemTrackerStrings.itemTracker.form.save,
                expand: true,
                isLoading: isSaving,
                onPressed: switch ((hasNumber, isNewItem)) {
                  (false, _) => null,
                  (true, true) => () => context.pop<List<IdentifierInput>>(state.identifiers),
                  (true, false) => () => unawaited(cubit.save()),
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GenerateBody extends StatelessWidget {
  const _GenerateBody({required this.itemName, required this.state});

  final String itemName;
  final GenerateCodeState state;

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$code$es strings = itemTrackerStrings.itemTracker.code;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color textSecondary = AppThemeColors.of(context).textSecondary;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: <Widget>[
          if (itemName.isNotEmpty)
            Text(strings.forItem(name: itemName), style: textTheme.bodyMedium?.copyWith(color: textSecondary)),
          AppChoiceSelector<CodeFormat>(
            label: strings.format,
            padding: EdgeInsets.zero,
            options: <AppChoice<CodeFormat>>[
              AppChoice<CodeFormat>(value: CodeFormat.qr, label: strings.formatQr),
              AppChoice<CodeFormat>(
                value: CodeFormat.barcode,
                label: strings.formatBarcode,
                semanticLabel: strings.barcode,
              ),
              AppChoice<CodeFormat>(value: CodeFormat.both, label: strings.formatBoth),
            ],
            selected: state.format,
            onChanged: context.read<GenerateCodeCubit>().setFormat,
          ),
          for (final ItemCode code in state.codes) ItemCodeView(code: code),
          Text(
            strings.why,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: textSecondary),
          ),
        ],
      ),
    );
  }
}
