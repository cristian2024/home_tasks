import 'package:flutter/material.dart';

import '../tokens/app_sizes.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_text_scale.dart';

/// Fila con un nombre y varias acciones de icono (p. ej. una categoría que se
/// ordena, se renombra y se borra).
///
/// Las [actions], normalmente [AppIconButton], van al final de la fila. Con el
/// texto grande pasan debajo del nombre, que así no se parte.
class AppActionsTile extends StatelessWidget {
  const AppActionsTile({super.key, required this.title, required this.actions});

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final Widget name = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Text(title, style: Theme.of(context).textTheme.bodyLarge),
    );
    final Widget buttons = Wrap(children: actions);
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.minTouchTarget),
        child: AppTextScale.isLarge(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  name,
                  Align(alignment: Alignment.centerRight, child: buttons),
                ],
              )
            : Row(
                children: <Widget>[
                  Expanded(child: name),
                  buttons,
                ],
              ),
      ),
    );
  }
}
