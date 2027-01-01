import 'package:core_hardware/core_hardware.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../domain/use_cases/create_item.dart';
import '../../i18n/strings.g.dart';
import '../code/item_code.dart';
import '../common/announce.dart';
import '../common/item_tracker_l10n.dart';
import '../item_tracker_routes.dart';
import 'scan_bloc.dart';

class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$scan$es scanStrings =
        itemTrackerStrings.itemTracker.scan;
    final bool binding = context.read<ScanBloc>().isAdding;
    return Scaffold(
      appBar: AppTopBar(
        title: Text(binding ? scanStrings.bindTitle : scanStrings.title),
      ),
      body: BlocConsumer<ScanBloc, ScanState>(
        listenWhen: (ScanState previous, ScanState current) =>
            previous.outcome != current.outcome ||
            previous.notice != current.notice,
        listener: _onStateChanged,
        builder: (BuildContext context, ScanState state) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.s300,
              ),
              child: _ModeSelector(mode: state.mode),
            ),
            if (state.lookingUp)
              Semantics(
                label: binding ? scanStrings.binding : scanStrings.lookingUp,
                liveRegion: true,
                child: const LinearProgressIndicator(),
              ),
            Expanded(
              child: switch (state.mode) {
                ScanMode.camera => _CameraView(state: state),
                ScanMode.nfc => _NfcView(state: state),
                ScanMode.manual => const _ManualView(),
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onStateChanged(BuildContext context, ScanState state) async {
    final ScanBloc bloc = context.read<ScanBloc>();
    final ScanNotice? notice = state.notice;
    if (notice != null) {
      final ItemTrackerTranslations$itemTracker$scan$es scanStrings =
          itemTrackerStrings.itemTracker.scan;
      final ItemTrackerTranslations$itemTracker$errors$es errors =
          itemTrackerStrings.itemTracker.errors;
      _showMessage(context, switch (notice) {
        ScanNotice.cameraError => scanStrings.cameraError,
        ScanNotice.readError => scanStrings.readError,
        ScanNotice.readCancelled => scanStrings.readCancelled,
        ScanNotice.invalidValue => errors.identifierInvalid,
        ScanNotice.itemNotFound => errors.itemNotFound,
        ScanNotice.unexpected => errors.unexpected,
      });
      bloc.add(const ScanNoticeShown());
    }

    final ScanOutcome? outcome = state.outcome;
    if (outcome == null) {
      return;
    }
    if (outcome.fromScanner) {
      // Anuncio para TalkBack / VoiceOver (§14.4). No se espera: con VoiceOver
      // activo, iOS no lo confirma nunca y la pantalla no seguiría.
      announce(
        context,
        itemTrackerStrings.itemTracker.scan.readAnnouncement(
          type: identifierTypeLabel(outcome.type),
          value: outcome.rawValue,
        ),
      );
    }
    if (!context.mounted) {
      return;
    }
    final ({String rawValue, IdentifierType type}) identifier = (
      rawValue: outcome.rawValue,
      type: outcome.type,
    );
    final String? itemId;
    switch (outcome) {
      case ScanItemFound():
        itemId = outcome.itemId;
      case ScanItemNotFound():
        // "No encontrado" devuelve el objeto creado o asociado, si lo hubo.
        itemId = await context.push<String>(
          ItemTrackerRoutes.withIdentifier(
            ItemTrackerRoutes.notFound,
            identifier,
          ),
        );
      case ScanIdentifierBound():
        // Al cerrar la pantalla se cierra el bloc: no se le envía nada más.
        _showMessage(context, itemTrackerStrings.itemTracker.scan.bound);
        context.pop(outcome.itemId);
        return;
      case ScanIdentifierPicked():
        // El aviso de un código rechazado antes taparía el pie del formulario.
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        context.pop<List<IdentifierInput>>(<IdentifierInput>[identifier]);
        return;
      case ScanBindRejected():
        // Se sigue escaneando: no se abre el otro objeto para no dejar la
        // cámara asociando lecturas por detrás.
        _showMessage(
          context,
          outcome.sameItem
              ? itemTrackerStrings.itemTracker.errors.alreadyBoundSame
              : itemTrackerStrings.itemTracker.scan.bindRejectedOther(
                  name: outcome.boundItemName,
                ),
        );
        itemId = null;
    }
    if (itemId != null && context.mounted) {
      await context.push<void>(ItemTrackerRoutes.detail(itemId));
    }
    bloc.add(const ScanOutcomeHandled());
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ModeSelector extends StatelessWidget {
  const _ModeSelector({required this.mode});

  final ScanMode mode;

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$scan$es scanStrings =
        itemTrackerStrings.itemTracker.scan;
    return AppChoiceSelector<ScanMode>(
      label: scanStrings.modeLabel,
      showLabel: false,
      padding: EdgeInsets.zero,
      options: <AppChoice<ScanMode>>[
        AppChoice<ScanMode>(
          value: ScanMode.camera,
          icon: AppIcons.scanLine,
          label: scanStrings.modeCamera,
        ),
        AppChoice<ScanMode>(
          value: ScanMode.nfc,
          icon: AppIcons.nfc,
          label: scanStrings.modeNfc,
        ),
        AppChoice<ScanMode>(
          value: ScanMode.manual,
          icon: AppIcons.keyboard,
          label: scanStrings.modeManual,
        ),
      ],
      selected: mode,
      onChanged: (ScanMode mode) =>
          context.read<ScanBloc>().add(ScanModeChanged(mode)),
    );
  }
}

class _CameraView extends StatefulWidget {
  const _CameraView({required this.state});

  final ScanState state;

  @override
  State<_CameraView> createState() => _CameraViewState();
}

class _CameraViewState extends State<_CameraView> {
  /// La vista previa falló: su error ocupa el sitio del marco y del aviso.
  bool _previewFailed = false;

  void _markPreviewFailed() {
    if (!_previewFailed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _previewFailed = true);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$scan$es scanStrings =
        itemTrackerStrings.itemTracker.scan;
    final ScanBloc bloc = context.read<ScanBloc>();
    final ScanState state = widget.state;
    final AppButton useManual = AppButton(
      label: scanStrings.useManual,
      variant: AppButtonVariant.secondary,
      size: AppButtonSize.medium,
      onPressed: () => bloc.add(const ScanModeChanged(ScanMode.manual)),
    );
    return switch (state.cameraPermission) {
      null => const AppLoadingView(),
      HardwarePermissionStatus.granted => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.s0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.s300,
          children: <Widget>[
            Expanded(
              child: _CameraPreview(
                failed: _previewFailed,
                onFailed: _markPreviewFailed,
                useManual: useManual,
              ),
            ),
            if (!_previewFailed)
              Text(
                scanStrings.promptCamera,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppThemeColors.of(context).textSecondary,
                ),
              ),
          ],
        ),
      ),
      HardwarePermissionStatus.denied => AppStatusView(
        icon: AppIcons.cameraOff,
        title: scanStrings.cameraPermissionTitle,
        message: scanStrings.cameraPermissionMessage,
        action: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          alignment: WrapAlignment.center,
          children: <Widget>[
            AppButton(
              label: scanStrings.grantPermission,
              size: AppButtonSize.medium,
              onPressed: () => bloc.add(const ScanCameraPermissionRequested()),
            ),
            useManual,
          ],
        ),
      ),
      HardwarePermissionStatus.permanentlyDenied => AppStatusView(
        icon: AppIcons.cameraOff,
        title: scanStrings.cameraPermissionTitle,
        message: scanStrings.cameraPermanentlyDeniedMessage,
        action: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          alignment: WrapAlignment.center,
          children: <Widget>[
            AppButton(
              label: scanStrings.openSettings,
              size: AppButtonSize.medium,
              onPressed: () => bloc.add(const ScanSettingsRequested()),
            ),
            useManual,
          ],
        ),
      ),
      HardwarePermissionStatus.restricted => AppStatusView(
        icon: AppIcons.ban,
        title: scanStrings.cameraPermissionTitle,
        message: scanStrings.cameraRestrictedMessage,
        action: useManual,
      ),
    };
  }
}

