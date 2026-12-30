import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The search field: a solid `surface` pill with a `line` border (olive
/// while focused), at least 48 high, with a clear button at the end once
/// there is text. A tap anywhere outside the pill closes the keyboard.
class AppSearchField extends StatefulWidget {
  const AppSearchField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.clearLabel,
    required this.onClear,
    this.onChanged,
    this.onSubmitted,
    this.maxLength,
    this.autofocus = false,
    super.key,
  });

  final TextEditingController controller;

  /// The accessibility name of the field.
  final String label;
  final String hint;

  /// The clear button's tooltip.
  final String clearLabel;
  final VoidCallback onClear;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int? maxLength;
  final bool autofocus;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final radius = BorderRadius.circular(AppDimens.radiusPill);
    final style = AppTextStyles.searchInput(arabic: arabic);
    const none = InputBorder.none;
    // The whole pill belongs to the field, so the clear button does not
    // count as a tap outside and the keyboard stays.
    return TextFieldTapRegion(
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (value) => setState(() => _focused = value),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: radius,
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: _focused ? scheme.primary : hk.line,
                width: _focused ? 2 : 1.5,
              ),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: AppDimens.searchFieldHeight,
              ),
              child: Row(
                children: [
                  SizedBox(width: AppDimens.lg),
                  Icon(
                    AdaptiveIcons.search(context),
                    size: AppDimens.searchIcon,
                    color: hk.inkSoft,
                  ),
                  SizedBox(width: AppDimens.cardGapH),
                  Expanded(
                    child: Semantics(
                      label: widget.label,
                      child: TextField(
                        key: const Key('search_field'),
                        controller: widget.controller,
                        autofocus: widget.autofocus,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.search,
                        maxLength: widget.maxLength,
                        maxLengthEnforcement: MaxLengthEnforcement.enforced,
                        onChanged: widget.onChanged,
                        onSubmitted: widget.onSubmitted,
                        onTapOutside: (_) =>
                            FocusManager.instance.primaryFocus?.unfocus(),
                        style: style.copyWith(color: scheme.onSurface),
                        cursorColor: scheme.primary,
                        decoration: InputDecoration(
                          isDense: true,
                          filled: false,
                          border: none,
                          enabledBorder: none,
                          focusedBorder: none,
                          counterText: '',
                          hintText: widget.hint,
                          hintMaxLines: 1,
                          hintStyle: style.copyWith(color: hk.inkSoft),
                          contentPadding: EdgeInsets.symmetric(
                            vertical: AppDimens.md,
                          ),
                        ),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: widget.controller,
                    builder: (context, value, _) => value.text.isEmpty
                        ? SizedBox(width: AppDimens.lg)
                        : IconButton(
                            key: const Key('search_clear_button'),
                            tooltip: widget.clearLabel,
                            icon: Icon(
                              AdaptiveIcons.close(context),
                              size: AppDimens.searchIcon,
                            ),
                            color: scheme.onSurface,
                            onPressed: widget.onClear,
                            style: IconButton.styleFrom(
                              fixedSize: Size.square(
                                AppDimens.searchFieldHeight,
                              ),
                              splashFactory: context.isCupertino
                                  ? NoSplash.splashFactory
                                  : null,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
