import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/localized_digits.dart';
import 'package:family_stories/core/ui/play_pause_icon.dart';
import 'package:family_stories/core/ui/wave_scrubber.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The story page's player (spec 22a): the waveform that doubles as the
/// scrubber, the time, and one row of speed, back 15 seconds, play, forward
/// 15 seconds and keep on this phone. The waveform mirrors in RTL; the row
/// reads left to right in every language, like a player.
class StoryPlayer extends StatelessWidget {
  const StoryPlayer({
    required this.position,
    required this.duration,
    required this.positionExact,
    required this.durationExact,
    required this.isPlaying,
    required this.speed,
    required this.waveform,
    required this.onToggle,
    required this.onSeek,
    required this.onSpeed,
    this.onSkipBack,
    this.onSkipForward,
    this.kept,
    this.onKeep,
    this.isLoading = false,
    this.speedFactor = 1,
    this.seed = '',
    super.key,
  });

  /// Already formatted ("1:12"), with Latin digits.
  final String position;
  final String duration;
  final Duration positionExact;
  final Duration durationExact;
  final bool isPlaying;

  /// The audio is loading: the play button shows a spinner.
  final bool isLoading;

  /// Already formatted ("1×").
  final String speed;
  final double speedFactor;

  /// Bar heights, 0..1. Empty draws a steady pattern from [seed].
  final List<double> waveform;
  final String seed;

  final VoidCallback onToggle;

  /// 0..1 through the story.
  final ValueChanged<double> onSeek;
  final VoidCallback onSpeed;

  /// Null disables the button.
  final VoidCallback? onSkipBack;
  final VoidCallback? onSkipForward;

  /// Whether the story is kept on this phone; null hides the button.
  final bool? kept;

  /// Null shows the state without offering a change.
  final VoidCallback? onKeep;

  /// "5:22 / 12:48" in the screen's digits. The marks keep Arabic digits
  /// from swapping the two around the slash.
  static String clock(String position, String duration, Locale locale) =>
      localizedDigits('$position\u200E / \u200E$duration', locale);

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final locale = Localizations.localeOf(context);
    final total = durationExact.inMicroseconds;
    final progress = total > 0
        ? (positionExact.inMicroseconds / total).clamp(0.0, 1.0)
        : 0.0;
    final shownSpeed = localizedDigits(speed, locale);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WaveScrubber(
          waveform: waveform,
          seed: seed,
          position: position,
          duration: duration,
          progress: progress,
          playing: isPlaying && !isLoading,
          speedFactor: speedFactor,
          totalSeconds: total / Duration.microsecondsPerSecond,
          onSeek: onSeek,
          height: AppDimens.storyWaveHeight,
          barCount: 48,
          // On the page's gradient, not a card: the outline colour is too
          // faint there.
          restColor: Theme.of(context).colorScheme.onSurface.withValues(
            alpha: Theme.of(context).brightness == Brightness.dark
                ? 0.38
                : 0.28,
          ),
        ),
        SizedBox(height: AppDimens.sm),
        Text(
          clock(position, duration, locale),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          style: AppTextStyles.caption.copyWith(
            fontWeight: FontWeight.w600,
            color: context.hk.inkSoft,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        SizedBox(height: AppDimens.md),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _SpeedPill(speed: shownSpeed, onSpeed: onSpeed),
              _SkipButton(
                key: const Key('story_skip_back'),
                forward: false,
                tooltip: s.storySkipBack,
                onPressed: onSkipBack,
              ),
              IconButton.filled(
                key: const Key('story_play'),
                onPressed: onToggle,
                tooltip: isLoading
                    ? s.loading
                    : (isPlaying ? s.storyPause : s.storyPlay),
                iconSize: AppDimens.transportPlay / 2,
                constraints: BoxConstraints.tightFor(
                  width: AppDimens.transportPlay,
                  height: AppDimens.transportPlay,
                ),
                icon: PlayPauseIcon(playing: isPlaying, loading: isLoading),
              ),
              _SkipButton(
                key: const Key('story_skip_forward'),
                forward: true,
                tooltip: s.storySkipForward,
                onPressed: onSkipForward,
              ),
              // The empty slot keeps play in the middle.
              if (kept case final kept?)
                _KeepButton(kept: kept, onPressed: onKeep)
              else
                SizedBox(width: AppDimens.keepButton),
            ],
          ),
        ),
      ],
    );
  }
}

/// The speed, on a soft pill; a screen reader says what it is and its value.
class _SpeedPill extends StatelessWidget {
  const _SpeedPill({required this.speed, required this.onSpeed});

  final String speed;
  final VoidCallback onSpeed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppDimens.radiusPill);
    return Semantics(
      button: true,
      label: context.l10n.storySpeedLabel,
      value: speed,
      child: Material(
        color: scheme.primary.withValues(alpha: 0.08),
        borderRadius: radius,
        child: InkWell(
          key: const Key('story_speed'),
          onTap: onSpeed,
          borderRadius: radius,
          child: SizedBox(
            width: AppDimens.speedPillWidth,
            height: AppDimens.speedPillHeight,
            child: Center(
              child: ExcludeSemantics(
                // Large text shrinks to the pill instead of spilling out.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppDimens.xs),
                    child: Text(
                      speed,
                      textDirection: TextDirection.ltr,
                      style: AppTextStyles.speed.copyWith(
                        color: scheme.onSurface,
                      ),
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

/// A circular arrow with "15" inside it.
class _SkipButton extends StatelessWidget {
  const _SkipButton({
    required this.forward,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final bool forward;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = onPressed == null
        ? scheme.onSurface.withValues(alpha: 0.38)
        : scheme.onSurface;
    final size = AppDimens.skipButton;
    Widget arrow = Icon(
      forward
          ? AdaptiveIcons.skipForward(context)
          : AdaptiveIcons.skipBack(context),
      size: size * 0.7,
      color: color,
    );
    if (forward && !context.isCupertino) {
      arrow = Transform.flip(flipX: true, child: arrow);
    }
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: BoxConstraints.tightFor(width: size, height: size),
      padding: EdgeInsets.zero,
      icon: Stack(
        alignment: Alignment.center,
        children: [
          arrow,
          // Part of the drawing: it doesn't grow with the text size.
          ExcludeSemantics(
            child: Padding(
              padding: EdgeInsets.only(top: size * 0.08),
              child: Text(
                localizedDigits('15', Localizations.localeOf(context)),
                textScaler: TextScaler.noScaling,
                style: AppTextStyles.tabLabel.copyWith(
                  fontSize: size * 0.21,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keep on this phone, on or off.
class _KeepButton extends StatelessWidget {
  const _KeepButton({required this.kept, required this.onPressed});

  final bool kept;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = AppDimens.keepButton;
    return MergeSemantics(
      child: Semantics(
        toggled: kept,
        child: IconButton(
          key: const Key('story_keep'),
          tooltip: context.l10n.keepOnPhone,
          onPressed: onPressed,
          constraints: BoxConstraints.tightFor(width: size, height: size),
          color: kept ? scheme.primary : scheme.onSurface,
          // Kept by another choice: nothing to change here, but it still
          // reads as on.
          disabledColor: scheme.primary.withValues(alpha: 0.6),
          icon: Icon(
            kept
                ? AdaptiveIcons.keptOnPhone(context)
                : AdaptiveIcons.onPhone(context),
          ),
        ),
      ),
    );
  }
}
