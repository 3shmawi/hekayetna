import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/notifications/local_notifications.dart';
import 'package:family_stories/core/notifications/notifications.dart';
import 'package:family_stories/core/notifications/reminder_scheduler.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/family/domain/remembrance.dart';
import 'package:family_stories/features/family/presentation/remembrance/remembrance_providers.dart';
import 'package:family_stories/features/memories/data/memories_flag.dart';
import 'package:family_stories/features/memories/data/memory_feedback_store.dart';
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:family_stories/features/memories/domain/memory_feedback.dart';
import 'package:family_stories/features/memories/domain/memory_picker.dart';
import 'package:family_stories/features/prompts/data/prompt_flag.dart';
import 'package:family_stories/features/prompts/data/prompt_library_loader.dart';
import 'package:family_stories/features/prompts/domain/interview_prompt.dart';
import 'package:family_stories/features/prompts/domain/prompt_logic.dart';
import 'package:family_stories/features/prompts/presentation/prompts_providers.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/presentation/home/home_controller.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderFamily;

/// The device's reminders. Demo mode never schedules or asks; tests use a
/// fake.
final notificationsProvider = Provider<Notifications>(
  (ref) => ref.watch(isDemoModeProvider)
      ? const NoNotifications()
      : LocalNotifications(),
);

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => ReminderScheduler(
    notifications: ref.watch(notificationsProvider),
    clock: ref.watch(homeClockProvider),
  ),
);

/// The database (emptied at sign-out), else preferences.
final memoryFeedbackStoreProvider = Provider<MemoryFeedbackStore>((ref) {
  final store = ref.watch(localStoreProvider);
  return store == null
      ? PrefsMemoryFeedbackStore()
      : DriftMemoryFeedbackStore(store.database);
});

final memoryFeedbackProvider = FutureProvider<MemoryFeedback>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(memoryFeedbackStoreProvider).read();
}, retry: (_, _) => null);

/// Hides a memory for good.
Future<void> hideMemory(WidgetRef ref, Memory memory) async {
  unawaited(Analytics.capture('memory_hidden', {'kind': memory.kind.slug}));
  final now = ref.read(homeClockProvider)();
  await ref.read(memoryFeedbackStoreProvider).hide(memory.key, now);
  ref.invalidate(memoryFeedbackProvider);
}

/// "Fewer like this": that kind half as often for 90 days.
Future<void> fewerMemories(WidgetRef ref, MemoryKind kind) async {
  final now = ref.read(homeClockProvider)();
  await ref.read(memoryFeedbackStoreProvider).fewer(kind, dateOnly(now));
  ref.invalidate(memoryFeedbackProvider);
}

/// Stories heard to the end; null when the phone keeps no history.
final finishedStoriesProvider = FutureProvider<Set<String>?>(
  (ref) async => await ref.watch(listeningStoreProvider)?.finished(),
  retry: (_, _) => null,
);

/// Everything the picker reads, for the row and the reminders.
class MemoryInputs {
  const MemoryInputs({
    required this.stories,
    required this.persons,
    required this.feedback,
    this.finished,
    this.myUserId,
    this.myPersonId,
    this.prompts,
    this.asked,
    this.answered = const {},
  });

  final List<Story> stories;
  final List<Person> persons;
  final MemoryFeedback feedback;
  final Set<String>? finished;
  final String? myUserId;
  final String? myPersonId;

  /// The question library and whom to ask; null with prompts off.
  final PromptLibrary? prompts;
  final Person? asked;
  final Set<String> answered;

  WeekQuestion? questionFor(DateTime day) {
    final library = prompts;
    final person = asked;
    if (library == null || person == null) return null;
    final prompt = weeklyPrompt([
      for (final p in library.prompts)
        if (!answered.contains(p.id)) p,
    ], day);
    return prompt == null ? null : WeekQuestion(prompt: prompt, person: person);
  }

  /// [skip] are keys the screen already shows another way.
  List<Memory> pick(
    DateTime today, {
    Set<String> skip = const {},
    bool withQuestion = true,
    int limit = kMaxMemories,
  }) => pickMemories(
    today: today,
    stories: stories,
    persons: persons,
    feedback: skip.isEmpty
        ? feedback
        : MemoryFeedback(
            hidden: {...feedback.hidden, ...skip},
            fewer: feedback.fewer,
          ),
    finished: finished,
    question: withQuestion ? questionFor(today) : null,
    myUserId: myUserId,
    myPersonId: myPersonId,
    limit: limit,
  );
}

