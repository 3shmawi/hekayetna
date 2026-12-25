import 'package:drift/drift.dart';
import 'package:family_stories/core/local_db/local_database.dart';

/// Where this member stopped in each story (spec 14). Stays on the phone and
/// is erased with the database.
class ListeningStore {
  ListeningStore(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final LocalDatabase _db;
  final DateTime Function() _clock;

  int get _now => _clock().millisecondsSinceEpoch;

  Future<Duration?> position(String storyId) async {
    final row = await (_db.select(
      _db.listening,
    )..where((t) => t.storyId.equals(storyId))).getSingleOrNull();
    return row == null || row.positionMs <= 0
        ? null
        : Duration(milliseconds: row.positionMs);
  }

  /// Every story heard to the end at least once.
  Future<Set<String>> finished() async {
    final rows = await (_db.select(
      _db.listening,
    )..where((t) => t.finishedAt.isNotNull())).get();
    return {for (final r in rows) r.storyId};
  }

  Future<void> save(String storyId, Duration position) => _db
      .into(_db.listening)
      .insertOnConflictUpdate(
        ListeningCompanion.insert(
          storyId: storyId,
          positionMs: Value(position.inMilliseconds),
          updatedAt: _now,
        ),
      );

  /// Heard to the end: nothing to continue.
  Future<void> finish(String storyId) => _db
      .into(_db.listening)
      .insertOnConflictUpdate(
        ListeningCompanion.insert(
          storyId: storyId,
          positionMs: const Value(0),
          finishedAt: Value(_now),
          updatedAt: _now,
        ),
      );
}

/// The position worth offering as "Continue from": past the first 5 seconds
/// and more than 30 seconds before the end.
Duration? resumePoint(Duration? saved, Duration duration) =>
    saved != null &&
        saved > const Duration(seconds: 5) &&
        saved < duration - const Duration(seconds: 30)
    ? saved
    : null;
