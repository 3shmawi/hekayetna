import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/ui/wave_bars.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// The waveform that doubles as the scrubber: it glides between position
/// updates while playing, mirrors in RTL and is a semantics slider.
class WaveScrubber extends StatefulWidget {
  const WaveScrubber({
    required this.waveform,
    required this.seed,
    required this.position,
    required this.duration,
    required this.progress,
    required this.onSeek,
    this.playing = false,
    this.speedFactor = 1,
    this.totalSeconds = 0,
    this.height,
    this.barCount,
    this.restColor,
    super.key,
  });

  final List<double> waveform;
  final String seed;

  /// Already formatted ("1:12"), for the spoken value.
  final String position;
  final String duration;
  final double progress;
  final ValueChanged<double> onSeek;

  /// While playing, the bars glide forward every frame at [speedFactor]
  /// between the player's position updates, and catch up on each update.
  final bool playing;
  final double speedFactor;
  final double totalSeconds;

  /// Defaults to the play button's height.
  final double? height;

  /// Null follows the width.
  final int? barCount;

  /// The unplayed bars; defaults to the outline colour, for use on a card.
  final Color? restColor;

  @override
  State<WaveScrubber> createState() => _WaveScrubberState();
}

class _WaveScrubberState extends State<WaveScrubber>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  late double _shown = widget.progress;
  double _base = 0;
  Duration _baseAt = Duration.zero;
  Duration _now = Duration.zero;

  bool get _animate =>
      widget.playing &&
      widget.totalSeconds > 0 &&
      !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(WaveScrubber old) {
    super.didUpdateWidget(old);
    if (old.progress != widget.progress ||
        old.playing != widget.playing ||
        old.speedFactor != widget.speedFactor ||
        old.totalSeconds != widget.totalSeconds) {
      _sync();
    }
  }

  /// A new position from the player: glide on from there.
  void _sync() {
    _shown = widget.progress;
    _base = widget.progress;
    _baseAt = _now;
    if (_animate) {
      if (!_ticker.isActive) {
        _now = Duration.zero;
        _baseAt = Duration.zero;
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    _now = elapsed;
    final seconds =
        (elapsed - _baseAt).inMicroseconds / Duration.microsecondsPerSecond;
    // Never run more than a second ahead of the last real position.
    final ahead = (seconds * widget.speedFactor).clamp(0.0, 1.0);
    final next = (_base + ahead / widget.totalSeconds).clamp(0.0, 1.0);
    if (next != _shown) setState(() => _shown = next);
    // At the end, or a full second past the last real position (no update
    // came): stop ticking until the next one. Saves frames, and keeps the
    // picture steady.
    if (next >= 1 || ahead >= 1) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _seekAt(Offset local, double width, TextDirection direction) {
    // The bars are drawn with Directionality, so the widget's own layout is
    // always LTR; convert the reading-direction position to time.
    var dx = local.dx / width;
    if (direction == TextDirection.rtl) dx = 1 - dx;
    widget.onSeek(dx.clamp(0.0, 1.0));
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
    final position = widget.position;
    final duration = widget.duration;
    final progress = _shown;
    final onSeek = widget.onSeek;
    final height = widget.height;
    final waveform = widget.waveform;
    final seed = widget.seed;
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
                    rest: widget.restColor ?? scheme.outlineVariant,
                    direction: direction,
                    barCount: widget.barCount,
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