/// La vista previa de la cámara en su marco. Si falla, muestra el error en su
/// lugar y avisa con [onFailed].
class _CameraPreview extends StatelessWidget {
  const _CameraPreview({
    required this.failed,
    required this.onFailed,
    required this.useManual,
  });

  final bool failed;
  final VoidCallback onFailed;
  final Widget useManual;

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$scan$es scanStrings =
        itemTrackerStrings.itemTracker.scan;
    final Widget view =
        context.read<ScanBloc>().cameraScanner?.buildPreview(
          context,
          errorBuilder: (BuildContext context, ScanException error) {
            onFailed();
            return AppStatusView(
              icon: AppIcons.videoOff,
              title: scanStrings.cameraError,
              action: useManual,
            );
          },
        ) ??
        const AppLoadingView();
    return failed ? view : AppCameraFrame(child: view);
  }
}

class _NfcView extends StatelessWidget {
  const _NfcView({required this.state});

  final ScanState state;

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$scan$es scanStrings =
        itemTrackerStrings.itemTracker.scan;
    final ScanBloc bloc = context.read<ScanBloc>();
    final Wrap alternatives = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      alignment: WrapAlignment.center,
      children: <Widget>[
        AppButton(
          label: scanStrings.modeCamera,
          icon: AppIcons.scanLine,
          variant: AppButtonVariant.secondary,
          size: AppButtonSize.medium,
          onPressed: () => bloc.add(const ScanModeChanged(ScanMode.camera)),
        ),
        AppButton(
          label: scanStrings.useManual,
          icon: AppIcons.keyboard,
          variant: AppButtonVariant.secondary,
          size: AppButtonSize.medium,
          onPressed: () => bloc.add(const ScanModeChanged(ScanMode.manual)),
        ),
      ],
    );

    return switch (state.nfcStatus) {
      null => const AppLoadingView(),
      // AC-06: sin NFC la opción se desactiva con un mensaje accesible.
      HardwareStatus.unsupported => AppStatusView(
        icon: AppIcons.nfc,
        title: scanStrings.nfcUnsupportedTitle,
        message: scanStrings.nfcUnsupportedMessage,
        action: alternatives,
      ),
      HardwareStatus.disabled => AppStatusView(
        icon: AppIcons.nfc,
        title: scanStrings.nfcDisabledTitle,
        message: scanStrings.nfcDisabledMessage,
        action: AppButton(
          label: scanStrings.checkAgain,
          size: AppButtonSize.medium,
          onPressed: () => bloc.add(const ScanNfcStatusRefreshed()),
        ),
      ),
      HardwareStatus.available => AppStatusView(
        icon: AppIcons.nfc,
        title: state.nfcReading
            ? scanStrings.nfcWaiting
            : scanStrings.promptNfc,
        action: state.nfcReading
            ? AppButton(
                label: scanStrings.nfcCancel,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.medium,
                onPressed: () => bloc.add(const ScanNfcReadCancelled()),
              )
            : AppButton(
                label: scanStrings.nfcStart,
                size: AppButtonSize.medium,
                onPressed: state.lookingUp
                    ? null
                    : () => bloc.add(const ScanNfcReadRequested()),
              ),
      ),
    };
  }
}

