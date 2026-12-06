import 'package:flutter/material.dart';

/// Durations, curves and scales for every animation in the app. Each
/// animation collapses to nothing when the system asks for reduced motion
/// ([reduced]).
abstract final class AppMotion {
  static const fast = Duration(milliseconds: 120);
  static const medium = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 360);

  static const Curve standard = Curves.easeOutCubic;

  /// Overshoots; use sparingly.
  static const Curve emphasized = Curves.easeOutBack;
  static const Curve exit = Curves.easeInCubic;

  /// How far a pressed control shrinks.
  static const pressScale = 0.97;

  /// Delay between list items entering, and how many items count.
  static const staggerStep = Duration(milliseconds: 40);
  static const staggerMax = 8;

  // Home v2 (spec 11, `#artboard-Motion`).

  /// A card entering: 420 ms, rising [cardEnterOffset] px, [cardStagger]
  /// apart, the first [cardStaggerMax] only.
  static const cardEnter = Duration(milliseconds: 420);
  static const cardEnterOffset = 12.0;
  static const cardStagger = Duration(milliseconds: 70);
  static const cardStaggerMax = 6;

  /// Play to pause swap.
  static const playToggle = Duration(milliseconds: 200);

  /// Playhead bars loop.
  static const playhead = Duration(milliseconds: 700);

  /// Card expand and collapse.
  static const expand = Duration(milliseconds: 280);

  /// Record button breathing loop.
  static const breathe = Duration(milliseconds: 3200);

  /// New-family add button pulse loop.
  static const pulse = Duration(milliseconds: 2000);

  /// Skeleton shimmer loop.
  static const shimmer = Duration(milliseconds: 1400);

  /// "New" chip pop, with [chipPopCurve] (8 % overshoot).
  static const chipPop = Duration(milliseconds: 320);
  static const Curve chipPopCurve = _OvershootCurve();

  /// Long-press preview lift.
  static const previewLift = Duration(milliseconds: 360);

  /// Quick menu, and the delay before it starts.
  static const menu = Duration(milliseconds: 260);
  static const menuDelay = Duration(milliseconds: 120);

  /// Plain fade.
  static const fadeIn = Duration(milliseconds: 240);

  /// The Home easing: cubic-bezier(.2, .8, .2, 1).
  static const Curve ease = Cubic(0.2, 0.8, 0.2, 1);

  /// True when the user turned animations off (Reduce Motion).
  static bool reduced(BuildContext c) => MediaQuery.of(c).disableAnimations;

  /// [d], or zero when motion is reduced.
  static Duration of(BuildContext c, Duration d) =>
      reduced(c) ? Duration.zero : d;
}

/// Rises to exactly 1.08 (8 % overshoot) and settles at 1.
class _OvershootCurve extends Curve {
  const _OvershootCurve();

  static const _peak = 1.08;
  static const _peakAt = 0.6;

  @override
  double transformInternal(double t) {
    if (t < _peakAt) return Curves.easeOut.transform(t / _peakAt) * _peak;
    return _peak +
        (1 - _peak) * Curves.easeInOut.transform((t - _peakAt) / (1 - _peakAt));
  }
}
