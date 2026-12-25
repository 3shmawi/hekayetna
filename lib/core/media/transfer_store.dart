import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/features/stories/data/models.dart';

/// Where a story being sent is (spec 13). Stored before its side effect
/// starts, so a kill at any point resumes from here.
enum TransferStage {
  queued,
  compressing,
  ready,
  uploading,
  uploaded,
  savingRow,
  done,
  waitingNetwork,
  failed,
}

/// Why a job stopped or is waiting. Stored by name; never holds a message,
/// a path or a URL.
enum TransferError {
  network,
  server,
  unauthorized,
  tooLarge,
  sizeMismatch,
  join,
  conflict,
  unknown,
}

/// One story being sent. File paths are relative to the app support
/// directory.
class TransferJob {
  const TransferJob({
    required this.storyId,
    required this.draftId,
    required this.story,
    required this.stage,
    required this.createdAt,
    required this.updatedAt,
    this.wavPath,
    this.filePath,
    this.contentType,
    this.bytes,
    this.storagePath,
    this.compressed = false,
    this.attempts = 0,
    this.nextTryAt = 0,
    this.error,
    this.reuploaded = false,
  });

  final String storyId;
  final String draftId;
  final Story story;
  final TransferStage stage;
  final String? wavPath;
  final String? filePath;
  final String? contentType;
  final int? bytes;
  final String? storagePath;
  final bool compressed;
  final int attempts;
  final int nextTryAt;
  final TransferError? error;
  final bool reuploaded;
  final int createdAt;
  final int updatedAt;

  String get spaceId => story.spaceId;

  TransferJob copyWith({
    Story? story,
    TransferStage? stage,
    String? Function()? wavPath,
    String? Function()? filePath,
    String? contentType,
    int? bytes,
    String? storagePath,
    bool? compressed,
    int? attempts,
    int? nextTryAt,
    TransferError? Function()? error,
    bool? reuploaded,
    int? updatedAt,
  }) => TransferJob(
    storyId: storyId,
    draftId: draftId,
    story: story ?? this.story,
    stage: stage ?? this.stage,
    wavPath: wavPath == null ? this.wavPath : wavPath(),
    filePath: filePath == null ? this.filePath : filePath(),
    contentType: contentType ?? this.contentType,
    bytes: bytes ?? this.bytes,
    storagePath: storagePath ?? this.storagePath,
    compressed: compressed ?? this.compressed,
    attempts: attempts ?? this.attempts,
    nextTryAt: nextTryAt ?? this.nextTryAt,
    error: error == null ? this.error : error(),
    reuploaded: reuploaded ?? this.reuploaded,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// The jobs in the on-device database. A job and the story row Home shows
/// for it always change together.
class TransferStore {
  TransferStore(this.store);

  final LocalStore store;

  LocalDatabase get _db => store.database;

  static TransferJob _job(TransferRow r) => TransferJob(
    storyId: r.storyId,
    draftId: r.draftId,
    story: Story.fromJson(jsonDecode(r.story) as JsonMap),
    stage: TransferStage.values.byName(r.stage),
    wavPath: r.wavPath,
    filePath: r.filePath,
    contentType: r.contentType,
    bytes: r.bytes,
    storagePath: r.storagePath,
    compressed: r.compressed,
    attempts: r.attempts,
    nextTryAt: r.nextTryAt,
    error: r.lastErrorKind == null
        ? null
        : TransferError.values.byName(r.lastErrorKind!),
    reuploaded: r.reuploaded,
    createdAt: r.createdAt,
    updatedAt: r.updatedAt,
  );

  static TransfersCompanion _row(TransferJob j) => TransfersCompanion.insert(
    storyId: j.storyId,
    draftId: j.draftId,
    spaceId: j.spaceId,
    story: jsonEncode(j.story.toRow()),
    wavPath: Value(j.wavPath),
    filePath: Value(j.filePath),
    contentType: Value(j.contentType),
    bytes: Value(j.bytes),
    storagePath: Value(j.storagePath),
    compressed: Value(j.compressed),
    stage: j.stage.name,
    attempts: Value(j.attempts),
    nextTryAt: Value(j.nextTryAt),
    lastErrorKind: Value(j.error?.name),
    reuploaded: Value(j.reuploaded),
    createdAt: j.createdAt,
    updatedAt: j.updatedAt,
  );

  /// Oldest first.
  Future<List<TransferJob>> all() async {
    final rows = await (_db.select(
      _db.transfers,
    )..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get();
    return [for (final r in rows) _job(r)];
  }

  Future<TransferJob?> get(String storyId) async {
    final r = await (_db.select(
      _db.transfers,
    )..where((t) => t.storyId.equals(storyId))).getSingleOrNull();
    return r == null ? null : _job(r);
  }

  /// Stores [job] and its story row, or returns the job this draft already
  /// has.
  Future<TransferJob> insert(TransferJob job) async {
    final stored = await _db.transaction(() async {
      final existing = await (_db.select(
        _db.transfers,
      )..where((t) => t.draftId.equals(job.draftId))).getSingleOrNull();
      if (existing != null) return _job(existing);
      await _db.into(_db.transfers).insert(_row(job));
      await _putStory(job.story);
      return job;
    });
    store.announce({RowKind.story});
    return stored;
  }

  Future<void> _putStory(Story story) =>
      store.writeRow(RowKind.story, story.id, story.spaceId, story.toRow());

  /// Applies [change] to the stored job, in one transaction, or returns null
  /// when the job is gone (cancelled, signed out). The story row follows
  /// when the story changed.
  Future<TransferJob?> update(
    String storyId,
    TransferJob Function(TransferJob job) change,
  ) async {
    var rowChanged = false;
    final next = await _db.transaction(() async {
      final current = await get(storyId);
      if (current == null) return null;
      final next = change(current);
      await _db.into(_db.transfers).insertOnConflictUpdate(_row(next));
      if (!identical(next.story, current.story)) {
        rowChanged = true;
        await _putStory(next.story);
      }
      return next;
    });
    if (rowChanged) store.announce({RowKind.story});
    return next;
  }

  /// The server has the story: shows its version and marks the job done.
  /// Returns false, changing nothing, when the story was edited since
  /// [sent] (it has to be saved again) or the job is gone.
  Future<bool> finish(
    String storyId, {
    required Story sent,
    Story? saved,
  }) async {
    final done = await _db.transaction(() async {
      final current = await get(storyId);
      if (current == null ||
          jsonEncode(current.story.toRow()) != jsonEncode(sent.toRow())) {
        return false;
      }
      await _db
          .into(_db.transfers)
          .insertOnConflictUpdate(
            _row(current.copyWith(stage: TransferStage.done)),
          );
      // Written now, so a pull that started before the row existed on the
      // server doesn't take it away again.
      await _putStory(saved ?? sent);
      return true;
    });
    if (done) store.announce({RowKind.story});
    return done;
  }

  Future<void> delete(String storyId) =>
      (_db.delete(_db.transfers)..where((t) => t.storyId.equals(storyId))).go();
}
