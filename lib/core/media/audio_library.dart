import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/core/media/audio_downloader.dart';
import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/media/eviction_plan.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncValue;

/// What a pin covers.
enum PinScope { story, person, all }

/// What the screens show about the files on this phone.
@immutable
class AudioShelf {
  const AudioShelf({
    this.onPhone = const {},
    this.own = const {},
    this.kept = const {},
    this.pinnedStories = const {},
    this.pinnedPeople = const {},
    this.keepEverything = false,
    this.ownBytes = 0,
    this.keptBytes = 0,
    this.downloadedBytes = 0,
  });

  /// Stories whose audio is on the phone.
  final Set<String> onPhone;

  /// Of those, the ones recorded here.
  final Set<String> own;

  /// Stories a pin covers, on the phone or not yet.
  final Set<String> kept;
  final Set<String> pinnedStories;
  final Set<String> pinnedPeople;
  final bool keepEverything;

  final int ownBytes;

  /// Downloaded and kept.
  final int keptBytes;

  /// Downloaded and free to be removed.
  final int downloadedBytes;

  int get totalBytes => ownBytes + keptBytes + downloadedBytes;

  /// Nothing can be removed to get under [limitBytes].
  bool protectedOver(int limitBytes) => ownBytes + keptBytes > limitBytes;
}

class _Job {
  _Job({required this.user, required this.wifiOnly, this.started = false});

  /// The member asked for it (they are playing it).
  bool user;
  final bool wifiOnly;

  /// The system has the task.
  bool started;
}

