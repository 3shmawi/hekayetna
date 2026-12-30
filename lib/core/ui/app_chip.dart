import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_glass.dart';
import 'package:flutter/material.dart';

/// How a selected [AppChip] looks.
enum AppChipStyle {
  /// Person and topic pickers: `olive` border on `olive-tint`.
  choice,

  /// The feed's filter row (artboard Main): selected is filled with `ink`
  /// and its label is `sand`.
  filter,

  /// Topic tags (artboard Family `.tchip`): `sand` fill, `line` border,
  /// 40 high; the tap area stays 48.
  topic,

  /// Search's filter row: [filter]'s selected look on a glass pill, 40 high
  /// with a 48 tap area.
  glass,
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
    final glass = style == AppChipStyle.glass;
    final filter = style == AppChipStyle.filter || glass;
    final topic = style == AppChipStyle.topic;
    final small = topic || glass;
    final glassLook = glass && !AppGlass.isLite(context)
        ? AppGlass.card(context)
        : null;
    final filled = selected && filter;
    final background = !selected
        ? (topic ? context.hk.sand : glassLook?.fill ?? scheme.surface)
        : filled
        ? scheme.onSurface
        : scheme.primaryContainer;
    final borderColor = !selected
        ? glassLook?.border ?? scheme.outlineVariant
        : filled
        ? scheme.onSurface
        : scheme.primary;
    final foreground = !selected
        ? (filter || topic ? scheme.onSurface : scheme.onSurfaceVariant)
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
          child: _TapArea(
            enabled: small,
            child: Container(
              constraints: BoxConstraints(
                minHeight: small
                    ? AppDimens.topicChipHeight
                    : filter
                    ? AppDimens.chipHeight
                    : AppDimens.targetMin,
              ),
              // `.hk-chip`: with an avatar the pill hugs it (4px at its side).
              padding: EdgeInsetsDirectional.fromSTEB(
                topic
                    ? AppDimens.md + 2
                    : leading == null
                    ? AppDimens.lg
                    : AppDimens.xs,
                filter || topic ? 0 : AppDimens.xs,
                topic ? AppDimens.md + 2 : AppDimens.lg,
                filter || topic ? 0 : AppDimens.xs,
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
                        style:
                            (glass
                                    ? AppTextStyles.tag
                                    : filter || topic
                                    ? AppTextStyles.chip
                                    : AppTextStyles.label)
                                .copyWith(color: foreground),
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
      ),
    );
  }
}

/// Keeps a 40-high chip's tap area at 48 (centred, never taller to the eye).
class _TapArea extends StatelessWidget {
  const _TapArea({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: AppDimens.targetMin),
      child: Center(widthFactor: 1, child: child),
    );
  }
}
