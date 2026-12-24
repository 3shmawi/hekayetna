import 'dart:async';
import 'dart:io';

import 'package:family_stories/features/recording/data/draft_store.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/player/audio_engine.dart';

/// A recorder that follows the real transitions and writes the same drafts,
/// without a microphone. [directory] gets a small file per take, so a real
/// save can read it.
class ElderRecorder implements RecorderService {
  ElderRecorder(this.drafts, {this.directory, this.permission = true});

  final DraftStore drafts;
  final Directory? directory;
  bool permission;
  final _states = StreamController<RecorderState>.broadcast();
  var _state = const RecorderState(status: RecorderStatus.idle);
  final calls = <String>[];
  ({String? narrator, String? topic, String? promptId})? startedWith;

  void _emit(RecorderState next) {
    _state = next;
    _states.add(next);
  }

  @override
  RecorderState get state => _state;
  @override
  Stream<RecorderState> watch() => _states.stream;
  @override
  Stream<double> get levels => const Stream.empty();
  @override
  List<int>? get waveform => null;
  @override
  Future<bool> ensurePermission() async => permission;
  @override
  Future<void> continueDraft(String draftId) async {}

  @override
  Future<void> start({
    required String draftId,
    String? narratorPersonId,
    String? topic,
    String? promptId,
    String? aboutPersonId,
  }) async {
    final next = RecorderTransitions.start(_state, draftId);
    if (identical(next, _state)) return;
    calls.add('start');
    startedWith = (
      narrator: narratorPersonId,
      topic: topic,
      promptId: promptId,
    );
    var path = '/nowhere/$draftId.m4a';
    final dir = directory;
    if (dir != null) {
      path = '${dir.path}/$draftId.m4a';
      File(path).writeAsBytesSync([1, 2, 3, 4]);
    }
    await drafts.save(
      StoryDraft(
        id: draftId,
        filePath: path,
        durationSeconds: 65,
        narratorPersonId: narratorPersonId,
        topic: topic,
        promptId: promptId,
        status: DraftStatus.recording,
        updatedAt: DateTime(2026, 12, 24),
        createdAt: DateTime(2026, 12, 24),
      ),
    );
    _emit(next.copyWith(elapsed: const Duration(seconds: 65)));
  }

  Future<void> _mark(DraftStatus status) async {
    final draft = await drafts.get(_state.draftId!);
    if (draft != null) await drafts.save(draft.copyWith(status: status));
  }

  @override
  Future<void> pause({PauseReason reason = PauseReason.user}) async {
    final next = RecorderTransitions.pause(_state, reason: reason);
    if (identical(next, _state)) return;
    calls.add('pause');
    await _mark(DraftStatus.paused);
    _emit(next);
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
    _emit(RecorderTransitions.resume(_state));
  }

  @override
  Future<void> stop() async {
    final next = RecorderTransitions.stop(_state);
    if (identical(next, _state)) return;
    calls.add('stop');
    await _mark(DraftStatus.finished);
    _emit(next);
  }

  @override
  Future<void> discard() async {
    calls.add('discard');
    _emit(RecorderTransitions.discard(_state));
  }

  @override
  Future<void> dispose() async {}
}

/// A player that only remembers what it was asked; [finish] ends the story.
class ElderEngine implements AudioEngine {
  final log = <String>[];
  final _position = StreamController<Duration>.broadcast();
  final _completed = StreamController<void>.broadcast();
  final _errors = StreamController<Object>.broadcast();

  void finish() => _completed.add(null);

  @override
  Duration position = Duration.zero;
  @override
  Duration? duration = const Duration(seconds: 100);
  @override
  Stream<Duration> get positionStream => _position.stream;
  @override
  Stream<void> get completed => _completed.stream;
  @override
  Stream<Object> get errors => _errors.stream;
  @override
  Future<void> load(String url, {Duration position = Duration.zero}) async =>
      log.add('load $url');
  @override
  Future<void> play() async => log.add('play');
  @override
  Future<void> pause() async => log.add('pause');
  @override
  Future<void> seek(Duration p) async => log.add('seek');
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> stop() async => log.add('stop');
  @override
  Future<void> dispose() async {}
}
