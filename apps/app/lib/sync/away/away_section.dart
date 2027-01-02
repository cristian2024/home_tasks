import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:sync_engine/sync_engine.dart';

import '../../i18n/strings.g.dart';
import '../announce.dart';
import '../sync_time_format.dart';

/// «Fuera de casa»: si el servidor del hogar funciona y, si no, qué hacer.
///
/// Solo quien creó el hogar lo configura: para los demás, la fila es texto.
/// Anuncia a los lectores de pantalla los problemas y su solución, no cada
/// sincronización correcta.
class AwaySection extends StatefulWidget {
  const AwaySection({
    super.key,
    required this.server,
    required this.isCreator,
    required this.onConfigure,
    required this.onScanCode,
    this.syncRequested = false,
    this.justSaved = false,
  });

  /// Estado del servidor, o `null` si el hogar no usa uno.
  final MailboxStatus? server;

  /// Si este dispositivo creó el hogar.
  final bool isCreator;

  /// Abre los datos del servidor.
  final VoidCallback onConfigure;

  /// Abre el lector del código del hogar.
  final VoidCallback onScanCode;

  /// Si el usuario pidió sincronizar y aún no ha terminado. Las demás veces no
  /// se muestran, porque la fila parpadearía.
  final bool syncRequested;

  /// Si se acaba de guardar: recuerda cómo lo reciben los demás.
  final bool justSaved;

  @override
  State<AwaySection> createState() => _AwaySectionState();
}

class _AwaySectionState extends State<AwaySection> {
  @override
  void didUpdateWidget(AwaySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final MailboxStatus? server = widget.server;
    final MailboxStatus? former = oldWidget.server;
    final MailboxProblem? problem = server?.problem;
    if (server == null ||
        former?.address != server.address ||
        former?.problem == problem) {
      return;
    }
    announce(
      context,
      problem == null
          ? appStrings.app.sync.away.problem.solved
          : _problemText(problem, isCreator: widget.isCreator),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$away$es awayStrings =
        appStrings.app.sync.away;
    final MailboxStatus? server = widget.server;
    final bool isCreator = widget.isCreator;
    return AppSettingsSection(
      title: awayStrings.section,
      children: <Widget>[
        if (server != null)
          _ServerStatus(
            server: server,
            isCreator: isCreator,
            syncRequested: widget.syncRequested,
            justSaved: widget.justSaved,
            onConfigure: widget.onConfigure,
            onScanCode: widget.onScanCode,
          )
        else if (isCreator)
          AppSettingsTile(
            icon: AppIcons.cloud,
            title: awayStrings.setUp,
            subtitle: awayStrings.setUpDescription,
            onTap: widget.onConfigure,
          )
        else
          AppSettingsTile(
            icon: AppIcons.cloud,
            title: awayStrings.onlyHome,
            subtitle: awayStrings.onlyHomeDescription,
          ),
      ],
    );
  }
}

/// Qué pasa y qué hacer. Lo que solo puede arreglar quien creó el hogar, a los
/// demás les dice a quién pedírselo.
String _problemText(MailboxProblem problem, {required bool isCreator}) {
  final AppTranslations$app$sync$away$problem$es problemStrings =
      appStrings.app.sync.away.problem;
  return switch (problem) {
    MailboxProblem.unreachable => problemStrings.unreachable,
    MailboxProblem.paused =>
      isCreator ? problemStrings.paused : problemStrings.pausedOther,
    MailboxProblem.full => problemStrings.full,
    MailboxProblem.notFound ||
    MailboxProblem.denied ||
    MailboxProblem.invalidAddress =>
      isCreator ? problemStrings.rejected : problemStrings.rejectedOther,
    MailboxProblem.closed => problemStrings.oldKey,
    MailboxProblem.unreadable => problemStrings.unreadable,
    MailboxProblem.unknown => appStrings.app.sync.status.errorUnknown,
  };
}

class _ServerStatus extends StatelessWidget {
  const _ServerStatus({
    required this.server,
    required this.isCreator,
    required this.syncRequested,
    required this.justSaved,
    required this.onConfigure,
    required this.onScanCode,
  });

  final MailboxStatus server;
  final bool isCreator;
  final bool syncRequested;
  final bool justSaved;
  final VoidCallback onConfigure;
  final VoidCallback onScanCode;

  /// Cuándo funcionó, o que está en ello. `null` si hay un problema y no se
  /// sabe la hora: el aviso basta.
  String? _activity(BuildContext context) {
    final AppTranslations$app$sync$away$es awayStrings =
        appStrings.app.sync.away;
    final MailboxProblem? problem = server.problem;
    final DateTime? lastSyncAt = server.lastSyncAt;
    if (syncRequested || (lastSyncAt == null && problem == null)) {
      return awayStrings.syncing;
    }
    if (lastSyncAt == null) {
      return null;
    }
    final String time = formatSyncTime(context, lastSyncAt);
    return problem == null || problem == MailboxProblem.unreadable
        ? awayStrings.workingAt(time: time)
        : awayStrings.lastTime(time: time);
  }

  @override
  Widget build(BuildContext context) {
    final AppTranslations$app$sync$away$es awayStrings =
        appStrings.app.sync.away;
    final MailboxProblem? problem = server.problem;
    final bool offline = problem == MailboxProblem.unreachable;
    // Sin conexión no hay nada que hacer: va en la fila, sin aviso.
    final String subtitle = <String>[
      ?_activity(context),
      if (offline) awayStrings.problem.unreachable,
    ].join('\n');
    final (String, VoidCallback)? action = switch (problem) {
      MailboxProblem.notFound ||
      MailboxProblem.denied ||
      MailboxProblem.invalidAddress when isCreator => (
        awayStrings.checkDetails,
        onConfigure,
      ),
      MailboxProblem.closed => (awayStrings.scanCode, onScanCode),
      _ => null,
    };
    final List<Widget> notes = <Widget>[
      if (problem != null && !offline)
        AppNote(
          icon: AppIcons.triangleAlert,
          tone: AppNoteTone.warning,
          text: _problemText(problem, isCreator: isCreator),
          actionLabel: action?.$1,
          onAction: action?.$2,
        ),
      if (justSaved)
        AppNote(icon: AppIcons.smartphone, text: awayStrings.savedShare),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSettingsTile(
          icon: offline ? AppIcons.cloudOff : AppIcons.cloud,
          title: awayStrings.server,
          subtitle: subtitle.isEmpty ? null : subtitle,
          onTap: isCreator ? onConfigure : null,
        ),
        for (final Widget note in notes)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s300,
              AppSpacing.s0,
              AppSpacing.s300,
              AppSpacing.s300,
            ),
            child: note,
          ),
      ],
    );
  }
}
