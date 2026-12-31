import 'dart:async';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/audio_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/analytics/analytics.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Signed URLs live 15 minutes (see `createAudioUrl`); refresh a minute early.
const signedUrlLifetime = Duration(minutes: 14);

const playbackSpeeds = [0.75, 1.0, 1.25, 1.5];

/// What one tap on a skip button moves by.
const skipStep = Duration(seconds: 15);

/// A forward skip stops this far before the end: a seek to the very end
/// completes the story, which would start the next one of a queue.
const skipEndMargin = Duration(seconds: 1);

enum PlayerStatus { idle, loading, playing, paused, completed, error }

@immutable
class PlayerState {
  const PlayerState({
    this.storyId,
    this.title,
    this.status = PlayerStatus.idle,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.failure,
  });

  final String? storyId;
  final String? title;
  final PlayerStatus status;
  final Duration position;
  final Duration duration;
  final double speed;
  final AppFailure? failure;

  bool get isPlaying => status == PlayerStatus.playing;

  /// 0 to 1, for progress bars.
  double get progress => duration.inMilliseconds == 0
      ? 0
      : (position.inMilliseconds / duration.inMilliseconds).clamp(0, 1);

  PlayerState copyWith({
    PlayerStatus? status,
    Duration? position,
    Duration? duration,
    double? speed,
    AppFailure? Function()? failure,
  }) => PlayerState(
    storyId: storyId,
    title: title,
    status: status ?? this.status,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    speed: speed ?? this.speed,
    failure: failure == null ? this.failure : failure(),
  );
}

