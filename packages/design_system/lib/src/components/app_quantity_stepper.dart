import 'package:flutter/material.dart';

import '../tokens/app_icons.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_sizes.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_theme_colors.dart';
import 'app_focus_ring.dart';

/// Control para subir y bajar una cantidad entera de una en una, sin abrir un
/// formulario: −, el valor y +.
///
/// No baja de [min]: ahí el − se desactiva. Cada toque llama a [onChanged] con
/// el valor nuevo; quien lo usa decide cuándo guardarlo.
///
/// Los lectores de pantalla leen el valor como un control ajustable
/// ([semanticLabel] y el valor, que se anuncia al cambiar), además de los dos
/// botones. Con el foco del teclado en uno de ellos, el control lleva el
/// anillo por dentro.
class AppQuantityStepper extends StatelessWidget {
  const AppQuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
    required this.decreaseTooltip,
    required this.increaseTooltip,
    this.format = _plain,
    this.semanticFormat,
    this.min = 0,
  }) : assert(value >= min);

  final int value;

  /// Recibe el valor nuevo; `null` desactiva el control.
  final ValueChanged<int>? onChanged;

  /// Qué se cuenta (p. ej. «Cantidad»).
  final String semanticLabel;

  /// Etiquetas de los botones (p. ej. «Quitar una» y «Añadir una»).
  final String decreaseTooltip;
  final String increaseTooltip;

  /// Texto de un valor (p. ej. «12 pilas»). Por defecto, solo el número.
  final String Function(int value) format;

  /// Cómo lo leen los lectores de pantalla, si debe ser distinto de [format]
  /// (p. ej. «0 pilas, agotado»).
  final String Function(int value)? semanticFormat;

  final int min;

  static const double _minValueWidth = 56.0;

  static String _plain(int value) => '$value';

  @override
  Widget build(BuildContext context) {
    final AppThemeColors colors = AppThemeColors.of(context);
    final ValueChanged<int>? onChanged = this.onChanged;
    final String Function(int value) spoken = semanticFormat ?? format;
    final int increased = value + 1;
    final int decreased = value - 1;
    final VoidCallback? onIncrease = onChanged == null ? null : () => onChanged(increased);
    final VoidCallback? onDecrease = onChanged == null || value <= min ? null : () => onChanged(decreased);
    final BorderRadius borderRadius = BorderRadius.circular(AppRadii.small);
    return AppFocusRing(
      borderRadius: borderRadius,
      position: AppFocusRingPosition.inside,
      child: Material(
        color: colors.bgSurface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: BorderSide(color: colors.borderStrong, width: AppSizes.strokeThin),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _StepButton(icon: AppIcons.minus, tooltip: decreaseTooltip, onPressed: onDecrease),
            Flexible(
              child: Semantics(
                container: true,
                excludeSemantics: true,
                liveRegion: true,
                label: semanticLabel,
                value: spoken(value),
                increasedValue: onIncrease == null ? null : spoken(increased),
                decreasedValue: onDecrease == null ? null : spoken(decreased),
                onIncrease: onIncrease,
                onDecrease: onDecrease,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: _minValueWidth),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                    child: Text(
                      format(value),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: colors.textPrimary),
                    ),
                  ),
                ),
              ),
            ),
            _StepButton(icon: AppIcons.plus, tooltip: increaseTooltip, onPressed: onIncrease),
          ],
        ),
      ),
    );
  }
}

/// Botón de 48 × 48 a sangre dentro del control.
class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppThemeColors colors = AppThemeColors.of(context);
    return IconButton(
      icon: Icon(icon, size: AppSizes.iconMedium),
      tooltip: tooltip,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppSizes.minTouchTarget),
        foregroundColor: colors.textPrimary,
        disabledForegroundColor: colors.textDisabled,
        shape: const RoundedRectangleBorder(),
      ),
      onPressed: onPressed,
    );
  }
}
