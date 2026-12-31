import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:barcode_display/barcode_display.dart';
import 'package:design_system/design_system.dart';
import 'package:ean13/ean13.dart';
import 'package:flutter/material.dart';
import 'package:qr_display/qr_display.dart';

import 'item_code.dart';
import 'item_code_view.dart';

/// Dibuja [codes] uno bajo otro, cada uno con su número, en un PNG con fondo
/// blanco para imprimirlo o enviarlo.
///
/// Se dibuja aparte de la pantalla: sale siempre a [scale] y con el texto a su
/// tamaño, sea cual sea la densidad del teléfono o el texto ampliado, para que
/// las barras midan píxeles enteros.
Future<Uint8List> itemCodeImage(List<ItemCode> codes, {required TextStyle captionStyle, double scale = 3}) async {
  const double width = AppCodeView.width;
  const double contentWidth = AppCodeView.contentWidth;
  const double padding = (width - contentWidth) / 2;
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder)
    ..scale(scale)
    ..drawColor(AppCodeView.backgroundColor, BlendMode.src);

  double top = 0;
  for (final ItemCode code in codes) {
    final Ean13? ean13 = code.ean13;
    final Size size = Size(contentWidth, ean13 == null ? contentWidth : ItemCodeDefaults.barcodeHeight);
    final CustomPainter painter = ean13 == null
        ? QrPainter(
            matrix: QrMatrix.encode(code.value),
            color: AppCodeView.foregroundColor,
            backgroundColor: AppCodeView.backgroundColor,
            quietZone: ItemCodeDefaults.qrQuietZone,
          )
        : BarcodePainter(
            modules: ean13.modules,
            tallModules: Ean13Layout.guardModules,
            leadingQuietZone: Ean13Layout.leadingQuietZone,
            trailingQuietZone: Ean13Layout.trailingQuietZone,
            color: AppCodeView.foregroundColor,
            backgroundColor: AppCodeView.backgroundColor,
            devicePixelRatio: scale,
          );
    top += padding;
    canvas
      ..save()
      ..translate(padding, top);
    painter.paint(canvas, size);
    canvas.restore();
    top += size.height + AppSpacing.s300;

    final TextPainter caption = TextPainter(
      text: TextSpan(text: code.caption, style: captionStyle.copyWith(color: AppCodeView.foregroundColor)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(minWidth: contentWidth, maxWidth: contentWidth);
    caption.paint(canvas, Offset(padding, top));
    top += caption.height + padding;
    caption.dispose();
  }

  final ui.Picture picture = recorder.endRecording();
  final ui.Image image = await picture.toImage((width * scale).round(), (top * scale).ceil());
  picture.dispose();
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
