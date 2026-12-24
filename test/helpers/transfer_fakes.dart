import 'dart:async';
import 'dart:io';

import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/core/media/audio_compressor.dart';
import 'package:family_stories/core/media/transfer_queue.dart';
import 'package:family_stories/core/media/transfer_remote.dart';
import 'package:family_stories/core/media/transfer_store.dart';
import 'package:family_stories/core/media/transfer_uploader.dart';
import 'package:family_stories/core/media/waveform_from_wav.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mp4_boxes.dart';
import 'sync_fakes.dart';
import 'wav_bytes.dart';

/// Places where a test can freeze the queue, as if the app were killed.
class Faults {
  String? hangAt;
  Completer<void> reached = Completer<void>();

  Future<void> at(String point) {
    if (hangAt != point) return Future.value();
    if (!reached.isCompleted) reached.complete();
    return Completer<void>().future;
  }
}

class FaultyDrafts extends MemoryDraftStore {
  FaultyDrafts(this.faults);
  final Faults faults;

  @override
  Future<StoryDraft?> get(String id) async {
    await faults.at('drafts.get');
    return await super.get(id);
  }

  @override
  Future<void> delete(String id) async {
    await faults.at('drafts.delete');
    return await super.delete(id);
  }
}

class FakeCompressor implements AudioCompressor {
  FakeCompressor(this.faults);
  final Faults faults;
  Object? error;
  int calls = 0;
  int cancels = 0;

  /// Holds the compression until completed.
  Completer<void>? gate;

  @override
  Future<CompressedAudio> compress(
    String wavPath,
    String outPath, {
    int bitrate = 48000,
  }) async {
    calls++;
    await faults.at('compress');
    await gate?.future;
    // ignore: only_throw_errors, the test decides what is thrown
    if (error case final e?) throw e;
    final bytes = slowMp4(audio: 100);
    await File(outPath).writeAsBytes(bytes);
    return CompressedAudio(durationMs: 1000, bytes: bytes.length);
  }

  @override
  Future<void> cancel() async => cancels++;
}

class FakeRemote implements TransferRemote {
  FakeRemote(this.faults);
  final Faults faults;

  /// Object path to stored size.
  final objects = <String, int>{};
  final rows = <String, Story>{};
  int creates = 0;
  int urls = 0;
  int deletes = 0;
  AppFailure? urlFailure;
  AppFailure? sizeFailure;
  AppFailure? saveFailure;

  @override
  Future<Result<String>> signedUploadUrl(String storagePath) async {
    await faults.at('signedUrl');
    if (urlFailure case final f?) return Failed(f);
    return Success('https://upload/$storagePath?token=SECRET${++urls}');
  }

  @override
  Future<Result<int?>> storedSize(String storagePath) async {
    await faults.at('storedSize');
    if (sizeFailure case final f?) return Failed(f);
    return Success(objects[storagePath]);
  }

  @override
  Future<Result<void>> deleteObject(String storagePath) async {
    deletes++;
    objects.remove(storagePath);
    return const Success(null);
  }

  @override
  Future<Result<Story>> saveStory(Story story) async {
    await faults.at('save.before');
    if (saveFailure case final f?) return Failed(f);
    if (!rows.containsKey(story.id)) creates++;
    rows[story.id] = story;
    await faults.at('save.after');
    return Success(story);
  }
}

class Upload {
  Upload(this.storyId, this.filePath, this.url, this.contentType);
  final String storyId;
  final String filePath;
  final String url;
  final String contentType;
}

/// The system's uploader: it outlives a queue, like the real one.
class FakeUploader implements Uploader {
  FakeUploader(this.faults, this.remote);
  final Faults faults;
  final FakeRemote remote;

  final _events = StreamController<UploadEvent>.broadcast();
  final started = <Upload>[];
  final cancelled = <String>[];
  final running = <String, Upload>{};
  final ended = <String, UploadOutcome>{};

  /// Each upload ends at once with this; null leaves it running.
  UploadOutcome? auto = UploadOutcome.complete;

  /// Bytes missing from what the server stores.
  int short = 0;
  Object? startError;
  int maxRunning = 0;

  @override
  Stream<UploadEvent> get events => _events.stream;

  @override
  Future<void> start({
    required String storyId,
    required String filePath,
    required String url,
    required String contentType,
  }) async {
    // ignore: only_throw_errors, the test decides what is thrown
    if (startError case final e?) throw e;
    final upload = Upload(storyId, filePath, url, contentType);
    started.add(upload);
    running[storyId] = upload;
    if (running.length > maxRunning) maxRunning = running.length;
    await faults.at('upload.start');
    if (auto case final outcome?) {
      scheduleMicrotask(() => end(storyId, outcome));
    }
  }

