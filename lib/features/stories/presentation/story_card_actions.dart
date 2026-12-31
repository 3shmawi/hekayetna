import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/visibility_sentence.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/story_preview.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_providers.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/stories/presentation/story_visibility_actions.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// What can be done about [story]'s file: keep it, or remove it from this
/// phone. Own recordings are always here, so they have no choice.
({bool keep, bool remove}) storyKeepOptions(AudioShelf shelf, Story story) {
  if (shelf.own.contains(story.id)) return (keep: false, remove: false);
  final kept =
      shelf.keepEverything ||
      shelf.pinnedStories.contains(story.id) ||
      story.narratorIds.any(shelf.pinnedPeople.contains);
  return (
    keep: !kept,
    remove:
        shelf.pinnedStories.contains(story.id) ||
        (shelf.onPhone.contains(story.id) && !kept),
  );
}

/// What a story card does, shared by the pages that show cards (Home and
/// Search): play, open, and the preview's menu.
mixin StoryCardActions<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  /// The `from` of the play events: `home` or `search`.
  String get analyticsSource;

  /// The family whose members "Who can listen" names.
  String? get spaceId;

  /// "Invite someone to hear this".
  void openInvite() =>
      unawaited(context.push('${AppRoutes.invite}?from=story'));

  void playStory(Story story) {
    final player = ref.read(audioPlayerControllerProvider);
    // With the audio library the player reports it, with where it played from.
    if (ref.read(audioLibraryProvider) == null &&
        !(player.storyId == story.id && player.isPlaying)) {
      unawaited(Analytics.capture('story_played', {'from': analyticsSource}));
    }
    unawaited(
      ref
          .read(audioPlayerControllerProvider.notifier)
          .playStory(story, from: analyticsSource),
    );
  }

  /// What the preview offers: keeping, or removing from this phone.
  ({bool keep, bool remove}) keepOptionsFor(AudioShelf shelf, Story story) =>
      storyKeepOptions(shelf, story);

  void openStory(Story story) {
    unawaited(Analytics.capture('story_opened'));
    unawaited(context.push(AppRoutes.storyDetail(story.id)));
  }

  void onStoryMenu(Story story, StoryMenuActionV2 action) {
    if (!mounted) return;
    unawaited(
      Analytics.capture('story_menu_action', {
        'action': switch (action) {
          StoryMenuActionV2.play => 'play',
          StoryMenuActionV2.open => 'open',
          StoryMenuActionV2.whoCanListen => 'who_can_listen',
          StoryMenuActionV2.shareFamily => 'share_family',
          StoryMenuActionV2.keep => 'keep',
          StoryMenuActionV2.removeFromPhone => 'remove',
          StoryMenuActionV2.inviteToHear => 'invite_to_hear',
        },
      }),
    );
    final mine = ref.read(currentUserIdProvider) == story.createdBy;
    switch (action) {
      case StoryMenuActionV2.play:
        playStory(story);
      case StoryMenuActionV2.open:
        openStory(story);
      case StoryMenuActionV2.whoCanListen when mine:
        unawaited(_whoCanListen(story));
      case StoryMenuActionV2.shareFamily when mine:
        unawaited(_shareWithFamily(story));
      case StoryMenuActionV2.inviteToHear when mine:
        unawaited(
          ref
              .read(pendingInvitesProvider.notifier)
              .remember(story)
              // Without the member list nothing is remembered; the invite
              // still works.
              .then<void>((_) {}, onError: (Object _) {}),
        );
        openInvite();
      case StoryMenuActionV2.keep:
        unawaited(
          ref.read(audioLibraryProvider)?.pin(PinScope.story, story.id),
        );
      case StoryMenuActionV2.removeFromPhone:
        unawaited(ref.read(audioLibraryProvider)?.removeFromPhone(story.id));
      case _:
        break;
    }
  }

  Future<void> _whoCanListen(Story story) async {
    final s = context.l10n;
    final id = spaceId;
    final members =
        (id == null ? null : ref.read(membersProvider(id)).value) ??
        const <FamilyMember>[];
    await changeStoryVisibility(
      context,
      ref,
      story,
      (v) => visibilitySentence(
        s,
        visibility: v,
        selectedNames: [
          for (final m in members)
            if (story.recipientUserIds.contains(m.userId)) m.displayName,
        ],
        familyCount: members.length,
      ),
    );
  }

  Future<void> _shareWithFamily(Story story) async {
    final l10n = context.l10n;
    final result = await saveStoryEdit(
      context,
      ref,
      story.copyWith(visibility: StoryVisibility.family),
    );
    if (!mounted) return;
    if (result is Success<Story>) {
      showAppMessage(context, l10n.storySharedWithFamily);
    }
  }
}
