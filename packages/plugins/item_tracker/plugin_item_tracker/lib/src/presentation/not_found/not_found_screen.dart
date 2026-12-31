import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../i18n/strings.g.dart';
import '../code/item_code.dart';
import '../common/item_tracker_l10n.dart';
import '../item_tracker_routes.dart';

/// Identificador desconocido (AC-04): crear un objeto nuevo o asociarlo a uno
/// existente. Devuelve con `pop` el ID del objeto resultante.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key, required this.identifier});

  final ({String rawValue, IdentifierType type}) identifier;

  Future<void> _open(BuildContext context, String path) async {
    final String? itemId = await context.push<String>(ItemTrackerRoutes.withIdentifier(path, identifier));
    if (itemId != null && context.mounted) {
      context.pop(itemId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$notFound$es notFoundStrings = itemTrackerStrings.itemTracker.notFound;
    final String type = identifierTypeLabel(identifier.type);
    return Scaffold(
      appBar: AppTopBar(title: Text(notFoundStrings.title)),
      body: AppStatusView(
        icon: AppIcons.qrCode,
        title: notFoundStrings.title,
        message: notFoundStrings.message(type: type),
        action: AppBadge(label: formatIdentifierValue(identifier.rawValue)),
      ),
      bottomNavigationBar: AppFooterActions(
        children: <Widget>[
          AppButton(
            label: notFoundStrings.create,
            icon: AppIcons.plus,
            expand: true,
            onPressed: () => _open(context, ItemTrackerRoutes.create),
          ),
          AppButton(
            label: notFoundStrings.associate,
            icon: AppIcons.link,
            variant: AppButtonVariant.secondary,
            expand: true,
            onPressed: () => _open(context, ItemTrackerRoutes.associate),
          ),
        ],
      ),
    );
  }
}
