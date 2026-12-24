import 'dart:async';

import 'package:drift/native.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_remote.dart';

/// A clock the test moves by hand.
class TestClock {
  DateTime now = DateTime.utc(2026, 12, 24, 10);
  DateTime call() => now;
  void advance(Duration by) => now = now.add(by);
}

LocalStore memoryStore([TestClock? clock]) =>
    LocalStore(LocalDatabase(NativeDatabase.memory()), clock: clock?.call);

JsonMap spaceRow([String id = 'sp']) => {
  'id': id,
  'name': 'The Ashmawy family',
  'invite_code': 'code',
  'invite_short_code': '7K4QM9X',
};

JsonMap storyRow(
  String id, {
  String title = 'Om Ali',
  String spaceId = 'sp',
  String createdAt = '2026-12-01T10:00:00.000Z',
  String? topic,
  int? year,
  List<String> narrators = const [],
  List<String> people = const [],
}) => {
  'id': id,
  'space_id': spaceId,
  'title': title,
  'description': null,
  'topic': topic,
  'approx_date_label': null,
  'approx_year': year,
  'visibility': 'private',
  'audio_path': '$spaceId/u1/$id/a.m4a',
  'duration_seconds': 9,
  'created_by': 'u1',
  'created_at': createdAt,
  'waveform': null,
  'story_narrators': [
    for (final p in narrators) {'person_id': p},
  ],
  'story_people': [
    for (final p in people) {'person_id': p},
  ],
  'story_photos': <JsonMap>[],
  'story_recipients': <JsonMap>[],
};

JsonMap personRow(String id, {String name = 'Sitto', String spaceId = 'sp'}) =>
    {
      'id': id,
      'space_id': spaceId,
      'full_name': name,
      'photo_path': null,
      'approx_birth_date': null,
      'approx_death_date': null,
      'bio': null,
      'linked_user_id': null,
      'created_by': 'u1',
      'gender': null,
    };

/// An in-memory server: what this member may see, with a stamp per row.
class FakeSyncRemote implements SyncRemote {
  JsonMap? space = spaceRow();
  final rows = <RowKind, Map<String, (String, JsonMap)>>{
    for (final kind in RowKind.values)
      if (kind.manifestKey != null) kind: {},
  };

  final pushed = <OutboxOp>[];
  final fetched = <(RowKind, List<String>)>[];
  int pulls = 0;
  Object? pullError;

  /// What pushing [OutboxOp] throws, or null to accept it.
  Object? Function(OutboxOp op)? pushError;

  /// Holds every pull until completed.
  Completer<void>? gate;

  int _version = 0;

  void put(RowKind kind, JsonMap body) =>
      rows[kind]![body['id'] as String] = ('v${++_version}', body);

  void remove(RowKind kind, String id) => rows[kind]!.remove(id);

  @override
  Future<JsonMap?> mySpace() async {
    pulls++;
    await gate?.future;
    // ignore: only_throw_errors, the test decides what is thrown
    if (pullError case final error?) throw error;
    return space;
  }

  @override
  Future<Map<RowKind, Map<String, String>>> manifest(String spaceId) async => {
    for (final MapEntry(key: kind, value: byId) in rows.entries)
      kind: {for (final e in byId.entries) e.key: e.value.$1},
  };

  @override
  Future<List<JsonMap>> fetch(RowKind kind, List<String> ids) async {
    fetched.add((kind, ids));
    return [for (final id in ids) rows[kind]![id]!.$2];
  }

  @override
  Future<void> push(OutboxOp op) async {
    // ignore: only_throw_errors, the test decides what is thrown
    if (pushError?.call(op) case final error?) throw error;
    pushed.add(op);
    if (op.type == OpType.storyDelete) {
      remove(op.rowKind, op.rowId);
    } else {
      put(op.rowKind, {...?rows[op.rowKind]![op.rowId]?.$2, ...op.payload});
    }
  }
}