/// Keeps stories on the phone (spec 14): downloads what is played, new and
/// kept stories, removes the least used when the limit is passed, and deletes
/// what the member may no longer hear.
class AudioLibrary {
  AudioLibrary({
    required this.store,
    required this.cache,
    required this.downloader,
    required this.signUrl,
    required this.remoteSize,
    required this.connection,
    required this.policy,
    required this.limitBytes,
    this.report,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    store.addStoryRemovalListener(_onRemoved);
    _events = downloader.events.listen((e) => _track(_onEvent(e)));
    _tables = _db
        .tableUpdates(
          TableUpdateQuery.onAllTables([_db.audioFiles, _db.audioPins]),
        )
        .listen((_) => unawaited(refresh()));
    unawaited(refresh());
  }

  final LocalStore store;
  final AudioCache cache;
  final Downloader downloader;

  /// A fresh signed URL (they live 15 minutes).
  final Future<Result<String>> Function(String audioPath) signUrl;

  /// The stored object's size, to check a download against.
  final Future<Result<int?>> Function(String audioPath) remoteSize;
  final Future<ConnectionKind> Function() connection;
  final DownloadPolicy Function() policy;
  final int Function() limitBytes;
  final void Function(String event, Map<String, Object> data)? report;
  final DateTime Function() _clock;

  static const maxDownloads = 2;

  /// `sync_meta` keys of stories the member removed: not fetched again by
  /// itself until they play or keep them.
  static const _skip = 'audio_skip:';

  final ValueNotifier<AsyncValue<AudioShelf>> shelf = ValueNotifier(
    const AsyncValue.loading(),
  );

  late final StreamSubscription<DownloadEvent> _events;
  late final StreamSubscription<Set<TableUpdate>> _tables;
  final _running = <String, _Job>{};
  final _queue = <String>[];

  /// Queued because the member is waiting for them.
  final _asked = <String>{};
  final _finishing = <String>{};
  final _work = <Future<void>>{};
  Future<void>? _syncing;
  var _again = false;
  var _generation = 0;
  var _disposed = false;

  LocalDatabase get _db => store.database;

  void _track(Future<void> work) {
    late final Future<void> tracked;
    tracked = work
        .catchError((Object error, StackTrace stackTrace) {
          // Nothing to tell the member: it is tried again at the next sync.
          unawaited(Monitoring.captureException(error, stackTrace));
        })
        .whenComplete(() => _work.remove(tracked));
    _work.add(tracked);
  }

  /// Completes when nothing is being worked on (downloads in the system's
  /// hands don't count).
  Future<void> settled() async {
    while (_work.isNotEmpty) {
      await Future.wait(List.of(_work));
    }
  }

  // ---------- reading ----------

  Future<List<Story>> _stories() async => [
    for (final row in await store.rows(RowKind.story)) Story.fromJson(row),
  ];

  Future<Story?> _story(String id) async {
    final row = await store.row(RowKind.story, id);
    return row == null ? null : Story.fromJson(row);
  }

  Future<List<AudioPinRow>> _pins() => _db.select(_db.audioPins).get();

  Future<List<AudioFileRow>> _files() => _db.select(_db.audioFiles).get();

  Future<bool> _sending(String id) async =>
      await (_db.select(
        _db.transfers,
      )..where((t) => t.storyId.equals(id))).getSingleOrNull() !=
      null;

  static bool _covers(List<AudioPinRow> pins, Story story) => pins.any(
    (p) =>
        p.scope == PinScope.all.name ||
        (p.scope == PinScope.story.name && p.targetId == story.id) ||
        (p.scope == PinScope.person.name &&
            story.narratorIds.contains(p.targetId)),
  );

  Future<Set<String>> _keptIds() async {
    final pins = await _pins();
    if (pins.isEmpty) return {};
    return {
      for (final s in await _stories())
        if (_covers(pins, s)) s.id,
      for (final p in pins)
        if (p.scope == PinScope.story.name) p.targetId,
    };
  }

  Future<bool> isKept(Story story) async => _covers(await _pins(), story);

  /// Reads the shelf again.
  Future<void> refresh() async {
    if (_disposed) return;
    try {
      final files = await _files();
      final pins = await _pins();
      final kept = await _keptIds();
      int bytes(bool Function(AudioFileRow) test) =>
          files.where(test).fold(0, (sum, f) => sum + f.bytes);
      bool own(AudioFileRow f) => f.source == AudioCache.own;
      final next = AudioShelf(
        onPhone: {for (final f in files) f.storyId},
        own: {
          for (final f in files)
            if (own(f)) f.storyId,
        },
        kept: kept,
        pinnedStories: {
          for (final p in pins)
            if (p.scope == PinScope.story.name) p.targetId,
        },
        pinnedPeople: {
          for (final p in pins)
            if (p.scope == PinScope.person.name) p.targetId,
        },
        keepEverything: pins.any((p) => p.scope == PinScope.all.name),
        ownBytes: bytes(own),
        keptBytes: bytes((f) => !own(f) && kept.contains(f.storyId)),
        downloadedBytes: bytes((f) => !own(f) && !kept.contains(f.storyId)),
      );
      if (!_disposed) shelf.value = AsyncValue.data(next);
    } on Object catch (error, stackTrace) {
      if (_disposed) return;
      unawaited(Monitoring.captureException(error, stackTrace));
      shelf.value = AsyncValue.error(error, stackTrace);
    }
  }

  // ---------- downloading ----------

  /// The member is playing this story: fetch it now, on any connection.
  Future<void> ensure(String storyId) async {
    if (_disposed) return;
    await _unskip([storyId]);
    if (await cache.localPath(storyId) != null || await _sending(storyId)) {
      return;
    }
    final running = _running[storyId];
    if (running != null) {
      if (!running.wifiOnly) {
        running.user = true;
        return;
      }
      // It was waiting for Wi-Fi.
      await _cancel(storyId);
    }
    _queue
      ..remove(storyId)
      ..insert(0, storyId);
    _asked.add(storyId);
    if (_running.length >= maxDownloads) {
      // An automatic one makes way and goes back to the front of the line.
      final auto = _running.keys.where((id) => !_running[id]!.user);
      if (auto.isNotEmpty) {
        final id = auto.first;
        await _cancel(id);
        _queue.insert(1, id);
      }
    }
    _pump();
  }

  void _pump() {
    while (!_disposed && _running.length < maxDownloads && _queue.isNotEmpty) {
      final id = _queue.removeAt(0);
      final user = _asked.remove(id);
      final job = _Job(
        user: user,
        wifiOnly: !user && policy() == DownloadPolicy.wifi,
      );
      _running[id] = job;
      _track(_start(id, job));
    }
  }

  bool _current(String id, _Job job) => identical(_running[id], job);

  void _release(String id, _Job job) {
    if (!_current(id, job)) return;
    _running.remove(id);
    _pump();
  }

  Future<void> _start(String id, _Job job) async {
    try {
      final story = await _story(id);
      if (story == null || await cache.localPath(id) != null) {
        return _release(id, job);
      }
      final url = await signUrl(story.audioPath);
      if (!_current(id, job)) return;
      if (url case Success(:final value)) {
        await cache.directory();
        if (!_current(id, job)) return;
        await downloader.start(storyId: id, url: value, wifiOnly: job.wifiOnly);
        // Cancelled while it was being queued.
        if (_running[id] == null) await downloader.cancel(id);
        job.started = true;
      } else {
        _release(id, job);
      }
    } on Object {
      _release(id, job);
      rethrow;
    }
  }

  Future<void> _cancel(String id) async {
    final job = _running.remove(id);
    _queue.remove(id);
    _asked.remove(id);
    if (job == null) return;
    await downloader.cancel(id);
    _deletePart(id);
  }

  String _partPath(String id) => cache.absolute(cache.relativePath(id, 'part'));

  void _deletePart(String id) {
    final part = File(_partPath(id));
    if (part.existsSync()) part.deleteSync();
  }

  Future<void> _onEvent(DownloadEvent event) async {
    final id = event.storyId;
    switch (event.outcome) {
      // Cancelling is done here, by us: a late news of it must not touch a
      // download started again under the same id.
      case DownloadOutcome.running || DownloadOutcome.canceled:
        break;
      case DownloadOutcome.failed:
        final job = _running[id];
        if (job == null) return;
        _deletePart(id);
        _release(id, job);
      case DownloadOutcome.complete:
        await _finish(id);
    }
  }

  static String _extensionOf(String audioPath) {
    final ext = audioPath.split('.').last.toLowerCase();
    return RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext) && ext != 'part'
        ? ext
        : 'm4a';
  }

