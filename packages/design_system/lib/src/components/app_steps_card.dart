import 'package:flutter/material.dart';

import '../tokens/app_icons.dart';
import '../tokens/app_sizes.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_text_scale.dart';
import '../tokens/app_theme_colors.dart';
import 'app_button.dart';
import 'app_card.dart';

/// Tarjeta con los pasos numerados de algo que se hace fuera de la app, y las
/// acciones para seguirlos: [actionLabel], la principal, y [secondaryLabel],
/// solo texto. Con el texto grande, las acciones se apilan.
class AppStepsCard extends StatelessWidget {
  const AppStepsCard({
    super.key,
    required this.icon,
    required this.title,
    required this.steps,
    required this.actionLabel,
    required this.onAction,
    this.actionIcon = AppIcons.share,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final List<String> steps;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;

  /// Texto de la segunda acción. Sin él, solo hay una.
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final String? secondaryLabel = this.secondaryLabel;
    final Widget action = AppButton(
      label: actionLabel,
      icon: actionIcon,
      variant: AppButtonVariant.secondary,
      size: AppButtonSize.medium,
      expand: true,
      onPressed: onAction,
    );
    final Widget? secondary = secondaryLabel == null
        ? null
        : AppButton(
            label: secondaryLabel,
            variant: AppButtonVariant.text,
            size: AppButtonSize.medium,
            onPressed: onSecondary,
          );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.s300,
        children: <Widget>[
          Row(
            spacing: AppSpacing.s300,
            children: <Widget>[
              ExcludeSemantics(
                child: Icon(
                  icon,
                  color: AppThemeColors.of(context).textSecondary,
                ),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            ],
          ),
          for (final (int index, String step) in steps.indexed)
            _Step(number: index + 1, text: step),
          if (secondary == null)
            action
          else if (AppTextScale.isLarge(context)) ...<Widget>[
            action,
            secondary,
          ] else
            Row(
              spacing: AppSpacing.sm,
              children: <Widget>[
                Expanded(child: action),
                secondary,
              ],
            ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final AppThemeColors colors = AppThemeColors.of(context);
    final TextTheme textTheme = Theme.of(context).textTheme;
    // El círculo crece con el texto para que el número no se salga.
    final double size = MediaQuery.textScalerOf(
      context,
    ).scale(AppSizes.iconMedium);
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: <Widget>[
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.bgBrandSubtle,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: textTheme.labelMedium?.copyWith(color: colors.textBrand),
            ),
          ),
          Expanded(
            child: Padding(
              // Centra la primera línea con el círculo.
              padding: const EdgeInsets.only(top: AppSpacing.s50),
              child: Text(text, style: textTheme.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }
}
