import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Elder screens never go below the spec's text sizes: a smaller system font
/// setting is ignored, a bigger one still applies.
Widget elderTextScale(Widget child) =>
    MediaQuery.withClampedTextScaling(minScaleFactor: 1, child: child);

/// The elder screens' page: one scrolling column (nothing clips at 200%
/// text) with an optional big Back row on top.
class ElderScaffold extends StatelessWidget {
  const ElderScaffold({
    required this.children,
    this.backLabel,
    this.onBack,
    super.key,
  });

  final List<Widget> children;
  final String? backLabel;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => elderTextScale(
    AppScaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppDimens.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppDimens.lg,
            children: [
              if (onBack != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ElderButton(
                    key: const Key('elder_back'),
                    label: backLabel!,
                    icon: AdaptiveIcons.back(context),
                    style: ElderButtonStyle.quiet,
                    expand: false,
                    onPressed: onBack,
                  ),
                ),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}

enum ElderButtonStyle { record, primary, outline, quiet }

/// A very large button: at least 72 high, the label wraps and the button
/// grows. [large] stacks a big icon over the label (the two home buttons).
class ElderButton extends StatelessWidget {
  const ElderButton({
    required this.label,
    required this.onPressed,
    this.style = ElderButtonStyle.primary,
    this.icon,
    this.hint,
    this.minHeight,
    this.large = false,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final ElderButtonStyle style;
  final IconData? icon;

  /// A second line under the label (the question of the week).
  final String? hint;
  final double? minHeight;
  final bool large;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final (background, foreground, border) = switch (style) {
      ElderButtonStyle.record => (hk.record, hk.onRecord, null),
      ElderButtonStyle.primary => (hk.fill, hk.onFill, null),
      ElderButtonStyle.outline => (
        scheme.surface,
        scheme.onSurface,
        BorderSide(color: hk.line, width: 2),
      ),
      ElderButtonStyle.quiet => (null, scheme.onSurface, null),
    };
    final ink = onPressed == null ? hk.inkSoft : foreground;
    final fill = onPressed == null && background != null
        ? Color.alphaBlend(scheme.onSurface.withValues(alpha: 0.12), hk.sand)
        : background;
    final text = Text(
      label,
      textAlign: large ? TextAlign.center : null,
      style: (large ? AppTextStyles.elderButton : AppTextStyles.elderTitle)
          .copyWith(color: ink),
    );
    final glyph = icon == null
        ? null
        : Icon(
            icon,
            size: large ? AppDimens.elderIcon : AppDimens.iconMd * 1.5,
            color: ink,
          );
    final content = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: minHeight ?? AppDimens.elderTarget,
        minWidth: AppDimens.elderTarget,
      ),
      child: Padding(
        padding: EdgeInsets.all(AppDimens.lg),
        child: large
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: AppDimens.sm,
                children: [
                  ?glyph,
                  text,
                  if (hint != null)
                    Text(
                      hint!,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.elderBody.copyWith(color: ink),
                    ),
                ],
              )
            : Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: AppDimens.md,
                children: [
                  ?glyph,
                  Flexible(child: text),
                ],
              ),
      ),
    );
    final button = MergeSemantics(
      child: AppPressable(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppDimens.radiusLg),
        color: fill,
        border: border,
        child: content,
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// A big line of text for the loading, empty, error and offline states.
class ElderMessage extends StatelessWidget {
  const ElderMessage(this.text, {this.color, super.key});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: AppTextStyles.elderBody.copyWith(
      color: color ?? Theme.of(context).colorScheme.onSurface,
    ),
  );
}
