import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

/// A Home section title (display font) with an optional [trailing] count at
/// the end ("3 new", olive 14/600).
class HomeSectionTitle extends StatelessWidget {
  const HomeSectionTitle({required this.title, this.trailing, super.key});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: AppTextStyles.sectionTitle(
                arabic: arabic,
              ).copyWith(color: scheme.onSurface),
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            maxLines: 1,
            style: AppTextStyles.newCount(
              arabic: arabic,
            ).copyWith(color: scheme.primary),
          ),
      ],
    );
  }
}
