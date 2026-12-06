import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The new family's Home (no stories yet): a mic, "No stories yet", the
/// three steps on a glass card and the "See questions" link.
class HomeEmptyState extends StatelessWidget {
  const HomeEmptyState({required this.onSeeQuestions, super.key});

  final VoidCallback onSeeQuestions;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final locale = Localizations.localeOf(context);
    final arabic = locale.languageCode == 'ar';
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final steps = [s.homeEmptyStep1, s.homeEmptyStep2, s.homeEmptyStep3];
    return Padding(
      padding: EdgeInsetsDirectional.only(top: AppDimens.xl + AppDimens.xs),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Container(
              width: AppDimens.emptyIcon,
              height: AppDimens.emptyIcon,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hk.recordTint,
              ),
              child: Icon(
                AdaptiveIcons.record(context),
                size: AppDimens.xxl,
                color: hk.record,
              ),
            ),
          ),
          SizedBox(height: AppDimens.section),
          Text(
            s.homeEmptyTitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle(
              arabic: arabic,
            ).copyWith(color: scheme.onSurface),
          ),
          SizedBox(height: AppDimens.xs),
          Text(
            s.homeEmptyBody,
            textAlign: TextAlign.center,
            style: AppTextStyles.homeBody(
              arabic: arabic,
            ).copyWith(color: hk.inkSoft),
          ),
          SizedBox(height: AppDimens.xl),
          SizedBox(
            width: double.infinity,
            child: GlassSurface(
              radius: BorderRadius.circular(AppDimens.cardRadius),
              padding: EdgeInsets.all(AppDimens.lg),
              child: Column(
                children: [
                  for (final (i, text) in steps.indexed) ...[
                    if (i > 0) SizedBox(height: AppDimens.md + 2),
                    _Step(number: i + 1, text: text),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(height: AppDimens.sm),
          AppPressable(
            key: const Key('home_empty_link'),
            onTap: onSeeQuestions,
            borderRadius: BorderRadius.circular(AppDimens.radiusMd),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: AppDimens.targetMin),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: AppDimens.md),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    s.homeEmptyLink,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.newCount(
                      arabic: arabic,
                    ).copyWith(color: scheme.primary),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final arabic = locale.languageCode == 'ar';
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Container(
            width: AppDimens.stepCircle,
            height: AppDimens.stepCircle,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.hk.oliveTint,
            ),
            child: Text(
              localizedDigits('$number', locale),
              style: AppTextStyles.homeSmall(
                arabic: arabic,
                weight: FontWeight.w600,
              ).copyWith(color: scheme.primary),
            ),
          ),
        ),
        SizedBox(width: AppDimens.md),
        Expanded(
          child: Padding(
            padding: EdgeInsetsDirectional.only(top: AppDimens.xs / 2),
            child: Text(
              text,
              style: AppTextStyles.homeStep(
                arabic: arabic,
              ).copyWith(color: scheme.onSurface),
            ),
          ),
        ),
      ],
    );
  }
}
