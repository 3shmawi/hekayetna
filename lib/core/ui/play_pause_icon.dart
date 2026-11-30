import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_motion.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// The play / pause glyph that morphs (scale + fade) when [playing] changes.
/// Size and color default to the ambient icon theme.
class PlayPauseIcon extends StatelessWidget {
  const PlayPauseIcon({
    required this.playing,
    this.size,
    this.color,
    this.loading = false,
    super.key,
  });

  final bool playing;
  final double? size;
  final Color? color;

  /// Shows a progress indicator instead of the glyph (audio is loading).
  final bool loading;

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
      child: loading
          ? Semantics(
              key: const ValueKey('loading'),
              label: context.l10n.loading,
              child: SizedBox.square(
                dimension: size ?? AppDimens.iconMd,
                child: Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: Theme.of(context).colorScheme.copyWith(
                      primary: color ?? IconTheme.of(context).color,
                    ),
                  ),
                  child: const CircularProgressIndicator.adaptive(
                    strokeWidth: 2,
                  ),
                ),
              ),
            )
          : Icon(
              playing
                  ? AdaptiveIcons.pause(context)
                  : AdaptiveIcons.play(context),
              key: ValueKey(playing),
              size: size,
              color: color,
            ),
    );
  }
}
