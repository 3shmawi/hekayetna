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

/// The on-device database (ADR 0002). It only ever holds what the server
/// returned to the signed-in member, and is emptied when they sign out.
@DriftDatabase(tables: [LocalRows, OutboxEntries, SyncMeta, Listening])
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
  int get schemaVersion => 1;
}
