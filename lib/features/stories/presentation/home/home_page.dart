import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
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
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/home/home_view.dart';
import 'package:family_stories/features/stories/presentation/sending_state.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_card.dart';
import 'package:family_stories/features/stories/presentation/share_suggestion_providers.dart';
import 'package:family_stories/features/stories/presentation/story_card_actions.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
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
    with WidgetsBindingObserver, StoryCardActions<HomePage> {
  @override
  String get analyticsSource => 'home';

  @override
  String get spaceId => widget.space.id;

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
      onPlay: playStory,
      onPhoneIds: shelf?.onPhone ?? const {},
      onPhoneOnly: library == null ? null : _onPhoneOnly,
      onToggleOnPhone: () => setState(() => _onPhoneOnly = !_onPhoneOnly),
      keepOptions: library == null || shelf == null
          ? null
          : (story) => keepOptionsFor(shelf, story),
      onOpen: openStory,
      onMenuAction: onStoryMenu,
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
}
