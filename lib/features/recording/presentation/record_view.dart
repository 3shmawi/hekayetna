import 'dart:math' as math;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Number of bars in the live level meter.
const kLevelBars = 30;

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
    return AppScaffold(
      brand: true,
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
      // The record button is always on screen: what is above it scrolls,
      // the dock below never does.
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Padding(
                    padding: EdgeInsetsDirectional.symmetric(
                      horizontal: AppDimens.lg,
                      vertical: AppDimens.sm,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: _content(context, box.maxHeight),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppDimens.lg,
              AppDimens.sm,
              AppDimens.lg,
              AppDimens.sm,
            ),
            child: _dock(context),
          ),
        ],
      ),
    );
  }

  /// Who and what, the question, and the take so far.
  List<Widget> _content(BuildContext context, double room) {
    final s = context.l10n;
    final hk = context.hk;
    final recording = buttonState == RecordButtonState.recording;
    final hasTake = buttonState != RecordButtonState.idle || canFinish;
    final caption = AppTextStyles.caption.copyWith(color: hk.inkSoft);
    final narrator = AppChip(
      label:
          '${s.recordSpeaking}: '
          '${narratorName ?? s.recordAddPerson}',
      // Artboard Record: the narrator chip shows who is speaking.
      selected: narratorName != null,
      leading: narratorName == null
          ? null
          : PersonAvatar(name: narratorName!, size: AppDimens.avatarChip),
      onTap: onPickNarrator,
    );
    return [
      // Once the take runs, one quiet line says who is speaking; the topic
      // can still be set when the story is saved.
      if (hasTake && narratorName != null)
        Text(
          '${s.recordSpeaking}: $narratorName',
          textAlign: TextAlign.center,
          style: AppTextStyles.homeSmall(
            arabic: Localizations.localeOf(context).languageCode == 'ar',
          ).copyWith(color: hk.inkSoft),
        )
      else if (hasTake)
        narrator
      else
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppDimens.sm,
          runSpacing: AppDimens.sm,
          children: [
            narrator,
            Tooltip(
              message: topicFullLabel ?? topicLabel ?? s.recordTopic,
              child: AppChip(
                key: const Key('record_topic_chip'),
                label: topicLabel ?? s.recordTopic,
                selected: topicLabel != null,
                onTap: onPickTopic,
              ),
            ),
          ],
        ),
      if (memoryName != null) ...[
        SizedBox(height: AppDimens.sm),
        if (onRemoveMemory == null)
          Text(
            s.recordMemoryOf(memoryName!),
            key: const Key('record_memory'),
            textAlign: TextAlign.center,
            style: caption,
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
        SizedBox(height: AppDimens.md),
        _PromptCard(
          text: promptText!,
          followUp: promptFollowUp,
          onDifferent: onDifferentQuestion,
          onMore: buttonState == RecordButtonState.idle
              ? onMoreQuestions
              : null,
        ),
      ],
      if (hasTake) ...[
        SizedBox(height: AppDimens.md),
        Text(
          _format(elapsed),
          style: AppTextStyles.recordTimer.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
          textDirection: TextDirection.ltr,
        ),
      ],
      if (note != null) ...[
        SizedBox(height: AppDimens.sm),
        Text(note!, textAlign: TextAlign.center, style: caption),
      ],
      if (recording) ...[
        SizedBox(height: AppDimens.md),
        _LevelMeter(
          levels: levels,
          // A short screen takes it out of the meter first.
          height: (room * 0.2).clamp(
            AppDimens.meterMinHeight,
            AppDimens.meterHeight,
          ),
        ),
      ],
    ];
  }

  /// The status, the record button and the one action under it.
  Widget _dock(BuildContext context) {
    final s = context.l10n;
    final Widget? action;
    if (canFinish) {
      action = AppButton.primary(label: s.done, onPressed: onDone);
    } else if (buttonState == RecordButtonState.idle && onUpload != null) {
      action = AppButton.text(
        key: const Key('record_upload_button'),
        label: s.uploadRecording,
        icon: AdaptiveIcons.upload(context),
        busy: uploading,
        onPressed: uploading ? null : onUpload,
      );
    } else {
      action = null;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Status(state: buttonState),
        if (buttonState == RecordButtonState.paused)
          Text(
            s.recordTapToContinue,
            textAlign: TextAlign.center,
            style: AppTextStyles.caption.copyWith(color: context.hk.inkSoft),
          ),
        SizedBox(height: AppDimens.xs),
        RecordButton(state: buttonState, onPressed: onToggle),
        SizedBox(height: AppDimens.xs),
        // The same height whatever is in it, so the button never jumps.
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(AppDimens.buttonHeight, AppDimens.targetMin),
          ),
          child: Center(heightFactor: 1, child: action),
        ),
      ],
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
        Flexible(
          child: Text(
            switch (state) {
              RecordButtonState.idle => s.tapToStart,
              RecordButtonState.recording => s.recordingStatus,
              RecordButtonState.paused => s.recordingPausedStatus,
            },
            textAlign: TextAlign.center,
            style: AppTextStyles.label.copyWith(color: color),
          ),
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
          padding: EdgeInsets.all(AppDimens.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppSectionLabel(s.recordAskLabel),
              SizedBox(height: AppDimens.xs),
              Text(text, style: AppTextStyles.title),
              if (followUp != null) ...[
                SizedBox(height: AppDimens.xs),
                Text(
                  s.recordThen(followUp!),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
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

/// [kLevelBars] bars driven by the live level. Plain containers: no
/// implicit animation, so it already honors Reduce Motion.
class _LevelMeter extends StatelessWidget {
  const _LevelMeter({required this.levels, required this.height});

  final List<double> levels;

  /// The height of a full bar.
  final double height;

  @override
  Widget build(BuildContext context) {
    final padded = [
      for (var i = 0; i < kLevelBars - levels.length; i++) 0.0,
      ...levels.skip(
        levels.length > kLevelBars ? levels.length - kLevelBars : 0,
      ),
    ];
    final minHeight = AppDimens.xs;
    return Semantics(
      label: context.l10n.recordMeterLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final v in padded)
                Container(
                  width: AppDimens.meterBarWidth,
                  height: minHeight + (height - minHeight) * v.clamp(0.0, 1.0),
                  margin: EdgeInsets.symmetric(
                    horizontal: AppDimens.meterBarGap / 2,
                  ),
                  decoration: BoxDecoration(
                    color: context.hk.record,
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
