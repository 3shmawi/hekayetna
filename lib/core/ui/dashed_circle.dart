import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A dashed ring around an empty spot: somebody still to be chosen or added.
class DashedCircle extends CustomPainter {
  const DashedCircle({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    const dashes = 28;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = color;
    final rect = (Offset.zero & size).deflate(paint.strokeWidth / 2);
    for (var i = 0; i < dashes; i++) {
      final start = i * 2 * math.pi / dashes;
      canvas.drawArc(rect, start, math.pi / dashes, false, paint);
    }
  }

  @override
  bool shouldRepaint(DashedCircle old) =>
      old.color != color || old.strokeWidth != strokeWidth;
}
