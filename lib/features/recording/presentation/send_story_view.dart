import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart' hide StoryVisibility;
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The send sheet (spec 13) drawn from plain values: listen back, an
/// optional title, who can listen, Send.
class SendStoryView extends StatelessWidget {
  const SendStoryView({
    required this.duration,
    required this.playing,
    required this.onTogglePlay,
    required this.titleController,
    required this.titleSuggestion,
    required this.visibility,
    required this.onVisibility,
    required this.members,
    required this.recipients,
    required this.onToggleRecipient,
    required this.consequence,
    required this.onSend,
    required this.onMoreDetails,
    this.titleError,
    this.recipientsError,
    this.busy = false,
    super.key,
  });

  final Duration duration;
  final bool playing;
  final VoidCallback onTogglePlay;
  final TextEditingController titleController;

  /// Shown in the empty field, and used as the title when it stays empty.
  final String titleSuggestion;
  final StoryVisibility visibility;
  final ValueChanged<StoryVisibility> onVisibility;
  final List<FamilyMember> members;
  final Set<String> recipients;
  final ValueChanged<String> onToggleRecipient;

  /// The plain sentence saying who will hear it.
  final String consequence;
  final VoidCallback? onSend;
  final VoidCallback onMoreDetails;
  final String? titleError;
  final String? recipientsError;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final clock = localizedDigits(
      formatClock(duration.inSeconds),
      Localizations.localeOf(context),
    );
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppDimens.lg,
        0,
        AppDimens.lg,
        AppDimens.lg,
      ).add(EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(s.sendSheetTitle, style: AppTextStyles.headline),
          ),
          SizedBox(height: AppDimens.md),
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(AppDimens.radiusLg),
              border: Border.all(color: scheme.outlineVariant),
              boxShadow: AppTheme.cardShadow(scheme.brightness),
            ),
            child: Padding(
              padding: EdgeInsets.all(AppDimens.md),
              child: Row(
                children: [
                  IconButton.filled(
                    key: const Key('send_play'),
                    icon: PlayPauseIcon(playing: playing),
                    tooltip: playing ? s.saveStoryPauseListen : s.saveStoryPlay,
                    onPressed: onTogglePlay,
                    style: IconButton.styleFrom(
                      backgroundColor: scheme.primary,
                      foregroundColor: scheme.onPrimary,
                      minimumSize: Size.square(AppDimens.targetMin),
                    ),
                  ),
                  SizedBox(width: AppDimens.md),
                  Expanded(
                    child: Text(
                      s.saveStoryYourRecording,
                      style: AppTextStyles.label.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  Text(
                    clock,
                    textDirection: TextDirection.ltr,
                    style: AppTextStyles.caption.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: AppDimens.lg),
          AppTextField(
            key: const Key('send_title'),
            controller: titleController,
            label: s.sendTitleLabel,
            hint: titleSuggestion,
          ),
          if (titleError != null) _Error(titleError!),
          SizedBox(height: AppDimens.lg),
          Text(s.saveStoryWhoCanListen, style: AppTextStyles.label),
          SizedBox(height: AppDimens.sm),
          Wrap(
            spacing: AppDimens.sm,
            runSpacing: AppDimens.sm,
            children: [
              for (final (value, label) in [
                (StoryVisibility.private, s.visibilityOnlyMe),
                (StoryVisibility.family, s.sendVisFamily),
                (StoryVisibility.selected, s.sendVisChoose),
              ])
                AppChip(
                  key: Key('send_vis_${value.name}'),
                  label: label,
                  selected: visibility == value,
                  onTap: () => onVisibility(value),
                ),
            ],
          ),
          if (visibility == StoryVisibility.selected) ...[
            SizedBox(height: AppDimens.md),
            Wrap(
              spacing: AppDimens.sm,
              runSpacing: AppDimens.sm,
              children: [
                for (final member in members)
                  AppChip(
                    label: member.displayName,
                    selected: recipients.contains(member.userId),
                    leading: PersonAvatar(
                      name: member.displayName,
                      size: AppDimens.avatarChip,
                    ),
                    onTap: () => onToggleRecipient(member.userId),
                  ),
              ],
            ),
          ],
          if (recipientsError != null) _Error(recipientsError!),
          SizedBox(height: AppDimens.sm),
          Row(
            children: [
              Icon(
                AdaptiveIcons.lock(context),
                size: AppDimens.iconSm,
                color: context.hk.inkSoft,
              ),
              SizedBox(width: AppDimens.sm),
              Expanded(
                child: Text(
                  consequence,
                  style: AppTextStyles.caption.copyWith(
                    color: context.hk.inkSoft,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppDimens.lg),
          AppButton.primary(
            key: const Key('send_button'),
            label: s.sendButton,
            busy: busy,
            onPressed: onSend,
          ),
          SizedBox(height: AppDimens.sm),
          Center(
            child: AppButton.text(
              key: const Key('send_more'),
              label: s.sendMoreDetails,
              onPressed: busy ? null : onMoreDetails,
            ),
          ),
        ],
      ),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: AppDimens.sm),
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: AppTextStyles.caption.copyWith(
          color: Theme.of(context).colorScheme.error,
        ),
      ),
    ),
  );
}
