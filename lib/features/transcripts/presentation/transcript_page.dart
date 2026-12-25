import 'dart:async';

import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/mini_player.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_actions.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_providers.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The words of one story, following the player (spec 10).
class TranscriptPage extends ConsumerStatefulWidget {
  const TranscriptPage({required this.storyId, super.key});

  final String storyId;

  @override
  ConsumerState<TranscriptPage> createState() => _TranscriptPageState();
}

class _TranscriptPageState extends ConsumerState<TranscriptPage> {
  Timer? _searched;

  @override
  void initState() {
    super.initState();
    unawaited(Analytics.capture('transcript_opened'));
  }

  @override
  void dispose() {
    _searched?.cancel();
    super.dispose();
  }

  /// Once per pause in typing, and only how many lines matched.
  void _onSearched(int count) {
    _searched?.cancel();
    _searched = Timer(const Duration(seconds: 1), () {
      unawaited(
        Analytics.capture('transcript_search', {
          'results_bucket': switch (count) {
            0 => '0',
            <= 5 => '1-5',
            _ => '6+',
          },
        }),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.storyId;
    final story = ref.watch(storyProvider(id));
    final words = ref.watch(storyWordsProvider(id));
    final player = ref.watch(audioPlayerControllerProvider);
    final controller = ref.read(audioPlayerControllerProvider.notifier);
    final value = story.value;
    final mine = player.storyId == id;
    final error = story.error ?? words.error;
    final failed = words.value?.status == TranscriptStatus.failed;
    final service = failed
        ? ref.watch(transcriptionSettingsProvider).value?.providerName ?? ''
        : '';
    return TranscriptView(
      // Nothing is shown for a story the member can't open.
      words: value == null ? null : words.value,
      loading: story.isLoading || words.isLoading,
      failure: error == null ? null : AppFailure.from(error),
      onReload: () {
        ref
          ..invalidate(storyProvider(id))
          ..invalidate(storyWordsProvider(id));
      },
      // Only while there is still a service to send it to.
      onTryAgain: (words.value?.isCreator ?? false) && service.isNotEmpty
          ? () => unawaited(requestWords(context, ref, id, service))
          : null,
      position: mine ? player.position : null,
      onSearched: _onSearched,
      onLine: (segment) {
        if (value == null) return;
        unawaited(Analytics.capture('transcript_line_tapped'));
        unawaited(controller.playFrom(value, segment.start, from: 'words'));
      },
      footer: _footer(player, value),
    );
  }

  Widget? _footer(PlayerState player, Story? story) {
    final playing = player.storyId;
    if (playing == null) return null;
    return MiniPlayer(
      title: player.title ?? story?.title ?? '',
      isPlaying: player.isPlaying,
      isLoading: player.status == PlayerStatus.loading,
      progress: player.progress,
      onToggle: () =>
          unawaited(ref.read(audioPlayerControllerProvider.notifier).toggle()),
      onOpen: () => playing == widget.storyId && context.canPop()
          ? context.pop()
          : unawaited(context.push(AppRoutes.storyDetail(playing))),
    );
  }
}
