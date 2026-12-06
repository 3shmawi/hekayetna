import 'package:family_stories/core/theme/app_motion.dart';
import 'package:flutter/material.dart';

/// Home's card entrance (spec 11): fades in while rising 12 px, 420 ms
/// ease-out, 70 ms apart. Only the first [AppMotion.cardStaggerMax] cards
/// animate; the rest, and everything with Reduce Motion, just appear. It
/// plays once and never on rebuilds.
class CardEnter extends StatefulWidget {
  const CardEnter({required this.index, required this.child, super.key});

  final int index;
  final Widget child;

  @override
  State<CardEnter> createState() => _CardEnterState();
}

class _CardEnterState extends State<CardEnter>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  late Animation<double> _t;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    if (AppMotion.reduced(context) ||
        widget.index >= AppMotion.cardStaggerMax) {
      return;
    }
    final delay = AppMotion.cardStagger * widget.index;
    final total = delay + AppMotion.cardEnter;
    final controller = AnimationController(vsync: this, duration: total);
    _t = CurvedAnimation(
      parent: controller,
      curve: Interval(
        delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: Curves.easeOut,
      ),
    );
    _controller = controller..forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, AppMotion.cardEnterOffset * (1 - _t.value)),
          child: child,
        ),
      ),
    );
  }
}
