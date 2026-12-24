import 'dart:async';
import 'dart:io';

import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/core/media/audio_downloader.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sync_fakes.dart';

class Download {
  Download(this.storyId, this.url, {required this.wifiOnly});
  final String storyId;
  final String url;
  final bool wifiOnly;
}

/// The system's downloader: writes the file where the real one would.
class FakeDownloader implements Downloader {
  FakeDownloader(this.destination);

  final String Function(String storyId) destination;

  final _events = StreamController<DownloadEvent>.broadcast();
  final started = <Download>[];
  final cancelled = <String>[];
  final running = <String, Download>{};
  final ended = <String, DownloadOutcome>{};
  int maxRunning = 0;
  int cancelledAll = 0;

  /// Ids in the order they were started.
  List<String> get ids => [for (final d in started) d.storyId];

  @override
  Stream<DownloadEvent> get events => _events.stream;

  @override
  Future<void> start({
    required String storyId,
    required String url,
    required bool wifiOnly,
  }) async {
    final download = Download(storyId, url, wifiOnly: wifiOnly);
    started.add(download);
    running[storyId] = download;
    if (running.length > maxRunning) maxRunning = running.length;
  }

  /// Ends the download with [bytes] in the file.
  void complete(String storyId, {int bytes = 100, List<int>? content}) {
    running.remove(storyId);
    File(destination(storyId))
      ..createSync(recursive: true)
      ..writeAsBytesSync(content ?? List.filled(bytes, 1));
    ended[storyId] = DownloadOutcome.complete;
    _events.add(DownloadEvent(storyId, DownloadOutcome.complete));
  }

  void fail(String storyId) {
    running.remove(storyId);
    ended[storyId] = DownloadOutcome.failed;
    _events.add(DownloadEvent(storyId, DownloadOutcome.failed));
  }

  @override
  Future<void> cancel(String storyId) async {
    cancelled.add(storyId);
    running.remove(storyId);
    ended.remove(storyId);
  }

  @override
  Future<void> cancelAll() async {
    cancelledAll++;
    running.clear();
    ended.clear();
  }

  @override
  Future<Map<String, DownloadOutcome>> reconcile() async {
    final result = {
      ...ended,
      for (final id in running.keys) id: DownloadOutcome.running,
    };
    ended.clear();
    return result;
  }
}

/// An [AudioLibrary] over a real database and real files, with a fake server
/// and system downloader.
class LibraryHarness {
  LibraryHarness() {
    root = Directory.systemTemp.createTempSync('library_');
    store = memoryStore(clock);
    cache = AudioCache(store: store, root: root, clock: clock.call);
    downloader = FakeDownloader(
      (id) => cache.absolute(cache.relativePath(id, 'part')),
    );
    library = newLibrary();
  }

  final clock = TestClock();
  late final Directory root;
  late final LocalStore store;
  late final AudioCache cache;
  late final FakeDownloader downloader;
  late AudioLibrary library;
  final _libraries = <AudioLibrary>[];

  ConnectionKind connection = ConnectionKind.wifi;
  DownloadPolicy policy = DownloadPolicy.wifi;
  int limit = 1000000;

  /// The size the server has for every object; null: it can't be asked.
  int? size = 100;
  final signed = <String>[];
  final events = <(String, Map<String, Object>)>[];

  AudioLibrary newLibrary() {
    final library = AudioLibrary(
      store: store,
      cache: cache,
      downloader: downloader,
      signUrl: (path) async {
        signed.add(path);
        return Success('https://dl/$path?token=SECRET');
      },
      remoteSize: (path) async => size == null
          ? const Failed<int?>(NetworkFailure())
          : Success<int?>(size),
      connection: () async => connection,
      policy: () => policy,
      limitBytes: () => limit,
      report: (event, data) => events.add((event, data)),
      clock: clock.call,
    );
    _libraries.add(library);
    return library;
  }

  /// The app is closed and opened again.
  Future<void> restart() async {
    await library.dispose();
    library = newLibrary();
  }

  /// A story on the phone's database; later [n] is newer.
  Future<void> story(String id, {int n = 1, String? narrator}) =>
      store.writeRow(RowKind.story, id, 'sp', {
        ...storyRow(
          id,
          createdAt: DateTime.utc(2026, 1, n).toIso8601String(),
          narrators: [?narrator],
        ),
      });

  /// A sync removes the story (deleted or no longer shared).
  Future<void> revoke(String id) => store.applyPull(
    space: spaceRow(),
    startedAt: clock.now.add(const Duration(seconds: 1)),
    fetched: const {},
    gone: {
      RowKind.story: {id},
    },
  );

  /// Lets the library do everything it can by itself.
  Future<void> run() async {
    for (var i = 0; i < 6; i++) {
      await pumpEventQueue();
      await library.settled();
    }
  }

  File file(String id, [String ext = 'm4a']) =>
      File(cache.absolute('audio/$id.$ext'));

  List<String> files() {
    final dir = Directory(cache.absolute('audio'));
    if (!dir.existsSync()) return [];
    return [for (final f in dir.listSync()) f.uri.pathSegments.last]..sort();
  }

  Future<void> dispose() async {
    await run();
    for (final l in _libraries) {
      await l.dispose();
    }
    await store.close();
    root.deleteSync(recursive: true);
  }
}