  /// The system finishes the upload, whether or not anyone listens.
  void end(String storyId, UploadOutcome outcome) {
    final upload = running.remove(storyId);
    if (upload == null) return;
    if (outcome == UploadOutcome.complete) {
      final path = Uri.parse(upload.url).path.substring(1);
      remote.objects[path] = File(upload.filePath).lengthSync() - short;
    }
    ended[storyId] = outcome;
    _events.add(UploadEvent(storyId, outcome));
  }

  void progress(String storyId, double value) =>
      _events.add(UploadEvent(storyId, UploadOutcome.running, progress: value));

  @override
  Future<void> cancel(String storyId) async {
    cancelled.add(storyId);
    running.remove(storyId);
    ended.remove(storyId);
  }

  @override
  Future<void> cancelAll() async => running.clear();

  @override
  Future<Map<String, UploadOutcome>> reconcile() async => {
    ...ended,
    for (final id in running.keys) id: UploadOutcome.running,
  };
}

/// A [TransferQueue] over a real database and real files, with a fake
/// server, encoder and system uploader.
class TransferHarness {
  TransferHarness({this.networkRetry = const Duration(minutes: 1)}) {
    root = Directory.systemTemp.createTempSync('transfer_');
    store = memoryStore(clock);
    cache = AudioCache(store: store, root: root, clock: clock.call);
    drafts = FaultyDrafts(faults);
    compressor = FakeCompressor(faults);
    remote = FakeRemote(faults);
    uploader = FakeUploader(faults, remote);
    queue = newQueue();
  }

  /// Short in the test that waits for it.
  final Duration networkRetry;
  final clock = TestClock();
  final faults = Faults();
  late final Directory root;
  late final LocalStore store;
  late final AudioCache cache;
  late final FaultyDrafts drafts;
  late final FakeCompressor compressor;
  late final FakeRemote remote;
  late final FakeUploader uploader;
  late TransferQueue queue;
  final events = <(String, Map<String, Object>)>[];
  int drains = 0;
  int refreshes = 0;
  int _ids = 0;
  final _queues = <TransferQueue>[];

  TransferStore get jobs => TransferStore(store);

  TransferQueue newQueue() {
    final queue = TransferQueue(
      networkRetry: networkRetry,
      store: TransferStore(store),
      compressor: compressor,
      uploader: uploader,
      remote: remote,
      cache: cache,
      drafts: drafts,
      userId: 'u1',
      drainOutbox: () async {
        drains++;
        await faults.at('drain');
      },
      refreshSession: () async => refreshes++,
      clock: clock.call,
      report: (event, data) => events.add((event, data)),
      waveform: readWavPeaks,
      newId: () => 'story-${++_ids}',
    );
    _queues.add(queue);
    return queue;
  }

  /// The app is killed and opened again.
  Future<void> restart() async {
    await queue.dispose();
    faults.hangAt = null;
    queue = newQueue();
    await queue.resume();
  }

  /// A recording of [segments] WAV pieces.
  Future<StoryDraft> draft({String id = 'd1', int segments = 2}) async {
    final dir = Directory('${root.path}/drafts/$id')
      ..createSync(recursive: true);
    final draft = StoryDraft(
      id: id,
      segments: [
        for (var i = 0; i < segments; i++)
          DraftSegment(
            path: (File(
              '${dir.path}/$i.wav',
            )..writeAsBytesSync(wavBytes(100))).path,
            durationMs: 100,
          ),
      ],
      durationSeconds: 1,
      updatedAt: clock.now,
    );
    await drafts.save(draft);
    return draft;
  }

  static Story details({
    String title = 'Om Ali',
    StoryVisibility visibility = StoryVisibility.private,
  }) => Story(
    id: '',
    spaceId: 'sp',
    title: title,
    visibility: visibility,
    audioPath: '',
    durationSeconds: 0,
    createdBy: '',
    createdAt: DateTime.utc(2026),
    narratorIds: const ['p1'],
  );

  /// Lets the queue work until it has nothing left to do by itself.
  Future<void> run() async {
    for (var i = 0; i < 8; i++) {
      await pumpEventQueue();
      await queue.settled();
    }
  }

  Future<TransferJob?> job([String id = 'story-1']) => jobs.get(id);

  Future<Story?> local([String id = 'story-1']) async {
    final rows = await store.rows(RowKind.story);
    final found = rows.where((r) => r['id'] == id);
    return found.isEmpty ? null : Story.fromJson(found.single);
  }

  Future<void> dispose() async {
    for (final q in _queues) {
      await q.dispose();
    }
    await store.close();
    root.deleteSync(recursive: true);
  }
}
