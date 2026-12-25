import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/ui/elder_ui.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Elder recording: the question, the record button and Done. Pure display.
class ElderRecordView extends StatelessWidget {
  const ElderRecordView({
    required this.gender,
    required this.buttonState,
    required this.elapsed,
    required this.question,
    required this.onToggle,
    required this.onDone,
    required this.onBack,
    this.note,
    super.key,
  });

  final String gender;
  final RecordButtonState buttonState;
  final Duration elapsed;
  final String? question;
  final VoidCallback onToggle;

  /// Null until there is something to keep.
  final VoidCallback? onDone;
  final VoidCallback onBack;

  /// Why the take stopped when it was not the elder's choice.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final hk = context.hk;
    final scheme = Theme.of(context).colorScheme;
    final recording = buttonState == RecordButtonState.recording;
    final m = elapsed.inMinutes.toString().padLeft(2, '0');
    final sec = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return ElderScaffold(
      backLabel: s.elderBack,
      onBack: onBack,
      children: [
        if (question != null)
          AppSurface(
            padding: EdgeInsets.all(AppDimens.lg),
            child: Text(
              question!,
              textAlign: TextAlign.center,
              style: AppTextStyles.elderTitle.copyWith(color: scheme.onSurface),
            ),
          ),
        Text(
          '$m:$sec',
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: AppTextStyles.timer.copyWith(color: scheme.onSurface),
        ),
        Center(
          child: RecordButton(state: buttonState, onPressed: onToggle),
        ),
        ElderMessage(switch (buttonState) {
          RecordButtonState.idle => s.elderRecordStart(gender),
          RecordButtonState.recording => s.elderRecording(gender),
          RecordButtonState.paused => s.elderPaused(gender),
        }, color: recording ? hk.record : null),
        if (note != null) ElderMessage(note!, color: scheme.error),
        ElderButton(
          key: const Key('elder_done'),
          label: s.done,
          onPressed: onDone,
        ),
      ],
    );
  }
}

/// After Done, one question. Keeping it private is first and the main choice.
class ElderShareView extends StatelessWidget {
  const ElderShareView({
    required this.gender,
    required this.onKeep,
    required this.onShare,
    super.key,
  });

  final String gender;
  final VoidCallback onKeep;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return ElderScaffold(
      children: [
        SizedBox(height: AppDimens.xxxl),
        Semantics(
          header: true,
          child: Text(
            s.elderShareQuestion(gender),
            textAlign: TextAlign.center,
            style: AppTextStyles.elderGreeting.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        ElderButton(
          key: const Key('elder_keep'),
          label: s.elderKeep,
          large: true,
          minHeight: AppDimens.elderListen,
          onPressed: onKeep,
        ),
        ElderButton(
          key: const Key('elder_share'),
          label: s.elderShare(gender),
          style: ElderButtonStyle.outline,
          large: true,
          minHeight: AppDimens.elderTarget,
          onPressed: onShare,
        ),
      ],
    );
  }
}

/// "Saving your story…" with a large bar; on failure a plain sentence, a big
/// Try again and a way home (the recording stays on the phone).
class ElderSavingView extends StatelessWidget {
  const ElderSavingView({
    required this.progress,
    required this.failed,
    required this.onRetry,
    required this.onHome,
    super.key,
  });

  final double progress;
  final bool failed;
  final VoidCallback onRetry;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return ElderScaffold(
      children: [
        SizedBox(height: AppDimens.xxxl),
        if (failed) ...[
          ElderMessage(s.elderSaveFailed),
          ElderButton(
            key: const Key('elder_try_again'),
            label: s.elderTryAgain,
            large: true,
            minHeight: AppDimens.elderListen,
            onPressed: onRetry,
          ),
          ElderButton(
            key: const Key('elder_go_home'),
            label: s.elderGoHome,
            style: ElderButtonStyle.outline,
            onPressed: onHome,
          ),
        ] else ...[
          ElderMessage(s.elderSaving),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: context.hk.line,
            semanticsLabel: s.elderSaving,
            minHeight: AppDimens.elderProgress,
            borderRadius: BorderRadius.circular(AppDimens.radiusPill),
          ),
        ],
      ],
    );
  }
}

/// The end: thanks, then back home by itself or with a tap anywhere.
class ElderThanksView extends StatelessWidget {
  const ElderThanksView({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return elderTextScale(
      Scaffold(
        backgroundColor: context.hk.sand,
        body: Semantics(
          button: true,
          liveRegion: true,
          child: GestureDetector(
            key: const Key('elder_thanks'),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(AppDimens.xl),
                  child: Text(
                    s.elderThanks,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.elderGreeting.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
