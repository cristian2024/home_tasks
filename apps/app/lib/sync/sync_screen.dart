import 'package:core_sync/core_sync.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:sync_engine/sync_engine.dart';

import '../i18n/strings.g.dart';
import '../navigation/app_router.dart';
import '../spaces/bring_data_dialog.dart';
import 'away/away_section.dart';
import 'away/away_server_cubit.dart';
import 'sync_cubit.dart';
import 'sync_time_format.dart';

/// Sincronización con los demás dispositivos de casa: estado, hogar
/// (crear, unirse, mostrar el código, salir y expulsar) y acceso a los
/// conflictos.
class SyncScreen extends StatelessWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(title: Text(appStrings.app.sync.title)),
      body: BlocBuilder<SyncCubit, SyncViewState>(
        builder: (BuildContext context, SyncViewState state) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          children: <Widget>[
            if (state.spaceName case final String spaceName) ...<Widget>[
              Text(
                appStrings.app.spaces.current(name: spaceName),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            _StatusCard(state: state),
            if (state.household == null)
              _NoHouseholdSection(busy: state.busy, spaceName: state.spaceName)
            else ...<Widget>[
              _HouseholdSection(state: state),
              if (context.read<SyncCubit>().supportsServer)
                AwaySection(
                  server: state.status.mailbox,
                  isCreator: state.isCreator,
                  syncRequested: state.syncRequested,
                  justSaved: state.serverJustSaved,
                  onConfigure: () => _configureServer(context),
                  onScanCode: () => context.push(AppRoutes.syncJoin),
                ),
              _DevicesSection(state: state),
              _ConflictsSection(openConflicts: state.openConflicts),
            ],
          ],
        ),
      ),
    );
  }
}

/// Abre los datos del servidor y, al volver, cuenta qué pasó.
Future<void> _configureServer(BuildContext context) async {
  final SyncCubit cubit = context.read<SyncCubit>();
  final AwayServerResult? result = await context.push<AwayServerResult>(
    AppRoutes.syncServer,
  );
  if (result == null || !context.mounted) {
    return;
  }
  cubit.serverChanged(saved: result != AwayServerResult.removed);
  final AppTranslations$app$sync$away$es awayStrings = appStrings.app.sync.away;
  final String message = switch (result) {
    AwayServerResult.saved => awayStrings.saved,
    AwayServerResult.savedUnchecked => awayStrings.savedUnchecked,
    AwayServerResult.removed => awayStrings.stop.done,
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Muestra el error de una acción del hogar, si lo hubo.
void showSyncActionError(BuildContext context, SyncActionError? error) {
  if (error == null || !context.mounted) {
    return;
  }
  final AppTranslations$app$sync$household$es householdStrings =
      appStrings.app.sync.household;
  final String message = switch (error) {
    SyncActionError.alreadyInHousehold =>
      householdStrings.errorAlreadyInHousehold,
    SyncActionError.notCreator => householdStrings.errorNotCreator,
    SyncActionError.generic => householdStrings.errorGeneric,
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state});

  final SyncViewState state;

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$status$es statusStrings =
        appStrings.app.sync.status;
    final SyncStatus status = state.status;
    final DateTime? lastSyncAt = status.lastSyncAt;
    final int? pending = status.pendingChanges;
    if (state.household == null) {
      return AppSyncStatusCard(
        tone: AppSyncTone.off,
        title: statusStrings.noHousehold,
        message: statusStrings.noHouseholdMessage,
      );
    }
    final SyncErrorKind? error = status.lastError;
    final AppSyncTone tone = switch (status.phase) {
      // Fuera de casa no hay sesiones: solo se sabe que el usuario lo pidió.
      _ when state.syncRequested => AppSyncTone.syncing,
      SyncPhase.syncing => AppSyncTone.syncing,
      _ when error != null => AppSyncTone.error,
      SyncPhase.disabled => AppSyncTone.off,
      SyncPhase.idle => AppSyncTone.idle,
    };
    return AppSyncStatusCard(
      tone: tone,
      title: switch (tone) {
        AppSyncTone.syncing => statusStrings.syncing,
        AppSyncTone.error => statusStrings.failed,
        _ =>
          lastSyncAt == null
              ? statusStrings.neverSynced
              : statusStrings.syncedAt(
                  time: formatSyncTime(context, lastSyncAt),
                ),
      },
      details: <String>[
        if (pending != null && pending > 0)
          statusStrings.pendingChanges(n: pending),
        statusStrings.visibleDevices(n: status.visibleDevices.length),
      ],
      message: switch (error) {
        null => null,
        SyncErrorKind.transport => statusStrings.errorTransport,
        SyncErrorKind.authentication => statusStrings.errorAuthentication,
        SyncErrorKind.protocol => statusStrings.errorProtocol,
        SyncErrorKind.unknown => statusStrings.errorUnknown,
      },
      actionLabel: statusStrings.syncNow,
      onAction: context.read<SyncCubit>().syncNow,
    );
  }
}

