import 'package:background_downloader/background_downloader.dart';
import 'package:family_stories/core/media/audio_downloader.dart';
import 'package:family_stories/core/media/transfer_uploader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('missed uploads and downloads each reach their own listener', () async {
    // Arrange: both registered at start-up, before anyone asks for news.
    final uploader = BackgroundUploader(apiKey: 'key')..register();
    final downloader = BackgroundDownloaderDownloader(
      destination: (id) => '/audio/$id.part',
    )..register();
    final uploads = uploader.events.first;
    final downloads = downloader.events.first;

    // Act: the package delivers what it kept, in one go.
    final process = FileDownloader().downloaderForTesting.processStatusUpdate;
    process(
      TaskStatusUpdate(
        UploadTask(
          taskId: 's1',
          url: 'https://example.com',
          filename: 'a.m4a',
          group: BackgroundUploader.group,
        ),
        TaskStatus.complete,
      ),
    );
    process(
      TaskStatusUpdate(
        DownloadTask(
          taskId: '${BackgroundDownloaderDownloader.prefix}s2',
          url: 'https://example.com',
          group: BackgroundDownloaderDownloader.group,
        ),
        TaskStatus.complete,
      ),
    );

    // Assert
    expect((await uploads).storyId, 's1');
    expect((await downloads).storyId, 's2');
  });
}
