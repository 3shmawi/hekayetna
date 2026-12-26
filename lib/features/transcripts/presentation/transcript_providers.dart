import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:family_stories/features/transcripts/data/demo_transcript_repository.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/features/transcripts/data/transcript_repository.dart';
import 'package:family_stories/features/transcripts/data/transcripts_flag.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final transcriptRepositoryProvider = Provider<TranscriptRepository>((ref) {
  if (ref.watch(isDemoModeProvider)) return DemoTranscriptRepository();
  final remote = SupabaseTranscriptRepository(
    ref.watch(supabaseClientProvider),
  );
  final engine = ref.watch(syncEngineProvider);
  return engine == null
      ? remote
      : CachedTranscriptRepository(remote: remote, store: engine.store);
});

/// The words of one story; null while the feature is off or the story isn't
/// the member's to hear. Asked again each time a screen opens it.
// ignore: specify_nonobvious_property_types
final storyWordsProvider = FutureProvider.autoDispose
    .family<StoryWords?, String>((ref, storyId) async {
      if (!await ref.watch(transcriptsEnabledProvider.future)) return null;
      refreshOnChange(ref, {RowKind.story});
      ref.watch(currentUserIdProvider);
      return (await ref.watch(transcriptRepositoryProvider).words(storyId))
          .unwrap();
    });

/// The family's settings for words; null while the feature is off, offline or
/// without a family.
// ignore: specify_nonobvious_property_types
final transcriptionSettingsProvider =
    FutureProvider.autoDispose<TranscriptionSettings?>((ref) async {
      if (!await ref.watch(transcriptsEnabledProvider.future)) return null;
      final space = await ref.watch(currentSpaceProvider.future);
      if (space == null) return null;
      final result = await ref
          .watch(transcriptRepositoryProvider)
          .settings(space.id);
      return result is Success<TranscriptionSettings?> ? result.value : null;
    });

/// Stories whose words match the query. Empty while words are off and when the
/// server can't be asked: the search on the phone never depends on it.
// ignore: specify_nonobvious_property_types
final wordsSearchProvider = FutureProvider.autoDispose
    .family<List<WordsHit>, String>((ref, query) async {
      if (query.trim().isEmpty) return const [];
      final settings = await ref.watch(transcriptionSettingsProvider.future);
      final space = await ref.watch(currentSpaceProvider.future);
      if (space == null || !(settings?.enabled ?? false)) return const [];
      final result = await ref
          .watch(transcriptRepositoryProvider)
          .search(query, space.id);
      return result is Success<List<WordsHit>> ? result.value : const [];
    });
