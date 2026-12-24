import 'dart:io';

import 'package:drift/drift.dart' show Value;

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/sync_fakes.dart';
import 'audio_player_controller_test.dart' show FakeEngine, UrlRepo;

class _Engine extends FakeEngine {
  bool brokenFiles = false;

  @override
  Future<void> load(String url, {Duration position = Duration.zero}) {
    if (brokenFiles && url.startsWith('/')) {
      throw const FileSystemException('cannot play');
    }
    return super.load(url, position: position);
  }
}

/// The player uses the file on the phone before the network (spec 13).
void main() {
  late Directory root;
  late LocalStore store;
  late AudioCache cache;
  late _Engine engine;
  late UrlRepo repo;
  late ProviderContainer c;
  late DateTime now;

  setUp(() {
    root = Directory.systemTemp.createTempSync('player_');
    store = memoryStore();
    cache = AudioCache(store: store, root: root);
    engine = _Engine();
    repo = UrlRepo();
    now = DateTime(2026, 1, 1, 12);
    c = ProviderContainer(
      overrides: [
        audioEngineProvider.overrideWithValue(engine),
        storyRepositoryProvider.overrideWithValue(repo),
        playerClockProvider.overrideWithValue(() => now),
        audioCacheProvider.overrideWithValue(cache),
        transferQueueProvider.overrideWithValue(null),
      ],
    )..listen(audioPlayerControllerProvider, (_, _) {});
  });

  tearDown(() async {
    c.dispose();
    await store.close();
    root.deleteSync(recursive: true);
  });

  final story = Story(
    id: 's1',
    spaceId: 'sp',
    title: 'T',
    visibility: StoryVisibility.private,
    audioPath: 'sp/u1/s1/a.m4a',
    durationSeconds: 100,
    createdBy: 'u1',
    createdAt: DateTime(2026),
  );

  Future<File> keep() async {
    await cache.directory();
    final file = File(cache.absolute(cache.relativePath('s1', 'm4a')))
      ..writeAsBytesSync([1]);
    await cache.registerOwn('s1', file);
    return file;
  }

  AudioPlayerController player() =>
      c.read(audioPlayerControllerProvider.notifier);

  test('plays the file on the phone and asks for no URL', () async {
    final file = await keep();

    await player().playStory(story);

    expect(engine.log, contains('load ${file.path} @0'));
    expect(repo.urls, 0);
  });

  test('a file never expires', () async {
    await keep();
    await player().playStory(story);
    await player().toggle();
    now = now.add(const Duration(hours: 2));
    engine.log.clear();

    await player().toggle();

    expect(engine.log, ['play']);
  });

  test('without a file it streams the signed URL', () async {
    await player().playStory(story);

    expect(engine.log, contains('load https://signed/1 @0'));
  });

  test('an own file that will not play is kept, the URL is used', () async {
    final file = await keep();
    engine.brokenFiles = true;

    await player().playStory(story);

    expect(engine.log, contains('load https://signed/1 @0'));
    expect(file.existsSync(), isTrue);
    expect(await cache.localPath('s1'), file.path);
  });

  test('a downloaded file that will not play is removed', () async {
    final file = await keep();
    await store.database
        .update(store.database.audioFiles)
        .write(const AudioFilesCompanion(source: Value(AudioCache.downloaded)));
    engine.brokenFiles = true;

    await player().playStory(story);

    expect(engine.log, contains('load https://signed/1 @0'));
    expect(file.existsSync(), isFalse);
    expect(await cache.entry('s1'), isNull);
  });
}
