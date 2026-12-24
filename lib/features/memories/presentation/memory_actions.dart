import 'dart:async';

import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The topic of a birthday nudge ("childhood").
const kBirthdayTopic = 'childhood_first_home';

/// Record with [personId] as the narrator and the topic (and question) set.
/// Both are picked from known ids, never from a link's text.
void recordWith(
  BuildContext context,
  WidgetRef ref, {
  required String personId,
  required String topic,
  String? promptId,
}) {
  ref.read(settingsControllerProvider.notifier).setLastNarrator(personId);
  context.go(
    Uri(
      path: AppRoutes.record,
      queryParameters: {'topic': topic, 'prompt': ?promptId},
    ).toString(),
  );
}

/// A card was tapped: the story opens and plays, a nudge opens Record.
void openMemory(BuildContext context, WidgetRef ref, Memory memory) {
  unawaited(
    Analytics.capture('memory_opened', {
      'kind': memory.kind.slug,
      'from': 'home',
    }),
  );
  if (memory.story case final story?) {
    unawaited(
      ref
          .read(audioPlayerControllerProvider.notifier)
          .playStory(story, from: 'memory'),
    );
    unawaited(context.push(AppRoutes.storyDetail(story.id)));
    return;
  }
  final question = memory.question;
  recordWith(
    context,
    ref,
    personId: memory.person!.id,
    topic: question?.prompt.topic ?? kBirthdayTopic,
    promptId: question?.prompt.id,
  );
}
