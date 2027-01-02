import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Anuncia [message] en los lectores de pantalla.
void announce(BuildContext context, String message) => unawaited(
  SemanticsService.sendAnnouncement(
    View.of(context),
    message,
    Directionality.of(context),
  ),
);
