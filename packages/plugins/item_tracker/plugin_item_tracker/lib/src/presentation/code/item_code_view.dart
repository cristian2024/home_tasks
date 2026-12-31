import 'package:barcode_display/barcode_display.dart';
import 'package:design_system/design_system.dart';
import 'package:ean13/ean13.dart';
import 'package:flutter/material.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';
import 'package:qr_display/qr_display.dart';

import '../../i18n/strings.g.dart';
import 'item_code.dart';

/// Medidas de los códigos, las mismas en pantalla y en la imagen que se
/// comparte.
abstract final class ItemCodeDefaults {
  /// Margen del QR en módulos. Con el del recuadro pasa de los 4 que pide el
  /// estándar.
  static const int qrQuietZone = 2;

  static const double barcodeHeight = AppCodeView.contentWidth / BarcodeDefaults.aspectRatio;
}

/// «Código QR» o «Código de barras».
String codeTypeName(IdentifierType type) {
  final ItemTrackerTranslations$itemTracker$code$es strings = itemTrackerStrings.itemTracker.code;
  return type == IdentifierType.qr ? strings.qr : strings.barcode;
}

/// Un código en grande, para escanearlo desde la pantalla.
class ItemCodeView extends StatelessWidget {
  const ItemCodeView({super.key, required this.code});

  final ItemCode code;

  @override
  Widget build(BuildContext context) {
    final String caption = code.caption;
    final Ean13? ean13 = code.ean13;
    final String label = itemTrackerStrings.itemTracker.code.imageLabel(type: codeTypeName(code.type), value: caption);
    return AppCodeView(
      caption: caption,
      child: ean13 == null
          ? AppQrCode(
              data: code.value,
              semanticLabel: label,
              color: AppCodeView.foregroundColor,
              backgroundColor: AppCodeView.backgroundColor,
              quietZone: ItemCodeDefaults.qrQuietZone,
            )
          : AppBarcode(
              modules: ean13.modules,
              semanticLabel: label,
              height: ItemCodeDefaults.barcodeHeight,
              tallModules: Ean13Layout.guardModules,
              leadingQuietZone: Ean13Layout.leadingQuietZone,
              trailingQuietZone: Ean13Layout.trailingQuietZone,
              color: AppCodeView.foregroundColor,
              backgroundColor: AppCodeView.backgroundColor,
            ),
    );
  }
}