  /// Checks a finished download and keeps it, unless its story left the phone
  /// meanwhile.
  Future<void> _finish(String id) async {
    if (!_finishing.add(id)) return;
    final generation = _generation;
    final job = _running[id];
    try {
      final part = File(_partPath(id));
      if (!part.existsSync()) return;
      final story = await _story(id);
      if (story == null) return _deletePart(id);
      final size = await remoteSize(story.audioPath);
      // Couldn't ask: the file waits for the next sync.
      if (size is! Success<int?>) return;
      if (generation != _generation || !part.existsSync()) return;
      final bytes = part.lengthSync();
      if (size.value != bytes) return _deletePart(id);
      final path = cache.relativePath(id, _extensionOf(story.audioPath));
      final file = part.renameSync(cache.absolute(path));
      final kept = await _db.transaction(() async {
        // In the same transaction as the check: a removal can't slip between.
        if (await store.row(RowKind.story, id) == null) return false;
        final now = _clock().millisecondsSinceEpoch;
        await _db
            .into(_db.audioFiles)
            .insertOnConflictUpdate(
              AudioFilesCompanion.insert(
                storyId: id,
                path: path,
                bytes: bytes,
                source: AudioCache.downloaded,
                lastPlayedAt: Value(job?.user ?? false ? now : null),
                createdAt: now,
              ),
            );
        return true;
      });
      if (!kept || generation != _generation) {
        if (file.existsSync()) file.deleteSync();
        return;
      }
      report?.call('audio_cached', {
        'source': job?.user ?? false ? 'played' : 'auto',
        'bytes_bucket': _bytesBucket(bytes),
      });
      await evict();
      await refresh();
    } finally {
      _finishing.remove(id);
      if (job != null) _release(id, job);
    }
  }

