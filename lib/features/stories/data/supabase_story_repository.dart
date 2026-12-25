import 'dart:io';
import 'dart:math';

import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/recording/data/audio_format.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Live backend implementation. Row-level security decides what rows come
/// back; this client asks plainly and never filters on the user's behalf.
class SupabaseStoryRepository implements StoryRepository {
  SupabaseStoryRepository(this._client);
  final SupabaseClient _client;

  static const _select =
      '*, story_narrators(person_id), story_people(person_id), '
      'story_photos(photo_id), story_recipients(grantee_user_id)';

  String get _uid => _client.auth.currentUser!.id;

  @override
  Future<Result<List<Story>>> listStories(
    String spaceId, {
    StoryFilter? filter,
  }) => guard(() => _listStories(spaceId, filter: filter));

  @override
  Future<Result<Story?>> getStory(String storyId) =>
      guard(() => _getStory(storyId));

  @override
  Future<Result<Story>> createStory(Story story) =>
      guard(() => _createStory(story));

  @override
  Future<Result<Story>> updateStory(Story story) =>
      guard(() => _updateStory(story));

  @override
  Future<Result<void>> deleteStory(String storyId) =>
      guard(() => _deleteStory(storyId));

  @override
  Future<Result<String>> createAudioUrl(String audioPath) =>
      guard(() => _createAudioUrl(audioPath));

  /// How long one upload of [bytes] may run: the slower of two minutes and
  /// the time at 32 KB/s, at most 15 minutes.
  @visibleForTesting
  static Duration uploadTimeout(int bytes) {
    final seconds = max(120, bytes ~/ (32 * 1024));
    return Duration(seconds: min(seconds, 15 * 60));
  }

  /// One attempt only: a timed-out upload keeps running, and a retry would
  /// start a second write to the same path. The saver reconciles a
  /// duplicate through [audioSize].
  @override
  Future<Result<String>> uploadAudio(
    String localPath,
    String storagePath,
  ) async {
    final int bytes;
    try {
      bytes = await File(localPath).length();
    } on Exception catch (e) {
      return Failed(AppFailure.from(e));
    }
    return await guard(
      () => _uploadAudio(localPath, storagePath),
      retries: 0,
      timeout: uploadTimeout(bytes),
    );
  }

  @override
  Future<Result<int?>> audioSize(String storagePath) => guard(
    () => _audioSize(storagePath),
    retries: 1,
    timeout: const Duration(seconds: 30),
  );

  @override
  Future<Result<void>> deleteAudio(String storagePath) => guard(
    () => _deleteAudio(storagePath),
    retries: 1,
    timeout: const Duration(seconds: 30),
  );

