import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/connectivity_provider.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/elder/domain/elder_logic.dart';
import 'package:family_stories/features/elder/presentation/elder_listen_view.dart';
import 'package:family_stories/features/elder/presentation/elder_providers.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ElderListenPage extends ConsumerWidget {
  const ElderListenPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.l10n;
    ref.listen(audioPlayerControllerProvider, (previous, next) {
      final id = next.storyId;
      if (id != null &&
          next.status == PlayerStatus.completed &&
          previous?.status != PlayerStatus.completed) {
        unawaited(_heard(ref, id));
      }
    });
    final feed = ref.watch(storyFeedProvider(const StoryFilter()));
    final space = ref.watch(currentSpaceProvider).value;
    final persons = space == null
        ? const <Person>[]
        : ref.watch(personsProvider(space.id)).value ?? const <Person>[];
    final names = {for (final p in persons) p.id: p.fullName};
    final player = ref.watch(audioPlayerControllerProvider);
    final heard = ref.watch(elderHeardProvider).value;
    final uid = ref.watch(currentUserIdProvider);
    final elder = ref.watch(
      settingsControllerProvider.select((v) => v.elderPersonId),
    );
    final stories = elderStories(feed.value ?? const <Story>[]);
    final loaded = player.storyId;
    return PopScope(
      onPopInvokedWithResult: (_, _) => _stop(ref),
      child: ElderListenView(
        loading: feed.isLoading && !feed.hasValue,
        failed: feed.hasError && !feed.hasValue,
        offline: ref.watch(onlineProvider).value == false,
        onRetry: () {
          ref
            ..invalidate(currentSpaceProvider)
            ..invalidate(storyFeedProvider);
        },
        onBack: () {
          _stop(ref);
          context.go(AppRoutes.elderHome);
        },
        onTap: (id) {
          final story = stories.firstWhere((st) => st.id == id);
          final starting = player.storyId != id || !player.isPlaying;
          if (starting) {
            unawaited(Analytics.capture('elder_listen_played'));
          }
          unawaited(
            ref
                .read(audioPlayerControllerProvider.notifier)
                .playStory(story, from: 'elder'),
          );
        },
        items: [
          for (final story in stories)
            ElderStoryItem(
              id: story.id,
              title: story.title,
              narrator: [
                for (final n in story.narratorIds) ?names[n],
              ].join('، ').ifEmpty(s.feedNarratorFallback),
              duration: Duration(seconds: story.durationSeconds),
              isNew:
                  heard != null &&
                  isNewForElder(
                    story,
                    heard: heard,
                    userId: uid,
                    elderPersonId: elder,
                  ),
              playing: loaded == story.id && player.isPlaying,
              progress: loaded == story.id ? player.progress : null,
              failed: loaded == story.id && player.status == PlayerStatus.error,
            ),
        ],
      ),
    );
  }

  void _stop(WidgetRef ref) =>
      unawaited(ref.read(audioPlayerControllerProvider.notifier).stop());

  Future<void> _heard(WidgetRef ref, String id) async {
    final store = await ref.read(elderHeardStoreProvider.future);
    await store.add(id);
    ref.invalidate(elderHeardProvider);
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
