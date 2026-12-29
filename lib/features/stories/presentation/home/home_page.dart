import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/family/presentation/remembrance/feed_anniversary_cards.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_providers.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/memories/presentation/home_memories.dart';
import 'package:family_stories/features/memories/presentation/memories_providers.dart';
import 'package:family_stories/features/prompts/data/prompt_flag.dart';
import 'package:family_stories/features/prompts/presentation/weekly_prompt_card.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/share_search_flag.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/domain/pending_invite.dart';
import 'package:family_stories/features/stories/domain/visibility_sentence.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/home/home_view.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/story_preview.dart';
import 'package:family_stories/features/stories/presentation/sending_state.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_card.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_providers.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/stories/presentation/story_visibility_actions.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Home v2: reads the feed, people, members, player and the last visit from
/// providers and hands plain values to [HomeView]. Rebuilding never
/// refetches; only pull-to-refresh and Retry do. Saves "last visit" when
/// Home is left (page closed, another tab, app in the background).
class HomePage extends ConsumerStatefulWidget {
  const HomePage({required this.space, super.key});

  final FamilySpace space;

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage>
    with WidgetsBindingObserver {
  late final HomeVisitController _visit;
  late final PlayingCardVisible _cardVisible;
  String? _narratorId;
  bool _onPhoneOnly = false;
  bool _away = false;
  bool _viewedReported = false;

  @override
  void initState() {
    super.initState();
    _visit = ref.read(homeVisitProvider.notifier);
    _cardVisible = ref.read(playingCardVisibleProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_visit.markLeft());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _leave();
      case AppLifecycleState.resumed:
        _enter();
      case _:
        break;
    }
  }

  void _leave() {
    if (_away) return;
    _away = true;
    unawaited(_visit.markLeft());
  }

