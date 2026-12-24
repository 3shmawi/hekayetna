import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/data/story_search.dart';
import 'package:family_stories/features/stories/domain/story_topics.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/feed_filters.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/stories/presentation/story_search_view.dart';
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

class _StorySearchPageState extends ConsumerState<StorySearchPage> {
  final _controller = TextEditingController();
  Timer? _debounce;

  /// The query the results show: the text after the debounce.
  var _settled = '';

  /// The settled query last reported to analytics.
  String? _reported;

  /// The topic and decade chips under the field.
  var _selection = const FeedSelection();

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

    return StorySearchView(
      controller: _controller,
      query: query,
      results: results,
      narratorNames: names,
      options: options,
      selection: selection,
      onSelectionChanged: (next) => setState(() => _selection = next),
      isDemo: ref.watch(isDemoModeProvider),
      playingStoryId: ref.watch(
        audioPlayerControllerProvider.select(
          (p) => p.isPlaying ? p.storyId : null,
        ),
      ),
      loadingStoryId: ref.watch(
        audioPlayerControllerProvider.select(
          (p) => p.status == PlayerStatus.loading ? p.storyId : null,
        ),
      ),
      onChanged: _onChanged,
      onClear: _clear,
      onRetry: () => ref.invalidate(feed),
      onOpen: (story) {
        unawaited(Analytics.capture('story_opened'));
        unawaited(context.push(AppRoutes.storyDetail(story.id)));
      },
      onPlay: (story) =>
          ref.read(audioPlayerControllerProvider.notifier).playStory(story),
    );
  }
}
