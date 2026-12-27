import 'dart:async';

import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_providers.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_view.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/keep_person_switch.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Wires the family's stories, the photo and the player into
/// [RemembranceView].
class RemembrancePage extends ConsumerStatefulWidget {
  const RemembrancePage({
    required this.person,
    required this.personNames,
    required this.onEdit,
    this.menu,
    super.key,
  });

  final Person person;
  final Map<String, String> personNames;
  final VoidCallback onEdit;
  final Widget? menu;

  @override
  ConsumerState<RemembrancePage> createState() => _RemembrancePageState();
}

class _RemembrancePageState extends ConsumerState<RemembrancePage> {
  @override
  void initState() {
    super.initState();
    unawaited(Analytics.capture('remembrance_opened'));
  }

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final date = person.deathDate;
    final feed = storyFeedProvider(const StoryFilter());
    final path = person.photoPath;
    return RemembranceView(
      person: person,
      personNames: widget.personNames,
      stories: ref.watch(feed),
      anniversary: date == null
          ? null
          : anniversaryOn(date, ref.watch(homeClockProvider)()),
      photo: path == null ? null : ref.watch(personPhotoProvider(path)).value,
      onPlayVoice: (voice) => playRemembered(ref, voice),
      onPlayStory: (story) {
        unawaited(Analytics.capture('remembrance_played'));
        unawaited(
          ref
              .read(audioPlayerControllerProvider.notifier)
              .playStory(story, from: 'remembrance'),
        );
      },
      onAddMemory: () => addMemory(context, person.id),
      onSeeAll: () {
        ref.read(feedNarratorRequestProvider.notifier).request(person.id);
        context.go(AppRoutes.stories);
      },
      onEdit: widget.onEdit,
      onDetails: () =>
          unawaited(context.push(AppRoutes.personDetails(person.id))),
      onRetry: () => ref.invalidate(feed),
      onCardShown: ref.read(anniversaryShownProvider),
      footer: KeepPersonSwitch(personId: person.id),
      menu: widget.menu,
    );
  }
}
