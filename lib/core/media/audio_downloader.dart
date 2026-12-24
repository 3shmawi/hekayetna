import 'dart:async';

import 'package:background_downloader/background_downloader.dart';

/// Where one download stands.
enum DownloadOutcome { running, complete, failed, canceled }

/// News about the download of one story.
class DownloadEvent {
  const DownloadEvent(this.storyId, this.outcome);
  final String storyId;
  final DownloadOutcome outcome;
}

/// Fetches a signed URL into a temporary file and keeps going without the
/// app.
abstract class Downloader {
  Stream<DownloadEvent> get events;

  /// Starts the download of the story's audio. [url] carries a token: it is
  /// never logged, stored or reported by the app.
  Future<void> start({
    required String storyId,
    required String url,
    required bool wifiOnly,
  });

  Future<void> cancel(String storyId);

  Future<void> cancelAll();

  /// What the system knows about downloads, both the ones still running and
  /// the ones that ended while nobody listened.
  Future<Map<String, DownloadOutcome>> reconcile();
}

/// `background_downloader` (checked 2026-12-24, 9.7.1), like the uploader:
/// its Dart database stays off (`trackTasks`), and the native store holds a
/// task, URL included, only until it ends (docs/security.md).
class BackgroundDownloaderDownloader implements Downloader {
  BackgroundDownloaderDownloader({required this.destination});

  /// The absolute path of the temporary file of a story.
  final String Function(String storyId) destination;

  static const group = 'story-audio';

  /// Keeps task ids apart from the uploads, which are plain story ids.
  static const prefix = 'audio-';

  final _events = StreamController<DownloadEvent>.broadcast();
  final _ended = <String, DownloadOutcome>{};
  bool _registered = false;

  FileDownloader get _downloader => FileDownloader();

  @override
  Stream<DownloadEvent> get events => _events.stream;

  /// Call at start-up, before anything reconciles: the package hands over
  /// missed updates once, for all groups, and drops those of a group nobody
  /// listens to yet.
  void register() {
    if (_registered) return;
    _registered = true;
    _downloader.registerCallbacks(group: group, taskStatusCallback: _onStatus);
  }

  void _onStatus(TaskStatusUpdate update) {
    final id = storyIdOf(update.task.taskId);
    if (id == null) return;
    final outcome = outcomeOf(update.status);
    if (outcome != DownloadOutcome.running) _ended[id] = outcome;
    _events.add(DownloadEvent(id, outcome));
  }

  static String? storyIdOf(String taskId) =>
      taskId.startsWith(prefix) ? taskId.substring(prefix.length) : null;

  static DownloadOutcome outcomeOf(TaskStatus status) => switch (status) {
    TaskStatus.complete => DownloadOutcome.complete,
    TaskStatus.canceled => DownloadOutcome.canceled,
    TaskStatus.failed || TaskStatus.notFound => DownloadOutcome.failed,
    TaskStatus.enqueued ||
    TaskStatus.running ||
    TaskStatus.waitingToRetry ||
    TaskStatus.paused => DownloadOutcome.running,
  };

  static Future<DownloadTask> taskFor({
    required String storyId,
    required String filePath,
    required String url,
    required bool wifiOnly,
  }) async {
    final (baseDirectory, directory, filename) = await Task.split(
      filePath: filePath,
    );
    return DownloadTask(
      taskId: '$prefix$storyId',
      url: url,
      baseDirectory: baseDirectory,
      directory: directory,
      filename: filename,
      group: group,
      requiresWiFi: wifiOnly,
      retries: 2,
    );
  }

  @override
  Future<void> start({
    required String storyId,
    required String url,
    required bool wifiOnly,
  }) async {
    register();
    _ended.remove(storyId);
    final task = await taskFor(
      storyId: storyId,
      filePath: destination(storyId),
      url: url,
      wifiOnly: wifiOnly,
    );
    // No details: the task holds the signed URL.
    if (!await _downloader.enqueue(task)) {
      throw StateError('The download could not be queued');
    }
  }

  @override
  Future<void> cancel(String storyId) async {
    register();
    await _downloader.cancelTaskWithId('$prefix$storyId');
    _ended.remove(storyId);
  }

  @override
  Future<void> cancelAll() async {
    register();
    await _downloader.cancelAll(group: group);
    _ended.clear();
  }

  @override
  Future<Map<String, DownloadOutcome>> reconcile() async {
    register();
    await _downloader.resumeFromBackground();
    final running = await _downloader.allTaskIds(group: group);
    final result = {
      ..._ended,
      for (final id in running) ?storyIdOf(id): DownloadOutcome.running,
    };
    _ended.clear();
    return result;
  }
}
