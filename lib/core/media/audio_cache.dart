import 'dart:io';

import 'package:drift/drift.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:flutter/services.dart';

/// Where the audio files of stories live on this phone (spec 14's cache, the
/// part spec 13 needs): `<app support>/audio/<story id>.<ext>`, out of
/// device backups, emptied with the database.
class AudioCache {
  AudioCache({
    required this.store,
    required this.root,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    store.addStoryRemovalListener((ids) async {
      if (ids == null) return await wipe();
      for (final id in ids) {
        await remove(id);
      }
    });
  }

  final LocalStore store;

  /// The app support directory. Paths in the database are relative to it.
  final Directory root;
  final DateTime Function() _clock;

  static const folder = 'audio';
  static const own = 'own';
  static const downloaded = 'downloaded';

  static const _storage = MethodChannel('com.mohager.hekayetna/storage');

  /// Ids come from the server and name files, so only plain ones are used.
  static final _safeId = RegExp(r'^[A-Za-z0-9_-]+$');

  LocalDatabase get _db => store.database;

  String absolute(String relative) => '${root.path}/$relative';

  Future<Directory> directory() =>
      Directory(absolute(folder)).create(recursive: true);

  /// The relative path of a file of [storyId] ending in [suffix] (`m4a`,
  /// `join.wav`).
  String relativePath(String storyId, String suffix) {
    if (!_safeId.hasMatch(storyId)) {
      throw ArgumentError.value(storyId, 'storyId');
    }
    return '$folder/$storyId.$suffix';
  }

  /// iOS marks the directory itself (ios/Runner/AppDelegate.swift); Android
  /// excludes it in res/xml.
  Future<void> excludeFromBackup() async {
    final dir = await directory();
    await _storage.invokeMethod<void>('excludeFromBackup', dir.path);
  }

  Future<AudioFileRow?> entry(String storyId) => (_db.select(
    _db.audioFiles,
  )..where((t) => t.storyId.equals(storyId))).getSingleOrNull();

  /// The absolute path of the story's audio, or null. A row whose file is
  /// gone is forgotten.
  Future<String?> localPath(String storyId) async {
    final row = await entry(storyId);
    if (row == null) return null;
    final path = absolute(row.path);
    if (File(path).existsSync()) return path;
    await _deleteRow(storyId);
    return null;
  }

  /// Keeps [file], already inside [directory], as the member's own
  /// recording: pinned, never downloaded back.
  Future<void> registerOwn(String storyId, File file) async {
    final name = file.uri.pathSegments.last;
    await _db
        .into(_db.audioFiles)
        .insertOnConflictUpdate(
          AudioFilesCompanion.insert(
            storyId: storyId,
            path: '$folder/$name',
            bytes: await file.length(),
            source: own,
            pinned: const Value(true),
            createdAt: _clock().millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> touch(String storyId) =>
      (_db.update(
        _db.audioFiles,
      )..where((t) => t.storyId.equals(storyId))).write(
        AudioFilesCompanion(
          lastPlayedAt: Value(_clock().millisecondsSinceEpoch),
        ),
      );

  Future<void> _deleteRow(String storyId) => (_db.delete(
    _db.audioFiles,
  )..where((t) => t.storyId.equals(storyId))).go();

  /// Deletes every file of the story, finished or half made.
  Future<void> remove(String storyId) async {
    await _deleteRow(storyId);
    await deleteFiles(storyId);
  }

  /// Deletes `<storyId>.*`, keeping [keep] (a relative path).
  Future<void> deleteFiles(String storyId, {String? keep}) async {
    final dir = Directory(absolute(folder));
    if (!_safeId.hasMatch(storyId) || !dir.existsSync()) return;
    for (final file in dir.listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (!name.startsWith('$storyId.') || '$folder/$name' == keep) continue;
      if (file.existsSync()) file.deleteSync();
    }
  }

  Future<void> wipe() async {
    await _db.delete(_db.audioFiles).go();
    final dir = Directory(absolute(folder));
    if (dir.existsSync()) await dir.delete(recursive: true);
  }
}