class _NoHouseholdSection extends StatelessWidget {
  const _NoHouseholdSection({required this.busy, this.spaceName});

  final bool busy;

  /// Espacio de datos abierto, o `null` sin espacios.
  final String? spaceName;

  /// Con espacios, pregunta si los datos de este van al hogar. Si no, el hogar
  /// se crea en un espacio nuevo y la app cambia de entorno (y muestra allí
  /// el código).
  Future<void> _create(BuildContext context) async {
    final SyncCubit cubit = context.read<SyncCubit>();
    final String? spaceName = this.spaceName;
    bool bringData = true;
    if (cubit.hasSpaces && spaceName != null) {
      final bool? choice = await showBringDataDialog(
        context,
        spaceName: spaceName,
      );
      if (choice == null) {
        return;
      }
      bringData = choice;
    }
    final SyncActionError? error = await cubit.createHousehold(
      bringData: bringData,
    );
    if (!context.mounted || !bringData) {
      return;
    }
    if (error == null) {
      await context.push(AppRoutes.syncInvitation);
    } else {
      showSyncActionError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$household$es householdStrings =
        appStrings.app.sync.household;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionHeader(householdStrings.section),
        AppButton(
          label: householdStrings.create,
          icon: AppIcons.house,
          isLoading: busy,
          expand: true,
          onPressed: () => _create(context),
        ),
        const SizedBox(height: AppSpacing.s300),
        AppButton(
          label: householdStrings.join,
          icon: AppIcons.scanLine,
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: busy ? null : () => context.push(AppRoutes.syncJoin),
        ),
      ],
    );
  }
}

class _HouseholdSection extends StatelessWidget {
  const _HouseholdSection({required this.state});

  final SyncViewState state;

