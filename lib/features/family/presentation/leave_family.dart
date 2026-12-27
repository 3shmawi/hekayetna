import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/adaptive/adaptive.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/export/presentation/export_providers.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/presentation/family_tree_providers.dart';
import 'package:family_stories/features/safety/presentation/safety_providers.dart';
import 'package:family_stories/features/stories/data/recent_searches_store.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_providers.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Asks, then leaves [space]. The last member is told it deletes everything.
Future<void> leaveFamily(BuildContext context, FamilySpace space) async {
  final s = context.l10n;
  // Taken before any await: this screen goes away with the family.
  final container = ProviderScope.containerOf(context);
  final show = appMessenger(context);
  final router = GoRouter.maybeOf(context);
  // Fresh, so the warning is about who is really still here. An old list
  // could hide that this deletes everything, so without one, don't ask.
  if (await container.read(syncEngineProvider)?.sync() case final failure?) {
    show(failure.message(s));
    return;
  }
  final members = await container
      .read(familyRepositoryProvider)
      .listMembers(space.id);
  if (members case Failed(:final failure)) {
    show(failure.message(s));
    return;
  }
  if (!context.mounted) return;
  final last = (members as Success<List<FamilyMember>>).value.length <= 1;
  final ok = await showAdaptiveDialog<bool>(
    context: context,
    builder: (context) => AlertDialog.adaptive(
      title: Text(s.leaveFamilyTitle(space.name)),
      content: Text(last ? s.leaveFamilyLastBody : s.leaveFamilyBody),
      actions: [
        AdaptiveDialogAction(
          key: const Key('leave_family_cancel'),
          isDefault: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        AdaptiveDialogAction(
          key: const Key('leave_family_confirm'),
          isDestructive: true,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(last ? s.leaveFamilyDeleteAll : s.leaveFamily),
        ),
      ],
    ),
  );
  if (ok != true) return;
  final result = await container
      .read(familyRepositoryProvider)
      .leaveSpace(space.id);
  switch (result) {
    case Failed(:final failure):
      show(failure.message(s));
    case Success(value: final deleted):
      unawaited(Analytics.capture('family_left', {'last_member': deleted}));
      await _forgetFamily(container);
      router?.go(AppRoutes.home);
      show(s.leaveFamilyDone);
  }
}

/// What this phone kept about the family it just left.
Future<void> _forgetFamily(ProviderContainer container) async {
  try {
    await container
        .read(audioPlayerControllerProvider.notifier)
        .stop(save: false);
    await RecentSearchesStore().clear();
    await container.read(pendingInviteStoreProvider).clear();
    container.read(exportControllerProvider.notifier).reset();
    await container.read(exportFilesProvider).wipe();
  } on Object catch (error, stackTrace) {
    unawaited(Monitoring.captureException(error, stackTrace));
  }
  await container.read(currentSpaceProvider.notifier).refresh();
  container
    ..invalidate(pendingInvitesProvider)
    ..invalidate(storyFeedProvider)
    ..invalidate(storyProvider)
    ..invalidate(personsProvider)
    ..invalidate(membersProvider)
    ..invalidate(relationshipsProvider)
    ..invalidate(spacePhotosProvider)
    ..invalidate(hiddenMembersProvider);
}
