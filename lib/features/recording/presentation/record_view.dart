import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Number of bars in the live level meter.
const kLevelBars = 20;

/// The recording screen, as pure display: every value comes in and every tap
/// goes out, so goldens and widget tests need no recorder.
class RecordView extends StatelessWidget {
  const RecordView({
    required this.buttonState,
    required this.elapsed,
    required this.levels,
    required this.narratorName,
    required this.draftSaved,
    required this.canFinish,
    required this.onClose,
    required this.onToggle,
    required this.onPickNarrator,
    required this.onPickTopic,
    required this.onDone,
    this.topicLabel,
    this.promptText,
    this.promptFollowUp,
    this.onDifferentQuestion,
    this.onMoreQuestions,
    this.note,
    this.onUpload,
    this.uploading = false,
    super.key,
  });

  final RecordButtonState buttonState;
  final Duration elapsed;

  /// Latest loudness values, 0..1, oldest first; padded to [kLevelBars].
  final List<double> levels;
  final String? narratorName;
  final bool draftSaved;
  final bool canFinish;
  final String? topicLabel;

  /// The question card; null hides it (prompts turned off).
  final String? promptText;

  /// The chosen prompt's follow-ups, joined; null for the starter questions.
  final String? promptFollowUp;
  final VoidCallback? onDifferentQuestion;

  /// Opens "Questions to ask" (spec 07); null hides the link. Only shown
  /// before a take starts.
  final VoidCallback? onMoreQuestions;

  /// Why the take paused when it was not the user's choice.
  final String? note;
  final VoidCallback onClose;
  final VoidCallback onToggle;
  final VoidCallback onPickNarrator;
  final VoidCallback onPickTopic;
  final VoidCallback onDone;

  /// "Upload a recording": offered only before a take starts.
  final VoidCallback? onUpload;

  /// A picked file is being copied and checked.
  final bool uploading;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final hk = context.hk;
    final recording = buttonState == RecordButtonState.recording;
    return AppScaffold(
      leading: AppIconButton(
        icon: AdaptiveIcons.close(context),
        tooltip: s.recordClose,
        onPressed: onClose,
      ),
      bottom: Row(
        children: [
          Expanded(
            child: AppButton.secondary(
              label: s.recordTopic,
              onPressed: onPickTopic,
            ),
          ),
          SizedBox(width: AppDimens.md),
          Expanded(
            child: AppButton.primary(
              label: s.done,
              onPressed: canFinish ? onDone : null,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppDimens.lg,
          0,
          AppDimens.lg,
          AppDimens.lg,
        ),
        children: [
          if (draftSaved)
            Center(
              child: Text(
                s.recordDraftSaved,
                style: AppTextStyles.caption.copyWith(color: hk.inkSoft),
              ),
            ),
          SizedBox(height: AppDimens.lg),
          Wrap(
            spacing: AppDimens.sm,
            runSpacing: AppDimens.sm,
            children: [
              AppChip(
                label:
                    '${s.recordSpeaking}: ${narratorName ?? s.recordAddPerson}',
                // Artboard Record: the narrator chip shows who is speaking.
                selected: narratorName != null,
                leading: narratorName == null
                    ? null
                    : PersonAvatar(name: narratorName!, size: AppDimens.xxl),
                onTap: onPickNarrator,
              ),
              if (topicLabel != null)
                AppChip(label: topicLabel!, selected: true, onTap: onPickTopic),
            ],
          ),
          if (promptText != null) ...[
            SizedBox(height: AppDimens.lg),
            _PromptCard(
              text: promptText!,
              followUp: promptFollowUp,
              onDifferent: onDifferentQuestion,
              onMore: buttonState == RecordButtonState.idle
                  ? onMoreQuestions
                  : null,
            ),
          ],
          SizedBox(height: AppDimens.xl),
          Center(
            child: Text(
              _format(elapsed),
              style: AppTextStyles.timer,
              textDirection: TextDirection.ltr,
            ),
          ),
          SizedBox(height: AppDimens.sm),
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (recording)
                  Container(
                    width: AppDimens.md,
                    height: AppDimens.md,
                    margin: EdgeInsetsDirectional.only(end: AppDimens.sm),
                    decoration: BoxDecoration(
                      color: hk.record,
                      shape: BoxShape.circle,
                    ),
                  ),
                Text(switch (buttonState) {
                  RecordButtonState.idle => s.tapToStart,
                  RecordButtonState.recording => s.recordingStatus,
                  RecordButtonState.paused => s.recordingPausedStatus,
                }, style: AppTextStyles.label.copyWith(color: hk.inkSoft)),
              ],
            ),
          ),
          if (note != null) ...[
            SizedBox(height: AppDimens.sm),
            Text(
              note!,
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(color: hk.inkSoft),
            ),
          ],
          SizedBox(height: AppDimens.lg),
          _LevelMeter(levels: levels, active: recording),
          SizedBox(height: AppDimens.lg),
          Center(
            child: RecordButton(state: buttonState, onPressed: onToggle),
          ),
          if (onUpload != null && buttonState == RecordButtonState.idle) ...[
            SizedBox(height: AppDimens.xl),
            _UploadRow(onUpload: onUpload!, uploading: uploading),
          ],
        ],
      ),
    );
  }

  static String _format(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final sec = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$sec' : '$m:$sec';
  }
}

