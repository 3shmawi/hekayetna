import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_remote.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [SyncRemote] on Supabase. Row-level security decides what comes back.
class SupabaseSyncRemote implements SyncRemote {
  SupabaseSyncRemote(
    this._client, {
    required this._stories,
    required this._family,
  });

  final SupabaseClient _client;
  final StoryRepository _stories;
  final FamilyRepository _family;

  static const _timeout = Duration(seconds: 20);

  static const Map<RowKind, (String, String)> _tables = {
    RowKind.member: (
      'family_memberships',
      'id, space_id, user_id, role, person_id, joined_at, '
          'profiles(display_name)',
    ),
    RowKind.person: ('persons', '*'),
    RowKind.relationship: ('relationships', '*'),
    RowKind.story: (
      'stories',
      '*, story_narrators(person_id), story_people(person_id), '
          'story_photos(photo_id), story_recipients(grantee_user_id)',
    ),
    RowKind.photo: ('photos', '*, photo_people(person_id)'),
  };

  String get _uid {
    final id = _client.auth.currentUser?.id;
    // The session ended under us; the change stays queued.
    if (id == null) throw const NetworkFailure('no session');
    return id;
  }

  @override
  Future<JsonMap?> mySpace() async {
    final rows = await _client
        .from('family_memberships')
        .select('family_spaces(id, name, invite_code, invite_short_code)')
        .eq('user_id', _uid)
        .limit(1)
        .timeout(_timeout);
    if (rows.isEmpty) return null;
    return Map.from(rows.first['family_spaces'] as Map);
  }

  @override
  Future<Map<RowKind, Map<String, String>>> manifest(String spaceId) async {
    final answer = await _client
        .rpc<JsonMap>('sync_manifest', params: {'p_space': spaceId})
        .timeout(_timeout);
    return {
      for (final kind in RowKind.values)
        if (kind.manifestKey case final key?)
          kind: {
            // A missing key throws: treating it as "no rows" would erase them.
            for (final pair in (answer[key] as List).cast<List<dynamic>>())
              pair[0] as String: pair[1] as String,
          },
    };
  }

  @override
  Future<List<JsonMap>> fetch(RowKind kind, List<String> ids) async {
    final (table, columns) = _tables[kind]!;
    return await _client
        .from(table)
        .select(columns)
        .inFilter('id', ids)
        .timeout(_timeout);
  }

  @override
  Future<void> push(OutboxOp op) async {
    switch (op.type) {
      case OpType.storyUpdate:
        if (await _stories.getStory(op.rowId).unwrap() == null) {
          throw const NotFoundFailure();
        }
        await _stories.updateStory(Story.fromJson(op.payload)).unwrap();
      case OpType.storyDelete:
        await _stories.deleteStory(op.rowId).unwrap();
        // The row is gone, so nobody can reach the file. A failure here only
        // leaves an orphan for the janitor (spec 18).
        await _stories.deleteAudio(op.payload['audio_path'] as String);
      case OpType.personCreate:
        await _insertOnce('persons', {
          for (final key in const [
            'id',
            'space_id',
            'full_name',
            'approx_birth_date',
            'approx_death_date',
            'bio',
            'gender',
            'birth_date',
            'death_date',
          ])
            key: op.payload[key],
          // Changes queued by an older version don't carry it.
          'show_mercy_line': op.payload['show_mercy_line'] ?? true,
          'created_by': _uid,
        });
      case OpType.personUpdate:
        await _family.updatePerson(Person.fromJson(op.payload)).unwrap();
      case OpType.relationshipCreate:
        await _insertOnce('relationships', {
          for (final key in const [
            'id',
            'space_id',
            'person_id',
            'related_person_id',
            'type',
          ])
            key: op.payload[key],
          'status': 'pending',
          'created_by': _uid,
        });
      case OpType.relationshipConfirm:
        await _family.confirmRelationship(op.rowId).unwrap();
    }
  }

  /// Inserts a row with an id made on the phone. "Already there" means an
  /// earlier try arrived and only its answer was lost.
  Future<void> _insertOnce(String table, JsonMap values) async {
    try {
      await _client.from(table).insert(values).timeout(_timeout);
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
    }
  }
}
