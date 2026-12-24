import 'dart:async';

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_motion.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/theme/app_theme.dart';
import 'package:family_stories/core/ui/app_button.dart';
import 'package:family_stories/core/ui/localized_digits.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Where a story being sent is, as a screen shows it (spec 13).
enum SendingPhase { preparing, sending, waiting, failed, sent }

@immutable
class CardSending {
  const CardSending(this.phase, {this.progress, this.onRetry});

  final SendingPhase phase;

  /// 0 to 1 while sending, when known.
  final double? progress;

  /// The "Try again" of a failed send.
  final VoidCallback? onRetry;

  /// Whether the play button carries a ring.
  bool get hasRing =>
      phase == SendingPhase.preparing || phase == SendingPhase.sending;

  /// The ring's value; null spins (preparing).
  double? get ring => phase == SendingPhase.sending ? progress : null;
}

/// The line that says where a send is: on the Home card and the story page.
class SendingLine extends StatelessWidget {
  const SendingLine({required this.sending, super.key});

  final CardSending sending;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final quiet = AppTextStyles.caption.copyWith(color: context.hk.inkSoft);
    final progress = sending.progress;
    return switch (sending.phase) {
      SendingPhase.preparing => Text(s.sendingPreparing, style: quiet),
      SendingPhase.sending => Text(
        progress == null
            ? s.sendingNow
            : s.sendingProgress(
                s.sendingPercent(
                  localizedDigits(
                    '${(progress * 100).round()}',
                    Localizations.localeOf(context),
                  ),
                ),
              ),
        style: quiet,
      ),
      SendingPhase.waiting => Row(
        children: [
          Icon(
            AdaptiveIcons.waitingToUpload(context),
            size: AppDimens.iconSm,
            color: context.hk.inkSoft,
          ),
          SizedBox(width: AppDimens.sm),
          Flexible(child: Text(s.sendingWaiting, style: quiet)),
        ],
      ),
      SendingPhase.failed => Row(
        children: [
          Icon(
            AdaptiveIcons.problem(context),
            size: AppDimens.iconSm,
            color: scheme.error,
          ),
          SizedBox(width: AppDimens.sm),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                s.sendingFailed,
                style: AppTextStyles.caption.copyWith(color: scheme.error),
              ),
            ),
          ),
          if (sending.onRetry != null)
            AppButton.text(
              key: const Key('sending_retry'),
              label: s.sendingRetry,
              onPressed: sending.onRetry,
            ),
        ],
      ),
      SendingPhase.sent => const _Sent(),
    };
  }
}

/// A check that fades after two seconds, leaving the normal card.
class _Sent extends StatefulWidget {
  const _Sent();

  @override
  State<_Sent> createState() => _SentState();
}

class _SentState extends State<_Sent> {
  static const _shown = Duration(seconds: 2);
  late final Timer _timer;
  var _gone = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_shown, () => setState(() => _gone = true));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedOpacity(
      key: const Key('sending_sent'),
      opacity: _gone ? 0 : 1,
      duration: AppMotion.of(context, AppMotion.slow),
      child: Row(
        children: [
          Icon(
            AdaptiveIcons.check(context),
            size: AppDimens.iconSm,
            color: scheme.primary,
          ),
          SizedBox(width: AppDimens.sm),
          Semantics(
            liveRegion: true,
            child: Text(
              context.l10n.sendingSent,
              style: AppTextStyles.caption.copyWith(color: context.hk.inkSoft),
            ),
          ),
        ],
      ),
    );
  }
}
