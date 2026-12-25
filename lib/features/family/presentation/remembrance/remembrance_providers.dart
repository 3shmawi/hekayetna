import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/family/data/remembrance_flag.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The feed's anniversary cards for this member. Empty, and nothing is read,
/// while the flag is off.
// ignore: specify_nonobvious_property_types, the family type is inferred
final feedAnniversariesProvider =
    Provider.family<List<FeedAnniversary>, String>((ref, spaceId) {
      if (!(ref.watch(remembranceEnabledProvider).value ?? false)) {
        return const [];
      }
      return feedAnniversaries(
        ref.watch(personsProvider(spaceId)).value ?? const [],
        // Only what the repository returns for this member.
        ref.watch(storyFeedProvider(const StoryFilter())).value ?? const [],
        ref.watch(homeClockProvider)(),
      );
    });

/// A photo in the family's directory, by its storage path; null while it
/// can't be read (the initial shows instead).
// ignore: specify_nonobvious_property_types, the family type is inferred
final personPhotoProvider = FutureProvider.autoDispose
    .family<ImageProvider?, String>((ref, path) async {
      final url = await ref.watch(photoRepositoryProvider).createImageUrl(path);
      return switch (url) {
        Success(:final value) when value.startsWith('https://') => NetworkImage(
          value,
        ),
        _ => null,
      };
    });

/// Reports `anniversary_card_shown` once per app session.
final anniversaryShownProvider = Provider<VoidCallback>((ref) {
  var reported = false;
  return () {
    if (reported) return;
    reported = true;
    unawaited(Analytics.capture('anniversary_card_shown'));
  };
});

/// Queues the person's [voice] (stories the repository returned to this
/// member).
void playRemembered(WidgetRef ref, List<Story> voice) {
  unawaited(Analytics.capture('remembrance_played'));
  unawaited(
    ref
        .read(audioPlayerControllerProvider.notifier)
        .playQueue(voice, from: 'remembrance'),
  );
}

/// Opens Record with the memory of [personId] pre-filled.
void addMemory(BuildContext context, String personId) =>
    context.go(AppRoutes.recordMemory(personId));
