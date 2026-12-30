import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// The Design System screen header (`.top` in hk.css), one look on iOS and
/// Android: 12px under the status bar, 16px at the sides, 8px below, a row
/// with 12px gaps. Colour is `sand` with no elevation and no divider.
///
/// Two variants, chosen by [pushed]:
/// - root (a tab): a large start-aligned title (700 26/34) and the actions
///   at the end;
/// - pushed: a leading back chevron button, then the title at 700 21/28
///   filling the row, then the actions.
///
/// An explicit [leading] replaces the back button. Actions are 48px circles
/// (`AppIconButton`) with 4px between them.
class AppHeader extends StatelessWidget {
  const AppHeader({
    required this.pushed,
    this.title,
    this.leading,
    this.actions = const [],
    this.background,
    this.titleWidget,
    super.key,
  });

  final bool pushed;
  final String? title;

  /// Fills the title's slot instead of [title] (e.g. a search field).
  final Widget? titleWidget;
  final Widget? leading;
  final List<Widget> actions;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final top = MediaQuery.paddingOf(context).top;
    final lead =
        leading ?? (pushed ? _BackButton(color: scheme.onSurface) : null);
    // Explicit on-surface colour: the default title colour turned
    // unreadable on the dark theme.
    final titleStyle =
        (pushed ? AppTextStyles.headerTitle : AppTextStyles.headline).copyWith(
          color: scheme.onSurface,
        );
    return ColoredBox(
      color: background ?? context.hk.sand,
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.lg,
          top + AppDimens.md,
          AppDimens.lg,
          AppDimens.sm,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppDimens.targetMin),
          child: Row(
            children: [
              if (lead != null) ...[lead, SizedBox(width: AppDimens.md)],
              Expanded(
                child: titleWidget != null
                    ? titleWidget!
                    : title == null
                    ? const SizedBox.shrink()
                    : Semantics(
                        header: true,
                        child: Text(
                          title!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: titleStyle,
                        ),
                      ),
              ),
              if (actions.isNotEmpty) ...[
                SizedBox(width: AppDimens.md),
                for (final (i, a) in actions.indexed) ...[
                  if (i > 0) SizedBox(width: AppDimens.xs),
                  a,
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      icon: Icon(AdaptiveIcons.back(context)),
      color: color,
      onPressed: () => Navigator.of(context).maybePop(),
      style: IconButton.styleFrom(
        fixedSize: Size.square(AppDimens.targetMin),
        splashFactory: context.isCupertino ? NoSplash.splashFactory : null,
      ),
    );
  }
}
