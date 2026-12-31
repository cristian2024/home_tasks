import 'package:flutter/material.dart';

import '../tokens/app_sizes.dart';
import '../tokens/app_theme_colors.dart';
import 'app_focus_ring.dart';

/// Fila que activa o desactiva algo, con un interruptor a la derecha y una
/// ayuda opcional debajo del título.
///
/// Toda la fila responde al toque y los lectores de pantalla la leen como un
/// solo interruptor. Con el foco del teclado, lleva el anillo por dentro.
class AppSwitchTile extends StatefulWidget {
  const AppSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;

  /// Ayuda (p. ej. «Cajas, cajones, estantes…»).
  final String? subtitle;
  final bool value;

  /// Recibe el valor nuevo; `null` desactiva la fila.
  final ValueChanged<bool>? onChanged;

  @override
  State<AppSwitchTile> createState() => _AppSwitchTileState();
}

class _AppSwitchTileState extends State<AppSwitchTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final AppThemeColors colors = AppThemeColors.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String? subtitle = widget.subtitle;
    final bool enabled = widget.onChanged != null;
    final Color titleColor = enabled ? colors.textPrimary : colors.textDisabled;
    return AppFocusRing.when(
      focused: _focused,
      child: SwitchTheme(
        data: SwitchTheme.of(context).copyWith(
          trackOutlineWidth: const WidgetStatePropertyAll<double>(AppSizes.strokeThin),
        ),
        child: SwitchListTile(
          title: Text(widget.title, style: textTheme.bodyMedium?.copyWith(color: titleColor)),
          // Desactivada, la ayuda debe seguir legible.
          subtitle: subtitle == null
              ? null
              : Text(subtitle, style: textTheme.bodySmall?.copyWith(color: colors.textSecondary)),
          value: widget.value,
          onChanged: widget.onChanged,
          onFocusChange: (bool focused) => setState(() => _focused = focused),
          thumbColor: _SwitchColor(selected: colors.textOnBrand, unselected: colors.textTertiary, disabled: colors.textDisabled),
          trackColor: _SwitchColor(
            selected: colors.actionPrimaryDefault,
            unselected: colors.bgSurfaceSunken,
            disabled: colors.bgDisabled,
          ),
          trackOutlineColor: _SwitchColor(
            selected: colors.actionPrimaryDefault,
            unselected: colors.borderStrong,
            disabled: colors.borderDisabled,
          ),
        ),
      ),
    );
  }
}

/// Color de una parte del interruptor según su estado.
class _SwitchColor extends WidgetStateProperty<Color> {
  _SwitchColor({required this.selected, required this.unselected, required this.disabled});

  final Color selected;
  final Color unselected;
  final Color disabled;

  @override
  Color resolve(Set<WidgetState> states) {
    if (states.contains(WidgetState.disabled)) {
      return disabled;
    }
    return states.contains(WidgetState.selected) ? selected : unselected;
  }
}
