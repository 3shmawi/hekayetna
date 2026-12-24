import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/pending_invite_store.dart';
import 'package:family_stories/features/stories/data/share_search_flag.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/domain/pending_invite.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final pendingInviteStoreProvider = Provider<PendingInviteStore>(
  (ref) => PendingInviteStore(),
);

/// The invites remembered on this phone, and what can be done with them.
final pendingInvitesProvider =
    AsyncNotifierProvider<PendingInvites, List<PendingInvite>>(
      PendingInvites.new,
    );

class PendingInvites extends AsyncNotifier<List<PendingInvite>> {
  Future<void> _queue = Future.value();

  @override
  Future<List<PendingInvite>> build() =>
      ref.watch(pendingInviteStoreProvider).read();

  /// One change at a time, each on what is stored now.
  Future<void> _change(List<PendingInvite> Function(List<PendingInvite>) edit) {
    final store = ref.read(pendingInviteStoreProvider);
    return _queue = _queue.then((_) async {
      final next = edit(await store.read());
      await store.write(next);
      if (ref.mounted) state = AsyncData(next);
    });
  }

  /// Remembers that someone was invited to hear [story]. Without the member
  /// list nothing is remembered: everyone would look new.
  Future<void> remember(Story story) async {
    final now = ref.read(homeClockProvider)().toUtc();
    final members = await ref.read(membersProvider(story.spaceId).future);
    if (!ref.mounted || members.isEmpty) return;
    await _change(
      (records) => addInvite(
        records,
        storyId: story.id,
        spaceId: story.spaceId,
        memberUserIds: {for (final m in members) m.userId},
        now: now,
      ),
    );
  }

  /// Never asks about this person and story again.
  Future<void> dismiss(ShareSuggestion suggestion) => _change(
    (records) => [
      for (final r in records)
        if (r.storyId == suggestion.story.id)
          r.copyWith(
            knownUserIds: {...r.knownUserIds, suggestion.member.userId},
          )
        else
          r,
    ],
  );

  /// Saves what a review dropped or settled.
  Future<void> prune(InviteReview Function(List<PendingInvite>) review) =>
      _change((records) => review(records).records);

  /// Adds the new member as a listener of the story. False when it could not
  /// be done safely; nothing is changed then.
  ///
  /// The repository's update replaces the whole list of listeners, so the
  /// story is read fresh from the server first (never from a copy that may
  /// be old) and nothing waiting to be sent may be overwritten.
  Future<bool> share(ShareSuggestion suggestion) async {
    final storyId = suggestion.story.id;
    final userId = suggestion.member.userId;
    try {
      final waiting = await ref.read(waitingToSendProvider.future);
      if (waiting.contains(storyId) ||
          ref.read(transferStatesProvider).containsKey(storyId)) {
        return false;
      }
      final story = await ref
          .read(remoteStoryRepositoryProvider)
          .getStory(storyId)
          .unwrap();
      if (story == null || story.createdBy != ref.read(currentUserIdProvider)) {
        return false;
      }
      // Someone who left meanwhile would make the whole list fail to save.
      final members = await ref
          .read(remoteFamilyRepositoryProvider)
          .listMembers(story.spaceId)
          .unwrap();
      if (!members.any((m) => m.userId == userId)) return false;
      final hears =
          story.visibility == StoryVisibility.family ||
          (story.visibility == StoryVisibility.selected &&
              story.recipientUserIds.contains(userId));
      if (!hears) {
        final result = await ref
            .read(storyActionsProvider)
            .updateStory(
              story.copyWith(
                visibility: StoryVisibility.selected,
                recipientUserIds: [
                  // A private story has no listeners to keep.
                  if (story.visibility == StoryVisibility.selected)
                    ...story.recipientUserIds,
                  userId,
                ],
              ),
            );
        if (result is Failed<Story>) return false;
        unawaited(Analytics.capture('story_share_suggestion_accepted'));
      }
      await dismiss(suggestion);
      return true;
    } on Object {
      // The repositories report unexpected errors themselves.
      return false;
    }
  }
}

/// What to ask on Home for the family `spaceId`, and what to tidy up. Null
/// until the invites, the members and the stories are all here.
// ignore: specify_nonobvious_property_types, the family type is inferred
final inviteReviewProvider = Provider.family<InviteReview?, String>((
  ref,
  spaceId,
) {
  if (!(ref.watch(shareAndSearchEnabledProvider).value ?? false)) return null;
  final records = ref.watch(pendingInvitesProvider).value;
  final userId = ref.watch(currentUserIdProvider);
  if (records == null || records.isEmpty || userId == null) return null;
  final members = ref.watch(membersProvider(spaceId));
  final stories = ref.watch(storyFeedProvider(const StoryFilter()));
  if (members.hasError || stories.hasError) return null;
  final m = members.value;
  final s = stories.value;
  if (m == null || m.isEmpty || s == null) return null;
  return reviewInvites(
    records: records,
    spaceId: spaceId,
    userId: userId,
    members: m,
    stories: s,
    now: ref.watch(homeClockProvider)().toUtc(),
  );
});

/// Reports `story_share_suggested` once per person and story while the app
/// runs.
final shareSuggestedProvider = Provider<void Function(ShareSuggestion)>((ref) {
  final reported = <String>{};
  return (suggestion) {
    if (reported.add('${suggestion.story.id}/${suggestion.member.userId}')) {
      unawaited(Analytics.capture('story_share_suggested'));
    }
  };
});

/// True when [review] has something to save.
bool inviteRecordsChanged(List<PendingInvite> before, InviteReview review) =>
    before.length != review.records.length ||
    review.records.any((r) => !before.contains(r));