/// "Already have a recording?" and the Upload button, under the record
/// button before a take starts.
class _UploadRow extends StatelessWidget {
  const _UploadRow({required this.onUpload, required this.uploading});

  final VoidCallback onUpload;
  final bool uploading;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final hk = context.hk;
    return Column(
      children: [
        Text(
          s.uploadRecordingHint,
          textAlign: TextAlign.center,
          style: AppTextStyles.caption.copyWith(color: hk.inkSoft),
        ),
        SizedBox(height: AppDimens.sm),
        AppButton.secondary(
          key: const Key('record_upload_button'),
          label: s.uploadRecording,
          icon: AdaptiveIcons.upload(context),
          busy: uploading,
          onPressed: uploading ? null : onUpload,
        ),
      ],
    );
  }
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({
    required this.text,
    this.followUp,
    this.onDifferent,
    this.onMore,
  });

  final String text;
  final String? followUp;
  final VoidCallback? onDifferent;

  /// "Questions to ask" (spec 07), same row as Different question.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final hk = context.hk;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        border: Border.all(color: hk.line),
        borderRadius: BorderRadius.circular(AppDimens.radiusLg),
      ),
      child: Padding(
        padding: EdgeInsets.all(AppDimens.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.recordAskLabel,
              style: AppTextStyles.label.copyWith(color: hk.inkSoft),
            ),
            SizedBox(height: AppDimens.xs),
            Text(text, style: AppTextStyles.bodyLarge),
            if (followUp != null) ...[
              SizedBox(height: AppDimens.xs),
              Text(
                s.recordThen(followUp!),
                style: AppTextStyles.caption.copyWith(color: hk.inkSoft),
              ),
            ],
            if (onDifferent != null || onMore != null)
              _CardLinks(
                more: onMore == null
                    ? null
                    : AppButton.secondary(
                        label: s.promptsTitle,
                        expand: false,
                        wrap: true,
                        onPressed: onMore,
                      ),
                different: onDifferent == null
                    ? null
                    : AppButton.secondary(
                        label: s.recordDifferentQuestion,
                        expand: false,
                        wrap: true,
                        onPressed: onDifferent,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 20 bars driven by the live level. Plain containers: no implicit
/// animation, so it already honors Reduce Motion.
class _LevelMeter extends StatelessWidget {
  const _LevelMeter({required this.levels, required this.active});

  final List<double> levels;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final padded = [
      for (var i = 0; i < kLevelBars - levels.length; i++) 0.0,
      ...levels.skip(
        levels.length > kLevelBars ? levels.length - kLevelBars : 0,
      ),
    ];
    final maxHeight = AppDimens.xxxl;
    final minHeight = AppDimens.xs;
    return Semantics(
      label: context.l10n.recordMeterLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          height: maxHeight,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final v in padded)
                Container(
                  width: AppDimens.sm,
                  height:
                      minHeight + (maxHeight - minHeight) * v.clamp(0.0, 1.0),
                  margin: EdgeInsets.symmetric(horizontal: AppDimens.xs / 2),
                  decoration: BoxDecoration(
                    color: active
                        ? Theme.of(context).colorScheme.primary
                        : hk.line,
                    borderRadius: BorderRadius.circular(AppDimens.radiusSm),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The links under the prompt card. Normal text: one row, each half wraps by
/// word. Enlarged text: they stack, so no word is split.
class _CardLinks extends StatelessWidget {
  const _CardLinks({this.more, this.different});

  final Widget? more;
  final Widget? different;

  @override
  Widget build(BuildContext context) {
    final big = MediaQuery.textScalerOf(context).scale(10) > 12;
    if (big) {
      return Wrap(
        alignment: more != null && different != null
            ? WrapAlignment.spaceBetween
            : WrapAlignment.end,
        children: [?more, ?different],
      );
    }
    return Row(
      children: [
        if (more != null)
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: more,
            ),
          ),
        if (different != null)
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: different,
            ),
          ),
      ],
    );
  }
}
