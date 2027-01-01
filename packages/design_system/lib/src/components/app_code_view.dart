import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_sizes.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_theme_colors.dart';

/// Recuadro para mostrar en grande un código que se va a escanear (QR, código
/// de barras…) con su número debajo.
///
/// Es blanco con el contenido oscuro en los dos temas, a propósito: muchos
/// lectores no leen un código invertido. Por eso usa los colores primitivos y
/// no los del tema. Mide siempre [width] y se centra; con el texto ampliado
/// solo crece [caption], que se puede seleccionar. Los lectores de pantalla lo
/// leen como texto, no como un campo que se pueda escribir.
///
/// [child] dibuja el código en [contentWidth] y lleva su propia etiqueta para
/// los lectores de pantalla.
class AppCodeView extends StatelessWidget {
  const AppCodeView({super.key, required this.child, required this.caption});

  final Widget child;

  /// El número, agrupado para leerlo (p. ej. «2 034819 273650»).
  final String caption;

  static const double width = 280.0;

  /// Ancho disponible para [child].
  static const double contentWidth = width - AppSpacing.s600 * 2;

  /// Color del código y del número.
  static const Color foregroundColor = AppColors.neutral900;

  /// Color del recuadro.
  static const Color backgroundColor = AppColors.neutral0;

  @override
  Widget build(BuildContext context) {
    return Align(
      heightFactor: 1,
      child: SizedBox(
        width: width,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(AppRadii.large),
            border: Border.all(
              color: AppThemeColors.of(context).borderDefault,
              width: AppSizes.strokeThin,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s600),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.s300,
              children: <Widget>[
                child,
                Semantics(
                  container: true,
                  label: caption,
                  excludeSemantics: true,
                  child: SelectableText(
                    caption,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(color: foregroundColor),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