class _ManualView extends StatefulWidget {
  const _ManualView();

  @override
  State<_ManualView> createState() => _ManualViewState();
}

class _ManualViewState extends State<_ManualView> {
  final TextEditingController _controller = TextEditingController();
  final GlobalKey<AppTextFieldState> _field = GlobalKey<AppTextFieldState>();
  IdentifierType _type = IdentifierType.qr;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Se recorta como al enviar, y se valida con la regla de los
  /// identificadores (vacío, largo, caracteres de control).
  String? _validate(String? value) => validateWith(
    parseIdentifierValue(value ?? ''),
    ItemValidator.identifierValue,
  );

  void _submit() {
    if (_field.currentState?.validate() ?? false) {
      context.read<ScanBloc>().add(
        ScanManualSubmitted(
          rawValue: parseIdentifierValue(_controller.text),
          type: _type,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$scan$es scanStrings =
        itemTrackerStrings.itemTracker.scan;
    final bool lookingUp = context.select<ScanBloc, bool>(
      (ScanBloc bloc) => bloc.state.lookingUp,
    );
    final bool binding = context.read<ScanBloc>().isAdding;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.s0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppTextField(
            key: _field,
            label: scanStrings.manualLabel,
            hint: scanStrings.manualHint,
            controller: _controller,
            autofocus: true,
            maxLength: ItemValidator.maxIdentifierLength,
            textInputAction: TextInputAction.search,
            validator: _validate,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: AppSpacing.s300),
          AppSectionHeader(scanStrings.typeLabel),
          AppChoiceSelector<IdentifierType>(
            label: scanStrings.typeLabel,
            showLabel: false,
            wrapLabels: true,
            padding: EdgeInsets.zero,
            options: <AppChoice<IdentifierType>>[
              for (final IdentifierType type in IdentifierType.values)
                AppChoice<IdentifierType>(
                  value: type,
                  label: identifierTypeLabel(type),
                ),
            ],
            selected: _type,
            onChanged: (IdentifierType type) => setState(() => _type = type),
          ),
          const SizedBox(height: AppSpacing.s300),
          AppButton(
            label: binding ? scanStrings.bindSubmit : scanStrings.manualSubmit,
            isLoading: lookingUp,
            expand: true,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
