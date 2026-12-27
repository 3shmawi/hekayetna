import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/safety/presentation/safety_providers.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Asks, then hides [member]'s stories and photos from me.
Future<void> hideMember(BuildContext context, FamilyMember member) async {
  final s = context.l10n;
  // Taken before any await: the list can be rebuilt meanwhile.
  final container = ProviderScope.containerOf(context);
  final show = appMessenger(context);
  final name = member.displayName.trim().isEmpty
      ? s.memberNoName
      : member.displayName;
  final ok = await showAdaptiveDialog<bool>(
    context: context,
    builder: (context) => AlertDialog.adaptive(
      title: Text(s.hideMemberTitle(name)),
      content: Text(s.hideMemberBody),
      actions: [
        AdaptiveDialogAction(
          key: const Key('hide_member_cancel'),
          isDefault: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        AdaptiveDialogAction(
          key: const Key('hide_member_confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(s.hideMember),
        ),
      ],
    ),
  );
  if (ok != true) return;
  // Found while their story is still readable.
  final playing = await _playsStoryOf(container, member.userId);
  final result = await container
      .read(safetyRepositoryProvider)
      .hideMember(member.userId);
  switch (result) {
    case Failed(:final failure):
      show(failure.message(s));
    case Success():
      unawaited(Analytics.capture('member_hidden'));
      if (playing) {
        await container
            .read(audioPlayerControllerProvider.notifier)
            .stop(save: false);
      }
      await _refresh(container);
  }
}

Future<void> showMemberAgain(BuildContext context, FamilyMember member) async {
  final s = context.l10n;
  final container = ProviderScope.containerOf(context);
  final show = appMessenger(context);
  final result = await container
      .read(safetyRepositoryProvider)
      .showMember(member.userId);
  switch (result) {
    case Failed(:final failure):
      show(failure.message(s));
    case Success():
      unawaited(Analytics.capture('member_shown'));
      await _refresh(container);
  }
}

Future<bool> _playsStoryOf(ProviderContainer container, String userId) async {
  final id = container.read(audioPlayerControllerProvider).storyId;
  if (id == null) return false;
  final story = await container.read(storyRepositoryProvider).getStory(id);
  return story.fold<bool>(
    onSuccess: (value) => value?.createdBy == userId,
    onFailure: (_) => false,
  );
}

/// The server decides what I may see now: read it again.
Future<void> _refresh(ProviderContainer container) async {
  await container.read(syncEngineProvider)?.sync();
  container
    ..invalidate(hiddenMembersProvider)
    ..invalidate(storyFeedProvider)
    ..invalidate(storyProvider)
    ..invalidate(spacePhotosProvider);
}
