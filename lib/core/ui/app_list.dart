import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

// Design System list building blocks: a surface card, rows grouped on one
// card with hairlines between them, and a 64px row (leading, title,
// caption, trailing). Wrap a row in AppPressable to make it tappable.

/// A Design System surface card: `surface`, hairline border, `radius-lg`,
/// the light-theme card shadow.
class AppSurface extends StatelessWidget {
  const AppSurface({required this.child, this.padding, super.key});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppDimens.radiusLg);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: radius,
        border: Border.all(color: context.hk.line),
        boxShadow: AppTheme.cardShadow(scheme.brightness),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: padding == null
              ? child
              : Padding(padding: padding!, child: child),
        ),
      ),
    );
  }
}

/// Rows grouped on one surface card, separated by hairlines.
class AppGroupCard extends StatelessWidget {
  const AppGroupCard({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final line = context.hk.line;
    return AppSurface(
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: line),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One row: avatar, name and a caption line, and an action at the end.
/// At least 64px tall so it is easy to tap.
class AppListRow extends StatelessWidget {
  const AppListRow({
    required this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.subtitleColor,
    this.wrap = false,
    super.key,
  });

  /// Long or large text goes onto more lines instead of being cut.
  final bool wrap;

  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: AppDimens.targetMin + AppDimens.lg,
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.lg,
          AppDimens.sm,
          AppDimens.sm,
          AppDimens.sm,
        ),
        child: Row(
          children: [
            leading,
            SizedBox(width: AppDimens.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: wrap ? null : 1,
                    overflow: wrap ? null : TextOverflow.ellipsis,
                    style: AppTextStyles.label.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: wrap ? null : 1,
                      overflow: wrap ? null : TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: subtitleColor ?? scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[SizedBox(width: AppDimens.sm), trailing!],
            if (trailing == null) SizedBox(width: AppDimens.sm),
          ],
        ),
      ),
    );
  }
}
