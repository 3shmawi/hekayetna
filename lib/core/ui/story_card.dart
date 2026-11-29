import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/person_avatar.dart';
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: radius,
        border: Border.all(color: hk.line),
        boxShadow: AppTheme.cardShadow(scheme.brightness),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onOpen,
          borderRadius: radius,
          child: Padding(
            padding: EdgeInsets.all(AppDimens.lg),
            child: Row(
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
                      Text(
                        narratorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      // The date may be cut short; the duration never is.
                      Row(
                        children: [
                          if (dateLabel case final date?) ...[
                            Flexible(
                              child: Text(
                                date,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Text(
                              ' · ',
                              style: AppTextStyles.caption.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          Text(
                            duration,
                            textDirection: TextDirection.ltr,
                            style: AppTextStyles.caption.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (topicLabel != null || isSample) ...[
                        SizedBox(height: AppDimens.md),
                        Wrap(
                          spacing: AppDimens.sm,
                          runSpacing: AppDimens.sm,
                          children: [
                            if (topicLabel case final topic?)
                              StoryTag(label: topic),
                            if (isSample)
                              StoryTag(label: s.storySampleTag, sample: true),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(width: AppDimens.md),
                _PlayButton(onPressed: onPlay, tooltip: s.storyPlay),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The card's quick-play button: a 48px olive-tint circle with an olive
/// play icon (mirrors in Arabic).
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.onPressed, required this.tooltip});

  final VoidCallback onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.primaryContainer,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: AppDimens.targetMin,
            child: Icon(
              AdaptiveIcons.play(context),
              color: scheme.primary,
              size: AppDimens.iconMd,
            ),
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
        style: AppTextStyles.caption.copyWith(
          color: sample ? hk.onGold : scheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
