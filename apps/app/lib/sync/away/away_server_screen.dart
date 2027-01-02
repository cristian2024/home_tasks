import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:sync_supabase/sync_supabase.dart';

import '../../i18n/strings.g.dart';
import '../announce.dart';
import 'away_guide.dart';
import 'away_server_cubit.dart';

/// Datos del servidor para sincronizar fuera de casa: los pide, los comprueba
/// y los guarda. Si el hogar ya usa uno, permite cambiarlo o dejar de usarlo.
/// Al terminar vuelve atrás con un [AwayServerResult].
class AwayServerScreen extends StatelessWidget {
  const AwayServerScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppTopBar(title: Text(appStrings.app.sync.away.form.title)),
    body: BlocBuilder<AwayServerCubit, AwayServerState>(
      buildWhen: (AwayServerState previous, AwayServerState current) =>
          previous.phase == AwayServerPhase.loading,
      builder: (BuildContext context, AwayServerState state) =>
          state.phase == AwayServerPhase.loading
          ? const AppLoadingView()
          : _ServerForm(initialUrl: state.savedUrl, initialKey: state.savedKey),
    ),
  );
}

/// Ejemplos de los dos datos. Son iguales en todos los idiomas.
const String _urlHint = 'https://abcd.supabase.co';
const String _keyHint = 'sb_publishable_…';

class _ServerForm extends StatefulWidget {
  const _ServerForm({required this.initialUrl, required this.initialKey});

  final String initialUrl;
  final String initialKey;

  @override
  State<_ServerForm> createState() => _ServerFormState();
}

class _ServerFormState extends State<_ServerForm> {
  static final RegExp _whitespace = RegExp(r'\s');

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final GlobalKey<AppTextFieldState> _urlField = GlobalKey<AppTextFieldState>();
  final GlobalKey<AppTextFieldState> _keyField = GlobalKey<AppTextFieldState>();
  late final TextEditingController _url = TextEditingController(
    text: widget.initialUrl,
  );
  late final TextEditingController _key = TextEditingController(
    text: widget.initialKey,
  );

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  String? _validateUrl(String? value) {
    final String text = value ?? '';
    final AppTranslations$app$sync$away$error$es errorStrings =
        appStrings.app.sync.away.error;
    if (text.isEmpty) {
      return errorStrings.urlEmpty;
    }
    return SupabaseAddress.problemOfUrl(text) == null
        ? null
        : errorStrings.urlInvalid;
  }

  String? _validateKey(String? value) {
    final String text = value ?? '';
    final AppTranslations$app$sync$away$error$es errorStrings =
        appStrings.app.sync.away.error;
    if (text.isEmpty) {
      return errorStrings.keyEmpty;
    }
    return switch (SupabaseAddress.problemOfKey(text)) {
      null => null,
      SupabaseAddressProblem.secretKey => errorStrings.keySecret,
      SupabaseAddressProblem.invalidKey ||
      SupabaseAddressProblem.invalidUrl => errorStrings.keyInvalid,
    };
  }

