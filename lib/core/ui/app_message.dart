import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';

/// A short message at the bottom of the screen ("Password updated."),
/// for every UI style: it doesn't need a Material `Scaffold` (the glass
/// style has none), and screen readers announce it.
///
/// After an `await`, the screen may be gone: take the messenger first.
/// ```dart
/// final message = appMessenger(context);
/// await save();
/// message(l10n.saved);
/// ```
///
/// With [actionLabel] the message carries one button; tapping it closes the
/// message and calls [onAction].
void Function(String message) appMessenger(
  BuildContext context, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  return (message) => showOverlayMessage(
    overlay,
    message,
    actionLabel: actionLabel,
    onAction: onAction,
  );
}

/// [appMessenger] when nothing is awaited first.
void showAppMessage(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) => appMessenger(context, actionLabel: actionLabel, onAction: onAction)(
  message,
);

/// For callers above the navigator (app/sync_triggers.dart), which have its
/// [overlay] but no context under it.
void showOverlayMessage(
  OverlayState? overlay,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  if (overlay == null || !overlay.mounted || message.isEmpty) return;
  late final OverlayEntry entry;
  var shown = true;
  void close() {
    if (!shown) return;
    shown = false;
    entry.remove();
  }

  entry = OverlayEntry(
    builder: (_) => _AppMessage(
      message: message,
      onDone: close,
      actionLabel: actionLabel,
      onAction: onAction,
    ),
  );
  overlay.insert(entry);
}

class _AppMessage extends StatefulWidget {
  const _AppMessage({
    required this.message,
    required this.onDone,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final VoidCallback onDone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<_AppMessage> createState() => _AppMessageState();
}

class _AppMessageState extends State<_AppMessage>
    with SingleTickerProviderStateMixin {
  // Fade in, stay, fade out: one animation, so tests settle on their own.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    // Longer when there is something to tap.
    duration: Duration(seconds: widget.actionLabel == null ? 4 : 8),
  )..forward().whenComplete(widget.onDone);

  late final Animation<double> _opacity = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 5),
    TweenSequenceItem(tween: ConstantTween(1), weight: 85),
    TweenSequenceItem(tween: Tween(begin: 1, end: 0), weight: 10),
  ]).animate(_controller);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PositionedDirectional(
      start: AppDimens.lg,
      end: AppDimens.lg,
      bottom: MediaQuery.paddingOf(context).bottom + AppDimens.xl,
      child: FadeTransition(
        opacity: _opacity,
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: scheme.inverseSurface,
            elevation: 6,
            borderRadius: BorderRadius.circular(AppDimens.radiusMd),
            child: Padding(
              padding: EdgeInsets.all(AppDimens.lg),
              child: _content(scheme),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(ColorScheme scheme) {
    final text = Text(
      widget.message,
      style: AppTextStyles.body.copyWith(color: scheme.onInverseSurface),
    );
    final label = widget.actionLabel;
    if (label == null) return text;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        text,
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            key: const Key('app_message_action'),
            style: TextButton.styleFrom(
              foregroundColor: scheme.inversePrimary,
              minimumSize: Size.square(AppDimens.targetMin),
              textStyle: AppTextStyles.label,
            ),
            onPressed: () {
              widget.onDone();
              widget.onAction?.call();
            },
            child: Text(label),
          ),
        ),
      ],
    );
  }
}