  Future<List<Story>> _listStories(
    String spaceId, {
    StoryFilter? filter,
  }) async {
    var q = _client.from('stories').select(_select).eq('space_id', spaceId);
    final f = filter;
    if (f?.topic != null) q = q.eq('topic', f!.topic!);
    if (f?.yearFrom != null) q = q.gte('approx_year', f!.yearFrom!);
    if (f?.yearTo != null) q = q.lte('approx_year', f!.yearTo!);
    final rows = await q.order('created_at', ascending: false);
    var stories = [
      for (final r in rows as List)
        Story.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
    if (f?.narratorId != null) {
      stories = stories
          .where((s) => s.narratorIds.contains(f!.narratorId))
          .toList();
    }
    if (f?.personId != null) {
      stories = stories
          .where((s) => s.peopleIds.contains(f!.personId))
          .toList();
    }
    return stories;
  }

  Future<Story?> _getStory(String storyId) async {
    final rows = await _client
        .from('stories')
        .select(_select)
        .eq('id', storyId)
        .limit(1);
    if ((rows as List).isEmpty) return null; // includes "not allowed to see it"
    return Story.fromJson(Map<String, dynamic>.from(rows[0] as Map));
  }

  Future<Story> _createStory(Story story) async {
    final values = <String, Object?>{
      'id': story.id.isNotEmpty ? story.id : _newId(),
      'space_id': story.spaceId,
      'title': story.title,
      'description': story.description,
      'topic': story.topic,
      'approx_date_label': story.approxDateLabel,
      'approx_year': story.approxYear,
      'visibility': story.visibility.name,
      'audio_path': story.audioPath,
      'duration_seconds': story.durationSeconds,
      'created_by': _uid,
    };
    final waveform = story.waveform;
    // No `.select()`: returning the row would run the SELECT policy against
    // a row the same statement is still inserting. The row is read back
    // afterwards, in its own request.
    Future<void> insert(Map<String, Object?> v) async {
      await _client.from('stories').insert(v);
    }

    try {
      if (waveform == null) {
        await insert(values);
      } else {
        try {
          await insert({...values, 'waveform': waveform});
        } on PostgrestException catch (e) {
          // A backend that has not applied the waveform migration yet
          // rejects the whole insert (no row is created), so one retry
          // without the waveform cannot duplicate the story. Any other error
          // is real.
          if (!_isMissingWaveformColumn(e)) rethrow;
          await insert(values);
        }
      }
    } on PostgrestException catch (e) {
      // 23505: this id already exists (an earlier attempt created it). Only
      // the caller's own story, in the same space and with the same audio,
      // is completed; anything else is a real error.
      if (e.code != '23505') rethrow;
      final mine = await _getStory(values['id']! as String);
      if (mine == null ||
          mine.createdBy != _uid ||
          mine.spaceId != story.spaceId ||
          mine.audioPath != story.audioPath) {
        rethrow;
      }
    }
    final id = values['id']! as String;
    // The row is read back in its own request; if it cannot be read, the
    // save is not reported as done.
    final current = await _getStory(id);
    if (current == null) throw const PostgrestException(message: 'unreadable');
    await _addMissingJoins(id, story, current);
    final done = await _getStory(id);
    if (done == null) throw const PostgrestException(message: 'unreadable');
    return done;
  }

  static String _newId() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// PostgREST says PGRST204 ("Could not find the 'waveform' column ...") for
  /// an unknown column; Postgres itself says 42703 (undefined_column).
  static bool _isMissingWaveformColumn(PostgrestException e) {
    final mentionsWaveform = e.message.contains('waveform');
    return mentionsWaveform && (e.code == 'PGRST204' || e.code == '42703');
  }

  Future<Story> _updateStory(Story story) async {
    final before = await _getStory(story.id);
    final visibilityChanged = before?.visibility != story.visibility;
    // Old grants go first, so removing someone from a "selected" story or
    // making a shared story private takes their access away. A family story
    // that stays a family story keeps its snapshot: re-saving it must not
    // share it with members who joined after it was shared.
    // A "selected" story loses only the people taken off it: the others are
    // never removed, so a failure half way can't cost them the story.
    final staysSelected =
        before != null &&
        !visibilityChanged &&
        story.visibility == StoryVisibility.selected;
    if (staysSelected) {
      final removed = [
        for (final u in before.recipientUserIds)
          if (!story.recipientUserIds.contains(u)) u,
      ];
      if (removed.isNotEmpty) {
        await _client
            .from('story_recipients')
            .delete()
            .eq('story_id', story.id)
            .inFilter('grantee_user_id', removed);
      }
    } else if (visibilityChanged ||
        story.visibility == StoryVisibility.selected) {
      await _client.from('story_recipients').delete().eq('story_id', story.id);
    }
    await _client
        .from('stories')
        .update({
          'title': story.title,
          'description': story.description,
          'topic': story.topic,
          'approx_date_label': story.approxDateLabel,
          'approx_year': story.approxYear,
          // Only when it changes: setting it fires the family-share
          // snapshot trigger (migration 0003).
          if (visibilityChanged) 'visibility': story.visibility.name,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', story.id);
    await _client.from('story_narrators').delete().eq('story_id', story.id);
    await _client.from('story_people').delete().eq('story_id', story.id);
    await _client.from('story_photos').delete().eq('story_id', story.id);
    await _syncJoins(
      story.id,
      story,
      heard: staysSelected ? before.recipientUserIds : const [],
    );
    return (await _getStory(story.id))!;
  }

  /// Adds only what the story does not have yet. Nothing is deleted, so an
  /// interrupted create is completed without touching relations that exist.
  /// The four tables are independent of each other (each row only needs the
  /// story row, which exists by now), so they are written in parallel: one
  /// round-trip of waiting instead of four.
  Future<void> _addMissingJoins(String id, Story want, Story have) {
    final narrators = [
      for (var i = 0; i < want.narratorIds.length; i++)
        if (!have.narratorIds.contains(want.narratorIds[i]))
          {'story_id': id, 'person_id': want.narratorIds[i], 'position': i},
    ];
    final people = [
      for (final p in want.peopleIds)
        if (!have.peopleIds.contains(p)) {'story_id': id, 'person_id': p},
    ];
    final photos = [
      for (final p in want.photoIds)
        if (!have.photoIds.contains(p)) {'story_id': id, 'photo_id': p},
    ];
    final grants = [
      if (want.visibility == StoryVisibility.selected)
        for (final u in want.recipientUserIds)
          if (!have.recipientUserIds.contains(u))
            {'story_id': id, 'grantee_user_id': u, 'granted_by': _uid},
    ];
    return _insertAll({
      'story_narrators': narrators,
      'story_people': people,
      'story_photos': photos,
      'story_recipients': grants,
    });
  }

  /// [heard]: who has the story already and needs no new grant.
  Future<void> _syncJoins(
    String storyId,
    Story story, {
    List<String> heard = const [],
  }) => _insertAll({
    'story_narrators': [
      for (var i = 0; i < story.narratorIds.length; i++)
        {'story_id': storyId, 'person_id': story.narratorIds[i], 'position': i},
    ],
    'story_people': [
      for (final p in story.peopleIds) {'story_id': storyId, 'person_id': p},
    ],
    'story_photos': [
      for (final p in story.photoIds) {'story_id': storyId, 'photo_id': p},
    ],
    'story_recipients': [
      if (story.visibility == StoryVisibility.selected)
        for (final u in story.recipientUserIds)
          if (!heard.contains(u))
            {'story_id': storyId, 'grantee_user_id': u, 'granted_by': _uid},
    ],
  });

  /// Inserts each non-empty batch into its table, all tables at once. If one
  /// fails the others still finish (they are independent and idempotent for a
  /// retry through [_addMissingJoins]); the first error is reported.
  Future<void> _insertAll(Map<String, List<Map<String, Object?>>> rows) async {
    final results = await Future.wait([
      for (final MapEntry(:key, :value) in rows.entries)
        if (value.isNotEmpty)
          _client
              .from(key)
              .insert(value)
              .then<Object?>(
                (_) => null,
                onError: (Object e, StackTrace st) => (e, st),
              ),
    ]);
    for (final r in results) {
      if (r case (final Object e, final StackTrace st)) {
        Error.throwWithStackTrace(e, st);
      }
    }
  }

  Future<void> _deleteStory(String storyId) async {
    await _client.from('stories').delete().eq('id', storyId);
  }

  /// Short-lived signed URL (15 minutes). A signed URL stays usable until it
  /// expires even if access is revoked a second later; the short TTL is the
  /// mitigation, so do not raise it.
  Future<String> _createAudioUrl(String audioPath) =>
      _client.storage.from('story-audio').createSignedUrl(audioPath, 60 * 15);

  Future<String> _uploadAudio(String localPath, String storagePath) async {
    await _client.storage
        .from('story-audio')
        .upload(
          storagePath,
          File(localPath),
          fileOptions: FileOptions(
            contentType: AudioFormat.ofTake(localPath).contentType,
          ),
        );
    return storagePath;
  }

  Future<int?> _audioSize(String storagePath) async {
    final files = _client.storage.from('story-audio');
    if (!await files.exists(storagePath)) return null;
    return (await files.info(storagePath)).size;
  }

  Future<void> _deleteAudio(String storagePath) async {
    await _client.storage.from('story-audio').remove([storagePath]);
  }
}
