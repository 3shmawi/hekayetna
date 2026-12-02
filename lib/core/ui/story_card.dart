import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_pressable.dart';
import 'package:family_stories/core/ui/person_avatar.dart';
import 'package:family_stories/core/ui/play_pause_icon.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// One story in the feed, a person's page or search (Design System
/// StoryCard): who tells it, what it is, when it happened and how long it
/// is. The whole card opens the story; the 48px play button plays it without
/// leaving the feed. Demo content carries a gold "Sample" tag.
class StoryCard extends StatelessWidget {
  const StoryCard({
    required this.title,
    required this.narratorName,
    required this.duration,
    required this.onOpen,
    required this.onPlay,
    this.dateLabel,
    this.topicLabel,
    this.isSample = false,
    this.isPlaying = false,
    this.isLoading = false,
    super.key,
  });

  final String title;
  final String narratorName;

  /// Approximate, on purpose ("Ramadan, late 1950s").
  final String? dateLabel;

  /// Already formatted ("2:34").
  final String duration;
  final String? topicLabel;
  final bool isSample;

  /// This story is the one playing now: the play button shows pause.
  final bool isPlaying;

  /// The audio of this story is loading: the button shows a spinner.
  final bool isLoading;
  final VoidCallback onOpen;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    final s = context.l10n;
    final radius = BorderRadius.circular(AppDimens.radiusLg);
    // Shadow outside, surface inside: a shadow drawn inside the clipped card
    // greys the whole card.
    return AppPressable(
      onTap: onOpen,
      borderRadius: radius,
      color: scheme.surface,
      border: BorderSide(color: hk.line),
      shadows: AppTheme.cardShadow(scheme.brightness),
      child: Padding(
        padding: EdgeInsets.all(AppDimens.lg),
        // `.hk-card`: avatar, title and one-line meta, play button; the tags
        // sit below, under the title column.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PersonAvatar(name: narratorName),
                SizedBox(width: AppDimens.lg),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.title.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      SizedBox(height: AppDimens.xs),
                      // "Narrator · date · duration", one run of text. The
                      // duration is isolated left-to-right so "2:34" keeps
                      // its digits in order in Arabic.
                      Text(
                        [
                          narratorName,
                          ?dateLabel,
                          '\u2066$duration\u2069',
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: AppDimens.lg),
                _PlayButton(
                  onPressed: onPlay,
                  playing: isPlaying,
                  loading: isLoading,
                  tooltip: isLoading
                      ? s.loading
                      : (isPlaying ? s.storyPause : s.storyPlay),
                ),
              ],
            ),
            if (topicLabel != null || isSample) ...[
              SizedBox(height: AppDimens.md),
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: AppDimens.avatar + AppDimens.lg,
                ),
                child: Wrap(
                  spacing: AppDimens.sm,
                  runSpacing: AppDimens.sm,
                  children: [
                    if (topicLabel case final topic?) StoryTag(label: topic),
                    if (isSample)
                      StoryTag(label: s.storySampleTag, sample: true),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The card's quick-play button: a 48px olive-tint circle with an olive
/// play icon (mirrors in Arabic).
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.onPressed,
    required this.playing,
    required this.loading,
    required this.tooltip,
  });

  final VoidCallback onPressed;
  final bool playing;
  final bool loading;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: AppPressable(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppDimens.targetMin),
        color: scheme.primaryContainer,
        child: SizedBox.square(
          dimension: AppDimens.targetMin,
          child: PlayPauseIcon(
            playing: playing,
            loading: loading,
            color: scheme.primary,
            size: AppDimens.playIcon,
          ),
        ),
      ),
    );
  }
}

/// A one-line pill tag (Design System `hk-tag`): the story's topic, or the
/// gold "Sample" tag on demo content. Never wraps; long labels end in "…".
class StoryTag extends StatelessWidget {
  const StoryTag({required this.label, this.sample = false, super.key});

  final String label;
  final bool sample;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hk = context.hk;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppDimens.md,
        vertical: AppDimens.xs,
      ),
      decoration: BoxDecoration(
        color: sample ? hk.goldTint : hk.sand,
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        border: sample ? null : Border.all(color: hk.line),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.tag.copyWith(
          color: sample ? scheme.onSurface : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
