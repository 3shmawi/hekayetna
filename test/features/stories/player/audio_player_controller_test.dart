import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/demo_story_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_engine.dart';
import 'package:family_stories/features/stories/player/audio_player_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeEngine implements AudioEngine {
  final log = <String>[];
  final _pos = StreamController<Duration>.broadcast();
  final _done = StreamController<void>.broadcast();
  final _err = StreamController<Object>.broadcast();
  @override
  Duration position = Duration.zero;
  @override
  Duration? duration = const Duration(seconds: 100);
  double speed = 1;

  @override
  Future<void> load(String url, {Duration position = Duration.zero}) async {
    log.add('load $url @${position.inSeconds}');
    this.position = position;
  }

  /// Like just_audio: the future completes only when playback is paused or
  /// stopped, not when it starts.
  Completer<void>? _playing;

  @override
  Future<void> play() {
    log.add('play');
    final c = _playing = Completer<void>();
    return c.future;
  }

  void _endPlay() {
    final c = _playing;
    _playing = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  @override
  Future<void> pause() async {
    log.add('pause');
    _endPlay();
  }

  /// While set, a seek lands only once this completes, like a slow engine.
  Completer<void>? seekGate;

  @override
  Future<void> seek(Duration p) async {
    log.add('seek ${p.inSeconds}');
    await seekGate?.future;
    position = p;
  }

  @override
  Future<void> setSpeed(double s) async {
    speed = s;
    log.add('speed $s');
  }

  @override
  Future<void> stop() async {
    log.add('stop');
    _endPlay();
  }

  @override
  Future<void> dispose() async {}
  @override
  Stream<Duration> get positionStream => _pos.stream;
  @override
  Stream<void> get completed => _done.stream;
  @override
  Stream<Object> get errors => _err.stream;

  void emitPosition(Duration p) {
    position = p;
    _pos.add(p);
  }

  void emitCompleted() => _done.add(null);
  void emitError() => _err.add('403');
}

class UrlRepo extends DemoStoryRepository {
  int urls = 0;
  bool fail = false;
  @override
  Future<Result<String>> createAudioUrl(String audioPath) async {
    if (fail) return const Failed(NetworkFailure());
    urls++;
    return Success('https://signed/$urls');
  }
}

Story _story(String id) => Story(
  id: id,
  spaceId: 's',
  title: 'Story $id',
  visibility: StoryVisibility.family,
  audioPath: 'p/$id.wav',
  durationSeconds: 100,
  createdBy: 'u',
  createdAt: DateTime(2026),
);

