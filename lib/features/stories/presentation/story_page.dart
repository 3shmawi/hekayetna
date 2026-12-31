import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/router/app_routes.dart';
import 'package:family_stories/core/ui/app_message.dart';
import 'package:family_stories/core/widgets/state_views.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/safety/data/safety_repository.dart';
import 'package:family_stories/features/safety/presentation/report_sheet.dart';
import 'package:family_stories/features/stories/data/listening_store.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/domain/visibility_sentence.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:family_stories/features/stories/presentation/sending_state.dart';
import 'package:family_stories/features/stories/presentation/story_card_actions.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/stories/presentation/story_screens.dart';
import 'package:family_stories/features/stories/presentation/story_sheets.dart';
import 'package:family_stories/features/stories/presentation/story_view.dart';
import 'package:family_stories/features/stories/presentation/story_visibility_actions.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_actions.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_providers.dart';
import 'package:family_stories/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// One story: loads it through [storyProvider] and hands plain values to
/// [StoryView]. Playback goes through the app-wide player controller.
class StoryPage extends ConsumerWidget {
  const StoryPage({required this.storyId, super.key});

  final String storyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final story = ref.watch(storyProvider(storyId));
    final value = story.value;
    if (value != null) return _Loaded(story: value);
    if (story.isLoading) return const StoryStateView.loading();
    if (story.hasError) {
      return StoryStateView.error(
        failure: AppFailure.from(story.error!),
        onRetry: () => ref.invalidate(storyProvider(storyId)),
      );
    }
    // Missing or not shared: the backend does not say which, on purpose.
    return const StoryStateView.notShared();
  }
}

class _Loaded extends ConsumerWidget {
  const _Loaded({required this.story});

  final Story story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.l10n;
    final space = ref.watch(currentSpaceProvider).value;
    final persons = space == null
        ? const <Person>[]
        : ref.watch(personsProvider(space.id)).value ?? const <Person>[];
    final members = space == null
        ? const <FamilyMember>[]
        : ref.watch(membersProvider(space.id)).value ?? const <FamilyMember>[];
    final player = ref.watch(audioPlayerControllerProvider);
    final controller = ref.read(audioPlayerControllerProvider.notifier);
    final me = ref.watch(currentUserIdProvider);

    String? nameOf(String id) {
      for (final p in persons) {
        if (p.id == id) return p.fullName;
      }
      return null;
    }

    final narrator = story.narratorIds.map(nameOf).whereType<String>();
    String? recordedBy;
    for (final m in members) {
      if (m.userId == story.createdBy) recordedBy = m.displayName;
    }

    // Nothing to offer while stories aren't kept, or for a recording made
    // here (it is always on this phone), as in the card's menu.
    final shelf = ref.watch(audioShelfProvider)?.value;
    final library = ref.watch(audioLibraryProvider);
    bool? kept;
    VoidCallback? onKeep;
    if (library != null && shelf != null && !shelf.own.contains(story.id)) {
      final options = storyKeepOptions(shelf, story);
      final isKept = !options.keep;
      kept = isKept;
      // Kept by "everything" or by a person: not this page's to change.
      if (options.keep || options.remove) {
        onKeep = () {
          unawaited(
            Analytics.capture('story_menu_action', {
              'action': isKept ? 'remove' : 'keep',
            }),
          );
          unawaited(
            isKept
                ? library.removeFromPhone(story.id)
                : library.pin(PinScope.story, story.id),
          );
        };
      }
    }

    String note(StoryVisibility v) => visibilitySentence(
      s,
      visibility: v,
      selectedNames: [
        for (final m in members)
          if (story.recipientUserIds.contains(m.userId)) m.displayName,
      ],
      familyCount: members.length,
    );

    final resumeFrom = resumePoint(
      ref.watch(resumePositionProvider(story.id)).value,
      Duration(seconds: story.durationSeconds),
    );

    final words = ref.watch(storyWordsProvider(story.id)).value;
    final wordsSettings = ref.watch(transcriptionSettingsProvider).value;
    final isCreator = me != null && me == story.createdBy;