  /// Sustituye el valor de [controller] por lo copiado. Anuncia el campo, no
  /// lo pegado.
  Future<void> _paste(
    BuildContext context,
    TextEditingController controller,
    String fieldName,
  ) async {
    final AwayServerCubit cubit = context.read<AwayServerCubit>();
    final AppTranslations$app$sync$away$form$es formStrings =
        appStrings.app.sync.away.form;
    final ClipboardData? copied = await Clipboard.getData(Clipboard.kTextPlain);
    if (!context.mounted) {
      return;
    }
    final String text = (copied?.text ?? '').replaceAll(_whitespace, '');
    if (text.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(formStrings.pasteEmpty)));
      return;
    }
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    cubit.edited();
    announce(context, formStrings.pasted(field: fieldName));
  }

  /// Comprueba los datos y lleva el foco al primero que no valga.
  Future<void> _submit(BuildContext context) async {
    if (!_form.currentState!.validate()) {
      final AppTextFieldState? first = <AppTextFieldState?>[
        _urlField.currentState,
        _keyField.currentState,
      ].nonNulls.where((AppTextFieldState field) => field.hasError).firstOrNull;
      first?.focus();
      return;
    }
    FocusScope.of(context).unfocus();
    announce(context, appStrings.app.sync.away.form.checking);
    await context.read<AwayServerCubit>().checkAndSave(
      url: _url.text,
      key: _key.text,
    );
  }

  Future<void> _remove(BuildContext context) async {
    final AwayServerCubit cubit = context.read<AwayServerCubit>();
    final AppTranslations$app$sync$away$stop$es stopStrings =
        appStrings.app.sync.away.stop;
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: stopStrings.title,
      message: stopStrings.message,
      confirmLabel: stopStrings.confirm,
      destructive: true,
    );
    if (confirmed) {
      await cubit.remove();
    }
  }

  void _shareGuide(BuildContext context) => unawaited(
    context.read<AwayServerCubit>().shareGuide(
      AwayGuide.urlFor(LocaleSettings.currentLocale.languageCode),
      subject: appStrings.app.sync.away.form.title,
    ),
  );

  void _onState(BuildContext context, AwayServerState state) {
    if (state.phase == AwayServerPhase.done) {
      context.pop(state.result);
      return;
    }
    final AwayServerFailure? failure = state.failure;
    if (failure == AwayServerFailure.keyRejected) {
      _keyField.currentState?.focus();
    } else if (failure != null) {
      announce(context, _noticeText(failure));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$away$es awayStrings =
        appStrings.app.sync.away;
    final AppTranslations$app$sync$away$form$es formStrings = awayStrings.form;
    final AwayServerCubit cubit = context.read<AwayServerCubit>();
    final ThemeData theme = Theme.of(context);
    final VoidCallback? shareGuide = cubit.canShare
        ? () => _shareGuide(context)
        : null;
    return BlocConsumer<AwayServerCubit, AwayServerState>(
      listenWhen: (AwayServerState previous, AwayServerState current) =>
          current.phase == AwayServerPhase.done ||
          current.attempt != previous.attempt,
      listener: _onState,
      builder: (BuildContext context, AwayServerState state) {
        final bool busy = state.phase != AwayServerPhase.editing;
        final AwayServerFailure? failure = state.failure;
        // Con el texto grande, el pie taparía el formulario: va detrás de él.
        final bool footerScrolls = AppTextScale.isLarge(context);
        final Widget footer = _Footer(
          failure: failure,
          busy: busy,
          onSubmit: () => _submit(context),
          onSaveUnchecked: () =>
              unawaited(cubit.saveUnchecked(url: _url.text, key: _key.text)),
          onShareGuide: shareGuide,
        );
        final Widget fields = Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.md,
            children: <Widget>[
              if (!state.isConfigured) ...<Widget>[
                Text(
                  formStrings.intro,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                AppStepsCard(
                  icon: AppIcons.monitor,
                  title: awayStrings.guide.title,
                  steps: <String>[
                    awayStrings.guide.step1,
                    awayStrings.guide.step2,
                    awayStrings.guide.step3,
                  ],
                  actionLabel: awayStrings.guide.send,
                  onAction: shareGuide,
                ),
              ],
              AppTextField(
                key: _urlField,
                label: formStrings.url,
                hint: _urlHint,
                helperText: formStrings.urlHelp,
                controller: _url,
                validator: _validateUrl,
                onChanged: (String _) => cubit.edited(),
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                minLines: 1,
                maxLines: null,
                literal: true,
                locked: busy,
                labelAction: AppFieldAction(
                  label: formStrings.paste,
                  semanticLabel: formStrings.pasteLabel(field: formStrings.url),
                  icon: AppIcons.clipboardPaste,
                  onPressed: () =>
                      unawaited(_paste(context, _url, formStrings.url)),
                ),
              ),
              AppTextField(
                key: _keyField,
                label: formStrings.key,
                hint: _keyHint,
                helperText: formStrings.keyHelp,
                errorText: failure == AwayServerFailure.keyRejected
                    ? awayStrings.error.keyRejected
                    : null,
                controller: _key,
                validator: _validateKey,
                onChanged: (String _) => cubit.edited(),
                textInputAction: TextInputAction.done,
                onSubmitted: (String _) => unawaited(_submit(context)),
                minLines: 1,
                maxLines: null,
                literal: true,
                locked: busy,
                labelAction: AppFieldAction(
                  label: formStrings.paste,
                  semanticLabel: formStrings.pasteLabel(field: formStrings.key),
                  icon: AppIcons.clipboardPaste,
                  onPressed: () =>
                      unawaited(_paste(context, _key, formStrings.key)),
                ),
              ),
              AppNote(icon: AppIcons.lock, text: formStrings.privacy),
              if (state.isConfigured)
                _ServerActions(
                  onShareGuide: busy ? null : shareGuide,
                  onRemove: busy ? null : () => _remove(context),
                ),
            ],
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: Form(
                key: _form,
                // Una columna y no un ListView: el Form solo valida los campos
                // construidos.
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[fields, if (footerScrolls) footer],
                  ),
                ),
              ),
            ),
            if (!footerScrolls) footer,
          ],
        );
      },
    );
  }
}

