import 'package:family_stories/core/theme/app_motion.dart';
import 'package:flutter/material.dart';

/// Fades [child] in while it slides up a little, once, when it first
/// appears. Items with a higher [index] start later (up to
/// [AppMotion.staggerMax]). It never replays on rebuilds.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({required this.index, required this.child, super.key});

  final int index;
  final Widget child;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  late Animation<double> _opacity;
  late Animation<Offset> _offset;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    final steps = widget.index.clamp(0, AppMotion.staggerMax);
    final delay = AppMotion.staggerStep * steps;
    final total = delay + AppMotion.medium;
    final controller = AnimationController(vsync: this, duration: total);
    // The delay is the first part of the timeline, so it is frame-driven.
    final curve = CurvedAnimation(
      parent: controller,
      curve: Interval(
        delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: AppMotion.standard,
      ),
    );
    _controller = controller;
    _opacity = curve;
    _offset = Tween(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(curve);
    if (AppMotion.reduced(context)) {
      controller.value = 1;
    } else {
      controller.forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}
