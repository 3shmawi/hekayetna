import 'package:background_downloader/background_downloader.dart';
import 'package:family_stories/core/media/transfer_uploader.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => switch (call.method) {
        'getApplicationSupportDirectory' => '/data/app/files',
        'getApplicationDocumentsDirectory' => '/data/app/app_flutter',
        'getTemporaryDirectory' => '/data/app/cache',
        _ => '/data/app/other',
      },
    );
  });

  test('the task is a raw PUT of the file, one per story', () async {
    final task = await BackgroundUploader.taskFor(
      storyId: 's1',
      filePath: '/data/app/files/audio/s1.m4a',
      url: 'https://x.supabase.co/storage/v1/object/upload/sign/a?token=t',
      contentType: 'audio/mp4',
      apiKey: 'publishable',
    );

    expect(task.taskId, 's1');
    expect(task.group, BackgroundUploader.group);
    expect(task.httpRequestMethod, 'PUT');
    expect(task.post, 'binary');
    expect(task.retries, 3);
    expect(task.updates, Updates.statusAndProgress);
    expect(task.headers['content-type'], 'audio/mp4');
    expect(task.headers['cache-control'], 'max-age=31536000');
    // Relative: the iOS container moves between updates.
    expect(task.baseDirectory, BaseDirectory.applicationSupport);
    expect(task.directory, 'audio');
    expect(task.filename, 's1.m4a');
  });

  Future<UploadTask> task() => BackgroundUploader.taskFor(
    storyId: 's1',
    filePath: '/data/app/files/audio/s1.m4a',
    url: 'https://x/upload?token=t',
    contentType: 'audio/mp4',
    apiKey: 'k',
  );

  for (final (name, status, exception, body, code, outcome) in [
    ('done', TaskStatus.complete, null, null, null, UploadOutcome.complete),
    ('stopped', TaskStatus.canceled, null, null, null, UploadOutcome.canceled),
    ('running', TaskStatus.running, null, null, null, UploadOutcome.running),
    (
      'retrying',
      TaskStatus.waitingToRetry,
      null,
      null,
      null,
      UploadOutcome.running,
    ),
    (
      'no connection',
      TaskStatus.failed,
      TaskConnectionException('gone'),
      null,
      null,
      UploadOutcome.network,
    ),
    (
      'already there, told as a 400',
      TaskStatus.failed,
      TaskHttpException('bad', 400),
      '{"statusCode":"409","error":"Duplicate"}',
      400,
      UploadOutcome.duplicate,
    ),
    (
      'too large',
      TaskStatus.failed,
      TaskHttpException('big', 413),
      null,
      413,
      UploadOutcome.tooLarge,
    ),
    (
      'an expired token',
      TaskStatus.failed,
      TaskHttpException('no', 400),
      '{"statusCode":"403","error":"Unauthorized"}',
      400,
      UploadOutcome.unauthorized,
    ),
    (
      'a server error',
      TaskStatus.failed,
      TaskHttpException('boom', 503),
      'not json',
      503,
      UploadOutcome.server,
    ),
    ('not found', TaskStatus.notFound, null, null, 404, UploadOutcome.server),
  ]) {
    test('$name is ${outcome.name}', () async {
      final update = TaskStatusUpdate(
        await task(),
        status,
        exception,
        body,
        null,
        code,
      );

      expect(BackgroundUploader.outcomeOf(update), outcome);
    });
  }
}
