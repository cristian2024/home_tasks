import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

/// Campos cortos en la misma línea. Con texto grande, uno debajo del otro: en
/// una parte de la pantalla se partirían las palabras de sus etiquetas.
class FieldRow extends StatelessWidget {
  const FieldRow({super.key, required this.children, this.spacing = AppSpacing.s300});

  final List<Widget> children;

  /// Separación entre campos en la misma línea.
  final double spacing;

  static const double _maxScaleSideBySide = 1.3;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(1) > _maxScaleSideBySide) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: AppSpacing.md, children: children);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: spacing,
      children: <Widget>[for (final Widget child in children) Expanded(child: child)],
    );
  }
}
