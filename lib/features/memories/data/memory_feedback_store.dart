import 'package:drift/drift.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:family_stories/features/memories/domain/memory_feedback.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What was hidden or asked for less, on this phone only; gone at sign-out.
abstract interface class MemoryFeedbackStore {
  Future<MemoryFeedback> read();
  Future<void> hide(String key, DateTime at);
  Future<void> fewer(MemoryKind kind, DateTime at);
}

/// In the on-device database, which is emptied at sign-out.
class DriftMemoryFeedbackStore implements MemoryFeedbackStore {
  DriftMemoryFeedbackStore(this._db);

  final LocalDatabase _db;

  @override
  Future<MemoryFeedback> read() async {
    final hidden = <String>{};
    final fewer = <MemoryKind, DateTime>{};
    for (final row in await _db.select(_db.memoryFeedbackEntries).get()) {
      final kind = MemoryKind.fromSlug(row.fewerKind);
      if (kind == null) {
        hidden.add(row.memoryKey);
      } else {
        fewer[kind] = DateTime.fromMillisecondsSinceEpoch(
          row.hiddenAt,
          isUtc: true,
        );
      }
    }
    return MemoryFeedback(hidden: hidden, fewer: fewer);
  }

  Future<void> _put(String key, DateTime at, String? fewerKind) => _db
      .into(_db.memoryFeedbackEntries)
      .insertOnConflictUpdate(
        MemoryFeedbackEntriesCompanion.insert(
          memoryKey: key,
          hiddenAt: at.millisecondsSinceEpoch,
          fewerKind: Value(fewerKind),
        ),
      );

  @override
  Future<void> hide(String key, DateTime at) => _put(key, at, null);

  @override
  Future<void> fewer(MemoryKind kind, DateTime at) =>
      _put('fewer:${kind.slug}', at, kind.slug);
}

/// Without the database (`local_first` off): preferences, cleared at
/// sign-out.
class PrefsMemoryFeedbackStore implements MemoryFeedbackStore {
  PrefsMemoryFeedbackStore([Future<SharedPreferences> Function()? preferences])
    : _preferences = preferences ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _preferences;

  static const hiddenKey = 'memories.hidden';
  static const _fewerPrefix = 'memories.fewer.';

  @override
  Future<MemoryFeedback> read() async {
    final prefs = await _preferences();
    return MemoryFeedback(
      hidden: {...?prefs.getStringList(hiddenKey)},
      fewer: {
        for (final kind in MemoryKind.values)
          if (prefs.getInt('$_fewerPrefix${kind.slug}') case final at?)
            kind: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
      },
    );
  }

  @override
  Future<void> hide(String key, DateTime at) async {
    final prefs = await _preferences();
    await prefs.setStringList(hiddenKey, [
      ...{...?prefs.getStringList(hiddenKey), key},
    ]);
  }

  @override
  Future<void> fewer(MemoryKind kind, DateTime at) async {
    final prefs = await _preferences();
    await prefs.setInt('$_fewerPrefix${kind.slug}', at.millisecondsSinceEpoch);
  }

  Future<void> clear() async {
    final prefs = await _preferences();
    await prefs.remove(hiddenKey);
    for (final kind in MemoryKind.values) {
      await prefs.remove('$_fewerPrefix${kind.slug}');
    }
  }
}
