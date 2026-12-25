import 'dart:async';
import 'dart:convert';

import 'package:background_downloader/background_downloader.dart';

/// Where one upload stands.
enum UploadOutcome {
  running,
  complete,

  /// The object is already there.
  duplicate,
  tooLarge,
  unauthorized,
  network,
  server,
  canceled,
}

/// News about the upload of one story.
class UploadEvent {
  const UploadEvent(this.storyId, this.outcome, {this.progress});
  final String storyId;
  final UploadOutcome outcome;

  /// 0 to 1, while running.
  final double? progress;
}

/// Sends a file to a signed upload URL and keeps going without the app.
abstract class Uploader {
  Stream<UploadEvent> get events;

  /// Starts the upload of [filePath]. [url] carries a token: it is never
  /// logged or stored by the app.
  Future<void> start({
    required String storyId,
    required String filePath,
    required String url,
    required String contentType,
  });

  Future<void> cancel(String storyId);

  Future<void> cancelAll();

  /// At start-up and on return: what the system knows about uploads, both the
  /// ones still running and the ones that ended while nobody listened.
  Future<Map<String, UploadOutcome>> reconcile();
}

/// `background_downloader`: a background `URLSession` on iOS, WorkManager on
/// Android (checked 2026-12-24, 9.7.1).
///
/// The package's Dart database is deliberately not switched on
/// (`trackTasks`), so it keeps no record of finished tasks. Its native store
/// holds a task, URL included, only until the task ends and its last update
/// is delivered (docs/security.md).
class BackgroundUploader implements Uploader {
  BackgroundUploader({required this.apiKey});

  /// The publishable key: public by design.
  final String apiKey;

  static const group = 'stories';

  final _events = StreamController<UploadEvent>.broadcast();
  final _ended = <String, UploadOutcome>{};
  bool _registered = false;

  FileDownloader get _downloader => FileDownloader();

  @override
  Stream<UploadEvent> get events => _events.stream;

  /// Call at start-up, before anything reconciles: the package hands over
  /// missed updates once, for all groups, and drops those of a group nobody
  /// listens to yet.
  void register() {
    if (_registered) return;
    _registered = true;
    _downloader.registerCallbacks(
      group: group,
      taskStatusCallback: _onStatus,
      taskProgressCallback: _onProgress,
    );
  }

  void _onStatus(TaskStatusUpdate update) {
    final outcome = outcomeOf(update);
    final id = update.task.taskId;
    if (outcome != UploadOutcome.running) _ended[id] = outcome;
    _events.add(UploadEvent(id, outcome));
  }

  void _onProgress(TaskProgressUpdate update) {
    // Negative values are status codes, not progress.
    if (update.progress < 0 || update.progress > 1) return;
    _events.add(
      UploadEvent(
        update.task.taskId,
        UploadOutcome.running,
        progress: update.progress,
      ),
    );
  }

  /// The signed-upload endpoint takes the raw file as the body of a PUT.
  static Future<UploadTask> taskFor({
    required String storyId,
    required String filePath,
    required String url,
    required String contentType,
    required String apiKey,
  }) async {
    final (baseDirectory, directory, filename) = await Task.split(
      filePath: filePath,
    );
    return UploadTask(
      taskId: storyId,
      url: url,
      baseDirectory: baseDirectory,
      directory: directory,
      filename: filename,
      group: group,
      post: 'binary',
      httpRequestMethod: 'PUT',
      mimeType: contentType,
      headers: {
        'content-type': contentType,
        // The file never changes: a new take is a new story id.
        'cache-control': 'max-age=31536000',
        'apikey': apiKey,
        'Content-Disposition': '',
      },
      retries: 3,
      updates: Updates.statusAndProgress,
    );
  }

  /// Storage answers some errors with HTTP 400 and the real status in the
  /// body.
  static UploadOutcome outcomeOf(TaskStatusUpdate update) {
    switch (update.status) {
      case TaskStatus.complete:
        return UploadOutcome.complete;
      case TaskStatus.canceled:
        return UploadOutcome.canceled;
      case TaskStatus.enqueued ||
          TaskStatus.running ||
          TaskStatus.waitingToRetry ||
          TaskStatus.paused:
        return UploadOutcome.running;
      case TaskStatus.failed || TaskStatus.notFound:
        break;
    }
    final error = update.exception;
    if (error is TaskConnectionException) return UploadOutcome.network;
    var code = error is TaskHttpException
        ? error.httpResponseCode
        : update.responseStatusCode;
    try {
      final body = jsonDecode(update.responseBody ?? '');
      if (body is Map) {
        if (body['error'] == 'Duplicate') return UploadOutcome.duplicate;
        code = int.tryParse('${body['statusCode']}') ?? code;
      }
    } on FormatException {
      // Not JSON: the status code alone decides.
    }
    return switch (code) {
      409 => UploadOutcome.duplicate,
      413 => UploadOutcome.tooLarge,
      400 || 401 || 403 => UploadOutcome.unauthorized,
      _ => UploadOutcome.server,
    };
  }

  @override
  Future<void> start({
    required String storyId,
    required String filePath,
    required String url,
    required String contentType,
  }) async {
    register();
    _ended.remove(storyId);
    final task = await taskFor(
      storyId: storyId,
      filePath: filePath,
      url: url,
      contentType: contentType,
      apiKey: apiKey,
    );
    // No details: the task holds the signed URL.
    if (!await _downloader.enqueue(task)) {
      throw StateError('The upload could not be queued');
    }
  }

  @override
  Future<void> cancel(String storyId) async {
    register();
    await _downloader.cancelTaskWithId(storyId);
    _ended.remove(storyId);
  }

  @override
  Future<void> cancelAll() async {
    register();
    await _downloader.cancelAll(group: group);
    _ended.clear();
  }

  @override
  Future<Map<String, UploadOutcome>> reconcile() async {
    register();
    await _downloader.resumeFromBackground();
    final running = await _downloader.allTaskIds(group: group);
    return {..._ended, for (final id in running) id: UploadOutcome.running};
  }
}
