import 'package:background_downloader/background_downloader.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:family_stories/core/media/audio_downloader.dart';
import 'package:family_stories/core/media/transfer_uploader.dart';
import 'package:family_stories/core/network/connectivity.dart';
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

  test('a download goes to a temporary file, apart from uploads', () async {
    final task = await BackgroundDownloaderDownloader.taskFor(
      storyId: 's1',
      filePath: '/data/app/files/audio/s1.part',
      url: 'https://x.supabase.co/storage/v1/object/sign/a?token=t',
      wifiOnly: true,
    );

    expect(task.taskId, 'audio-s1');
    expect(task.group, isNot(BackgroundUploader.group));
    expect(task.requiresWiFi, isTrue);
    expect(task.baseDirectory, BaseDirectory.applicationSupport);
    expect(task.directory, 'audio');
    expect(task.filename, 's1.part');
    expect(BackgroundDownloaderDownloader.storyIdOf(task.taskId), 's1');
    expect(BackgroundDownloaderDownloader.storyIdOf('s1'), isNull);
  });

  for (final (status, outcome) in [
    (TaskStatus.complete, DownloadOutcome.complete),
    (TaskStatus.canceled, DownloadOutcome.canceled),
    (TaskStatus.failed, DownloadOutcome.failed),
    (TaskStatus.notFound, DownloadOutcome.failed),
    (TaskStatus.running, DownloadOutcome.running),
    (TaskStatus.waitingToRetry, DownloadOutcome.running),
    (TaskStatus.paused, DownloadOutcome.running),
  ]) {
    test('${status.name} is ${outcome.name}', () {
      expect(BackgroundDownloaderDownloader.outcomeOf(status), outcome);
    });
  }

  test('only Wi-Fi and cables count as Wi-Fi', () {
    expect(
      [
        ConnectivityStatus.kindOf([ConnectivityResult.wifi]),
        ConnectivityStatus.kindOf([ConnectivityResult.ethernet]),
        ConnectivityStatus.kindOf([ConnectivityResult.mobile]),
        ConnectivityStatus.kindOf([ConnectivityResult.vpn]),
        ConnectivityStatus.kindOf([ConnectivityResult.none]),
      ],
      [
        ConnectionKind.wifi,
        ConnectionKind.wifi,
        ConnectionKind.mobile,
        ConnectionKind.mobile,
        ConnectionKind.none,
      ],
    );
  });
}
