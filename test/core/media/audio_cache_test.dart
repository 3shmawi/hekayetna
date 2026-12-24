import 'dart:io';

import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/sync_fakes.dart';

void main() {
  late Directory root;
  late TestClock clock;
  late LocalStore store;
  late AudioCache cache;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cache_');
    clock = TestClock();
    store = memoryStore(clock);
    cache = AudioCache(store: store, root: root, clock: clock.call);
  });

  tearDown(() async {
    await store.close();
    root.deleteSync(recursive: true);
  });

  Future<File> add(String id) async {
    await cache.directory();
    final file = File(cache.absolute(cache.relativePath(id, 'm4a')))
      ..writeAsBytesSync([1, 2, 3]);
    await cache.registerOwn(id, file);
    return file;
  }

  test('keeps a relative path and finds the file', () async {
    final file = await add('s1');

    final row = await cache.entry('s1');

    expect(row!.path, 'audio/s1.m4a');
    expect(row.bytes, 3);
    expect(row.source, AudioCache.own);
    expect(row.pinned, isTrue);
    expect(await cache.localPath('s1'), file.path);
  });

  test('forgets a row whose file is gone', () async {
    (await add('s1')).deleteSync();

    expect(await cache.localPath('s1'), isNull);
    expect(await cache.entry('s1'), isNull);
  });

  test('touch records when it was played', () async {
    await add('s1');
    clock.advance(const Duration(hours: 1));

    await cache.touch('s1');

    expect(
      (await cache.entry('s1'))!.lastPlayedAt,
      clock.now.millisecondsSinceEpoch,
    );
  });

  test('remove deletes every file of that story only', () async {
    final one = await add('s1');
    final ten = await add('s10');
    final half = File('${root.path}/audio/s1.join.wav')..writeAsBytesSync([1]);

    await cache.remove('s1');

    expect(one.existsSync(), isFalse);
    expect(half.existsSync(), isFalse);
    expect(ten.existsSync(), isTrue);
  });

  test('a story id that could leave the folder is refused', () async {
    for (final id in ['../x', 'a/b', '', 'a.b', 'x; rm -rf /']) {
      expect(() => cache.relativePath(id, 'm4a'), throwsArgumentError);
      await cache.deleteFiles(id); // does nothing
    }
  });

  test('a database wipe deletes the files too', () async {
    final file = await add('s1');

    await store.wipe();

    expect(file.existsSync(), isFalse);
    expect(await cache.entry('s1'), isNull);
  });

  test('losing access to the space deletes the files too', () async {
    final file = await add('s1');

    await store.applyNoSpace();

    expect(file.existsSync(), isFalse);
  });
}
