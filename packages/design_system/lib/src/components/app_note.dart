import 'package:flutter/material.dart';

import '../tokens/app_radii.dart';
import '../tokens/app_sizes.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_text_scale.dart';
import '../tokens/app_theme_colors.dart';
import 'app_button.dart';

/// Qué cuenta una [AppNote]. Elige el color.
enum AppNoteTone {
  /// Un dato que acompaña a la pantalla.
  info,

  /// Algo que conviene resolver o tener en cuenta.
  warning,
}

/// Nota destacada con un icono: un dato que acompaña a la pantalla (p. ej. qué
/// identificador se va a asociar) o, con [AppNoteTone.warning], un aviso.
///
/// Con [actionLabel] lleva debajo un botón para resolverlo. Con el texto
/// grande, el botón ocupa todo el ancho de la nota.
class AppNote extends StatelessWidget {
  const AppNote({
    super.key,
    required this.icon,
    required this.text,
    this.tone = AppNoteTone.info,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final AppNoteTone tone;

  /// Texto de la acción. Sin él, no hay botón.
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final AppThemeColors colors = AppThemeColors.of(context);
    final String? actionLabel = this.actionLabel;
    final bool largeText = AppTextScale.isLarge(context);
    final (Color background, Color foreground) = switch (tone) {
      AppNoteTone.info => (colors.bgBrandSubtle, colors.textBrand),
      AppNoteTone.warning => (colors.bgWarningSubtle, colors.textWarning),
    };
    final Widget message = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.s300,
      children: <Widget>[
        ExcludeSemantics(
          child: Icon(icon, size: AppSizes.iconCompact, color: foreground),
        ),
        Expanded(
          child: Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: colors.textPrimary),
          ),
        ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadii.small),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s300),
        child: actionLabel == null
            ? message
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.s300,
                children: <Widget>[
                  message,
                  Padding(
                    // Alineado con el texto, no con el icono.
                    padding: EdgeInsets.only(
                      left: largeText
                          ? 0
                          : AppSizes.iconCompact + AppSpacing.s300,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppButton(
                        label: actionLabel,
                        variant: AppButtonVariant.outline,
                        size: AppButtonSize.medium,
                        expand: largeText,
                        onPressed: onAction,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
