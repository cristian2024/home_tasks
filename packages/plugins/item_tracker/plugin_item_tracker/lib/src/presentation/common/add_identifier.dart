import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../i18n/strings.g.dart';
import '../item_tracker_routes.dart';

enum _AddIdentifier { scan, generate }

/// Pregunta cómo añadir un identificador al objeto [itemId], escaneándolo o
/// generándolo, y abre su pantalla.
Future<void> addIdentifier(BuildContext context, {required String itemId, required String itemName}) async {
  final ItemTrackerTranslations$itemTracker$identifier$es strings = itemTrackerStrings.itemTracker.identifier;
  final _AddIdentifier? choice = await showAppActionSheet<_AddIdentifier>(
    context,
    label: itemTrackerStrings.itemTracker.detail.addIdentifier,
    showLabel: true,
    actions: <AppSheetAction<_AddIdentifier>>[
      AppSheetAction<_AddIdentifier>(
        value: _AddIdentifier.scan,
        icon: AppIcons.scanLine,
        label: strings.scan,
        subtitle: strings.scanHelp,
        opensScreen: true,
      ),
      AppSheetAction<_AddIdentifier>(
        value: _AddIdentifier.generate,
        icon: AppIcons.qrCode,
        label: strings.generate,
        subtitle: strings.generateHelp,
        opensScreen: true,
      ),
    ],
  );
  if (choice == null || !context.mounted) {
    return;
  }
  await context.push<Object?>(switch (choice) {
    _AddIdentifier.scan => ItemTrackerRoutes.addIdentifier(itemId),
    _AddIdentifier.generate => ItemTrackerRoutes.generateCode(itemId, name: itemName),
  });
}
