import 'dart:async';

import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/stories/presentation/story_sheets.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Saves [next] (an edited copy of a story), shows the failure message when
/// it fails and reports `story_edited` when it works. Used by the story page
/// and Home's story menu. Returns the result so callers can add their own
/// message.
Future<Result<Story>?> saveStoryEdit(
  BuildContext context,
  WidgetRef ref,
  Story next,
) async {
  final result = await ref.read(storyActionsProvider).updateStory(next);
  if (!context.mounted) return null;
  if (result case Failed(:final failure)) {
    showAppMessage(context, failure.message(context.l10n));
  } else {
    unawaited(Analytics.capture('story_edited'));
  }
  return result;
}

/// Opens the "Who can listen" sheet and saves what the creator picks.
Future<void> changeStoryVisibility(
  BuildContext context,
  WidgetRef ref,
  Story story,
  String Function(StoryVisibility) note,
) async {
  final next = await showVisibilitySheet(
    context,
    current: story.visibility,
    consequence: note,
  );
  if (next == null || !context.mounted) return;
  await saveStoryEdit(context, ref, story.copyWith(visibility: next));
}
