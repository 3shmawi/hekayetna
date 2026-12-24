import 'dart:async';

import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/theme/app_dimens.dart';
import 'package:family_stories/core/theme/app_text_styles.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/domain/pending_invite.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_providers.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Nour joined. Let her hear 'The first Om Ali'?" with Share and Not now.
class ShareSuggestionCard extends StatelessWidget {
  const ShareSuggestionCard({
    required this.name,
    required this.title,
    required this.onShare,
    required this.onDismiss,
    this.gender,
    this.busy = false,
    super.key,
  });

  final String name;
  final String title;

  /// Null when not known: the wording stays neutral.
  final PersonGender? gender;
  final bool busy;
  final VoidCallback onShare;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Padding(
        padding: EdgeInsets.all(AppDimens.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    AdaptiveIcons.invite(context),
                    size: AppDimens.iconMd,
                    color: scheme.primary,
                  ),
                ),
                SizedBox(width: AppDimens.sm),
                Expanded(
                  child: Text(
                    s.shareSuggestion(gender?.name ?? 'other', name, title),
                    style: AppTextStyles.body.copyWith(color: scheme.onSurface),
                  ),
                ),
              ],
            ),
            SizedBox(height: AppDimens.lg),
            AppButton.primary(
              key: const Key('share_suggestion_share'),
              label: s.shareSuggestionShare,
              busy: busy,
              onPressed: busy ? null : onShare,
            ),
            SizedBox(height: AppDimens.sm),
            AppButton.text(
              key: const Key('share_suggestion_dismiss'),
              expand: true,
              label: s.shareSuggestionNotNow,
              onPressed: busy ? null : onDismiss,
            ),
          ],
        ),
      ),
    );
  }
}

/// Wires [ShareSuggestionCard] for one person and story.
class ShareSuggestionSlot extends ConsumerStatefulWidget {
  const ShareSuggestionSlot({required this.suggestion, super.key});

  final ShareSuggestion suggestion;

  @override
  ConsumerState<ShareSuggestionSlot> createState() =>
      _ShareSuggestionSlotState();
}

class _ShareSuggestionSlotState extends ConsumerState<ShareSuggestionSlot> {
  var _busy = false;

  @override
  void initState() {
    super.initState();
    ref.read(shareSuggestedProvider)(widget.suggestion);
  }

  Future<void> _share(String name) async {
    setState(() => _busy = true);
    final say = appMessenger(context);
    final l10n = context.l10n;
    final done = await ref
        .read(pendingInvitesProvider.notifier)
        .share(widget.suggestion);
    say(done ? l10n.shareSuggestionDone(name) : l10n.shareSuggestionFailed);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final member = widget.suggestion.member;
    final persons =
        ref.watch(personsProvider(widget.suggestion.story.spaceId)).value ??
        const <Person>[];
    final person = persons
        .where(
          (p) => p.id == member.personId || p.linkedUserId == member.userId,
        )
        .firstOrNull;
    final name = member.displayName.trim().isEmpty
        ? context.l10n.memberNoName
        : member.displayName;
    return ShareSuggestionCard(
      name: name,
      title: widget.suggestion.story.title,
      gender: person?.gender,
      busy: _busy,
      onShare: () => unawaited(_share(name)),
      onDismiss: () => unawaited(
        ref.read(pendingInvitesProvider.notifier).dismiss(widget.suggestion),
      ),
    );
  }
}