/// Override in tests with a fake engine.
final audioEngineProvider = Provider<AudioEngine>((ref) {
  final engine = JustAudioEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

/// Override in tests to move time forward.
final playerClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

final audioPlayerControllerProvider =
    NotifierProvider<AudioPlayerController, PlayerState>(
      AudioPlayerController.new,
    );

/// The one player of the app: the story page, the feed cards and the mini
/// player all talk to it, so only one story plays at a time.
class AudioPlayerController extends Notifier<PlayerState> {
  final _subs = <StreamSubscription<Object?>>[];
  DateTime? _urlFetchedAt;

  /// Playing a file on the phone, which never expires.
  var _local = false;

  /// The story's local file failed: use the network.
  var _skipLocal = false;
  String? _audioPath;
  var _refreshing = false;
  var _queue = <Story>[];

  /// Where playing started from, for analytics.
  var _from = 'other';

  /// The last position written to the phone.
  Duration _saved = Duration.zero;

  static const Duration _saveEvery = Duration(seconds: 10);

  /// Where a skip still on its way to the engine is going, so a second quick
  /// tap counts from there and not from the old position.
  Duration? _skipTarget;

  AudioEngine get _engine => ref.read(audioEngineProvider);

  @override
  PlayerState build() {
    final engine = ref.watch(audioEngineProvider);
    _subs
      ..add(
        engine.positionStream.listen((p) {
          if (state.storyId == null) return;
          // A late, lower position must not pull the wave back from the end.
          if (state.status == PlayerStatus.completed) return;
          state = state.copyWith(position: p);
          if ((p - _saved).abs() >= _saveEvery) savePosition();
        }),
      )
      ..add(
        engine.completed.listen((_) {
          if (state.storyId == null) return;
          _finished(state.storyId!);
          state = state.copyWith(
            status: PlayerStatus.completed,
            position: state.duration,
          );
          if (hasNext) unawaited(next());
        }),
      )
      ..add(engine.errors.listen((_) => unawaited(_recoverFromError())));
    ref.onDispose(() {
      for (final s in _subs) {
        unawaited(s.cancel());
      }
      _subs.clear();
    });
    // Stops on sign-out (and when the user changes).
    ref.listen(currentUserIdProvider, (prev, next) {
      // Nothing is written: the database is no longer this member's.
      if (prev != next) unawaited(stop(save: false));
    });
    return const PlayerState();
  }

  /// Writes where the loaded story is, so it can be continued (spec 14).
  void savePosition() {
    final id = state.storyId;
    final position = state.position;
    if (id == null || position <= Duration.zero) return;
    if (state.status
        case PlayerStatus.idle ||
            PlayerStatus.loading ||
            PlayerStatus.completed) {
      return;
    }
    final store = ref.read(listeningStoreProvider);
    if (store == null) return;
    _saved = position;
    unawaited(_write(id, store.save(id, position)));
  }

  void _finished(String id) {
    final store = ref.read(listeningStoreProvider);
    if (store != null) unawaited(_write(id, store.finish(id)));
  }

  Future<void> _write(String id, Future<void> writing) async {
    try {
      await writing;
      ref.invalidate(resumePositionProvider(id));
    } on Object catch (error, stackTrace) {
      unawaited(Monitoring.captureException(error, stackTrace));
    }
  }

  /// Starts [story], or toggles it when it is already the loaded one.
  /// [at] starts somewhere else than the beginning ("Continue from").
  Future<void> playStory(
    Story story, {
    String from = 'other',
    Duration at = Duration.zero,
  }) async {
    if (!_queue.any((q) => q.id == story.id)) _queue = [];
    if (at == Duration.zero &&
        state.storyId == story.id &&
        state.status != PlayerStatus.error) {
      await toggle();
      return;
    }
    savePosition();
    _from = from;
    _saved = at;
    _skipTarget = null;
    state = PlayerState(
      storyId: story.id,
      title: story.title,
      status: PlayerStatus.loading,
      duration: Duration(seconds: story.durationSeconds),
      position: at,
      speed: state.speed,
    );
    _audioPath = story.audioPath;
    _local = false;
    _skipLocal = false;
    final loaded = await _load(at);
    if (!loaded || state.storyId != story.id) return;
    await _engine.setSpeed(state.speed);
    state = state.copyWith(status: PlayerStatus.playing);
    _startPlayback(story.id);
    unawaited(
      ref.read(audioLibraryProvider) == null
          ? Analytics.capture('story_played')
          : Analytics.capture('story_played', {'from': _from, 'local': _local}),
    );
  }

  /// Plays [story] from [at]: the line or search hit that was tapped
  /// (spec 10).
  Future<void> playFrom(
    Story story,
    Duration at, {
    String from = 'other',
  }) async {
    if (state.storyId == story.id) {
      switch (state.status) {
        case PlayerStatus.playing:
          await seek(at);
          return;
        case PlayerStatus.paused:
          await seek(at);
          await toggle();
          return;
        case PlayerStatus.loading:
          return;
        case PlayerStatus.idle || PlayerStatus.completed || PlayerStatus.error:
          // Loaded afresh at that point.
          state = PlayerState(speed: state.speed);
      }
    }
    await playStory(story, from: from, at: at);
  }

  /// The stories queued by [playQueue], in order.
  List<Story> get queue => List.unmodifiable(_queue);

  int get _queueIndex => _queue.indexWhere((s) => s.id == state.storyId);

  bool get hasNext => _queueIndex >= 0 && _queueIndex < _queue.length - 1;

  bool get hasPrevious => _queueIndex > 0;

  /// Plays [stories] one after another, starting at the first.
  Future<void> playQueue(List<Story> stories, {String from = 'other'}) async {
    if (stories.isEmpty) return;
    _queue = List.of(stories);
    _from = from;
    await _playFresh(stories.first);
  }

  Future<void> next() async {
    if (hasNext) await _playFresh(_queue[_queueIndex + 1]);
  }

  Future<void> previous() async {
    if (hasPrevious) await _playFresh(_queue[_queueIndex - 1]);
  }

  /// Starts [story] from the beginning even if it is the loaded one.
  Future<void> _playFresh(Story story) async {
    savePosition();
    if (state.storyId == story.id) state = const PlayerState();
    await playStory(story, from: _from);
  }

  Future<void> toggle() async {
    if (state.storyId == null) return;
    switch (state.status) {
      case PlayerStatus.playing:
        await _engine.pause();
        state = state.copyWith(status: PlayerStatus.paused);
        savePosition();
      case PlayerStatus.paused:
        await _resume(state.position);
      case PlayerStatus.completed:
        await _resume(Duration.zero);
      case PlayerStatus.error:
        await _resume(state.position);
      case PlayerStatus.idle || PlayerStatus.loading:
        break;
    }
  }

  Future<void> seek(Duration position) async {
    if (state.storyId == null) return;
    final target = position < Duration.zero
        ? Duration.zero
        : (state.duration > Duration.zero && position > state.duration
              ? state.duration
              : position);
    _skipTarget = null;
    await _seekTo(target);
  }

  /// Moves [delta] back or forward from where the sound is, stopping at the
  /// start and just before the end. Playing stays playing and paused stays
  /// paused. Nothing happens unless a story is loaded.
  Future<void> skip(Duration delta) async {
    if (state.storyId == null) return;
    if (state.status
        case PlayerStatus.idle || PlayerStatus.loading || PlayerStatus.error) {
      return;
    }
    final total = state.duration;
    final from =
        _skipTarget ??
        (state.status == PlayerStatus.completed ? total : _engine.position);
    var to = from + delta;
    if (delta > Duration.zero && total > Duration.zero) {
      final last = total > skipEndMargin
          ? total - skipEndMargin
          : Duration.zero;
      // Already past it: stay, never jump back.
      if (to > last) to = from > last ? from : last;
    }
    if (to < Duration.zero) to = Duration.zero;
    if (to == from) return;
    unawaited(
      Analytics.capture('story_skipped', {
        'direction': delta.isNegative ? 'back' : 'forward',
      }),
    );
    _skipTarget = to;
    try {
      await _seekTo(to);
    } finally {
      // Also after a failed seek, or the next skip would count from here.
      if (_skipTarget == to) _skipTarget = null;
    }
    savePosition();
  }

  Future<void> _seekTo(Duration target) async {
    final id = state.storyId;
    final ended = state.status == PlayerStatus.completed;
    // Shown at once; the engine's own updates follow.
    state = state.copyWith(
      position: target,
      status: ended ? PlayerStatus.paused : null,
    );
    await _engine.seek(target);
    // just_audio still counts as playing after the end, so a seek would set
    // it off again. Paused after the seek: pausing first would report the
    // end a second time.
    if (ended && state.storyId == id && state.status == PlayerStatus.paused) {
      await _engine.pause();
    }
  }

  Future<void> setSpeed(double speed) async {
    state = state.copyWith(speed: speed);
    unawaited(Analytics.capture('story_speed_changed', {'speed': speed}));
    if (state.storyId != null) await _engine.setSpeed(speed);
  }

  Future<void> stop({bool save = true}) async {
    _queue = [];
    if (state.storyId == null) return;
    if (save) savePosition();
    state = PlayerState(speed: state.speed);
    _audioPath = null;
    _urlFetchedAt = null;
    _local = false;
    await _engine.stop();
  }

  /// Resumes at [position]; a URL that is about to expire (or has) is
  /// replaced first, with no visible interruption.
  Future<void> _resume(Duration position) async {
    if (_urlExpired) {
      state = state.copyWith(status: PlayerStatus.loading);
      final ok = await _load(position);
      if (!ok) return;
      await _engine.setSpeed(state.speed);
    } else if (state.status == PlayerStatus.completed) {
      await _engine.seek(Duration.zero);
    }
    state = state.copyWith(
      status: PlayerStatus.playing,
      position: position,
      failure: () => null,
    );
    _startPlayback(state.storyId);
  }

  /// Starts playback without awaiting it: just_audio's `play()` completes
  /// only when playback pauses, stops or ends, so the state is already
  /// `playing` when this is called.
  void _startPlayback(String? storyId) {
    unawaited(
      _engine.play().catchError((Object error) {
        if (state.storyId != storyId) return;
        state = state.copyWith(
          status: PlayerStatus.error,
          failure: () => AppFailure.from(error),
        );
      }),
    );
  }

  bool get _urlExpired {
    if (_local) return false;
    final at = _urlFetchedAt;
    return at == null ||
        ref.read(playerClockProvider)().difference(at) >= signedUrlLifetime;
  }

  /// Loads the file on the phone when there is one (spec 13).
  Future<bool> _loadLocal(Duration position) async {
    _local = false;
    final cache = ref.read(audioCacheProvider);
    final id = state.storyId;
    if (cache == null || id == null || _skipLocal) return false;
    try {
      final file =
          await cache.localPath(id) ??
          await ref.read(transferQueueProvider)?.previewPath(id);
      if (file == null) return false;
      await _engine.load(file, position: position);
      _local = true;
      unawaited(cache.touch(id));
      return true;
    } on Object catch (error, stackTrace) {
      unawaited(Monitoring.captureException(error, stackTrace));
      await _dropLocal(id);
      return false;
    }
  }

  /// A downloaded copy that doesn't play is deleted. Our own recording is
  /// never removed: it may be the only copy.
  Future<void> _dropLocal(String storyId) async {
    _skipLocal = true;
    final cache = ref.read(audioCacheProvider);
    if ((await cache?.entry(storyId))?.source == AudioCache.downloaded) {
      await cache?.remove(storyId);
    }
  }

  /// Loads the file on the phone, or a fresh signed URL, at [position].
  Future<bool> _load(Duration position) async {
    if (await _loadLocal(position)) {
      final d = _engine.duration;
      if (d != null) state = state.copyWith(duration: d);
      return true;
    }
    final path = _audioPath;
    if (path == null) return false;
    final urlResult = await ref
        .read(storyRepositoryProvider)
        .createAudioUrl(path);
    switch (urlResult) {
      case Failed(:final failure):
        state = state.copyWith(
          status: PlayerStatus.error,
          failure: () => failure,
        );
        return false;
      case Success(:final value):
        _urlFetchedAt = ref.read(playerClockProvider)();
        try {
          await _engine.load(value, position: position);
        } on Object catch (error) {
          state = state.copyWith(
            status: PlayerStatus.error,
            failure: () => AppFailure.from(error),
          );
          return false;
        }
        final d = _engine.duration;
        if (d != null) state = state.copyWith(duration: d);
        // Streaming now; the next play is from the phone.
        final library = ref.read(audioLibraryProvider);
        final id = state.storyId;
        if (library != null && id != null) unawaited(library.ensure(id));
        return true;
    }
  }

  /// A 400/403 from the storage host means the signed URL expired: get a
  /// new one and carry on from the same position.
  Future<void> _recoverFromError() async {
    if (_refreshing || state.storyId == null) return;
    _refreshing = true;
    try {
      final position = _engine.position;
      final wasPlaying = state.status == PlayerStatus.playing;
      if (_local) await _dropLocal(state.storyId!);
      final ok = await _load(position);
      if (!ok) return;
      await _engine.setSpeed(state.speed);
      if (wasPlaying) {
        state = state.copyWith(
          status: PlayerStatus.playing,
          position: position,
        );
        _startPlayback(state.storyId);
      } else {
        state = state.copyWith(status: PlayerStatus.paused, position: position);
      }
    } finally {
      _refreshing = false;
    }
  }
}
