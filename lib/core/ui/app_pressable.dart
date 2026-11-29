import 'dart:async';

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Press feedback for anything tappable: scales down a little while pressed,
/// a light haptic tick on tap, an ink ripple on Android and a fade on iOS.
/// `onTap == null` means disabled (no scale, no haptic).
///
/// [color], [border] and [shadows] paint the control's own surface so the
/// ripple shows above it (a surface painted by the child would hide it).
class AppPressable extends StatefulWidget {
  const AppPressable({
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.borderRadius,
    this.color,
    this.border,
    this.shadows,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;
  final Color? color;
  final BorderSide? border;
  final List<BoxShadow>? shadows;

  @override
  State<AppPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<AppPressable> {
  bool _pressed = false;

  bool get _enabled => widget.onTap != null;

  void _setPressed(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  void _tap() {
    unawaited(HapticFeedback.selectionClick());
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    final cupertino = context.isCupertino;
    final radius = widget.borderRadius;
    final shape = RoundedRectangleBorder(
      borderRadius: radius ?? BorderRadius.zero,
      side: widget.border ?? BorderSide.none,
    );

    final Widget surface;
    if (cupertino) {
      surface = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: _enabled ? _tap : null,
        onLongPress: widget.onLongPress,
        child: AnimatedOpacity(
          opacity: _pressed && _enabled && !reduced ? 0.7 : 1,
          duration: AppMotion.of(context, AppMotion.fast),
          child: Material(
            type: widget.color == null
                ? MaterialType.transparency
                : MaterialType.canvas,
            color: widget.color,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: widget.child,
          ),
        ),
      );
    } else {
      surface = Material(
        type: widget.color == null
            ? MaterialType.transparency
            : MaterialType.canvas,
        color: widget.color,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _enabled ? _tap : null,
          onLongPress: widget.onLongPress,
          onHighlightChanged: _enabled ? _setPressed : null,
          customBorder: shape,
          splashFactory: InkSparkle.splashFactory,
          child: widget.child,
        ),
      );
    }

    final decorated = widget.shadows == null
        ? surface
        : DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: widget.shadows,
            ),
            child: surface,
          );

    return Semantics(
      button: true,
      enabled: _enabled,
      child: AnimatedScale(
        scale: _pressed && _enabled && !reduced ? AppMotion.pressScale : 1,
        duration: AppMotion.of(context, AppMotion.fast),
        curve: AppMotion.standard,
        child: decorated,
      ),
    );
  }
}
