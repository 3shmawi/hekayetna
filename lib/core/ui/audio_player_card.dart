import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/play_pause_icon.dart';
import 'package:family_stories/core/ui/wave_bars.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The story's voice, front and centre on the story page (Design System
/// card): a big play button, a waveform that doubles as the scrubber,
/// times and speed. The waveform mirrors in RTL; it is a semantics slider.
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
    this.eyebrow,
    this.name,
    this.nameDirection,
    this.isLoading = false,
    this.seed = '',
    super.key,
  });

  final String? title;
  final String subtitle;

  /// With [name], the story page layout: a small [eyebrow] ("Told by") over
  /// the bold narrator [name] beside the play button, the scrubber under
  /// them, and the times with the speed between them. [subtitle] is unused
  /// then.
  final String? eyebrow;
  final String? name;

  /// Direction of [name], which is user-written text.
  final TextDirection? nameDirection;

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
    final p = _parse(position) / _parse(duration);
    return p.isFinite ? p.clamp(0.0, 1.0) : 0;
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
    if (eyebrow != null && name != null) {
      return _narratorLayout(context, scheme, s, progress);
    }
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
                  child: _WaveformScrubber(
                    waveform: waveform,
                    seed: seed,
                    position: position,
                    duration: duration,
                    progress: progress,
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

extension on AudioPlayerCard {
  Widget _narratorLayout(
    BuildContext context,
    ColorScheme scheme,
    AppLocalizations s,
    double progress,
  ) {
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        name!,
                        textDirection: nameDirection,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.title,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: AppDimens.lg),
            _WaveformScrubber(
              waveform: waveform,
              seed: seed,
              position: position,
              duration: duration,
              progress: progress,
              onSeek: onSeek,
              height: AppDimens.xxxl * 40 / 48,
            ),
            SizedBox(height: AppDimens.lg - _speedInset),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: _speedInset),
                  child: Text(position, style: _timeStyle(context)),
                ),
                _SpeedPill(speed: speed, onSpeed: onSpeed),
                Padding(
                  padding: EdgeInsets.only(top: _speedInset),
                  child: Text(duration, style: _timeStyle(context)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Half the gap between the speed pill (36) and its 48px tap target.
double get _speedInset => AppDimens.xs * 1.5;

TextStyle _timeStyle(BuildContext context) => AppTextStyles.caption.copyWith(
  color: context.hk.inkSoft,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The Design System `.hk-speed` pill: 36px high, bordered, 48px to tap.
class _SpeedPill extends StatelessWidget {
  const _SpeedPill({required this.speed, required this.onSpeed});

  final String speed;
  final VoidCallback onSpeed;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    return Semantics(
      button: true,
      label: '${s.storySpeedLabel} $speed',
      child: InkWell(
        onTap: onSpeed,
        borderRadius: BorderRadius.circular(AppDimens.radiusPill),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: AppDimens.targetMin,
            minWidth: AppDimens.targetMin,
          ),
          child: Center(
            child: Container(
              constraints: BoxConstraints(
                minHeight: AppDimens.targetMin * 0.75,
              ),
              padding: EdgeInsets.symmetric(horizontal: AppDimens.md),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                border: Border.all(color: context.hk.line),
              ),
              child: ExcludeSemantics(
                child: Text(
                  speed,
                  textDirection: TextDirection.ltr,
                  style: AppTextStyles.speed,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WaveformScrubber extends StatelessWidget {
  const _WaveformScrubber({
    required this.waveform,
    required this.seed,
    required this.position,
    required this.duration,
    required this.progress,
    required this.onSeek,
    this.height,
  });

  final List<double> waveform;
  final String seed;

  /// Already formatted ("1:12"), for the spoken value.
  final String position;
  final String duration;
  final double progress;
  final ValueChanged<double> onSeek;

  /// Defaults to the play button's height.
  final double? height;

  void _seekAt(Offset local, double width, TextDirection direction) {
    // The bars are drawn with Directionality, so the widget's own layout is
    // always LTR; convert the reading-direction position to time.
    var dx = local.dx / width;
    if (direction == TextDirection.rtl) dx = 1 - dx;
    onSeek(dx.clamp(0.0, 1.0));
  }

  /// "1 minute 12 seconds", as the artboard's `aria-valuetext` says it.
  static String _spoken(AppLocalizations s, String mmss) {
    final parts = mmss.split(':');
    if (parts.length != 2) return mmss;
    return s.durationSpoken(
      int.tryParse(parts[0]) ?? 0,
      int.tryParse(parts[1]) ?? 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = context.l10n;
    return Semantics(
      slider: true,
      label: s.storyPosition,
      value: s.storyPositionValue(_spoken(s, position), _spoken(s, duration)),
      increasedValue: '${(((progress + 0.05).clamp(0.0, 1.0)) * 100).round()}%',
      decreasedValue: '${(((progress - 0.05).clamp(0.0, 1.0)) * 100).round()}%',
      onIncrease: () => onSeek((progress + 0.05).clamp(0.0, 1.0)),
      onDecrease: () => onSeek((progress - 0.05).clamp(0.0, 1.0)),
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final direction = Directionality.of(context);
            final h = height ?? AppDimens.playButton;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) =>
                  _seekAt(d.localPosition, constraints.maxWidth, direction),
              onHorizontalDragUpdate: (d) =>
                  _seekAt(d.localPosition, constraints.maxWidth, direction),
              child: SizedBox(
                height: h,
                child: CustomPaint(
                  key: const Key('waveform-scrubber'),
                  size: Size(constraints.maxWidth, h),
                  painter: WaveBars(
                    heights: waveform.isEmpty ? pseudoWaveform(seed) : waveform,
                    progress: progress,
                    played: scheme.primary,
                    rest: scheme.outlineVariant,
                    direction: direction,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
