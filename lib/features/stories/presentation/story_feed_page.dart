import 'dart:async';
import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/app_ui.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/join_links_flag.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/presentation/display_name_dialog.dart';
import 'package:family_stories/features/family/presentation/remembrance/feed_anniversary_cards.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_providers.dart';
import 'package:family_stories/features/prompts/data/prompt_flag.dart';
import 'package:family_stories/features/prompts/presentation/weekly_prompt_card.dart';
import 'package:family_stories/features/safety/presentation/terms_sheet.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/feed_filters.dart';
import 'package:family_stories/features/stories/presentation/home/home_page.dart';
import 'package:family_stories/features/stories/presentation/home/home_providers.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/home_loading_view.dart';
import 'package:family_stories/features/stories/presentation/no_space_view.dart';
import 'package:family_stories/features/stories/presentation/story_feed_view.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Home: reads the space and the feed from providers. With the `home_v2`
/// flag on it shows [HomePage] (spec 11); otherwise it hands plain values to
/// [StoryFeedView]. Rebuilding never refetches; only pull-to-refresh and
/// Retry do.
class StoryFeedPage extends ConsumerStatefulWidget {
  const StoryFeedPage({super.key});

  @override
  ConsumerState<StoryFeedPage> createState() => _StoryFeedPageState();
}

class _StoryFeedPageState extends ConsumerState<StoryFeedPage> {
  var _selection = const FeedSelection();

  @override
  Widget build(BuildContext context) {
    final homeV2 = ref.watch(homeV2EnabledProvider);
    ref.listen(feedNarratorRequestProvider, (_, id) {
      // With the new Home on, HomePage handles the request.
      if (id == null || homeV2.value == true) return;
      setState(() => _selection = FeedSelection(narratorId: id));
      ref.read(feedNarratorRequestProvider.notifier).request(null);
    });
    final space = ref.watch(currentSpaceProvider);
    final notifier = ref.read(currentSpaceProvider.notifier);
    return switch (space) {
      AsyncData(value: null) => AppScaffold(
        body: NoSpaceView(
          pasteInvite: ref.watch(joinLinksEnabledProvider).value ?? false,
          confirm: () => ensureTermsAccepted(context, ref),
          onCreate: (name) => _thenAskName(notifier.createSpace(name)),
          onJoin: (code) => _thenAskName(notifier.joinSpace(code)),
        ),
      ),
      AsyncData(value: final s?) => switch (homeV2) {
        AsyncData(value: true) => HomePage(space: s),
        AsyncData() || AsyncError() => _feed(s.id),
        _ => const HomeLoadingView(),
      },
      AsyncError(:final error) => AppScaffold(
        body: ErrorView(
          failure: AppFailure.from(error),
          onRetry: notifier.refresh,
        ),
      ),
      _ => const HomeLoadingView(),
    };
  }

  /// After a family is created or joined, ask once what the family calls
  /// the person, if they have no name yet. Cancelling skips it (Settings >
  /// Account can set it later).
  Future<Result<FamilySpace>> _thenAskName(
    Future<Result<FamilySpace>> action,
  ) async {
    final result = await action;
    if (result is Success<FamilySpace> && mounted) {
      unawaited(_askNameIfMissing());
    }
    return result;
  }

  Future<void> _askNameIfMissing() async {
    final r = await ref.read(familyRepositoryProvider).getMyDisplayName();
    if (!mounted) return;
    if (r case Success(:final value) when value.trim().isEmpty) {
      await showDisplayNameDialog(context, ref, current: '');
    }
  }

  Widget _feed(String spaceId) {
    final feed = storyFeedProvider(_selection.toFilter());
    // Chips come from the unfiltered list, so they stay while one is on.
    final all = ref.watch(storyFeedProvider(const StoryFilter()));
    final persons = ref.watch(personsProvider(spaceId)).value ?? const [];
    final options = FeedFilterOptions.from(all.value ?? const [], persons);
    return StoryFeedView(
      anniversarySlot: ref.watch(feedAnniversariesProvider(spaceId)).isEmpty
          ? null
          : FeedAnniversaryCards(spaceId: spaceId),
      // Nothing at all with the flag off, so the feed is unchanged.
      questionSlot: (ref.watch(interviewPromptsEnabledProvider).value ?? false)
          ? const WeeklyPromptCard()
          : null,
      stories: ref.watch(feed),
      options: options,
      selection: _selection,
      narratorNames: {for (final p in persons) p.id: p.fullName},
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
      onSelectionChanged: (next) {
        setState(() => _selection = next);
        unawaited(
          Analytics.capture('story_feed_filtered', {
            'narrator': next.narratorId != null,
            'topic': next.topic != null,
            'decade': next.decade != null,
          }),
        );
      },
      onRefresh: () async {
        await ref.read(feed.notifier).refresh();
        if (!_selection.isAll) {
          await ref
              .read(storyFeedProvider(const StoryFilter()).notifier)
              .refresh();
        }
      },
      onRetry: () => ref.invalidate(feed),
      onOpen: (story) {
        unawaited(Analytics.capture('story_opened'));
        unawaited(context.push(AppRoutes.storyDetail(story.id)));
      },
      onPlay: (story) =>
          ref.read(audioPlayerControllerProvider.notifier).playStory(story),
      onRecord: () => context.go(AppRoutes.record),
      onSearch: () => unawaited(context.push(AppRoutes.search)),
      onAccount: () => context.go(AppRoutes.settings),
    );
  }
}