/// Loading while something is still being read; an error when it can't be
/// read (the row is then absent and the reminders stay as they are); null
/// data with the flag off or without a family.
final memoryInputsProvider = Provider<AsyncValue<MemoryInputs?>>((ref) {
  final enabled = ref.watch(memoriesEnabledProvider);
  if (enabled.value != true) {
    return enabled.hasValue || enabled.hasError
        ? const AsyncData(null)
        : const AsyncLoading();
  }
  final space = ref.watch(currentSpaceProvider);
  final spaceId = space.value?.id;
  if (spaceId == null) {
    return switch (space) {
      AsyncData() => const AsyncData(null),
      AsyncError(:final error, :final stackTrace) => AsyncError(
        error,
        stackTrace,
      ),
      _ => const AsyncLoading(),
    };
  }
  final stories = ref.watch(storyFeedProvider(const StoryFilter()));
  final persons = ref.watch(personsProvider(spaceId));
  final members = ref.watch(membersProvider(spaceId));
  final feedback = ref.watch(memoryFeedbackProvider);
  final finished = ref.watch(finishedStoriesProvider);
  final promptsOn = ref.watch(interviewPromptsEnabledProvider).value ?? false;
  final library = promptsOn ? ref.watch(promptLibraryProvider) : null;
  // Not the question library: the row never waits for it (the reminders plan
  // again once it is read).
  final waiting = [stories, persons, members, feedback, finished];
  if (waiting.any((v) => !v.hasValue && !v.hasError)) {
    return const AsyncLoading();
  }
  if (!stories.hasValue || !persons.hasValue) {
    return AsyncError(stories.error ?? persons.error!, StackTrace.current);
  }
  final userId = ref.watch(currentUserIdProvider);
  final told = stories.requireValue;
  final everyone = persons.requireValue;
  // Whom the week's question is for: as the question card chooses, never
  // someone who passed.
  final order = orderAsking([
    for (final p in everyone)
      if (!isRemembered(p))
        AskablePerson(
          id: p.id,
          name: p.fullName,
          storyCount: told.where((s) => s.narratorIds.contains(p.id)).length,
        ),
  ]);
  final asked = order.isEmpty
      ? null
      : everyone.firstWhere((p) => p.id == order.first.id);
  return AsyncData(
    MemoryInputs(
      stories: told,
      persons: everyone,
      feedback: feedback.value ?? const MemoryFeedback(),
      finished: finished.value,
      myUserId: userId,
      myPersonId: members.value
          ?.where((m) => m.userId == userId)
          .firstOrNull
          ?.personId,
      prompts: library?.value,
      asked: asked,
      answered: asked == null
          ? const {}
          : ref.watch(answeredPromptsProvider(asked.id)).keys.toSet(),
    ),
  );
});

/// Today's memories for Home's row. What Home already shows another way is
/// left out: the anniversary card (spec 09) and the question card.
final ProviderFamily<List<Memory>, String> homeMemoriesProvider =
    Provider.family<List<Memory>, String>((ref, spaceId) {
      final inputs = ref.watch(memoryInputsProvider).value;
      if (inputs == null) return const [];
      return inputs.pick(
        ref.watch(homeClockProvider)(),
        skip: {
          for (final card in ref.watch(feedAnniversariesProvider(spaceId)))
            '${MemoryKind.anniversary.slug}:${card.person.id}',
        },
        withQuestion:
            !(ref.watch(interviewPromptsEnabledProvider).value ?? false),
      );
    });

/// Asks the listener for the permission sheet at the next good moment.
final reminderPromptProvider =
    NotifierProvider<ReminderPrompt, ReminderPromptRequest>(ReminderPrompt.new);

typedef ReminderPromptRequest = ({bool sent, bool row});

/// A story was sent, or the memories row appeared.
class ReminderPrompt extends Notifier<ReminderPromptRequest> {
  @override
  ReminderPromptRequest build() => (sent: false, row: false);

  void storySent() => state = (sent: true, row: state.row);

  void rowShown() {
    if (!state.row) state = (sent: state.sent, row: true);
  }
}
