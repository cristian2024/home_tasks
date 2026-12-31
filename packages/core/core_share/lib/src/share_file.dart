import 'dart:convert';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';

/// Archivo que se comparte o se guarda: un texto o, con [ShareFile.bytes],
/// cualquier otro contenido (p. ej. una imagen).
class ShareFile extends Equatable {
  /// Archivo de texto, en UTF-8. Lanza [ArgumentError] si [fileName] está
  /// vacío, contiene `/` o `\`, o no tiene extensión.
  ShareFile({required String fileName, required String content, required String mimeType})
      : this.bytes(fileName: fileName, bytes: utf8.encode(content), mimeType: mimeType);

  /// Archivo con [bytes] tal cual. Valida [fileName] igual que [ShareFile.new].
  ShareFile.bytes({required this.fileName, required this.bytes, required this.mimeType}) {
    if (!_validName.hasMatch(fileName)) {
      throw ArgumentError.value(fileName, 'fileName', 'Debe tener nombre y extensión, sin separadores de ruta');
    }
  }

  /// Archivo Markdown `<baseName>.md`.
  ShareFile.markdown({required String baseName, required String content})
      : this(fileName: '$baseName.md', content: content, mimeType: markdownMimeType);

  /// Imagen PNG `<baseName>.png`.
  ShareFile.png({required String baseName, required Uint8List bytes})
      : this.bytes(fileName: '$baseName.png', bytes: bytes, mimeType: pngMimeType);

  static const String markdownMimeType = 'text/markdown';
  static const String pngMimeType = 'image/png';

  static final RegExp _validName = RegExp(r'^[^/\\]*[^/\\.][^/\\]*\.[^/\\.]+$');

  final String fileName;

  /// Lo que se comparte o se guarda.
  final Uint8List bytes;
  final String mimeType;

  /// [bytes] leídos como texto. Solo tiene sentido en un archivo de texto.
  String get content => utf8.decode(bytes, allowMalformed: true);

  @override
  List<Object?> get props => <Object?>[fileName, bytes, mimeType];
}
