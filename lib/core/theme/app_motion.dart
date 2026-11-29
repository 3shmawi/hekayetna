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

  /// True when the user turned animations off (Reduce Motion).
  static bool reduced(BuildContext c) => MediaQuery.of(c).disableAnimations;

  /// [d], or zero when motion is reduced.
  static Duration of(BuildContext c, Duration d) =>
      reduced(c) ? Duration.zero : d;
}
