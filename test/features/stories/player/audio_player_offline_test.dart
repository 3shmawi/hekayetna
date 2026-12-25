import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/media/audio_library.dart';
import 'package:family_stories/features/stories/data/listening_store.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/audio_fakes.dart';
import '../../../helpers/sync_fakes.dart';
import 'audio_player_controller_test.dart';

Story _story(String id) => Story.fromJson(storyRow(id));

/// A file on the phone that doesn't decode.
class _BadFiles extends FakeEngine {
  @override
  Future<void> load(String url, {Duration position = Duration.zero}) {
    if (url.startsWith('/')) throw const FormatException('decode');
    return super.load(url, position: position);
  }
}

void main() {
  late LibraryHarness h;
  late FakeEngine engine;
  late UrlRepo repo;

  setUp(() async {
    h = LibraryHarness();
    await h.store.bindUser('u1');
    engine = FakeEngine()..duration = const Duration(seconds: 200);
    repo = UrlRepo();
    await h.story('s1');
    await h.story('s2');
  });
  tearDown(() => h.dispose());

  ProviderContainer container({bool on = true, FakeEngine? withEngine}) {
    final c = ProviderContainer(
      overrides: [
        audioEngineProvider.overrideWithValue(withEngine ?? engine),
        storyRepositoryProvider.overrideWithValue(repo),
        audioLibraryProvider.overrideWithValue(on ? h.library : null),
        audioCacheProvider.overrideWithValue(h.cache),
        transferQueueProvider.overrideWithValue(null),
      ],
    );
    addTearDown(c.dispose);
    c.listen(audioPlayerControllerProvider, (_, _) {});
    return c;
  }

  ListeningStore listening() => ListeningStore(h.store.database);

  test('streams at once, downloads, and plays from the phone next', () async {
    final c = container();
    final player = c.read(audioPlayerControllerProvider.notifier);

    await player.playStory(_story('s1'));
    await h.run();
    final streamed = engine.log.first;
    h.downloader.complete('s1');
    await h.run();
    await player.stop();
    repo.fail = true; // airplane mode
    await player.playStory(_story('s1'));

    expect(streamed, 'load https://signed/1 @0');
    expect(engine.log, contains('load ${h.file('s1').path} @0'));
    expect(c.read(audioPlayerControllerProvider).isPlaying, isTrue);
    expect(h.downloader.ids, ['s1']);
  });

  test('a file that does not play is deleted and streamed', () async {
    final bad = _BadFiles();
    final c = container(withEngine: bad);
    await h.library.ensure('s1');
    await h.run();
    h.downloader.complete('s1');
    await h.run();

    await c
        .read(audioPlayerControllerProvider.notifier)
        .playStory(_story('s1'));
    await h.run();

    expect(bad.log.first, 'load https://signed/1 @0');
    expect(h.file('s1').existsSync(), isFalse);
    expect(h.downloader.ids, ['s1', 's1']);
  });

  test('saves where it stopped: pause, every 10 s, change, stop', () async {
    final c = container();
    final player = c.read(audioPlayerControllerProvider.notifier);
    await player.playStory(_story('s1'));

    engine.emitPosition(const Duration(seconds: 4));
    await h.run();
    final early = await listening().position('s1');
    engine.emitPosition(const Duration(seconds: 12));
    await h.run();
    final periodic = await listening().position('s1');
    engine.emitPosition(const Duration(seconds: 15));
    await pumpEventQueue();
    await player.toggle(); // pause
    await h.run();
    final paused = await listening().position('s1');
    await player.toggle();
    engine.emitPosition(const Duration(seconds: 17));
    await pumpEventQueue();
    await player.playStory(_story('s2'));
    await h.run();
    final changed = await listening().position('s1');
    engine.emitPosition(const Duration(seconds: 7));
    await pumpEventQueue();
    await player.stop();
    await h.run();

    expect(early, isNull);
    expect(periodic, const Duration(seconds: 12));
    expect(paused, const Duration(seconds: 15));
    expect(changed, const Duration(seconds: 17));
    expect(await listening().position('s2'), const Duration(seconds: 7));
  });

  test('heard to the end: nothing left to continue', () async {
    final c = container();
    await c
        .read(audioPlayerControllerProvider.notifier)
        .playStory(_story('s1'));
    engine.emitPosition(const Duration(seconds: 50));
    await h.run();

    engine.emitCompleted();
    await h.run();

    expect(await listening().position('s1'), isNull);
    final row = await h.store.database
        .select(h.store.database.listening)
        .getSingle();
    expect(row.finishedAt, isNotNull);
  });

  test('continues from the saved place', () async {
    final c = container();
    await listening().save('s1', const Duration(seconds: 91));

    final saved = await c.read(resumePositionProvider('s1').future);
    await c
        .read(audioPlayerControllerProvider.notifier)
        .playStory(_story('s1'), from: 'story', at: saved!);

    expect(engine.log.first, 'load https://signed/1 @91');
    expect(
      c.read(audioPlayerControllerProvider).position,
      const Duration(seconds: 91),
    );
  });

  test('flag off: streams only, writes nothing', () async {
    final c = container(on: false);
    final player = c.read(audioPlayerControllerProvider.notifier);

    await player.playStory(_story('s1'));
    engine.emitPosition(const Duration(seconds: 40));
    await pumpEventQueue();
    await player.toggle();
    await h.run();

    expect(h.downloader.started, isEmpty);
    expect(await listening().position('s1'), isNull);
    expect(await c.read(resumePositionProvider('s1').future), isNull);
  });

  test('continue is offered past 5 s and before the last 30 s', () {
    const total = Duration(seconds: 100);
    Duration? at(int s) => resumePoint(Duration(seconds: s), total);

    expect(
      [at(5), at(6), at(69), at(70), resumePoint(null, total)],
      [
        null,
        const Duration(seconds: 6),
        const Duration(seconds: 69),
        null,
        null,
      ],
    );
  });

  test('a removed story forgets where it was', () async {
    await listening().save('s1', const Duration(seconds: 9));

    await h.revoke('s1');
    await h.run();

    expect(await listening().position('s1'), isNull);
    expect(h.library.shelf.value.value, isA<AudioShelf>());
  });
}
