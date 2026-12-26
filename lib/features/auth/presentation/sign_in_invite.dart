import 'dart:async';

import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/pending_join.dart';
import 'package:family_stories/features/family/presentation/invite_entry.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// "Joining a family? Paste your invite" on the sign-in screen (flag
/// `join_links`). The code is kept (see [PendingJoin]) until signing in.
class SignInInvite extends StatefulWidget {
  const SignInInvite({this.open = false, super.key});

  /// Start with the field showing (the person said they have an invite).
  final bool open;

  @override
  State<SignInInvite> createState() => _SignInInviteState();
}

class _SignInInviteState extends State<SignInInvite> {
  late bool _open = widget.open;
  late bool _saved = PendingJoin.code != null;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    if (_saved) {
      return Semantics(
        liveRegion: true,
        child: Text(
          l10n.invitePasteSaved,
          key: const Key('sign_in_invite_saved'),
          textAlign: TextAlign.center,
          style: AppTextStyles.body.copyWith(color: scheme.onSurface),
        ),
      );
    }
    if (!_open) {
      return AppButton.text(
        key: const Key('sign_in_invite'),
        expand: true,
        wrap: true,
        label: l10n.invitePasteTitle,
        onPressed: () => setState(() => _open = true),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.invitePasteTitle,
          style: AppTextStyles.label.copyWith(color: scheme.onSurface),
        ),
        SizedBox(height: AppDimens.sm),
        InviteEntry(
          buttonLabel: l10n.inviteSave,
          primary: false,
          onCode: (code, via) {
            PendingJoin.save(code);
            unawaited(Analytics.capture('join_opened', {'via': via}));
            setState(() => _saved = true);
          },
        ),
      ],
    );
  }
}
