import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_pressable.dart';
import 'package:family_stories/core/ui/app_theme_link.dart';
import 'package:flutter/material.dart';

/// The app's three buttons (Design System card): primary for the one action
/// a screen exists for, secondary for the alternative, destructive for
/// delete, record for the recording flow. Height 56, radius md, label
/// **never wraps** (single line, ellipsis). `busy` shows a small progress
/// indicator and keeps the width.
class AppButton extends StatelessWidget {
  const AppButton.primary({
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
    this.busy = false,
    this.wrap = false,
    this.horizontalPadding,
    super.key,
  }) : destructive = false,
       color = null,
       _kind = _Kind.primary;

  const AppButton.secondary({
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
    this.busy = false,
    this.wrap = false,
    this.color,
    this.horizontalPadding,
    super.key,
  }) : destructive = false,
       _kind = _Kind.secondary;

  const AppButton.destructive({
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
    this.busy = false,
    this.wrap = false,
    super.key,
  }) : destructive = false,
       color = null,
       horizontalPadding = null,
       _kind = _Kind.destructive;

  /// Terracotta: the recording flow only.
  const AppButton.record({
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
    this.busy = false,
    this.wrap = false,
    super.key,
  }) : destructive = false,
       color = null,
       horizontalPadding = null,
       _kind = _Kind.record;

  /// Low-emphasis action: no fill, no border, just a label (and optional
  /// icon) in the primary colour (error colour when [destructive]). For
  /// links and secondary or cancel actions next to a primary button.
  /// 48 high (the tap target), hugs its content by default.
  const AppButton.text({
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = false,
    this.busy = false,
    this.wrap = false,
    this.destructive = false,
    this.color,
    super.key,
  }) : horizontalPadding = null,
       _kind = _Kind.text;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final bool busy;

  /// A long label wraps onto more lines and the button grows, instead of
  /// one line cut with an ellipsis. Only for buttons in a scrolling column:
  /// the default keeps the fixed height that Row/Expanded layouts need.
  final bool wrap;

  /// Only for [AppButton.text]: paint the label in the error colour.
  final bool destructive;

  /// For [AppButton.text] and [AppButton.secondary]: the label colour.
  final Color? color;

  /// Primary and secondary only: the space at each side of the content,
  /// 24 by default. A pair of buttons sharing a row on a phone may use 16.
  final double? horizontalPadding;
  final _Kind _kind;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    if (_kind == _Kind.text) return _buildText(context, scheme);
    final (background, foreground, border) = switch (_kind) {
      _Kind.primary => (hk.fill, hk.onFill, null),
      _Kind.secondary => (
        Colors.transparent,
        color ?? LinkColor.of(context),
        BorderSide(color: scheme.outlineVariant),
      ),
      _Kind.destructive => (scheme.errorContainer, scheme.error, null),
      _Kind.record => (hk.record, hk.onRecord, null),
      _Kind.text => (Colors.transparent, scheme.primary, null),
    };
    final enabled = !busy && onPressed != null;
    // A disabled filled button is a quiet neutral chip with readable
    // text, not the brand fill at half strength (that was ~2:1 in light).
    final fill = enabled
        ? background
        : busy
        ? background.withValues(alpha: 0.85)
        : _kind == _Kind.secondary
        ? background.withValues(alpha: 0.5)
        : Color.alphaBlend(scheme.onSurface.withValues(alpha: 0.12), hk.sand);
    final ink = enabled || busy
        ? foreground
        : _kind == _Kind.secondary
        ? foreground.withValues(alpha: 0.6)
        : hk.inkSoft;
    final content = ConstrainedBox(
      constraints: wrap
          ? BoxConstraints(minHeight: AppDimens.buttonHeight)
          : BoxConstraints.tightFor(height: AppDimens.buttonHeight),
      child: Center(
        widthFactor: expand ? null : 1,
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: horizontalPadding ?? AppDimens.xl,
            vertical: wrap ? AppDimens.sm : 0,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Busy: a clear spinner next to the (still readable) label.
              if (busy) ...[
                SizedBox.square(
                  dimension: AppDimens.iconMd,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: AlwaysStoppedAnimation(foreground),
                  ),
                ),
                SizedBox(width: AppDimens.sm),
              ] else if (icon != null) ...[
                Icon(icon, size: AppDimens.iconMd, color: ink),
                SizedBox(width: AppDimens.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: wrap ? TextAlign.center : null,
                  maxLines: wrap ? null : 1,
                  overflow: wrap ? null : TextOverflow.ellipsis,
                  style: AppTextStyles.label.copyWith(color: ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final button = AppPressable(
      onTap: enabled ? onPressed : null,
      borderRadius: BorderRadius.circular(AppDimens.radiusMd),
      color: fill,
      border: border,
      child: content,
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }

  Widget _buildText(BuildContext context, ColorScheme scheme) {
    final enabled = !busy && onPressed != null;
    final base = color ?? (destructive ? scheme.error : scheme.primary);
    final ink = onPressed == null && !busy
        ? scheme.onSurface.withValues(alpha: 0.38)
        : base;
    final content = ConstrainedBox(
      constraints: wrap
          ? BoxConstraints(minHeight: AppDimens.targetMin)
          : BoxConstraints.tightFor(height: AppDimens.targetMin),
      child: Center(
        widthFactor: expand ? null : 1,
        child: Padding(
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: AppDimens.md,
            vertical: wrap ? AppDimens.xs : 0,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy) ...[
                SizedBox.square(
                  dimension: AppDimens.iconMd,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: AlwaysStoppedAnimation(base),
                  ),
                ),
                SizedBox(width: AppDimens.sm),
              ] else if (icon != null) ...[
                Icon(icon, size: AppDimens.iconMd, color: ink),
                SizedBox(width: AppDimens.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: wrap ? TextAlign.center : null,
                  maxLines: wrap ? null : 1,
                  overflow: wrap ? null : TextOverflow.ellipsis,
                  style: AppTextStyles.label.copyWith(color: ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final button = AppPressable(
      onTap: enabled ? onPressed : null,
      borderRadius: BorderRadius.circular(AppDimens.radiusPill),
      child: content,
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

enum _Kind { primary, secondary, destructive, record, text }