  Future<void> _rename(BuildContext context) async {
    final SyncCubit cubit = context.read<SyncCubit>();
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) =>
          _RenameDialog(initialName: state.device?.name ?? ''),
    );
    if (name == null || name.trim().isEmpty) {
      return;
    }
    final SyncActionError? error = await cubit.rename(name.trim());
    if (context.mounted) {
      showSyncActionError(context, error);
    }
  }

  Future<void> _leave(BuildContext context) async {
    final AppTranslations$app$sync$household$es householdStrings =
        appStrings.app.sync.household;
    final SyncCubit cubit = context.read<SyncCubit>();
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: householdStrings.leaveTitle,
      message: householdStrings.leaveMessage,
      confirmLabel: householdStrings.leaveConfirm,
      destructive: true,
    );
    if (!confirmed) {
      return;
    }
    final SyncActionError? error = await cubit.leave();
    if (context.mounted) {
      showSyncActionError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$household$es householdStrings =
        appStrings.app.sync.household;
    return AppSettingsSection(
      title: householdStrings.section,
      children: <Widget>[
        AppSettingsTile(
          icon: AppIcons.qrCode,
          title: householdStrings.showCode,
          subtitle: householdStrings.showCodeDescription,
          onTap: () => context.push(AppRoutes.syncInvitation),
        ),
        AppSettingsTile(
          icon: AppIcons.smartphone,
          title: householdStrings.thisDevice,
          subtitle: <String>[
            state.device?.name ?? '',
            if (state.isCreator) householdStrings.creator,
          ].join(' · '),
          trailing: AppIconButton(
            icon: AppIcons.pencil,
            tooltip: householdStrings.rename,
            variant: AppIconButtonVariant.subtle,
            onPressed: () => _rename(context),
          ),
        ),
        AppSettingsTile(
          icon: AppIcons.logOut,
          title: householdStrings.leave,
          enabled: !state.busy,
          destructive: true,
          onTap: () => _leave(context),
        ),
      ],
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initialName});

  final String initialName;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$household$es householdStrings =
        appStrings.app.sync.household;
    return AlertDialog(
      title: Text(householdStrings.renameTitle),
      content: SizedBox(
        // Sin esto, el diálogo se encoge al ancho mínimo del campo.
        width: double.maxFinite,
        child: AppTextField(
          label: householdStrings.renameField,
          controller: _controller,
          autofocus: true,
          maxLength: 40,
          onSubmitted: (String value) => Navigator.of(context).pop(value),
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: householdStrings.save,
          size: AppButtonSize.medium,
          onPressed: () => Navigator.of(context).pop(_controller.text),
        ),
      ],
    );
  }
}

class _DevicesSection extends StatelessWidget {
  const _DevicesSection({required this.state});

  final SyncViewState state;

  Future<void> _expel(BuildContext context, SyncPeer peer) async {
    final AppTranslations$app$sync$household$es householdStrings =
        appStrings.app.sync.household;
    final SyncCubit cubit = context.read<SyncCubit>();
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: householdStrings.expelTitle(name: peer.name),
      message: householdStrings.expelMessage(name: peer.name),
      confirmLabel: householdStrings.expelConfirm,
      destructive: true,
    );
    if (!confirmed || !context.mounted) {
      return;
    }
    final SyncActionError? error = await cubit.expel(peer.deviceId);
    if (!context.mounted) {
      return;
    }
    if (error != null) {
      showSyncActionError(context, error);
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(householdStrings.expelled)));
    await context.push(AppRoutes.syncInvitation);
  }

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$household$es householdStrings =
        appStrings.app.sync.household;
    final List<SyncPeer> peers = state.peers;
    return AppSettingsSection(
      title: householdStrings.devicesSection,
      children: <Widget>[
        if (peers.isEmpty)
          ListTile(title: Text(householdStrings.noDevices))
        else
          for (final SyncPeer peer in peers)
            AppSettingsTile(
              icon: AppIcons.smartphone,
              title: peer.name,
              subtitle: householdStrings.lastSynced(
                time: formatSyncTime(context, peer.lastSyncedAt),
              ),
              trailing: state.isCreator
                  ? AppIconButton(
                      icon: AppIcons.userMinus,
                      variant: AppIconButtonVariant.subtle,
                      tooltip: householdStrings.expel(name: peer.name),
                      onPressed: state.busy
                          ? null
                          : () => _expel(context, peer),
                    )
                  : null,
            ),
      ],
    );
  }
}

class _ConflictsSection extends StatelessWidget {
  const _ConflictsSection({required this.openConflicts});

  final int openConflicts;

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$conflicts$es conflictStrings =
        appStrings.app.sync.conflicts;
    return AppSettingsSection(
      title: conflictStrings.title,
      children: <Widget>[
        AppSettingsTile(
          icon: openConflicts == 0
              ? AppIcons.circleCheck
              : AppIcons.triangleAlert,
          title: conflictStrings.tile,
          subtitle: openConflicts == 0
              ? conflictStrings.tileNone
              : conflictStrings.tileCount(n: openConflicts),
          onTap: () => context.push(AppRoutes.syncConflicts),
        ),
      ],
    );
  }
}
