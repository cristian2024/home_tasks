import 'dart:async';

import 'package:core_share/core_share.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../i18n/strings.g.dart';
import '../../item_tracker_dependencies.dart';
import '../common/item_tracker_l10n.dart';
import 'item_code.dart';
import 'item_code_image.dart';
import 'item_code_view.dart';

/// Los códigos de un objeto en grande, para escanearlos o compartirlos como
/// imagen. Sin un `ShareService`, «Compartir imagen» no aparece.
class CodeScreen extends StatefulWidget {
  const CodeScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.codes,
    required this.shareService,
  });

  final String title;

  /// Nombre del objeto. Vacío, no se muestra.
  final String subtitle;
  final List<ItemCode> codes;
  final ShareServiceLookup shareService;

  @override
  State<CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<CodeScreen> {
  bool _sharing = false;

  List<ItemCode> get _codes => widget.codes;

  String get _subtitle => widget.subtitle;

  Future<void> _share(ShareService service, TextStyle captionStyle) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _sharing = true);
    try {
      await service.shareFile(
        ShareFile.png(
          baseName: itemTrackerStrings.itemTracker.code.fileName,
          bytes: await itemCodeImage(_codes, captionStyle: captionStyle),
        ),
      );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(errorMessage(error))));
    }
    if (mounted) {
      setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$code$es strings = itemTrackerStrings.itemTracker.code;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ShareService? service = widget.shareService();
    return Scaffold(
      appBar: AppTopBar(title: Text(widget.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: <Widget>[
            if (_subtitle.isNotEmpty)
              Text(
                _subtitle,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(color: AppThemeColors.of(context).textSecondary),
              ),
            for (final ItemCode code in _codes) ItemCodeView(code: code),
          ],
        ),
      ),
      bottomNavigationBar: AppFooterActions(
        children: <Widget>[
          if (service != null)
            AppButton(
              label: strings.share,
              icon: AppIcons.share,
              expand: true,
              isLoading: _sharing,
              onPressed: () => unawaited(_share(service, textTheme.titleLarge!)),
            ),
          AppButton(
            label: strings.done,
            variant: AppButtonVariant.text,
            expand: true,
            onPressed: () => context.pop(),
          ),
        ],
      ),
    );
  }
}