  void _enter() {
    if (!_away) return;
    _away = false;
    unawaited(_visit.reload());
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(feedNarratorRequestProvider, (_, id) {
        if (id == null) return;
        setState(() => _narratorId = id);
        ref.read(feedNarratorRequestProvider.notifier).request(null);
      })
      ..listen(currentTabProvider, (prev, next) {
        if (next != 0) {
          _leave();
        } else {
          _enter();
        }
      });
    final spaceId = widget.space.id;
    final feed = ref.watch(storyFeedProvider(const StoryFilter()));
    final visit = ref.watch(homeVisitProvider);
    final persons = ref.watch(personsProvider(spaceId)).value ?? const [];
    final members = ref.watch(membersProvider(spaceId)).value;
    final player = ref.watch(audioPlayerControllerProvider);
    // The memories row is read with the stories, so it doesn't push them down
    // a moment later.
    final memoriesPending =
        ref.watch(memoriesEnabledProvider).value != false &&
        ref.watch(memoryInputsProvider) is AsyncLoading;
    final stories = feed.hasError || (visit.loaded && !memoriesPending)
        ? feed
        : const AsyncLoading<List<Story>>();
    final now = ref.watch(homeClockProvider)();
    final data = stories.value;
    if (!_viewedReported && data != null) {
      _viewedReported = true;
      // Trace only when the stories came from the phone's database.
      if (ref.read(localStoreProvider) != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => Monitoring.reportHomeFirstFrame(),
        );
      }
      final lastVisit = visit.lastVisit;
      final hasNew =
          lastVisit != null && data.any((s) => s.createdAt.isAfter(lastVisit));
      unawaited(Analytics.capture('home_viewed', {'has_new': hasNew}));
    }
    final library = ref.watch(audioLibraryProvider);
    final shelf = ref.watch(audioShelfProvider)?.value;
    final care = ref.watch(shareAndSearchEnabledProvider).value ?? false;
    // One attention card at a time: an anniversary comes first.
    final anniversary = ref.watch(feedAnniversariesProvider(spaceId)).isEmpty
        ? null
        : FeedAnniversaryCards(spaceId: spaceId);
    return HomeView(
      stories: stories,
      now: now,
      lastVisit: visit.lastVisit,
      selectedNarratorId: _narratorId,
      personNames: {for (final p in persons) p.id: p.fullName},
      familyName: widget.space.name,
      isSoloFamily: members != null && members.length <= 1,
      currentUserId: ref.watch(currentUserIdProvider),
      player: player,
      anniversarySlot: anniversary ?? _shareSlot(spaceId),
      showAudience: care,
      canInviteToHear:
          care &&
          InviteCode.parse(widget.space.inviteShortCode) is ShortInviteCode,
      memoriesSlot: ref.watch(homeMemoriesProvider(spaceId)).isEmpty
          ? null
          : HomeMemories(spaceId: spaceId),
      questionSlot: (ref.watch(interviewPromptsEnabledProvider).value ?? false)
          ? const WeeklyPromptCard(glass: true)
          : null,
      onInvite: () => unawaited(context.push('${AppRoutes.invite}?from=home')),
      onSearch: () => unawaited(context.push(AppRoutes.search)),
      onPerson: (id) {
        setState(() => _narratorId = id);
        unawaited(Analytics.capture('home_person_filtered'));
      },
      onPlay: _play,
      onPhoneIds: shelf?.onPhone ?? const {},
      onPhoneOnly: library == null ? null : _onPhoneOnly,
      onToggleOnPhone: () => setState(() => _onPhoneOnly = !_onPhoneOnly),
      keepOptions: library == null || shelf == null
          ? null
          : (story) => _keepOptions(shelf, story),
      onOpen: _open,
      onMenuAction: _onMenu,
      onRefresh: _refresh,
      onRetry: () => ref.invalidate(storyFeedProvider(const StoryFilter())),
      onSeeQuestions: () =>
          unawaited(context.push(AppRoutes.promptsFrom('home'))),
      onCardExpanded: () => unawaited(Analytics.capture('story_card_expanded')),
      onPreviewOpened: (via) =>
          unawaited(Analytics.capture('story_preview_opened', {'via': via})),
      onPlayingCardVisible: (visible) => _cardVisible.set(visible: visible),
      waitingIds: ref.watch(waitingToSendProvider).value ?? const {},
      sending: {
        for (final MapEntry(key: id, value: state)
            in ref.watch(transferStatesProvider).entries)
          id: ?cardSending(
            state,
            () => unawaited(ref.read(transferQueueProvider)?.retry(id)),
          ),
      },
    );
  }

  /// Pull-to-refresh. Offline the stories on the phone stay, so say why
  /// nothing new came.
  Future<void> _refresh() async {
    await ref.read(storyFeedProvider(const StoryFilter()).notifier).refresh();
    if (!mounted) return;
    final phase = ref.read(syncEngineProvider)?.status.value.phase;
    if (phase == SyncPhase.offline) {
      showAppMessage(context, context.l10n.errorNetwork);
    }
  }

  /// The oldest "joined, share?" question; also saves what the review
  /// dropped or settled.
  Widget? _shareSlot(String spaceId) {
    final review = ref.watch(inviteReviewProvider(spaceId));
    if (review == null) return null;
    final records = ref.read(pendingInvitesProvider).value ?? const [];
    if (inviteRecordsChanged(records, review)) {
      final userId = ref.read(currentUserIdProvider)!;
      final members = ref.read(membersProvider(spaceId)).value!;
      final stories = ref.read(storyFeedProvider(const StoryFilter())).value!;
      final now = ref.read(homeClockProvider)().toUtc();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref
              .read(pendingInvitesProvider.notifier)
              .prune(
                (stored) => reviewInvites(
                  records: stored,
                  spaceId: spaceId,
                  userId: userId,
                  members: members,
                  stories: stories,
                  now: now,
                ),
              ),
        );
      });
    }
    final next = review.suggestions.firstOrNull;
    if (next == null) return null;
    return ShareSuggestionSlot(
      key: ValueKey('share_${next.story.id}_${next.member.userId}'),
      suggestion: next,
    );
  }

  void _play(Story story) {
    final player = ref.read(audioPlayerControllerProvider);
    // With the audio library the player reports it, with where it played from.
    if (ref.read(audioLibraryProvider) == null &&
        !(player.storyId == story.id && player.isPlaying)) {
      unawaited(Analytics.capture('story_played', {'from': 'home'}));
    }
    unawaited(
      ref
          .read(audioPlayerControllerProvider.notifier)
          .playStory(story, from: 'home'),
    );
  }

  /// What the preview offers: keeping, or removing from this phone. Own
  /// recordings are always here.
  ({bool keep, bool remove}) _keepOptions(AudioShelf shelf, Story story) {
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

  void _open(Story story) {
    unawaited(Analytics.capture('story_opened'));
    unawaited(context.push(AppRoutes.storyDetail(story.id)));
  }

  void _onMenu(Story story, StoryMenuActionV2 action) {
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
        _play(story);
      case StoryMenuActionV2.open:
        _open(story);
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
        unawaited(context.push('${AppRoutes.invite}?from=story'));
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
    final members =
        ref.read(membersProvider(widget.space.id)).value ??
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