/// Lo que se puede hacer con un servidor ya guardado, además de cambiarlo.
class _ServerActions extends StatelessWidget {
  const _ServerActions({required this.onShareGuide, required this.onRemove});

  final VoidCallback? onShareGuide;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$away$es awayStrings =
        appStrings.app.sync.away;
    return Column(
      children: <Widget>[
        AppButton(
          label: awayStrings.guide.send,
          icon: AppIcons.share,
          variant: AppButtonVariant.text,
          onPressed: onShareGuide,
        ),
        AppButton(
          label: awayStrings.stop.action,
          icon: AppIcons.cloudOff,
          variant: AppButtonVariant.dangerText,
          onPressed: onRemove,
        ),
      ],
    );
  }
}

/// Texto del aviso de [failure], que va encima de los botones.
String _noticeText(AwayServerFailure failure) {
  final AppTranslations$app$sync$away$check$es checkStrings =
      appStrings.app.sync.away.check;
  return switch (failure) {
    AwayServerFailure.notReady => checkStrings.notReady,
    AwayServerFailure.unreachable => checkStrings.unreachable,
    AwayServerFailure.paused => checkStrings.paused,
    AwayServerFailure.full => checkStrings.full,
    AwayServerFailure.keyRejected => appStrings.app.sync.away.error.keyRejected,
    AwayServerFailure.generic => appStrings.app.sync.household.errorGeneric,
  };
}

/// Pie del formulario: el resultado de comprobar, junto al botón que se acaba
/// de pulsar, y las acciones.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.failure,
    required this.busy,
    required this.onSubmit,
    required this.onSaveUnchecked,
    required this.onShareGuide,
  });

  final AwayServerFailure? failure;
  final bool busy;
  final VoidCallback onSubmit;
  final VoidCallback onSaveUnchecked;
  final VoidCallback? onShareGuide;

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$away$es awayStrings =
        appStrings.app.sync.away;
    final AwayServerFailure? failure = this.failure;
    final bool unreachable = failure == AwayServerFailure.unreachable;
    final bool offersGuide =
        failure == AwayServerFailure.notReady && onShareGuide != null;
    return AppFooterActions(
      children: <Widget>[
        if (failure != null && failure != AwayServerFailure.keyRejected)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: AppNote(
              icon: AppIcons.triangleAlert,
              tone: AppNoteTone.warning,
              text: _noticeText(failure),
              actionLabel: offersGuide ? awayStrings.guide.send : null,
              onAction: offersGuide ? onShareGuide : null,
            ),
          ),
        AppButton(
          label: busy
              ? awayStrings.form.checking
              : unreachable
              ? awayStrings.check.retry
              : awayStrings.form.submit,
          isLoading: busy,
          expand: true,
          onPressed: onSubmit,
        ),
        if (unreachable)
          AppButton(
            label: awayStrings.check.saveAnyway,
            variant: AppButtonVariant.outline,
            expand: true,
            onPressed: onSaveUnchecked,
          ),
      ],
    );
  }
}
