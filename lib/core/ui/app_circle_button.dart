import 'dart:math' as math;

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// A round 48 button on its own surface with a `line` border and an olive
/// icon: the family map's tools and the Record page's close.
class AppCircleButton extends StatelessWidget {
  const AppCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;

  /// Also the accessibility label.
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon),
      color: scheme.primary,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: Size.square(math.max(48, AppDimens.targetMin)),
        backgroundColor: scheme.surface,
        side: BorderSide(color: context.hk.line),
        splashFactory: context.isCupertino ? NoSplash.splashFactory : null,
      ),
    );
  }
}