  /// After a successful sync, and when the phone gets Wi-Fi.
  Future<void> afterSync() {
    final running = _syncing;
    if (running != null) {
      _again = true;
      return running;
    }
    Future<void> run() async {
      do {
        _again = false;
        await _afterSync();
      } while (_again && !_disposed);
    }

    final work = run().whenComplete(() => _syncing = null);
    _syncing = work;
    _track(work);
    return work;
  }

  Future<void> _afterSync() async {
    if (_disposed) return;
    await _reconcile();
    await _plan();
    await evict();
    await refresh();
  }

  Future<void> _reconcile() async {
    final generation = _generation;
    // Read first: one queued while the system is asked isn't in its answer.
    final started = {
      for (final e in _running.entries)
        if (e.value.started) e.key: e.value,
    };
    final known = await downloader.reconcile();
    if (generation != _generation) return;
    for (final MapEntry(key: id, value: outcome) in known.entries) {
      if (outcome != DownloadOutcome.running) continue;
      if (await _story(id) == null) {
        await downloader.cancel(id);
      } else {
        // Still running from before the app was closed.
        _running.putIfAbsent(
          id,
          () => _Job(user: false, wifiOnly: true, started: true),
        );
      }
    }
    for (final MapEntry(key: id, value: job) in started.entries) {
      if (_current(id, job) && known[id] != DownloadOutcome.running) {
        await _finish(id);
        _release(id, job);
      }
    }
    // Finished while the app was closed, or waiting for its size check.
    final dir = Directory(cache.absolute(AudioCache.folder));
    if (!dir.existsSync()) return;
    for (final file in dir.listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (!name.endsWith('.part')) continue;
      final id = name.substring(0, name.length - '.part'.length);
      if (!_running.containsKey(id)) await _finish(id);
    }
  }

  Future<void> _plan() async {
    // Planned afresh: only what the member asked for stays queued.
    _queue.removeWhere((id) => !_asked.contains(id));
    final connected = await connection();
    final pins = await _pins();
    final files = {for (final f in await _files()) f.storyId: f};
    final sending = {
      for (final t in await _db.select(_db.transfers).get()) t.storyId,
    };
    final skipped = await _skipped();
    final stories = await _stories();
    var used = files.values.fold<int>(0, (sum, f) => sum + f.bytes);
    final candidates = <DownloadCandidate>[];
    for (final s in stories) {
      final bytes = estimatedAudioBytes(s.durationSeconds);
      if (files.containsKey(s.id)) continue;
      if (_running.containsKey(s.id) || _asked.contains(s.id)) {
        used += bytes;
        continue;
      }
      final kept = _covers(pins, s);
      if (sending.contains(s.id) || (!kept && skipped.contains(s.id))) {
        continue;
      }
      candidates.add(
        DownloadCandidate(
          id: s.id,
          createdAt: s.createdAt,
          bytes: bytes,
          kept: kept,
        ),
      );
    }
    _queue.addAll(
      planDownloads(
        candidates: candidates,
        policy: policy(),
        connection: connected,
        usedBytes: used,
        limitBytes: limitBytes(),
      ),
    );
    _pump();
  }

  /// The limit or "Download automatically" changed.
  Future<void> settingsChanged() async {
    _queue.removeWhere((id) => !_asked.contains(id));
    for (final id in List.of(_running.keys)) {
      if (!_running[id]!.user) await _cancel(id);
    }
    await afterSync();
  }

  // ---------- keeping and removing ----------

  Future<void> pin(PinScope scope, [String id = '']) async {
    await _db
        .into(_db.audioPins)
        .insertOnConflictUpdate(
          AudioPinsCompanion.insert(
            scope: scope.name,
            targetId: scope == PinScope.all ? '' : id,
            createdAt: _clock().millisecondsSinceEpoch,
          ),
        );
    final kept = await _keptIds();
    await _unskip(kept);
    report?.call('audio_pinned', {'scope': scope.name});
    await refresh();
    unawaited(afterSync());
  }

