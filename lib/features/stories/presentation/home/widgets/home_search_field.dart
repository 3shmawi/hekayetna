import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The 44 glass search pill. The whole pill is one button that opens the
/// search page (the tap area is 48 high).
class HomeSearchField extends StatelessWidget {
  const HomeSearchField({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hint = context.l10n.homeSearchHint;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final radius = BorderRadius.circular(AppDimens.radiusPill);
    return Semantics(
      button: true,
      label: hint,
      onTap: onTap,
      excludeSemantics: true,
      child: AppPressable(
        key: const Key('home_search_field'),
        onTap: onTap,
        borderRadius: radius,
        child: SizedBox(
          height: AppDimens.targetMin,
          child: Center(
            child: GlassSurface(
              radius: radius,
              child: SizedBox(
                height: AppDimens.searchHeight,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppDimens.lg),
                  child: Row(
                    children: [
                      Icon(
                        AdaptiveIcons.search(context),
                        size: AppDimens.iconSm,
                        color: context.hk.inkSoft,
                      ),
                      SizedBox(width: AppDimens.cardGapH),
                      Expanded(
                        child: Text(
                          hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.homeBody(
                            arabic: arabic,
                          ).copyWith(color: context.hk.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
