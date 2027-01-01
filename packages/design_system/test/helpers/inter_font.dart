import 'dart:io';

import 'package:flutter/services.dart';

/// Carga la fuente real: la de los tests es mucho más ancha y partiría
/// palabras que en un teléfono caben.
Future<void> loadInterFont() async {
  final FontLoader loader = FontLoader('packages/design_system/Inter');
  for (final String weight in <String>[
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
  ]) {
    final Uint8List bytes = File(
      'assets/fonts/Inter-$weight.ttf',
    ).readAsBytesSync();
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
