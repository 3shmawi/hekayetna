import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/sync/outbox_op.dart';

typedef JsonMap = Map<String, dynamic>;

/// The kinds of rows the phone keeps. [manifestKey] is their key in the
/// `sync_manifest` answer; the family space itself is fetched on every sync.
enum RowKind {
  space(null),
  member('members'),
  person('persons'),
  relationship('relationships'),
  story('stories'),
  photo('photos');

  const RowKind(this.manifestKey);
  final String? manifestKey;
}

/// A row as the server sent it, with its manifest stamp.
class PulledRow {
  const PulledRow({required this.id, required this.stamp, required this.body});
  final String id;
  final String stamp;
  final JsonMap body;
}

/// Reads and writes the on-device database. Every write that changes what a
/// screen shows is announced on [changes].
class LocalStore {
  LocalStore(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final LocalDatabase _db;
  final DateTime Function() _clock;
  final _changes = StreamController<Set<RowKind>>.broadcast();

  /// The kinds of rows that just changed.
  Stream<Set<RowKind>> get changes => _changes.stream;

  /// For the other users of the same database (the send queue, the audio
  /// cache).
  LocalDatabase get database => _db;

  /// Told when stories leave the phone: their ids, or null for everything.
  final _storyRemovals = <Future<void> Function(Set<String>? ids)>[];

  void addStoryRemovalListener(Future<void> Function(Set<String>? ids) l) =>
      _storyRemovals.add(l);

  void removeStoryRemovalListener(Future<void> Function(Set<String>? ids) l) =>
      _storyRemovals.remove(l);

  Future<void> _storiesRemoved(Set<String>? ids) async {
    if (ids != null && ids.isEmpty) return;
    // Words go with their story; a wipe empties every table itself.
    if (ids != null) await _deleteWords(ids);
    for (final listener in List.of(_storyRemovals)) {
      try {
        await listener(ids);
      } on Object catch (error, stackTrace) {
        // A file that can't be deleted must not stop a sync or a sign-out.
        unawaited(Monitoring.captureException(error, stackTrace));
      }
    }
  }

  int get _now => _clock().millisecondsSinceEpoch;

  /// Tells the screens that rows of [kinds] changed.
  void announce(Set<RowKind> kinds) => _announce(kinds);

  void _announce(Set<RowKind> kinds) {
    if (kinds.isNotEmpty && !_changes.isClosed) _changes.add(kinds);
  }

  // ---------- whose data this is ----------

  static const _userKey = 'user_id';
  static const _pulledKey = 'last_pulled_at';

  /// Makes the database belong to [userId]; another member's data is erased
  /// before anything can read it.
  Future<void> bindUser(String userId) async {
    final owner = await _meta(_userKey);
    if (owner == userId) return;
    if (owner != null) await wipe();
    await _setMeta(_userKey, userId);
  }

  /// Erases everything: rows, unsent changes, listening positions.
  Future<void> wipe() async {
    await _db.transaction(() async {
      for (final table in _db.allTables) {
        await _db.delete(table).go();
      }
    });
    await _storiesRemoved(null);
    _announce(RowKind.values.toSet());
  }

  Future<void> close() async {
    await _changes.close();
    await _db.close();
  }

  Future<String?> _meta(String key) async => (await (_db.select(
    _db.syncMeta,
  )..where((t) => t.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _setMeta(String key, String value) => _db
      .into(_db.syncMeta)
      .insertOnConflictUpdate(SyncMetaCompanion.insert(key: key, value: value));

  /// Whether one pull has ever finished. Before that, an empty database
  /// means "not loaded", not "nothing there".
  Future<bool> hasPulled() async => await _meta(_pulledKey) != null;

  // ---------- words (spec 10) ----------

  Future<JsonMap?> words(String storyId) async {
    final r = await (_db.select(
      _db.cachedWords,
    )..where((t) => t.storyId.equals(storyId))).getSingleOrNull();
    return r == null ? null : _decode(r.body);
  }

  /// Kept only for a story this phone still has.
  Future<void> saveWords(String storyId, JsonMap body) =>
      _db.transaction(() async {
        if (await row(RowKind.story, storyId) == null) return;
        await _db
            .into(_db.cachedWords)
            .insertOnConflictUpdate(
              CachedWordsCompanion.insert(
                storyId: storyId,
                body: jsonEncode(body),
              ),
            );
      });

  Future<void> deleteWords(String storyId) => _deleteWords({storyId});

  Future<void> _deleteWords(Iterable<String> ids) =>
      (_db.delete(_db.cachedWords)..where((t) => t.storyId.isIn(ids))).go();

  // ---------- rows ----------

  Future<List<JsonMap>> rows(RowKind kind, {String? spaceId}) async {
    final query = _db.select(_db.localRows)
      ..where((t) => t.kind.equals(kind.name));
    if (spaceId != null) query.where((t) => t.spaceId.equals(spaceId));
    return [for (final r in await query.get()) _decode(r.body)];
  }

  Future<JsonMap?> row(RowKind kind, String id) async {
    final r = await _rowQuery(kind, id).getSingleOrNull();
    return r == null ? null : _decode(r.body);
  }

  SimpleSelectStatement<$LocalRowsTable, LocalRow> _rowQuery(
    RowKind kind,
    String id,
  ) =>
      _db.select(_db.localRows)
        ..where((t) => t.kind.equals(kind.name) & t.id.equals(id));

  static JsonMap _decode(String body) => jsonDecode(body) as JsonMap;

  Future<void> _put(
    RowKind kind,
    String id,
    String spaceId,
    JsonMap body, {
    String stamp = '',
  }) => _db
      .into(_db.localRows)
      .insertOnConflictUpdate(
        LocalRowsCompanion.insert(
          kind: kind.name,
          id: id,
          spaceId: spaceId,
          stamp: Value(stamp),
          body: jsonEncode(body),
          writtenAt: _now,
        ),
      );

  /// Writes a row without announcing it: for a caller inside its own
  /// transaction, which calls [announce] after it.
  Future<void> writeRow(
    RowKind kind,
    String id,
    String spaceId,
    JsonMap body,
  ) => _put(kind, id, spaceId, body);

  Future<void> deleteRow(RowKind kind, String id) => _delete(kind, id);

  Future<void> _delete(RowKind kind, String id) => (_db.delete(
    _db.localRows,
  )..where((t) => t.kind.equals(kind.name) & t.id.equals(id))).go();

  /// Stores a row the server already has (an online write that succeeded).
  /// The next sync fetches the server's own version of it.
  Future<void> putSaved(
    RowKind kind,
    String id,
    String spaceId,
    JsonMap body,
  ) async {
    await _put(kind, id, spaceId, body);
    _announce({kind});
  }

  /// Applies a change made on this phone and queues it for the server, both
  /// or neither. A null [body] deletes the row.
  Future<void> change(OutboxOp op, {required String spaceId, JsonMap? body}) =>
      _db
          .transaction(() async {
            if (body == null) {
              await _delete(op.rowKind, op.rowId);
            } else {
              await _put(op.rowKind, op.rowId, spaceId, body);
            }
            await _db
                .into(_db.outboxEntries)
                .insert(
                  OutboxEntriesCompanion.insert(
                    op: op.type.name,
                    rowKind: op.rowKind.name,
                    rowId: op.rowId,
                    payload: jsonEncode(op.payload),
                    createdAt: _now,
                  ),
                );
          })
          .then((_) async {
            if (body == null && op.rowKind == RowKind.story) {
              await _storiesRemoved({op.rowId});
            }
            _announce({op.rowKind});
          });

  // ---------- pull ----------

  /// id → stamp of every stored row of [kind].
  Future<Map<String, String>> stamps(RowKind kind) async {
    final query = _db.select(_db.localRows)
      ..where((t) => t.kind.equals(kind.name));
    return {for (final r in await query.get()) r.id: r.stamp};
  }

  /// Writes one pull in a single transaction. Rows changed on this phone and
  /// not sent yet are left alone, and so are rows written after the pull
  /// started: that manifest can't know about them.
  Future<void> applyPull({
    required JsonMap space,
    required DateTime startedAt,
    required Map<RowKind, List<PulledRow>> fetched,
    required Map<RowKind, Set<String>> gone,
  }) async {
    final spaceId = space['id'] as String;
    final changed = <RowKind>{};
    final removedStories = <String>{};
    await _db.transaction(() async {
      // The first pull ever: whatever failed to load before reads again.
      if (!await hasPulled()) changed.addAll(RowKind.values);

      // One family per phone: a different one replaces everything.
      final otherStories =
          await (_db.select(_db.localRows)..where(
                (t) =>
                    t.spaceId.equals(spaceId).not() &
                    t.kind.equals(RowKind.story.name),
              ))
              .get();
      removedStories.addAll([for (final r in otherStories) r.id]);
      await (_db.delete(
        _db.transfers,
      )..where((t) => t.spaceId.equals(spaceId).not())).go();
      final other = await (_db.delete(
        _db.localRows,
      )..where((t) => t.spaceId.equals(spaceId).not())).go();
      if (other > 0) changed.addAll(RowKind.values);

      final before = await _rowQuery(RowKind.space, spaceId).getSingleOrNull();
      if (before?.body != jsonEncode(space)) changed.add(RowKind.space);
      await _put(RowKind.space, spaceId, spaceId, space);

      // A story still being sent is as untouchable as an unsent change.
      final pending = {
        for (final op in await pendingOps()) (op.rowKind, op.rowId),
        for (final job in await _db.select(_db.transfers).get())
          (RowKind.story, job.storyId),
      };
      for (final MapEntry(key: kind, value: rows) in fetched.entries) {
        for (final r in rows) {
          if (pending.contains((kind, r.id))) continue;
          await _put(kind, r.id, spaceId, r.body, stamp: r.stamp);
          // A changed story may have lost its words (opted out, new audio,
          // deleted): they are fetched again when they are opened.
          if (kind == RowKind.story) await _deleteWords({r.id});
          changed.add(kind);
        }
      }
      for (final MapEntry(key: kind, value: ids) in gone.entries) {
        for (final id in ids) {
          if (pending.contains((kind, id))) continue;
          final removed =
              await (_db.delete(_db.localRows)..where(
                    (t) =>
                        t.kind.equals(kind.name) &
                        t.id.equals(id) &
                        t.writtenAt.isSmallerThanValue(
                          startedAt.millisecondsSinceEpoch,
                        ),
                  ))
                  .go();
          if (removed > 0) {
            changed.add(kind);
            if (kind == RowKind.story) removedStories.add(id);
          }
        }
      }
      await _setMeta(_pulledKey, '$_now');
    });
    await _storiesRemoved(removedStories);
    _announce(changed);
  }

  /// The server says this member has no family (they left or were removed):
  /// nothing they could see before may stay on the phone.
  Future<void> applyNoSpace() async {
    var changed = false;
    await _db.transaction(() async {
      final first = !await hasPulled();
      final removed =
          await _db.delete(_db.localRows).go() +
          await _db.delete(_db.outboxEntries).go() +
          await _db.delete(_db.listening).go() +
          await _db.delete(_db.transfers).go() +
          await _db.delete(_db.audioFiles).go() +
          await _db.delete(_db.audioPins).go() +
          await _db.delete(_db.memoryFeedbackEntries).go() +
          await _db.delete(_db.cachedWords).go();
      // Announced only when something is different: a screen that syncs
      // for a missing story would otherwise reload and sync for ever.
      changed = first || removed > 0;
      await _setMeta(_pulledKey, '$_now');
    });
    await _storiesRemoved(null);
    if (changed) _announce(RowKind.values.toSet());
  }

  // ---------- outbox ----------

  /// Unsent changes, oldest first.
  Future<List<OutboxOp>> pendingOps() => _ops('pending');

  /// Changes the server refused.
  Future<List<OutboxOp>> failedOps() => _ops('failed');

  Future<List<OutboxOp>> _ops(String state) async {
    final query = _db.select(_db.outboxEntries)
      ..where((t) => t.state.equals(state))
      ..orderBy([(t) => OrderingTerm.asc(t.seq)]);
    return [
      for (final e in await query.get())
        OutboxOp(
          seq: e.seq,
          type: OpType.values.byName(e.op),
          rowKind: RowKind.values.byName(e.rowKind),
          rowId: e.rowId,
          payload: _decode(e.payload),
          attempts: e.attempts,
          nextTryAt: DateTime.fromMillisecondsSinceEpoch(e.nextTryAt),
        ),
    ];
  }

  Future<void> _updateOp(OutboxOp op, OutboxEntriesCompanion values) =>
      (_db.update(
        _db.outboxEntries,
      )..where((t) => t.seq.equals(op.seq))).write(values);

  /// The server has it: forget the change and fetch the server's version.
  Future<void> completeOp(OutboxOp op) async {
    await _db.transaction(() async {
      await dropOp(op);
      await _refetch(op);
    });
    _announce({op.rowKind});
  }

  Future<void> dropOp(OutboxOp op) =>
      (_db.delete(_db.outboxEntries)..where((t) => t.seq.equals(op.seq))).go();

  /// Try again at [at].
  Future<void> deferOp(OutboxOp op, DateTime at, String errorKind) => _updateOp(
    op,
    OutboxEntriesCompanion(
      attempts: Value(op.attempts + 1),
      nextTryAt: Value(at.millisecondsSinceEpoch),
      lastErrorKind: Value(errorKind),
    ),
  );

  /// The server refused it: keep it for a retry by the user and let the next
  /// pull bring back the server's version of the row.
  Future<void> failOp(OutboxOp op, String errorKind) async {
    await _db.transaction(() async {
      await _updateOp(
        op,
        OutboxEntriesCompanion(
          state: const Value('failed'),
          lastErrorKind: Value(errorKind),
        ),
      );
      await _refetch(op);
    });
    _announce({op.rowKind});
  }

  Future<void> _refetch(OutboxOp op) =>
      (_db.update(_db.localRows)..where(
            (t) => t.kind.equals(op.rowKind.name) & t.id.equals(op.rowId),
          ))
          .write(const LocalRowsCompanion(stamp: Value('')));
}