    return StoryView(
      onReport: me == null || isCreator
          ? null
          : () => unawaited(
              showReportSheet(
                context,
                ref,
                target: ReportTarget.story,
                targetId: story.id,
              ),
            ),
      onWords: words?.hasPage ?? false
          ? () => unawaited(context.push(AppRoutes.storyWords(story.id)))
          : null,
      wordsActions: isCreator
          ? wordsMenuActions(words, wordsSettings)
          : const [],
      resumeFrom: resumeFrom,
      onContinue: resumeFrom == null
          ? null
          : () => unawaited(
              controller.playStory(story, from: 'story', at: resumeFrom),
            ),
      story: story,
      player: player,
      narratorName: narrator.isEmpty ? s.feedNarratorFallback : narrator.first,
      recordedBy: recordedBy == null ? null : s.storyRecordedBy(recordedBy),
      waitingToSend:
          ref.watch(waitingToSendProvider).value?.contains(story.id) ?? false,
      sending: cardSending(
        ref.watch(transferStatesProvider)[story.id],
        () => unawaited(ref.read(transferQueueProvider)?.retry(story.id)),
      ),
      isCreator: isCreator,
      // A listener only sees their own grant, so no names or count.
      visibilityNote: !isCreator && story.visibility == StoryVisibility.selected
          ? s.storyVisChosen
          : note(story.visibility),
      kept: kept,
      onKeep: onKeep,
      onSkip: (delta) {
        if (player.storyId == story.id) unawaited(controller.skip(delta));
      },
      people: [
        for (final p in persons)
          if (story.peopleIds.contains(p.id)) p,
      ],
      photos: story.photoIds.isEmpty
          ? null
          : StoryPhotosGrid(photoIds: story.photoIds),
      onToggle: () => unawaited(
        player.storyId == story.id
            ? controller.toggle()
            : controller.playStory(story, from: 'story'),
      ),
      onSeek: (to) {
        if (player.storyId == story.id) unawaited(controller.seek(to));
      },
      onSpeed: () {
        final i = playbackSpeeds.indexOf(player.speed);
        unawaited(
          controller.setSpeed(playbackSpeeds[(i + 1) % playbackSpeeds.length]),
        );
      },
      onMenu: (action) => switch (action) {
        StoryMenuAction.edit => _edit(context, ref),
        StoryMenuAction.whoCanListen => _visibility(context, ref, note),
        StoryMenuAction.delete => _delete(context, ref),
        StoryMenuAction.writeWords => requestWords(
          context,
          ref,
          story.id,
          wordsSettings?.providerName ?? '',
        ),
        StoryMenuAction.leaveOutOfWords => leaveOutOfWords(
          context,
          ref,
          story.id,
        ),
        StoryMenuAction.includeInWords => includeInWords(
          context,
          ref,
          story.id,
        ),
      },
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final edited = await showEditDetailsSheet(context, story);
    if (edited == null || !context.mounted) return;
    await _save(context, ref, edited);
  }

  Future<void> _visibility(
    BuildContext context,
    WidgetRef ref,
    String Function(StoryVisibility) note,
  ) => changeStoryVisibility(context, ref, story, note);

  Future<void> _save(BuildContext context, WidgetRef ref, Story next) async {
    await saveStoryEdit(context, ref, next);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirmDeleteStory(context) || !context.mounted) return;
    final show = appMessenger(context);
    final l10n = context.l10n;
    final router = GoRouter.of(context);
    final result = await ref.read(storyActionsProvider).deleteStory(story);
    switch (result) {
      case Failed(:final failure):
        show(failure.message(l10n));
      case Success():
        unawaited(Analytics.capture('story_deleted'));
        if (ref.read(audioPlayerControllerProvider).storyId == story.id) {
          await ref.read(audioPlayerControllerProvider.notifier).stop();
        }
        show(l10n.storyDeleted);
        router.go(AppRoutes.stories);
    }
  }
}
