import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

part 'local_database.g.dart';

/// One backend row this member may see, stored as the JSON the server sent
/// (join rows included). The models read it with their usual `fromJson`, so
/// a new backend column needs no change here.
class LocalRows extends Table {
  TextColumn get kind => text()();
  TextColumn get id => text()();
  TextColumn get spaceId => text()();

  /// `updated_at` from the sync manifest that brought the row; empty means
  /// "fetch it again" (it was changed on this phone).
  TextColumn get stamp => text().withDefault(const Constant(''))();
  TextColumn get body => text()();

  /// Milliseconds since epoch when this phone wrote the row.
  IntColumn get writtenAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {kind, id};
}

/// Changes made on this phone that the server doesn't have yet, in order.
class OutboxEntries extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get op => text()();
  TextColumn get rowKind => text()();
  TextColumn get rowId => text()();
  TextColumn get payload => text()();
  IntColumn get createdAt => integer()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  IntColumn get nextTryAt => integer().withDefault(const Constant(0))();
  TextColumn get lastErrorKind => text().nullable()();

  /// `pending` or `failed` (the server refused it; the user can retry).
  TextColumn get state => text().withDefault(const Constant('pending'))();
}

/// Small facts about the database itself: whose it is, the last pull.
class SyncMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Where this member stopped in each story. Stays on the phone.
class Listening extends Table {
  TextColumn get storyId => text()();
  IntColumn get positionMs => integer().withDefault(const Constant(0))();
  IntColumn get finishedAt => integer().nullable()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {storyId};
}

/// One story being sent (spec 13). The queue keeps its stage here before it
/// does anything, so a kill at any point resumes. File paths are relative to
/// the app support directory: the iOS container path changes between
/// launches and updates.
@DataClassName('TransferRow')
class Transfers extends Table {
  TextColumn get storyId => text()();
  TextColumn get draftId => text().unique()();
  TextColumn get spaceId => text()();

  /// The story as JSON, in the shape of the backend row.
  TextColumn get story => text()();

  /// The joined WAV, while there is one (the player can use it).
  TextColumn get wavPath => text().nullable()();
  TextColumn get filePath => text().nullable()();
  TextColumn get contentType => text().nullable()();
  IntColumn get bytes => integer().nullable()();
  TextColumn get storagePath => text().nullable()();
  BoolColumn get compressed => boolean().withDefault(const Constant(false))();
  TextColumn get stage => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  IntColumn get nextTryAt => integer().withDefault(const Constant(0))();
  TextColumn get lastErrorKind => text().nullable()();
  BoolColumn get reuploaded => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {storyId};
}

/// The audio files kept on this phone (spec 14, the part spec 13 needs).
@DataClassName('AudioFileRow')
class AudioFiles extends Table {
  TextColumn get storyId => text()();

  /// Relative to the app support directory.
  TextColumn get path => text()();
  IntColumn get bytes => integer()();

  /// `own` (recorded here) or `downloaded`.
  TextColumn get source => text()();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  IntColumn get lastPlayedAt => integer().nullable()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {storyId};
}

/// What the member asked to keep on this phone (spec 14). Whether a
/// downloaded file is kept is read from here alone, never from
/// `audio_files.pinned` (that column only marks the member's own recordings).
@DataClassName('AudioPinRow')
class AudioPins extends Table {
  /// `story`, `person` or `all`.
  TextColumn get scope => text()();

  /// The story or person id; empty for `all`.
  TextColumn get targetId => text()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {scope, targetId};
}

/// Memories hidden or asked for less (spec 15). Stays on the phone.
@DataClassName('MemoryFeedbackRow')
class MemoryFeedbackEntries extends Table {
  @override
  String get tableName => 'memory_feedback';

  /// `<kind>:<id>` for a hidden memory, `fewer:<kind>` for "Fewer like this".
  TextColumn get memoryKey => text()();

  /// Milliseconds since epoch when it was chosen.
  IntColumn get hiddenAt => integer()();
  TextColumn get fewerKind => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {memoryKey};
}

/// The words of a story, kept after they were first opened (spec 10).
@DataClassName('CachedWordsRow')
class CachedWords extends Table {
  TextColumn get storyId => text()();
  TextColumn get body => text()();

  @override
  Set<Column<Object>> get primaryKey => {storyId};
}

/// The on-device database (ADR 0002). It only ever holds what the server
/// returned to the signed-in member, and is emptied when they sign out.
@DriftDatabase(
  tables: [
    LocalRows,
    OutboxEntries,
    SyncMeta,
    Listening,
    Transfers,
    AudioFiles,
    AudioPins,
    MemoryFeedbackEntries,
    CachedWords,
  ],
)
class LocalDatabase extends _$LocalDatabase {
  LocalDatabase(super.e);

  /// The app's own file, in [directory].
  LocalDatabase.onDevice()
    : super(
        driftDatabase(
          name: fileName,
          native: const DriftNativeOptions(databaseDirectory: directory),
        ),
      );

  /// `<fileName>.sqlite` on disk.
  static const fileName = 'hekayetna_local';

  /// `<app support>/local`: the database and its -wal / -shm files, alone in
  /// one directory so that all of it stays out of device backups (Android:
  /// res/xml/backup_rules.xml and data_extraction_rules.xml).
  static Future<Directory> directory() async {
    final support = await getApplicationSupportDirectory();
    return await Directory('${support.path}/local').create(recursive: true);
  }

  static const _storage = MethodChannel('com.mohager.hekayetna/storage');

  /// iOS marks the directory itself (ios/Runner/AppDelegate.swift).
  static Future<void> excludeFromBackup() async {
    final path = (await directory()).path;
    await _storage.invokeMethod<void>('excludeFromBackup', path);
  }

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      // v2 (spec 13): the send queue and the audio kept on the phone.
      if (from < 2) {
        await m.createTable(transfers);
        await m.createTable(audioFiles);
      }
      // v3 (spec 14): what to keep on the phone.
      if (from < 3) await m.createTable(audioPins);
      // v4 (spec 15): memories hidden or asked for less.
      if (from < 4) await m.createTable(memoryFeedbackEntries);
      // v5 (spec 10): the words of stories opened on this phone.
      if (from < 5) await m.createTable(cachedWords);
    },
  );
}
