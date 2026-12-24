import 'dart:async';

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/prompts/data/prompt_flag.dart';
import 'package:family_stories/features/prompts/data/prompt_library_loader.dart';
import 'package:family_stories/features/prompts/domain/prompt_logic.dart';
import 'package:family_stories/features/prompts/presentation/prompts_providers.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The feed's question of the week (spec 07, section 4). Same question for
/// everyone in the same ISO week, for the relative who has told the most
/// stories. Renders nothing with the flag off or when there is nobody or
/// nothing to ask.
class WeeklyPromptCard extends ConsumerStatefulWidget {
  const WeeklyPromptCard({this.glass = false, super.key});

  /// The Home v2 look (spec 11): a glass card with an olive title, the
  /// question, a terracotta outlined record button and a "More questions"
  /// link. Off: the olive card of the old feed.
  final bool glass;

  @override
  ConsumerState<WeeklyPromptCard> createState() => _WeeklyPromptCardState();
}

class _WeeklyPromptCardState extends ConsumerState<WeeklyPromptCard> {
  bool _shownReported = false;

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(interviewPromptsEnabledProvider).value ?? false;
    if (!enabled) return const SizedBox.shrink();
    final lib = ref.watch(promptLibraryProvider).value;
    final space = ref.watch(currentSpaceProvider).value;
    if (lib == null || space == null) {
      return const SizedBox.shrink();
    }
    final today = ref.watch(promptsClockProvider)();

    final persons = ref.watch(personsProvider(space.id)).value ?? const [];
    final stories =
        ref.watch(storyFeedProvider(const StoryFilter())).value ??
        const <Story>[];
    final people = orderAsking([
      for (final p in persons)
        if (!isRemembered(p))
          AskablePerson(
            id: p.id,
            name: p.fullName,
            storyCount: stories
                .where((s) => s.narratorIds.contains(p.id))
                .length,
          ),
    ]);
    if (people.isEmpty) return const SizedBox.shrink();
    final who = people.first;
    final answered = ref.watch(answeredPromptsProvider(who.id)).keys.toSet();
    final prompt = weeklyPrompt([
      for (final p in lib.prompts)
        if (!answered.contains(p.id)) p,
    ], today);
    if (prompt == null) return const SizedBox.shrink();

    if (!_shownReported) {
      _shownReported = true;
      unawaited(ref.read(promptEventsProvider)('weekly_prompt_shown'));
    }
    final s = context.l10n;
    final lang = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    final text = prompt.text(lang);
    final q = text.question;
    final q1 = lang == 'en' && q.length > 1 && q[1] == q[1].toLowerCase()
        ? q[0].toLowerCase() + q.substring(1)
        : q;
    void record() {
      ref.read(settingsControllerProvider.notifier).setLastNarrator(who.id);
      unawaited(ref.read(promptEventsProvider)('weekly_prompt_recorded'));
      context.go(
        Uri(
          path: AppRoutes.record,
          queryParameters: {'topic': prompt.topic, 'prompt': prompt.id},
        ).toString(),
      );
    }

    if (widget.glass) {
      return _GlassPrompt(
        title: s.promptsWeekTitle,
        question: s.promptsWeekAsk(who.name, q1),
        recordLabel: s.promptsWeekRecord,
        moreLabel: s.promptsWeekMore,
        onRecord: record,
        onMore: () => unawaited(context.push(AppRoutes.promptsFrom('home'))),
      );
    }
    // `.prompt`: olive card, radius-lg, 20px padding, 12px between rows.
    final onOlive = scheme.onPrimary;
    return DecoratedBox(
      key: const ValueKey('weekly-prompt'),
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(AppDimens.radiusLg),
      ),
      child: Padding(
        padding: EdgeInsets.all(AppDimens.promptPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.promptsWeekTitle,
              style: AppTextStyles.caption.copyWith(
                color: onOlive.withValues(alpha: 0.85),
              ),
            ),
            SizedBox(height: AppDimens.md),
            Text(
              s.promptsWeekAsk(who.name, q1),
              style: AppTextStyles.title.copyWith(color: onOlive),
            ),
            SizedBox(height: AppDimens.md),
            _PromptPill(label: s.promptsWeekRecord, onPressed: record),
          ],
        ),
      ),
    );
  }
}

/// The card's pill button (`.prompt a`): `on-olive` fill, olive text,
/// 600 15/20, at least 48 high (a long name wraps and the pill grows).
class _PromptPill extends StatelessWidget {
  const _PromptPill({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppPressable(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(AppDimens.radiusPill),
      color: scheme.onPrimary,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: AppDimens.targetMin),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppDimens.xl - AppDimens.xs,
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.pillButton.copyWith(color: scheme.primary),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Home v2 question card (Home4 `section[aria-labelledby=q-h]`).
class _GlassPrompt extends StatelessWidget {
  const _GlassPrompt({
    required this.title,
    required this.question,
    required this.recordLabel,
    required this.moreLabel,
    required this.onRecord,
    required this.onMore,
  });

  final String title;
  final String question;
  final String recordLabel;
  final String moreLabel;
  final VoidCallback onRecord;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return GlassSurface(
      key: const ValueKey('weekly-prompt'),
      radius: BorderRadius.circular(AppDimens.cardRadius),
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        AppDimens.md,
        AppDimens.lg,
        AppDimens.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                AdaptiveIcons.question(context),
                size: AppDimens.iconSm,
                color: scheme.primary,
              ),
              SizedBox(width: AppDimens.sm),
              Expanded(
                child: Text(
                  title,
                  style: AppTextStyles.newCount(
                    arabic: arabic,
                  ).copyWith(color: scheme.primary),
                ),
              ),
            ],
          ),
          SizedBox(height: AppDimens.xs),
          Text(
            question,
            style: AppTextStyles.storyTitle(
              arabic: arabic,
            ).copyWith(color: scheme.onSurface),
          ),
          SizedBox(height: AppDimens.sm),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppPressable(
                onTap: onRecord,
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                border: BorderSide(color: hk.record, width: 1.5),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: AppDimens.targetMin),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppDimens.lg),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          AdaptiveIcons.record(context),
                          size: AppDimens.iconSm,
                          color: hk.record,
                        ),
                        SizedBox(width: AppDimens.sm),
                        Text(
                          recordLabel,
                          style: AppTextStyles.newCount(
                            arabic: arabic,
                          ).copyWith(color: hk.record),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: AppDimens.xs),
              AppPressable(
                onTap: onMore,
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: AppDimens.targetMin),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppDimens.md),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        moreLabel,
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
        ],
      ),
    );
  }
}
