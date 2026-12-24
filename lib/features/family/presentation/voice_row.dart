import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// "2:34", the same duration format as the story cards.
String voiceDuration(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// One story of a person (artboard PersonSheet): an olive-tint play button,
/// the title and one line under it, and the duration at the end. With
/// [avatarName] the narrator's avatar stands in for the play button.
class VoiceRow extends StatelessWidget {
  const VoiceRow({
    required this.title,
    required this.duration,
    required this.playLabel,
    required this.onPlay,
    this.meta,
    this.avatarName,
    super.key,
  });

  final String title;
  final String? meta;
  final String duration;
  final String playLabel;
  final String? avatarName;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onPlay,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: AppDimens.sm),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: '$playLabel: $title',
              child: avatarName != null
                  ? ExcludeSemantics(
                      child: PersonAvatar(
                        name: avatarName!,
                        size: AppDimens.targetMin,
                      ),
                    )
                  : Container(
                      width: AppDimens.targetMin,
                      height: AppDimens.targetMin,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        AdaptiveIcons.play(context),
                        color: scheme.primary,
                        size: AppDimens.iconMd,
                      ),
                    ),
            ),
            SizedBox(width: AppDimens.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                  if (meta != null)
                    Text(
                      meta!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: AppDimens.md),
            Text(
              duration,
              textDirection: TextDirection.ltr,
              style: AppTextStyles.caption.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
