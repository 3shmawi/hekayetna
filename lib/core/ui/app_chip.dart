import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

/// How a selected [AppChip] looks.
enum AppChipStyle {
  /// Person and topic pickers: `olive` border on `olive-tint`.
  choice,

  /// The feed's filter row (artboard Main): selected is filled with `ink`
  /// and its label is `sand`.
  filter,
}

/// A filter/topic pill (Design System card): `line` border on `surface`.
/// Minimum height 48 so elders can tap it.
class AppChip extends StatelessWidget {
  const AppChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
    this.trailing,
    this.style = AppChipStyle.choice,
    super.key,
  });

  final AppChipStyle style;

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filled = selected && style == AppChipStyle.filter;
    final background = !selected
        ? scheme.surface
        : filled
        ? scheme.onSurface
        : scheme.primaryContainer;
    final borderColor = !selected
        ? scheme.outlineVariant
        : filled
        ? scheme.onSurface
        : scheme.primary;
    final foreground = !selected
        ? scheme.onSurfaceVariant
        : filled
        ? Theme.of(context).scaffoldBackgroundColor
        : scheme.onSurface;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppDimens.radiusPill),
          child: Container(
            constraints: BoxConstraints(minHeight: AppDimens.targetMin),
            // `.hk-chip`: with an avatar the pill hugs it (4px at its side).
            padding: EdgeInsetsDirectional.fromSTEB(
              leading == null ? AppDimens.lg : AppDimens.xs,
              AppDimens.xs,
              AppDimens.lg,
              AppDimens.xs,
            ),
            decoration: BoxDecoration(
              color: background,
              border: Border.all(color: borderColor),
              borderRadius: BorderRadius.circular(AppDimens.radiusPill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[
                  leading!,
                  SizedBox(width: AppDimens.sm),
                ],
                Flexible(
                  child: ExcludeSemantics(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.label.copyWith(color: foreground),
                    ),
                  ),
                ),
                if (trailing != null) ...[
                  SizedBox(width: AppDimens.sm),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
