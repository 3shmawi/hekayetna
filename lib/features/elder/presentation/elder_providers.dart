import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/features/elder/data/elder_heard_store.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/prompts/data/prompt_flag.dart';
import 'package:family_stories/features/prompts/data/prompt_library_loader.dart';
import 'package:family_stories/features/prompts/domain/interview_prompt.dart';
import 'package:family_stories/features/prompts/domain/prompt_logic.dart';
import 'package:family_stories/features/prompts/presentation/prompts_providers.dart';
import 'package:family_stories/features/settings/presentation/settings_controller.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The person whose phone this is; null while unknown.
final elderPersonProvider = Provider<Person?>((ref) {
  final id = ref.watch(
    settingsControllerProvider.select((s) => s.elderPersonId),
  );
  final space = ref.watch(currentSpaceProvider).value;
  if (id == null || space == null) return null;
  final persons = ref.watch(personsProvider(space.id)).value;
  return persons?.where((p) => p.id == id).firstOrNull;
});

/// True only when the family was really read and the person is not in it (or
/// there is no family any more). Errors and a not-yet-synced phone say false,
/// so a bad connection never turns elder mode off.
final elderPersonGoneProvider = FutureProvider<bool>((ref) async {
  final id = ref.watch(
    settingsControllerProvider.select((s) => s.elderPersonId),
  );
  if (id == null) return false;
  final store = ref.watch(localStoreProvider);
  try {
    final space = await ref.watch(currentSpaceProvider.future);
    final persons = space == null
        ? const <Person>[]
        : await ref.watch(personsProvider(space.id).future);
    if (persons.any((p) => p.id == id)) return false;
    return persons.isNotEmpty || store == null || await store.hasPulled();
  } on Object {
    return false;
  }
});

final elderHeardStoreProvider = FutureProvider<ElderHeardStore>(
  (ref) async => ElderHeardStore(await SharedPreferences.getInstance()),
);

/// Stories heard to the end on this phone.
final elderHeardProvider = FutureProvider<Set<String>>((ref) async {
  ref.watch(currentUserIdProvider);
  final local = (await ref.watch(elderHeardStoreProvider.future)).read();
  final listened = await ref.watch(listeningStoreProvider)?.finished();
  return {...local, ...?listened};
});

/// The question of the week, offered to the elder; null while questions are
/// off or still loading.
final elderQuestionProvider = Provider<InterviewPrompt?>((ref) {
  if (!(ref.watch(interviewPromptsEnabledProvider).value ?? false)) {
    return null;
  }
  final library = ref.watch(promptLibraryProvider).value;
  if (library == null) return null;
  final person = ref.watch(
    settingsControllerProvider.select((s) => s.elderPersonId),
  );
  final answered = ref.watch(answeredPromptsProvider(person)).keys.toSet();
  return weeklyPrompt([
    for (final p in library.prompts)
      if (!answered.contains(p.id)) p,
  ], ref.watch(promptsClockProvider)());
});
