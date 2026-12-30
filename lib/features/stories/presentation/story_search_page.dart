import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/invite_code.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/recent_searches_store.dart';
import 'package:family_stories/features/stories/data/share_search_flag.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/data/story_search.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/feed_filters.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/feed_story_card.dart';
import 'package:family_stories/features/stories/presentation/sending_state.dart';
import 'package:family_stories/features/stories/presentation/story_card_actions.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/stories/presentation/story_search_view.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// How long typing must pause before the results update.
const Duration kSearchDebounce = Duration(milliseconds: 200);

/// Search over the stories the member can already see (the same list as the
/// feed): no extra backend call. The query is only used on the device and
/// is never sent to analytics; only the result and query lengths are.
class StorySearchPage extends ConsumerStatefulWidget {
  const StorySearchPage({super.key});

  @override
  ConsumerState<StorySearchPage> createState() => _StorySearchPageState();
}

class _StorySearchPageState extends ConsumerState<StorySearchPage>
    with StoryCardActions<StorySearchPage> {
  @override
  String get analyticsSource => 'search';

  @override
  String? get spaceId => ref.read(currentSpaceProvider).value?.id;

  /// `go`, not push: pushing a tab's page over this full-screen one would
  /// build a second tab shell and crash go_router.
  @override
  void openInvite() => context.go('${AppRoutes.invite}?from=story');

  /// Closed first, or it comes back with the page it was left from.
  void _closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  @override
  void openStory(Story story) {
    _closeKeyboard();
    _remember();
    super.openStory(story);
  }

  /// One result, listening to what its own card shows: a position tick
  /// rebuilds only the playing card, never the page.
  Widget _card(Story story, Map<String, String> names) => Consumer(
    builder: (context, ref, _) {
      final player = ref.watch(
        audioPlayerControllerProvider.select(
          (p) => p.storyId == story.id ? p : null,
        ),
      );
      final library = ref.watch(audioLibraryProvider);
      final shelf = ref.watch(audioShelfProvider)?.value;
      final care = ref.watch(shareAndSearchEnabledProvider).value ?? false;
      final space = ref.watch(currentSpaceProvider).value;
      final transfer = ref.watch(
        transferStatesProvider.select((states) => states[story.id]),
      );
      return FeedStoryCard(
        story: story,
        personNames: names,
        now: ref.watch(homeClockProvider)(),
        player: player ?? const PlayerState(),
        currentUserId: ref.watch(currentUserIdProvider),
        showAudience: care,
        canInviteToHear:
            care &&
            space != null &&
            InviteCode.parse(space.inviteShortCode) is ShortInviteCode,
        waiting: ref.watch(
          waitingToSendProvider.select(
            (w) => w.value?.contains(story.id) ?? false,
          ),
        ),
        sending: cardSending(
          transfer,
          () => unawaited(ref.read(transferQueueProvider)?.retry(story.id)),
        ),
        onPhone: shelf?.onPhone.contains(story.id) ?? false,
        keepOptions: library == null || shelf == null
            ? null
            : (story) => keepOptionsFor(shelf, story),
        onPlay: playStory,
        onOpen: openStory,
        onMenuAction: onStoryMenu,
        onCardExpanded: () =>
            unawaited(Analytics.capture('story_card_expanded')),
        onPreviewOpened: (via) {
          _closeKeyboard();
          unawaited(Analytics.capture('story_preview_opened', {'via': via}));
        },
      );
    },
  );

  final _controller = TextEditingController();
  Timer? _debounce;

  /// The query the results show: the text after the debounce.
  var _settled = '';

  /// The settled query last reported to analytics.
  String? _reported;

  /// The topic and decade chips under the field.
  var _selection = const FeedSelection();

  final _recentStore = RecentSearchesStore();
  List<String> _recents = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_apply(_recentStore.read()));
  }

  Future<void> _apply(Future<List<String>> change) async {
    try {
      final next = await change;
      if (mounted) setState(() => _recents = next);
    } on Object {
      // Search works without its recents when the phone can't keep them.
    }
  }

  /// Keeps what was searched, once a result is opened or it is submitted.
  void _remember() {
    if (!(ref.read(shareAndSearchEnabledProvider).value ?? false)) return;
    unawaited(_apply(_recentStore.add(_controller.text)));
  }

  void _searchAgain(String query) {
    _debounce?.cancel();
    _controller.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    setState(() => _settled = query);
    _remember();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(kSearchDebounce, () {
      if (mounted) setState(() => _settled = text);
    });
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() => _settled = '');
  }

  void _report(int count, int queryLength) {
    unawaited(
      Analytics.capture(
        'stories_searched',
        searchEventProperties(resultCount: count, queryLength: queryLength),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.l10n;
    final spaceId = ref.watch(currentSpaceProvider).value?.id;
    final persons = spaceId == null
        ? const <Person>[]
        : ref.watch(personsProvider(spaceId)).value ?? const <Person>[];
    final names = {for (final p in persons) p.id: p.fullName};
    final feed = storyFeedProvider(const StoryFilter());
    final query = _settled;
    final selection = _selection;
    final loaded = ref.watch(feed);
    // While a background sync reloads the feed, keep searching what is here
    // (`whenData` alone would drop it and flash the skeleton).
    final source = loaded.isLoading && loaded.value != null
        ? AsyncData(loaded.value!)
        : loaded;
    final results = source.whenData((all) {
      // With no words typed, the chips alone list their stories.
      final found = normalizeForSearch(query).isEmpty
          ? (selection.isAll ? const <Story>[] : all)
          : searchStories(
              all,
              query,
              names: names,
              topicLabel: (topic) => topicLabel(s, topic),
            );
      return [
        for (final story in found)
          if ((selection.topic == null || story.topic == selection.topic) &&
              (selection.decade == null ||
                  (story.approxYear != null &&
                      story.approxYear! ~/ 10 * 10 == selection.decade)))
            story,
      ];
    });
    // Words are searched on the server; the list above never waits for it.
    final hits = normalizeForSearch(query).isEmpty
        ? const <WordsHit>[]
        : ref.watch(wordsSearchProvider(query)).value ?? const <WordsHit>[];
    final here = {for (final s in source.value ?? const <Story>[]) s.id: s};
    final inWords = [
      for (final hit in hits)
        if (here[hit.storyId] case final story?
            when (selection.topic == null || story.topic == selection.topic) &&
                (selection.decade == null ||
                    (story.approxYear != null &&
                        story.approxYear! ~/ 10 * 10 == selection.decade)))
          (story, hit),
    ];
    final options = FeedFilterOptions.from(
      ref.watch(feed).value ?? const <Story>[],
      persons,
    );

    final data = results.value;
    if (data != null && normalizeForSearch(query).isNotEmpty) {
      final key = query;
      if (_reported != key) {
        _reported = key;
        // Once per settled query; after the frame, never during build.
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _report(data.length, query.trim().length),
        );
      }
    } else if (query.isEmpty) {
      _reported = null;
    }

    final grouped = ref.watch(shareAndSearchEnabledProvider).value ?? false;
    return StorySearchView(
      grouped: grouped,
      people: grouped ? searchPeople(persons, query) : const [],
      storyCounts: {
        for (final person in persons)
          person.id: (source.value ?? const <Story>[])
              .where((story) => story.narratorIds.contains(person.id))
              .length,
      },
      onOpenPerson: (person) {
        _remember();
        // `go`, not push: pushing a tab's page over this full-screen one
        // would build a second tab shell and crash go_router.
        context.go(AppRoutes.personDetail(person.id));
      },
      recents: _recents,
      onRecent: _searchAgain,
      onRemoveRecent: (q) => unawaited(_apply(_recentStore.remove(q))),
      onClearRecents: () =>
          unawaited(_apply(_recentStore.clear().then((_) => const <String>[]))),
      onSubmitted: (_) => _remember(),
      inWords: inWords,
      onOpenWords: (story, hit) {
        _remember();
        unawaited(Analytics.capture('story_opened'));
        unawaited(
          ref
              .read(audioPlayerControllerProvider.notifier)
              .playFrom(
                story,
                Duration(milliseconds: hit.startMs),
                from: 'search',
              ),
        );
        unawaited(context.push(AppRoutes.storyDetail(story.id)));
      },
      controller: _controller,
      query: query,
      results: results,
      storyCard: (context, story) => _card(story, names),
      options: options,
      selection: selection,
      onSelectionChanged: (next) => setState(() => _selection = next),
      onChanged: _onChanged,
      onClear: _clear,
      onRetry: () => ref.invalidate(feed),
    );
  }
}