  Future<void> unpin(PinScope scope, [String id = '']) async {
    await (_db.delete(_db.audioPins)..where(
          (t) =>
              t.scope.equals(scope.name) &
              t.targetId.equals(scope == PinScope.all ? '' : id),
        ))
        .go();
    await evict();
    await refresh();
  }

  /// "Remove from this phone". Own recordings and stories another pin covers
  /// stay.
  Future<void> removeFromPhone(String storyId) async {
    await unpin(PinScope.story, storyId);
    final story = await _story(storyId);
    if (story == null || await isKept(story)) return;
    if ((await cache.entry(storyId))?.source == AudioCache.own) return;
    await _cancel(storyId);
    if ((await cache.entry(storyId)) != null) await cache.remove(storyId);
    await _markSkipped(storyId);
    await refresh();
    _pump();
  }

  /// "Remove downloaded stories": own recordings and kept stories stay.
  Future<void> removeDownloaded() async {
    final kept = await _keptIds();
    for (final id in {..._running.keys, ..._queue}) {
      if (!kept.contains(id)) await _cancel(id);
    }
    for (final f in await _files()) {
      if (f.source != AudioCache.downloaded || kept.contains(f.storyId)) {
        continue;
      }
      await cache.remove(f.storyId);
      await _markSkipped(f.storyId);
    }
    await refresh();
  }

  Future<void> _markSkipped(String id) => _db
      .into(_db.syncMeta)
      .insertOnConflictUpdate(
        SyncMetaCompanion.insert(key: '$_skip$id', value: '1'),
      );

  Future<void> _unskip(Iterable<String> ids) => (_db.delete(
    _db.syncMeta,
  )..where((t) => t.key.isIn([for (final id in ids) '$_skip$id']))).go();

  Future<Set<String>> _skipped() async => {
    for (final row in await (_db.select(
      _db.syncMeta,
    )..where((t) => t.key.like('$_skip%'))).get())
      row.key.substring(_skip.length),
  };

  Future<void> evict() async {
    final plan = planEviction(
      files: [
        for (final f in await _files())
          CachedFile(
            id: f.storyId,
            bytes: f.bytes,
            own: f.source == AudioCache.own,
            createdAt: f.createdAt,
            lastPlayedAt: f.lastPlayedAt,
          ),
      ],
      kept: await _keptIds(),
      limitBytes: limitBytes(),
    );
    for (final id in plan.delete) {
      await cache.remove(id);
    }
    if (plan.delete.isNotEmpty) {
      report?.call('audio_cache_evicted', {
        'count_bucket': _countBucket(plan.delete.length),
      });
    }
  }

  /// Stories left the phone (revoked, deleted, signed out, another family).
  /// Their files are deleted by [AudioCache]; this stops the downloads.
  Future<void> _onRemoved(Set<String>? ids) async {
    if (ids == null) {
      _generation++;
      _queue.clear();
      _asked.clear();
      _running.clear();
      await downloader.cancelAll();
    } else {
      for (final id in ids) {
        await _cancel(id);
        await downloader.cancel(id);
        await (_db.delete(
          _db.listening,
        )..where((t) => t.storyId.equals(id))).go();
        _deletePart(id);
      }
      _pump();
    }
    await refresh();
  }

  static String _bytesBucket(int bytes) {
    const mb = 1000 * 1000;
    if (bytes <= mb) return '<=1MB';
    if (bytes <= 5 * mb) return '<=5MB';
    if (bytes <= 20 * mb) return '<=20MB';
    return '>20MB';
  }

  static String _countBucket(int n) {
    if (n <= 1) return '1';
    if (n <= 5) return '2-5';
    if (n <= 20) return '6-20';
    return '>20';
  }

  Future<void> dispose() async {
    _disposed = true;
    store.removeStoryRemovalListener(_onRemoved);
    await _events.cancel();
    await _tables.cancel();
  }
}
