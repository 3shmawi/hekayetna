import 'dart:math' as math;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_motion.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_glass.dart';
import 'package:family_stories/core/ui/app_pressable.dart';
import 'package:family_stories/core/ui/localized_digits.dart';
import 'package:family_stories/core/ui/play_pause_icon.dart';
import 'package:family_stories/core/ui/wave_bars.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// "4:51", or "1:07:45" past an hour (Latin digits; [VoiceStrip] localizes).
String formatClock(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$sec' : '$m:$sec';
}

/// The card's voice strip (spec 11): a 48 pill with the 36 olive play/pause
/// button, 30 waveform bars and the time. Laid out left-to-right in both
/// languages, like every media control. While playing the three bars at the
/// playhead breathe (unless Reduce Motion is on) and the time reads
/// "4:51 / 12:04".
class VoiceStrip extends StatefulWidget {
  const VoiceStrip({
    required this.durationSeconds,
    required this.heights,
    required this.onPlay,
    this.position,
    this.progress,
    this.isPlaying = false,
    this.isLoading = false,
    this.showRing = false,
    this.ring,
    this.onPhone = false,
    super.key,
  });

  /// The audio is on this phone: a small icon after the time (spec 14).
  final bool onPhone;

  final int durationSeconds;

  /// Where playback is (null when this story is not the loaded one).
  final Duration? position;

  /// How much has been heard, 0 to 1, from the player's real duration (the
  /// saved [durationSeconds] is rounded, so the wave would stop short).
  final double? progress;

  /// Bar heights, 0 to 1 (see `pseudoWaveform`).
  final List<double> heights;
  final bool isPlaying;
  final bool isLoading;
  final VoidCallback onPlay;

  /// A ring round the play button while the story is being sent; [ring] is
  /// how far (0 to 1), or null while that isn't known.
  final bool showRing;
  final double? ring;

  @override
  State<VoiceStrip> createState() => _VoiceStripState();
}

class _VoiceStripState extends State<VoiceStrip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.playhead,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(VoiceStrip old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final run = widget.isPlaying && !AppMotion.reduced(context);
    if (run && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (!run && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context);
    final s = context.l10n;
    final dark = scheme.brightness == Brightness.dark;
    final lite = AppGlass.isLite(context);
    final fill = lite
        ? context.hk.sand
        : scheme.onSurface.withValues(alpha: dark ? 0.06 : 0.045);
    final total = widget.durationSeconds;
    // Never more than the total the label shows next to it.
    final pos = widget.position == null
        ? null
        : math.min(widget.position!.inSeconds, total);
    final progress = pos == null ? 0.0 : (widget.progress ?? 0).clamp(0.0, 1.0);
    final showPos = widget.isPlaying && pos != null;
    final style = AppTextStyles.stripTime(arabic: locale.languageCode == 'ar');
    final time = Text.rich(
      TextSpan(
        children: [
          if (showPos) ...[
            TextSpan(
              text: localizedDigits(formatClock(pos), locale),
              style: style.copyWith(color: scheme.primary),
            ),
            TextSpan(text: ' / ', style: style),
          ],
          TextSpan(
            text: localizedDigits(formatClock(total), locale),
            style: style,
          ),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      style: style.copyWith(color: context.hk.inkSoft),
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        ),
        child: SizedBox(
          height: AppDimens.stripHeight,
          child: Row(
            children: [
              _PlayButton(
                playing: widget.isPlaying,
                loading: widget.isLoading,
                label: widget.isLoading
                    ? s.loading
                    : (widget.isPlaying ? s.storyPause : s.storyPlay),
                onPlay: widget.onPlay,
                showRing: widget.showRing,
                ring: widget.ring,
              ),
              SizedBox(width: AppDimens.cardGapH - AppDimens.xs),
              Expanded(
                child: ExcludeSemantics(
                  child: SizedBox(
                    height: AppDimens.stripWave,
                    child: CustomPaint(
                      painter: WaveBars(
                        heights: widget.heights,
                        played: scheme.primary,
                        rest: scheme.primary.withValues(alpha: 0.35),
                        direction: TextDirection.ltr,
                        progress: progress,
                        barCount: AppDimens.stripBars,
                        pulse: widget.isPlaying && pos != null ? _pulse : null,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: AppDimens.cardGapH),
              time,
              if (widget.onPhone) ...[
                SizedBox(width: AppDimens.xs),
                Icon(
                  AdaptiveIcons.onPhone(context),
                  key: const Key('on_phone_icon'),
                  size: AppDimens.iconSm,
                  color: context.hk.inkSoft,
                  semanticLabel: s.onThisPhone,
                ),
              ],
              SizedBox(width: AppDimens.stripPad),
            ],
          ),
        ),
      ),
    );
  }
}

/// The 36 olive circle inside a 48 tap target.
class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.playing,
    required this.loading,
    required this.label,
    required this.onPlay,
    required this.showRing,
    required this.ring,
  });

  final bool showRing;
  final double? ring;
  final bool playing;
  final bool loading;
  final String label;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      onTap: onPlay,
      excludeSemantics: true,
      child: AppPressable(
        onTap: onPlay,
        borderRadius: BorderRadius.circular(AppDimens.targetMin),
        child: SizedBox.square(
          dimension: AppDimens.targetMin,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (showRing)
                Positioned.fill(
                  child: CircularProgressIndicator(
                    key: const Key('sending_ring'),
                    strokeWidth: 2,
                    // With Reduce Motion nothing spins: a still arc.
                    value: ring ?? (AppMotion.reduced(context) ? 0.25 : null),
                  ),
                ),
              Container(
                width: AppDimens.stripPlay,
                height: AppDimens.stripPlay,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
                child: PlayPauseIcon(
                  playing: playing,
                  loading: loading,
                  color: scheme.onPrimary,
                  size: AppDimens.iconSm,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
