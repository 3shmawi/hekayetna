import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/story_search.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The words of stories (spec 10). Who may read and change what is enforced
/// by the database (migration 0016); only the server writes words.
abstract class TranscriptRepository {
  /// Null when the member may not hear the story.
  Future<Result<StoryWords?>> words(String storyId);

  /// Null when the member isn't in the family.
  Future<Result<TranscriptionSettings?>> settings(String spaceId);

  /// Family owner only.
  Future<Result<void>> setEnabled(String spaceId, {required bool enabled});

  /// Family owner only: deletes the words of every story in the family.
  Future<Result<void>> deleteAll(String spaceId);

  /// Story creator only; leaving a story out deletes its words.
  Future<Result<void>> setOptOut(String storyId, {required bool optOut});

  /// Story creator only; also "Try again". False when the server says no.
  Future<Result<bool>> request(String storyId);

  Future<Result<List<WordsHit>>> search(String query, String spaceId);
}

class SupabaseTranscriptRepository implements TranscriptRepository {
  SupabaseTranscriptRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<Result<StoryWords?>> words(String storyId) => guard(() async {
    final json = await _client.rpc<Map<String, dynamic>?>(
      'story_words',
      params: {'p_story': storyId},
    );
    return json == null ? null : StoryWords.fromJson(json);
  });

  @override
  Future<Result<TranscriptionSettings?>> settings(String spaceId) =>
      guard(() async {
        final json = await _client.rpc<Map<String, dynamic>?>(
          'transcription_settings',
          params: {'p_space': spaceId},
        );
        return json == null ? null : TranscriptionSettings.fromJson(json);
      });

  @override
  Future<Result<void>> setEnabled(String spaceId, {required bool enabled}) =>
      guard(
        () => _client.rpc<void>(
          'set_transcription_enabled',
          params: {'p_space': spaceId, 'p_enabled': enabled},
        ),
      );

  @override
  Future<Result<void>> deleteAll(String spaceId) => guard(
    () => _client.rpc<void>(
      'delete_family_transcripts',
      params: {'p_space': spaceId},
    ),
  );

  @override
  Future<Result<void>> setOptOut(String storyId, {required bool optOut}) =>
      guard(() async {
        // Row-level security answers someone else's story with no rows.
        final rows = await _client
            .from('stories')
            .update({'transcription_opt_out': optOut})
            .eq('id', storyId)
            .select('id');
        if (rows.isEmpty) throw const NotFoundFailure();
      });

  @override
  Future<Result<bool>> request(String storyId) => guard(
    () => _client.rpc<bool>('request_transcript', params: {'p_story': storyId}),
  );

  @override
  Future<Result<List<WordsHit>>> search(String query, String spaceId) => guard(
    () async {
      final rows = await _client.rpc<List<dynamic>>(
        'search_transcripts',
        params: {'p_query': tidyQuery(query), 'p_space': spaceId},
      );
      return [
        for (final r in rows.cast<Map<String, dynamic>>())
          WordsHit(
            storyId: r['story_id'] as String,
            startMs: (r['start_ms'] as num).toInt(),
            snippet: r['snippet'] as String,
          ),
      ];
    },
    // Local search never waits for this one.
    retries: 0,
  );
}

/// Keeps the words of an opened story on the phone, so they can be read
/// offline. The server is asked first; its answer replaces the copy.
class CachedTranscriptRepository implements TranscriptRepository {
  CachedTranscriptRepository({required this.remote, required this.store});

  final TranscriptRepository remote;
  final LocalStore store;

  @override
  Future<Result<StoryWords?>> words(String storyId) async {
    final result = await remote.words(storyId);
    switch (result) {
      case Success(value: final words)
          when words?.status == TranscriptStatus.ready:
        await store.saveWords(storyId, words!.toJson());
      case Success():
        await store.deleteWords(storyId);
      case Failed(:final failure)
          when failure is NetworkFailure || failure is TimeoutFailure:
        final kept = await store.words(storyId);
        if (kept != null) return Success(StoryWords.fromJson(kept));
      case Failed():
    }
    return result;
  }

  @override
  Future<Result<void>> setOptOut(String storyId, {required bool optOut}) async {
    final result = await remote.setOptOut(storyId, optOut: optOut);
    if (result is Success && optOut) await store.deleteWords(storyId);
    return result;
  }

  @override
  Future<Result<TranscriptionSettings?>> settings(String spaceId) =>
      remote.settings(spaceId);

  @override
  Future<Result<void>> setEnabled(String spaceId, {required bool enabled}) =>
      remote.setEnabled(spaceId, enabled: enabled);

  @override
  Future<Result<void>> deleteAll(String spaceId) => remote.deleteAll(spaceId);

  @override
  Future<Result<bool>> request(String storyId) => remote.request(storyId);

  @override
  Future<Result<List<WordsHit>>> search(String query, String spaceId) =>
      remote.search(query, spaceId);
}
