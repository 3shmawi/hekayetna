import 'dart:async';
import 'dart:io';

import 'package:family_stories/features/export/data/audio_fetcher.dart';
import 'package:family_stories/features/export/data/export_cancel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Directory temp;
  late File target;
  setUp(() {
    temp = Directory.systemTemp.createTempSync('fetch_test');
    target = File('${temp.path}/a.part');
  });
  tearDown(() => temp.deleteSync(recursive: true));

  HttpAudioFetcher fetcher(
    Stream<List<int>> body, {
    int status = 200,
    int? length,
  }) => HttpAudioFetcher(
    client: () => MockClient.streaming(
      (request, _) async =>
          http.StreamedResponse(body, status, contentLength: length),
    ),
  );

  const url = 'https://files.example.com/a?token=t';

  test('writes each piece to disk before the next arrives', () async {
    final body = StreamController<List<int>>();
    final chunk = List.filled(64 * 1024, 7);
    final done = fetcher(
      body.stream,
      length: 2 * chunk.length,
    ).fetch(url, target, ExportCancel());

    body.add(chunk);
    while (!target.existsSync() || target.lengthSync() < chunk.length) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    body.add(chunk);
    unawaited(body.close());

    expect(await done, isTrue);
    expect(target.lengthSync(), 2 * chunk.length);
  });

  test('a short, refused, broken or empty answer is no file', () async {
    final cases = [
      fetcher(Stream.value([1]), length: 2),
      fetcher(Stream.value([1]), status: 403),
      fetcher(Stream.error(const SocketException('gone'))),
      fetcher(const Stream.empty()),
    ];
    for (final f in cases) {
      expect(await f.fetch(url, target, ExportCancel()), isFalse);
    }
  });

  test('cancel stops it', () async {
    final cancel = ExportCancel()..cancel();

    final ok = await fetcher(Stream.value([1])).fetch(url, target, cancel);

    expect(ok, isFalse);
    expect(target.existsSync(), isFalse);
  });

  test('a link that is not a URL is no file', () async {
    final ok = await HttpAudioFetcher().fetch(
      'demo://audio/x',
      target,
      ExportCancel(),
    );

    expect(ok, isFalse);
  });
}
