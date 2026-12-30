import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/play_pause_icon.dart';
import 'package:family_stories/core/ui/wave_scrubber.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The Design System player card: a big play button, a waveform that doubles
/// as the scrubber, times and speed. The waveform mirrors in RTL; it is a
/// semantics slider. The story page has its own block (`StoryPlayer`).
class AudioPlayerCard extends StatelessWidget {
  const AudioPlayerCard({
    required this.subtitle,
    required this.position,
    required this.duration,
    required this.isPlaying,
    required this.speed,
    required this.onToggle,
    required this.onSeek,
    required this.onSpeed,
    required this.waveform,
    this.title,
    this.isLoading = false,
    this.seed = '',
    this.positionExact,
    this.durationExact,
    this.speedFactor = 1,
    super.key,
  });

  /// The exact playback position and length. When given, the waveform uses
  /// them instead of the whole-second [position] / [duration] labels, so it
  /// moves smoothly.
  final Duration? positionExact;
  final Duration? durationExact;

  /// Playback speed (1 = normal): how fast the waveform glides between
  /// position updates while playing.
  final double speedFactor;

  final String? title;
  final String subtitle;

  /// Already formatted ("1:12").
  final String position;

  /// Already formatted ("2:34").
  final String duration;
  final bool isPlaying;

  /// The audio is loading: the button shows a spinner.
  final bool isLoading;

  /// Already formatted ("1×").
  final String speed;
  final VoidCallback onToggle;

  /// 0..1 through the story.
  final ValueChanged<double> onSeek;
  final VoidCallback onSpeed;

  /// Bar heights, 0..1. Empty draws a steady pattern from [seed].
  final List<double> waveform;

  /// Picks the pattern for a story with no waveform (its id).
  final String seed;

  double get _progress {
    final exact = positionExact;
    final total = durationExact;
    final p = exact != null && total != null && total > Duration.zero
        ? exact.inMicroseconds / total.inMicroseconds
        : _parse(position) / _parse(duration);
    return p.isFinite ? p.clamp(0.0, 1.0) : 0;
  }

  double get _total {
    final total = durationExact;
    return total != null
        ? total.inMicroseconds / Duration.microsecondsPerSecond
        : _parse(duration);
  }

  static double _parse(String mmss) {
    final parts = mmss.split(':');
    if (parts.length != 2) return 0;
    return (int.tryParse(parts[0]) ?? 0) * 60 +
        (double.tryParse(parts[1]) ?? 0);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = context.l10n;
    final progress = _progress;
    return Semantics(
      container: true,
      child: Container(
        padding: EdgeInsets.all(AppDimens.lg),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(AppDimens.radiusLg),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Text(title!, maxLines: 1, style: AppTextStyles.title),
              SizedBox(height: AppDimens.xs),
            ],
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: AppDimens.lg),
            Row(
              children: [
                IconButton.filled(
                  onPressed: onToggle,
                  tooltip: isLoading
                      ? s.loading
                      : (isPlaying ? s.storyPause : s.storyPlay),
                  iconSize: AppDimens.playButton / 2,
                  constraints: BoxConstraints.tightFor(
                    width: AppDimens.playButton,
                    height: AppDimens.playButton,
                  ),
                  icon: PlayPauseIcon(playing: isPlaying, loading: isLoading),
                ),
                SizedBox(width: AppDimens.lg),
                Expanded(
                  child: WaveScrubber(
                    waveform: waveform,
                    seed: seed,
                    position: position,
                    duration: duration,
                    progress: progress,
                    playing: isPlaying && !isLoading,
                    speedFactor: speedFactor,
                    totalSeconds: _total,
                    onSeek: onSeek,
                  ),
                ),
                SizedBox(width: AppDimens.lg),
                TextButton(
                  onPressed: onSpeed,
                  child: Text(
                    speed,
                    textDirection: TextDirection.ltr,
                    style: AppTextStyles.label,
                  ),
                ),
              ],
            ),
            SizedBox(height: AppDimens.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  position,
                  style: AppTextStyles.caption.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  duration,
                  style: AppTextStyles.caption.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
