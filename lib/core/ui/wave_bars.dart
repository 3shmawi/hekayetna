import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Bar heights for a story that has no waveform yet (older stories): a
/// steady pseudo-random pattern from the story id, so the same story always
/// draws the same bars. Values are 0.3..0.95.
List<double> pseudoWaveform(String seed, {int count = 28}) {
  var h = 2166136261;
  for (final unit in seed.codeUnits) {
    h = ((h ^ unit) * 16777619) & 0xFFFFFFFF;
  }
  final out = <double>[];
  for (var i = 0; i < count; i++) {
    h = (h * 1664525 + 1013904223) & 0xFFFFFFFF;
    out.add(0.3 + 0.65 * ((h >> 8) & 0xFFFF) / 0xFFFF);
  }
  return out;
}

/// The Design System `.hk-wave`: pill bars with a 3px gap, centred on the
/// middle line. Bars up to [progress] are drawn in [played], the rest in
/// [rest]. [progress] null paints every bar [played] (the live meter).
///
/// With [barCount] null, the number of bars follows the width (about 8.5px
/// bars) and [heights] is averaged down or stretched to fit. Bars start at
/// the reading start edge, so they mirror in RTL.
class WaveBars extends CustomPainter {
  WaveBars({
    required this.heights,
    required this.played,
    required this.rest,
    required this.direction,
    this.progress,
    this.barCount,
    this.gap = 3,
    this.pulse,
    this.pulseCount = 3,
  }) : super(repaint: pulse);

  final List<double> heights;
  final Color played;
  final Color rest;
  final TextDirection direction;
  final double? progress;
  final int? barCount;
  final double gap;

  /// While set, the [pulseCount] bars just before the playhead breathe
  /// (scaleY 1, .4, 1 over one loop of this animation, 120 ms apart). Needs
  /// a [progress]. Home's voice strip uses it while a story plays.
  final Animation<double>? pulse;
  final int pulseCount;

  /// The bar width the design draws at the card width (308px, 27 bars).
  static double get _slot => 8.5.w + 3.w;

  @override
  void paint(Canvas canvas, Size size) {
    if (heights.isEmpty || size.width <= 0) return;
    final gap = this.gap.w;
    // A fixed [barCount] drops bars when the width cannot fit them (large
    // text next to the strip).
    final fit = ((size.width + gap) / (gap + 2)).floor().clamp(1, 1 << 20);
    final count =
        (barCount == null ? null : math.min(barCount!, fit)) ??
        ((size.width + gap) / _slot).floor().clamp(8, 200);
    final barW = (size.width - gap * (count - 1)) / count;
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final from = (i * heights.length / count).floor();
      final to = ((i + 1) * heights.length / count).ceil().clamp(
        from + 1,
        heights.length,
      );
      var sum = 0.0;
      for (var j = from; j < to; j++) {
        sum += heights[j];
      }
      final v = (sum / (to - from)).clamp(0.08, 1.0);
      final h = v * size.height * _scale(i, count);
      final x = direction == TextDirection.rtl
          ? size.width - (i + 1) * barW - i * gap
          : i * (barW + gap);
      final bar = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, (size.height - h) / 2, barW, h),
        Radius.circular(barW / 2),
      );
      // How much of this bar is played (0..1): the edge moves through the
      // bar itself, so playback glides instead of jumping a bar at a time.
      final fill = progress == null
          ? 1.0
          : (progress! * count - i).clamp(0.0, 1.0);
      if (fill >= 1) {
        canvas.drawRRect(bar, paint..color = played);
        continue;
      }
      canvas.drawRRect(bar, paint..color = rest);
      if (fill <= 0) continue;
      final w = barW * fill;
      final clip = direction == TextDirection.rtl
          ? Rect.fromLTWH(x + barW - w, 0, w, size.height)
          : Rect.fromLTWH(x, 0, w, size.height);
      canvas
        ..save()
        ..clipRect(clip)
        ..drawRRect(bar, paint..color = played)
        ..restore();
    }
  }

  /// The pulse scale of bar [i]: 1 away from the playhead, 1 to .4 to 1.
  double _scale(int i, int count) {
    final p = progress;
    if (pulse == null || p == null) return 1;
    final head = (p * count).floor();
    if (i >= head || i < head - pulseCount) return 1;
    final t = (pulse!.value - (i % 3) * 120 / 700) % 1;
    return 1 - 0.6 * (0.5 - 0.5 * math.cos(2 * math.pi * t));
  }

  @override
  bool shouldRepaint(WaveBars old) =>
      old.pulse != pulse ||
      old.progress != progress ||
      old.heights != heights ||
      old.played != played ||
      old.rest != rest ||
      old.direction != direction ||
      old.barCount != barCount;
}
