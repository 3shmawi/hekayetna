import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_motion.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The Design System text field: a label above, a surface-filled box with a
/// 1.5 line border that turns olive (2) on focus and error-colored on
/// error, and the error text below. Looks the same on both platforms.
class AppTextField extends StatefulWidget {
  const AppTextField({
    required this.label,
    required this.controller,
    this.hint,
    this.errorText,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.inputFormatters,
    this.textDirection,
    this.obscureText = false,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.autofocus = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.fieldKey,
    this.prefixIcon,
    this.trailing,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? errorText;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;

  /// The direction of the typed text alone (digits are left to right).
  final TextDirection? textDirection;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;

  /// Focus the field (and open the keyboard) when it first appears.
  final bool autofocus;
  final bool autocorrect;
  final bool enableSuggestions;

  /// The key of the inner [TextField], for tests and automation.
  final Key? fieldKey;
  final IconData? prefixIcon;
  final Widget? trailing;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final hasError = widget.errorText != null;
    final borderColor = hasError
        ? scheme.error
        : _focused
        ? scheme.primary
        : hk.line;
    final multiline = widget.maxLines != 1;
    final textStyle = AppTextStyles.body.copyWith(color: scheme.onSurface);
    const none = InputBorder.none;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(bottom: AppDimens.xs * 1.5),
          child: ExcludeSemantics(
            child: Text(
              widget.label,
              // 600 15/21 in ink, as the artboard's label.
              style: AppTextStyles.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (value) => setState(() => _focused = value),
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.fast),
            curve: AppMotion.standard,
            constraints: BoxConstraints(minHeight: AppDimens.buttonHeight),
            decoration: BoxDecoration(
              // surface-raised
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppDimens.radiusMd),
              border: Border.all(
                color: borderColor,
                width: _focused || hasError ? 2 : 1.5,
              ),
            ),
            child: Row(
              crossAxisAlignment: multiline
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                if (widget.prefixIcon != null)
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: AppDimens.lg,
                      top: multiline ? AppDimens.lg : 0,
                    ),
                    child: Icon(
                      widget.prefixIcon,
                      color: hk.inkSoft,
                      size: AppDimens.iconMd,
                    ),
                  ),
                Expanded(
                  child: Semantics(
                    label: widget.label,
                    child: TextField(
                      key: widget.fieldKey,
                      controller: widget.controller,
                      enabled: widget.enabled,
                      autofocus: widget.autofocus,
                      autocorrect: widget.autocorrect,
                      enableSuggestions: widget.enableSuggestions,
                      obscureText: widget.obscureText,
                      keyboardType: widget.keyboardType,
                      textInputAction: widget.textInputAction,
                      textCapitalization: widget.textCapitalization,
                      autofillHints: widget.autofillHints,
                      inputFormatters: widget.inputFormatters,
                      textDirection: widget.textDirection,
                      maxLines: widget.maxLines,
                      maxLength: widget.maxLength,
                      maxLengthEnforcement: MaxLengthEnforcement.enforced,
                      onChanged: widget.onChanged,
                      onSubmitted: widget.onSubmitted,
                      style: textStyle,
                      cursorColor: scheme.primary,
                      decoration: InputDecoration(
                        filled: false,
                        border: none,
                        enabledBorder: none,
                        focusedBorder: none,
                        disabledBorder: none,
                        errorBorder: none,
                        focusedErrorBorder: none,
                        counterText: '',
                        hintText: widget.hint,
                        hintStyle: textStyle.copyWith(color: hk.inkSoft),
                        contentPadding: EdgeInsetsDirectional.symmetric(
                          horizontal: AppDimens.lg,
                          vertical: AppDimens.md,
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.trailing != null) widget.trailing!,
              ],
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: AppDimens.xs,
              top: AppDimens.xs,
            ),
            child: Semantics(
              liveRegion: true,
              child: Text(
                widget.errorText!,
                style: AppTextStyles.caption.copyWith(color: scheme.error),
              ),
            ),
          ),
      ],
    );
  }
}
