import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The Record page's header row: close, who is telling and, before a take,
/// the topic. Pure display, like the view it sits in.
class RecordHeader extends StatelessWidget {
  const RecordHeader({
    required this.narratorName,
    required this.narratorIsWoman,
    required this.draftSaved,
    required this.showTopic,
    required this.onClose,
    required this.onPickNarrator,
    required this.onPickTopic,
    this.topicLabel,
    this.topicFullLabel,
    super.key,
  });

  /// Null while nobody is chosen.
  final String? narratorName;
  final bool narratorIsWoman;

  /// The paused take is kept on the phone: says so instead of "Telling".
  final bool draftSaved;

  /// False once the take runs: the topic goes, and a chosen narrator can no
  /// longer be changed.
  final bool showTopic;
  final String? topicLabel;
  final String? topicFullLabel;
  final VoidCallback onClose;
  final VoidCallback onPickNarrator;
  final VoidCallback onPickTopic;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          AppCircleButton(
            icon: AdaptiveIcons.close(context),
            tooltip: s.recordClose,
            onPressed: onClose,
          ),
          SizedBox(width: AppDimens.sm),
          Expanded(
            child: _Who(
              name: narratorName,
              isWoman: narratorIsWoman,
              draftSaved: draftSaved,
              onTap: showTopic || narratorName == null ? onPickNarrator : null,
            ),
          ),
          if (showTopic) ...[
            SizedBox(width: AppDimens.sm),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.4),
              child: _TopicPill(
                label: topicLabel ?? s.recordTopic,
                chosen: topicLabel != null,
                fullLabel: topicFullLabel ?? topicLabel ?? s.recordTopic,
                onTap: onPickTopic,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The glass capsule: the narrator's avatar and two lines.
class _Who extends StatelessWidget {
  const _Who({
    required this.name,
    required this.isWoman,
    required this.draftSaved,
    required this.onTap,
  });

  final String? name;
  final bool isWoman;
  final bool draftSaved;

  /// Null when the narrator is fixed.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final name = this.name;
    final onTap = this.onTap;
    final radius = BorderRadius.circular(AppDimens.whoRadius);
    final hint = name == null
        ? s.recordWho
        : draftSaved
        ? s.recordDraftSavedShort
        : s.recordTelling(isWoman ? 'female' : 'other');
    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: AppDimens.whoHeight),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.sm,
          AppDimens.xs,
          AppDimens.cardPadH,
          AppDimens.xs,
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: name == null
                  ? CustomPaint(
                      painter: DashedCircle(
                        color: scheme.primary,
                        strokeWidth: AppDimens.whoRing,
                      ),
                      child: SizedBox.square(
                        dimension: AppDimens.personRowAvatar,
                        child: Icon(
                          AdaptiveIcons.add(context),
                          size: AppDimens.iconSm,
                          color: scheme.primary,
                        ),
                      ),
                    )
                  : PersonAvatar(name: name, size: AppDimens.personRowAvatar),
            ),
            SizedBox(width: AppDimens.gap10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.whoHint.copyWith(
                      color: context.hk.inkSoft,
                    ),
                  ),
                  Text(
                    name ?? s.recordChoose,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.whoName.copyWith(
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(
                AdaptiveIcons.chevronDown(context),
                size: AppDimens.iconSm,
                color: context.hk.inkSoft,
              ),
          ],
        ),
      ),
    );
    return GlassSurface(
      key: const Key('record_who'),
      radius: radius,
      child: MergeSemantics(
        child: onTap == null
            ? content
            : AppPressable(
                onTap: onTap,
                borderRadius: radius,
                child: Semantics(label: s.recordChangeWho, child: content),
              ),
      ),
    );
  }
}

class _TopicPill extends StatelessWidget {
  const _TopicPill({
    required this.label,
    required this.chosen,
    required this.fullLabel,
    required this.onTap,
  });

  final String label;

  /// A topic is picked: its word stands alone, so the narrator's name keeps
  /// the room the icon would take.
  final bool chosen;
  final String fullLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    // With enlarged text the pill keeps only its icon (the tooltip still
    // names it), so the narrator's name keeps the room.
    final big = MediaQuery.textScalerOf(context).scale(10) > 12;
    return Tooltip(
      message: fullLabel,
      child: AppPressable(
        key: const Key('record_topic_chip'),
        onTap: onTap,
        color: context.hk.oliveTint,
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: AppDimens.topicPillHeight,
            minWidth: AppDimens.topicPillHeight,
          ),
          child: Padding(
            padding: EdgeInsetsDirectional.symmetric(
              horizontal: chosen ? AppDimens.md : AppDimens.cardPadH,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (big || !chosen)
                  Icon(
                    AdaptiveIcons.tag(context),
                    size: AppDimens.iconSm,
                    color: color,
                  ),
                if (!big) ...[
                  if (!chosen) SizedBox(width: AppDimens.gap6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.topicPill.copyWith(color: color),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
