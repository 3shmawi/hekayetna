import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/widgets/feed_story_card.dart';
import 'package:flutter/widgets.dart';

/// Search's result card as StorySearchPage builds it, from plain values.
Widget Function(BuildContext, Story) searchCard({
  Map<String, String> names = const {},
  DateTime? now,
  ValueChanged<Story>? onOpen,
  String? loadingStoryId,
}) =>
    (context, story) => FeedStoryCard(
      story: story,
      personNames: names,
      now: now ?? DateTime(2026, 12, 25),
      player: story.id == loadingStoryId
          ? PlayerState(storyId: story.id, status: PlayerStatus.loading)
          : const PlayerState(),
      currentUserId: 'me',
      onPlay: (_) {},
      onOpen: onOpen ?? (_) {},
      onMenuAction: (_, _) {},
    );
