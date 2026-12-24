import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/ui/elder_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// One story on the elder listen screen.
class ElderStoryItem {
  const ElderStoryItem({
    required this.id,
    required this.title,
    required this.narrator,
    required this.duration,
    this.isNew = false,
    this.playing = false,
    this.progress,
    this.failed = false,
  });

  final String id;
  final String title;
  final String narrator;
  final Duration duration;
  final bool isNew;
  final bool playing;

  /// 0 to 1 for the story that is loaded, else null (no bar).
  final double? progress;
  final bool failed;
}

/// Very large cards, one tap plays or pauses. Pure display.
class ElderListenView extends StatelessWidget {
  const ElderListenView({
    required this.items,
    required this.onBack,
    required this.onTap,
    this.loading = false,
    this.failed = false,
    this.offline = false,
    this.onRetry,
    super.key,
  });

  final List<ElderStoryItem> items;
  final VoidCallback onBack;
  final ValueChanged<String> onTap;
  final bool loading;
  final bool failed;
  final bool offline;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return ElderScaffold(
      backLabel: s.elderBack,
      onBack: onBack,
      children: [
        Semantics(
          header: true,
          child: Text(
            s.elderListenTitle,
            style: AppTextStyles.elderGreeting.copyWith(
              color: scheme.onSurface,
            ),
          ),
        ),
        if (offline) ElderMessage(s.elderOffline),
        if (loading)
          ElderMessage(s.elderLoading)
        else if (failed) ...[
          ElderMessage(s.elderLoadFailed),
          ElderButton(
            key: const Key('elder_retry'),
            label: s.elderTryAgain,
            onPressed: onRetry,
          ),
        ] else if (items.isEmpty)
          ElderMessage(s.elderEmpty)
        else
          for (final item in items)
            _StoryCard(item: item, onTap: () => onTap(item.id)),
      ],
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.item, required this.onTap});

  final ElderStoryItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final hk = context.hk;
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context);
    final d = item.duration;
    final time = localizedDigits(
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}',
      locale,
    );
    return MergeSemantics(
      key: Key('elder_story_${item.id}'),
      child: AppPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimens.radiusLg),
        color: scheme.surface,
        border: BorderSide(color: hk.line, width: 2),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: AppDimens.elderTarget),
          child: Padding(
            padding: EdgeInsets.all(AppDimens.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppDimens.sm,
              children: [
                if (item.isNew)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: hk.record,
                        borderRadius: BorderRadius.circular(
                          AppDimens.radiusPill,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: AppDimens.md),
                        child: Text(
                          s.elderNewBadge,
                          style: AppTextStyles.elderHint.copyWith(
                            color: hk.onRecord,
                          ),
                        ),
                      ),
                    ),
                  ),
                Row(
                  spacing: AppDimens.md,
                  children: [
                    Icon(
                      item.playing
                          ? AdaptiveIcons.pause(context)
                          : AdaptiveIcons.play(context),
                      size: AppDimens.iconMd * 2,
                      color: scheme.primary,
                      semanticLabel: item.playing
                          ? s.saveStoryPauseListen
                          : s.saveStoryPlay,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: AppTextStyles.elderTitle.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          Text(
                            '${item.narrator} · $time',
                            style: AppTextStyles.elderBody.copyWith(
                              color: hk.inkSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (item.progress != null)
                  ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: item.progress,
                      backgroundColor: context.hk.line,
                      minHeight: AppDimens.elderProgress,
                      borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                    ),
                  ),
                if (item.failed)
                  ElderMessage(s.elderPlayFailed, color: scheme.error),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