void main() {
  late FakeEngine engine;
  late UrlRepo repo;
  late DateTime now;
  late ProviderContainer c;

  setUp(() {
    engine = FakeEngine();
    repo = UrlRepo();
    now = DateTime(2026, 1, 1, 12);
    c = ProviderContainer(
      overrides: [
        audioEngineProvider.overrideWithValue(engine),
        storyRepositoryProvider.overrideWithValue(repo),
        playerClockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    c.listen(audioPlayerControllerProvider, (_, _) {});
  });

  PlayerState state() => c.read(audioPlayerControllerProvider);
  AudioPlayerController ctl() => c.read(audioPlayerControllerProvider.notifier);

  test('is playing while engine play() is still pending', () async {
    await ctl().playStory(_story('a'));
    expect(state().status, PlayerStatus.playing);
    await ctl().toggle();
    expect(state().status, PlayerStatus.paused);
    await ctl().toggle();
    expect(state().status, PlayerStatus.playing);
  });

  test('play, pause and resume', () async {
    await ctl().playStory(_story('a'));
    expect(state().status, PlayerStatus.playing);
    expect(engine.log, ['load https://signed/1 @0', 'speed 1.0', 'play']);
    await ctl().toggle();
    expect(state().status, PlayerStatus.paused);
    await ctl().toggle();
    expect(state().status, PlayerStatus.playing);
    expect(repo.urls, 1);
  });

  test('tapping the playing story again pauses it', () async {
    await ctl().playStory(_story('a'));
    await ctl().playStory(_story('a'));
    expect(state().status, PlayerStatus.paused);
  });

  test('seek clamps to the story length', () async {
    await ctl().playStory(_story('a'));
    await ctl().seek(const Duration(seconds: 30));
    expect(state().position, const Duration(seconds: 30));
    await ctl().seek(const Duration(seconds: 500));
    expect(state().position, const Duration(seconds: 100));
    await ctl().seek(const Duration(seconds: -4));
    expect(state().position, Duration.zero);
  });

  group('skip 15 seconds (spec 22a)', () {
    Future<void> playingAt(int seconds) async {
      await ctl().playStory(_story('a'));
      engine.emitPosition(Duration(seconds: seconds));
      await Future<void>.delayed(Duration.zero);
      engine.log.clear();
    }

    test('moves from the engine position and keeps playing', () async {
      await playingAt(40);
      // The engine is ahead of the last reported position.
      engine.position = const Duration(seconds: 42);
      await ctl().skip(skipStep);
      expect(engine.log, ['seek 57']);
      expect(state().position, const Duration(seconds: 57));
      expect(state().status, PlayerStatus.playing);
      await ctl().skip(-skipStep);
      expect(state().position, const Duration(seconds: 42));
    });

    test('while paused it stays paused', () async {
      await playingAt(40);
      await ctl().toggle();
      engine.log.clear();
      await ctl().skip(-skipStep);
      expect(engine.log, ['seek 25']);
      expect(state().status, PlayerStatus.paused);
      expect(state().position, const Duration(seconds: 25));
    });

    test('stops at the start', () async {
      await playingAt(4);
      await ctl().skip(-skipStep);
      expect(state().position, Duration.zero);
      engine.log.clear();
      await ctl().skip(-skipStep);
      expect(engine.log, isEmpty);
    });

    test('stops just before the end, and never goes back there', () async {
      await playingAt(95);
      await ctl().skip(skipStep);
      expect(state().position, const Duration(seconds: 99));
      engine.position = const Duration(milliseconds: 99500);
      engine.log.clear();
      await ctl().skip(skipStep);
      expect(engine.log, isEmpty);
    });

    test('at the end it does not start the next story of a queue', () async {
      await ctl().playQueue([_story('a'), _story('b')]);
      engine.emitPosition(const Duration(seconds: 92));
      await Future<void>.delayed(Duration.zero);
      await ctl().skip(skipStep);
      await ctl().skip(skipStep);
      await Future<void>.delayed(Duration.zero);
      expect(state().storyId, 'a');
      expect(state().position, const Duration(seconds: 99));
      expect(repo.urls, 1);
    });

    test('back after the end waits, paused, and play resumes there', () async {
      await ctl().playStory(_story('a'));
      engine.emitCompleted();
      await Future<void>.delayed(Duration.zero);
      engine.log.clear();
      await ctl().skip(-skipStep);
      // Paused after the seek, so the end is not reported a second time.
      expect(engine.log, ['seek 85', 'pause']);
      expect(state().status, PlayerStatus.paused);
      expect(state().position, const Duration(seconds: 85));
      await ctl().toggle();
      expect(state().status, PlayerStatus.playing);
      expect(state().position, const Duration(seconds: 85));
    });

    test('a tap on the waveform after the end waits, paused', () async {
      await ctl().playStory(_story('a'));
      engine.emitCompleted();
      await Future<void>.delayed(Duration.zero);
      engine.log.clear();
      await ctl().seek(const Duration(seconds: 30));
      expect(engine.log, ['seek 30', 'pause']);
      expect(state().status, PlayerStatus.paused);
    });

    test('two quick taps add up before the engine has moved', () async {
      await playingAt(10);
      engine.seekGate = Completer<void>();
      final first = ctl().skip(skipStep);
      final second = ctl().skip(skipStep);
      expect(state().position, const Duration(seconds: 40));
      engine.seekGate!.complete();
      await Future.wait([first, second]);
      expect(engine.log, ['seek 25', 'seek 40']);
      // Once landed, the engine is asked again.
      engine
        ..seekGate = null
        ..position = const Duration(seconds: 50);
      await ctl().skip(skipStep);
      expect(state().position, const Duration(seconds: 65));
    });

    test('does nothing with no story loaded, or after stop', () async {
      await ctl().skip(skipStep);
      expect(engine.log, isEmpty);
      await ctl().playStory(_story('a'));
      await ctl().stop();
      engine.log.clear();
      await ctl().skip(skipStep);
      expect(engine.log, isEmpty);
    });
  });

  test('speed is kept across stories', () async {
    await ctl().playStory(_story('a'));
    await ctl().setSpeed(1.5);
    expect(engine.speed, 1.5);
    await ctl().playStory(_story('b'));
    expect(state().speed, 1.5);
    expect(engine.speed, 1.5);
    expect(state().storyId, 'b');
  });

  test('position and completion follow the engine', () async {
    await ctl().playStory(_story('a'));
    engine.emitPosition(const Duration(seconds: 12));
    await Future<void>.delayed(Duration.zero);
    expect(state().position, const Duration(seconds: 12));
    engine.emitCompleted();
    await Future<void>.delayed(Duration.zero);
    expect(state().status, PlayerStatus.completed);
    await ctl().toggle();
    expect(state().status, PlayerStatus.playing);
  });

  test('a late position after the end does not pull it back', () async {
    await ctl().playStory(_story('a'));
    engine.emitCompleted();
    await Future<void>.delayed(Duration.zero);
    engine.emitPosition(const Duration(seconds: 99));
    await Future<void>.delayed(Duration.zero);
    expect(state().position, state().duration);
    expect(state().progress, 1);
  });

  test(
    'resuming after the URL expired refetches and keeps the position',
    () async {
      await ctl().playStory(_story('a'));
      engine.emitPosition(const Duration(seconds: 40));
      await Future<void>.delayed(Duration.zero);
      await ctl().toggle();
      now = now.add(const Duration(minutes: 16));
      await ctl().toggle();
      expect(repo.urls, 2);
      expect(engine.log, contains('load https://signed/2 @40'));
      expect(state().status, PlayerStatus.playing);
    },
  );

  test(
    'a playback error refreshes the URL and continues from the same position',
    () async {
      await ctl().playStory(_story('a'));
      engine.emitPosition(const Duration(seconds: 25));
      await Future<void>.delayed(Duration.zero);
      engine.emitError();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repo.urls, 2);
      expect(engine.log, contains('load https://signed/2 @25'));
      expect(state().status, PlayerStatus.playing);
      expect(state().position, const Duration(seconds: 25));
    },
  );

  test('a failed URL fetch shows an error state', () async {
    repo.fail = true;
    await ctl().playStory(_story('a'));
    expect(state().status, PlayerStatus.error);
    expect(state().failure, isA<NetworkFailure>());
  });

  test('stop clears the player', () async {
    await ctl().playStory(_story('a'));
    await ctl().stop();
    expect(state().storyId, isNull);
    expect(engine.log.last, 'stop');
  });

  test('a queue plays in order, auto-advances and steps back', () async {
    await ctl().playQueue([_story('a'), _story('b'), _story('c')]);
    expect(state().storyId, 'a');
    expect(ctl().hasPrevious, isFalse);
    engine.emitCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(state().storyId, 'b');
    expect(state().status, PlayerStatus.playing);
    await ctl().next();
    expect(state().storyId, 'c');
    expect(ctl().hasNext, isFalse);
    engine.emitCompleted();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(state().status, PlayerStatus.completed);
    await ctl().previous();
    expect(state().storyId, 'b');
  });

  test('playing a story outside the queue drops the queue', () async {
    await ctl().playQueue([_story('a'), _story('b')]);
    await ctl().playStory(_story('z'));
    expect(ctl().queue, isEmpty);
    expect(ctl().hasNext, isFalse);
  });

  group('playFrom (spec 10)', () {
    const at = Duration(seconds: 30);

    test('loads another story at that point', () async {
      await ctl().playFrom(_story('a'), at);

      expect(engine.log, contains('load https://signed/1 @30'));
      expect(state().status, PlayerStatus.playing);
    });

    test('seeks a playing or paused story and keeps playing', () async {
      await ctl().playStory(_story('a'));
      await ctl().playFrom(_story('a'), at);
      expect(state().position, at);
      expect(state().status, PlayerStatus.playing);

      await ctl().toggle();
      await ctl().playFrom(_story('a'), Duration.zero);
      expect(state().position, Duration.zero);
      expect(state().status, PlayerStatus.playing);
      expect(repo.urls, 1, reason: 'never loaded again');
    });

    test('a finished story starts at the tapped line', () async {
      await ctl().playStory(_story('a'));
      engine.emitCompleted();
      await Future<void>.delayed(Duration.zero);

      await ctl().playFrom(_story('a'), at);

      expect(state().position, at);
      expect(state().status, PlayerStatus.playing);
    });
  });
}
