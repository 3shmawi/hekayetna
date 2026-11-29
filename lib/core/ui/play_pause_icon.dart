import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_motion.dart';
import 'package:flutter/material.dart';

/// The play / pause glyph that morphs (scale + fade) when [playing] changes.
/// Size and color default to the ambient icon theme.
class PlayPauseIcon extends StatelessWidget {
  const PlayPauseIcon({
    required this.playing,
    this.size,
    this.color,
    super.key,
  });

  final bool playing;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.medium),
      switchInCurve: AppMotion.standard,
      switchOutCurve: AppMotion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: animation, child: child),
      ),
      child: Icon(
        playing ? AdaptiveIcons.pause(context) : AdaptiveIcons.play(context),
        key: ValueKey(playing),
        size: size,
        color: color,
      ),
    );
  }
}
