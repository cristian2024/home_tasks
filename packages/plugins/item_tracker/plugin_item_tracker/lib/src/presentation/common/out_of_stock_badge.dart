import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../../i18n/strings.g.dart';

/// Etiqueta de un objeto con cantidad 0.
class OutOfStockBadge extends StatelessWidget {
  const OutOfStockBadge({super.key});

  @override
  Widget build(BuildContext context) => AppBadge(
        label: itemTrackerStrings.itemTracker.quantity.outOfStock,
        tone: AppBadgeTone.warning,
        icon: AppIcons.ban,
      );
}
