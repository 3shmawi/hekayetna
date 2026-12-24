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
    this.topicFullLabel,
    this.promptText,
    this.promptFollowUp,
    this.onDifferentQuestion,
    this.onMoreQuestions,
    this.note,
    this.onUpload,
    this.uploading = false,
    this.memoryName,
    this.onRemoveMemory,
    super.key,
  });

  final RecordButtonState buttonState;
  final Duration elapsed;

  /// Latest loudness values, 0..1, oldest first; padded to [kLevelBars].
  final List<double> levels;
  final String? narratorName;
  final bool draftSaved;
  final bool canFinish;

  /// Short name of the chosen topic (button text); null when none.
  final String? topicLabel;

  /// Full name of the chosen topic (tooltip and semantics).
  final String? topicFullLabel;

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

  /// Set while this take is a memory of someone (spec 09).
  final String? memoryName;

  /// Drops the memory; null once the take runs.
  final VoidCallback? onRemoveMemory;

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
      actions: [
        if (draftSaved)
          ConstrainedBox(
            // Never reaches the close button, even in a bigger font.
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.6,
            ),
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: AppDimens.sm),
              child: Text(
                s.recordDraftSaved,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                // The iOS bar's slot has its own text style; keep the app font.
                style: AppTextStyles.caption.copyWith(
                  fontFamily: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.fontFamily,
                  fontFamilyFallback: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.fontFamilyFallback,
                  fontWeight: FontWeight.w500,
                  color: hk.inkSoft,
                ),
              ),
            ),
          ),
      ],
      // Two equal buttons, 40px from the bottom edge.
      bottom: Padding(
        padding: EdgeInsetsDirectional.only(bottom: AppDimens.recordBottom),
        child: Row(
          children: [
            Expanded(
              child: Tooltip(
                message: topicFullLabel ?? topicLabel ?? s.recordTopic,
                child: AppButton.secondary(
                  label: topicLabel ?? s.recordTopic,
                  onPressed: onPickTopic,
                ),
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
      ),
      body: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppDimens.lg,
                AppDimens.sm,
                AppDimens.lg,
                AppDimens.lg,
              ),
              child: Column(
                children: [
                  AppChip(
                    label:
                        '${s.recordSpeaking}: '
                        '${narratorName ?? s.recordAddPerson}',
                    // Artboard Record: the narrator chip shows who is
                    // speaking.
                    selected: narratorName != null,
                    leading: narratorName == null
                        ? null
                        : PersonAvatar(
                            name: narratorName!,
                            size: AppDimens.avatarChip,
                          ),
                    onTap: onPickNarrator,
                  ),
                  if (memoryName != null) ...[
                    SizedBox(height: AppDimens.sm),
                    if (onRemoveMemory == null)
                      Text(
                        s.recordMemoryOf(memoryName!),
                        key: const Key('record_memory'),
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption.copyWith(
                          color: hk.inkSoft,
                        ),
                      )
                    else
                      AppChip(
                        key: const Key('record_memory'),
                        label: s.recordMemoryOf(memoryName!),
                        selected: true,
                        trailing: Icon(
                          AdaptiveIcons.close(context),
                          size: AppDimens.iconMd,
                          semanticLabel: s.recordMemoryRemove,
                        ),
                        onTap: onRemoveMemory!,
                      ),
                  ],
                  if (promptText != null) ...[
                    SizedBox(height: AppDimens.xl),
                    _PromptCard(
                      text: promptText!,
                      followUp: promptFollowUp,
                      onDifferent: onDifferentQuestion,
                      onMore: buttonState == RecordButtonState.idle
                          ? onMoreQuestions
                          : null,
                    ),
                  ],
                  // `.hk-record`: the timer, status, meter and button sit in
                  // the middle of what is left.
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _format(elapsed),
                            style: AppTextStyles.timer.copyWith(
                              letterSpacing: 0.88,
                            ),
                            textDirection: TextDirection.ltr,
                          ),
                          SizedBox(height: AppDimens.lg),
                          _Status(state: buttonState),
                          if (note != null) ...[
                            SizedBox(height: AppDimens.sm),
                            Text(
                              note!,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.caption.copyWith(
                                color: hk.inkSoft,
                              ),
                            ),
                          ],
                          if (buttonState != RecordButtonState.paused) ...[
                            SizedBox(height: AppDimens.lg),
                            _LevelMeter(levels: levels, active: recording),
                          ],
                          SizedBox(height: AppDimens.lg),
                          RecordButton(state: buttonState, onPressed: onToggle),
                          if (buttonState == RecordButtonState.paused) ...[
                            SizedBox(height: AppDimens.lg),
                            Text(
                              s.recordTapToContinue,
                              style: AppTextStyles.caption.copyWith(
                                color: hk.inkSoft,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (onUpload != null &&
                      buttonState == RecordButtonState.idle) ...[
                    SizedBox(height: AppDimens.lg),
                    _UploadRow(onUpload: onUpload!, uploading: uploading),
                  ],
                ],
              ),
            ),
          ),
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

/// `.hk-status`: a dot and the state, in terracotta while recording and in
/// the paused style otherwise.
class _Status extends StatelessWidget {
  const _Status({required this.state});

  final RecordButtonState state;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final hk = context.hk;
    final recording = state == RecordButtonState.recording;
    final idle = state == RecordButtonState.idle;
    final color = recording ? hk.record : hk.inkSoft;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!idle)
          Container(
            width: AppDimens.statusDot,
            height: AppDimens.statusDot,
            margin: EdgeInsetsDirectional.only(end: AppDimens.sm),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        Text(switch (state) {
          RecordButtonState.idle => s.tapToStart,
          RecordButtonState.recording => s.recordingStatus,
          RecordButtonState.paused => s.recordingPausedStatus,
        }, style: AppTextStyles.label.copyWith(color: color)),
      ],
    );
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
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: hk.line),
        borderRadius: BorderRadius.circular(AppDimens.radiusLg),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppDimens.xl - AppDimens.xs,
            vertical: AppDimens.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionLabel(s.recordAskLabel),
              SizedBox(height: AppDimens.xs * 1.5),
              Text(text, style: AppTextStyles.title),
              if (followUp != null) ...[
                SizedBox(height: AppDimens.xs * 1.5),
                Text(
                  s.recordThen(followUp!),
                  style: AppTextStyles.caption.copyWith(color: hk.inkSoft),
                ),
              ],
              if (onDifferent != null || onMore != null)
                _CardLinks(
                  more: onMore == null
                      ? null
                      : AppButton.text(
                          label: s.promptsTitle,
                          wrap: true,
                          onPressed: onMore,
                        ),
                  different: onDifferent == null
                      ? null
                      : AppButton.text(
                          label: s.recordDifferentQuestion,
                          wrap: true,
                          onPressed: onDifferent,
                        ),
                ),
            ],
          ),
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
    // `.hk-wave` at 260x48: pill bars, 3px apart.
    final maxHeight = AppDimens.meterHeight;
    final minHeight = AppDimens.xs;
    final gap = AppDimens.xs * 0.75;
    final barWidth = (AppDimens.meterWidth - 2 * gap * kLevelBars) / kLevelBars;
    return Semantics(
      label: context.l10n.recordMeterLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          height: maxHeight,
          width: AppDimens.meterWidth,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final v in padded)
                Container(
                  width: barWidth,
                  height:
                      minHeight + (maxHeight - minHeight) * v.clamp(0.0, 1.0),
                  margin: EdgeInsets.symmetric(horizontal: gap),
                  decoration: BoxDecoration(
                    color: active
                        ? Theme.of(context).colorScheme.primary
                        : hk.line,
                    borderRadius: BorderRadius.circular(AppDimens.radiusPill),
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
