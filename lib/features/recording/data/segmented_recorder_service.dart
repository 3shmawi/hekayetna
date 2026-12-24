import 'dart:async';
import 'dart:io';

import 'package:family_stories/core/device/screen_awake.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/features/recording/data/draft_store.dart';
import 'package:family_stories/features/recording/data/recorder_service.dart';
import 'package:family_stories/features/recording/data/segment_recorder.dart';
import 'package:family_stories/features/recording/data/wav_repair.dart';
import 'package:family_stories/features/recording/domain/waveform_builder.dart';
import 'package:family_stories/features/stories/data/models.dart';

/// Segmented capture coordinated with the draft index (spec 02). A take is a
/// list of WAV segments: a new segment starts on start, on every resume, and
/// every [rotationInterval] of continuous recording. The index is written
/// when recording starts (before the recorder, AC-1), on every rotation,
/// pause and resume, and every [flushInterval] while recording, so a kill
/// never loses more than the open segment.
///
/// Rotation stops the old file and then starts the next: one AudioRecorder
/// cannot overlap two files. The gap is tens of milliseconds, which the spec
/// explicitly allows (< 50 ms, documented in the PR).
class SegmentedRecorderService implements RecorderService {
  SegmentedRecorderService({
    required this._draftStore,
    required this._recorder,
    DateTime Function()? now,
    this.rotationInterval = const Duration(seconds: 30),
    this.flushInterval = const Duration(seconds: 5),
    this.freeBytes,
    this.minFreeBytes = 50 * 1024 * 1024,
    this.storageCheckInterval = const Duration(seconds: 30),
    this._screenAwake,
  }) : _now = now ?? DateTime.now {
    _stops = _recorder.unexpectedStops.listen(_onUnexpectedStop);
  }

  final DraftStore _draftStore;
  final SegmentRecorder _recorder;
  final DateTime Function() _now;
  final ScreenAwake? _screenAwake;
  final Duration rotationInterval;
  final Duration flushInterval;

  /// Free space on the drafts volume, in bytes; null when unknown. Injected
  /// because reading free space needs a platform call (see the PR).
  final Future<int?> Function()? freeBytes;
  final int minFreeBytes;
  final Duration storageCheckInterval;
  StreamSubscription<SegmentStopReason>? _stops;
  // Cancelled in _stopLevels, which every stop path and dispose call.
  // ignore: cancel_subscriptions
  StreamSubscription<double>? _levelSub;
  final _levels = StreamController<double>.broadcast();
  final _waveform = WaveformAccumulator();
  DateTime? _lastStorageCheck;

  final _controller = StreamController<RecorderState>.broadcast();
  RecorderState _state = const RecorderState(status: RecorderStatus.idle);
  Timer? _ticker;
  DateTime? _segmentStartedAt;
  DateTime? _lastFlush;

  /// True while start / continue / resume is in flight: a double tap on the
  /// record button must never open two recordings.
  bool _starting = false;

  /// True while a rotation is running (the ticker fires every 250 ms).
  bool _rotating = false;

  /// Bumped whenever capture is stopped or paused. A rotation that was
  /// started earlier sees a different value after an await and gives up, so
  /// it can never reopen the microphone after stop / pause.
  int _epoch = 0;

  String? _narratorPersonId;
  String? _aboutPersonId;
  String? _topic;
  String? _promptId;

  /// False while the app is in the background (screen locked). iOS cannot
  /// re-activate the audio session from the background, so a rotation would
  /// fail and end the take; the open segment just keeps growing instead.
  bool _foreground = true;
  bool _awake = false;

  /// Called from the app lifecycle: rotation only happens in the foreground.
  // ignore: avoid_positional_boolean_parameters, use_setters_to_change_properties
  void setForeground(bool value) => _foreground = value;

  void _emit(RecorderState next) {
    _state = next;
    _controller.add(next);
    final wantAwake = next.status == RecorderStatus.recording;
    if (wantAwake != _awake) {
      _awake = wantAwake;
      unawaited(_screenAwake?.set(enabled: wantAwake));
    }
  }

  @override
  RecorderState get state => _state;

  @override
  Stream<RecorderState> watch() => _controller.stream;

  @override
  Stream<double> get levels => _levels.stream;

  @override
  List<int>? get waveform => _waveform.build();

  // Listened only while capturing: the plugin's amplitude stream runs a
  // timer, which must not exist while idle or paused.
  void _startLevels() => _levelSub ??= _recorder.levels.listen(_onLevel);

  Future<void> _stopLevels() async {
    final sub = _levelSub;
    _levelSub = null;
    await sub?.cancel();
  }

  void _onLevel(double level) {
    // Paused or stopped capture must not move the meter or the waveform.
    if (_state.status != RecorderStatus.recording) return;
    _waveform.add(level, _state.elapsed);
    _levels.add(level);
  }

  @override
  Future<bool> ensurePermission() => _recorder.hasPermission();

  @override
  Future<void> start({
    required String draftId,
    String? narratorPersonId,
    String? topic,
    String? promptId,
    String? aboutPersonId,
  }) async {
    final next = RecorderTransitions.start(_state, draftId);
    if (identical(next, _state) || _starting) return;
    _starting = true; // before the first await: a double tap stops here
    try {
      if (await _storageLow()) {
        _emit(RecorderTransitions.fail(_state, storageFullError));
        return;
      }
      _waveform.reset();
      _narratorPersonId = narratorPersonId;
      _topic = topic;
      _promptId = promptId;
      _aboutPersonId = aboutPersonId;
      final path = await _draftStore.newSegmentPath(draftId);
      final segment = DraftSegment(path: path, durationMs: 0);
      // AC-1: the draft is in the index BEFORE the recorder starts.
      await _saveDraft(draftId, DraftStatus.recording, [segment]);
      _segmentStartedAt = _now();
      _lastFlush = _segmentStartedAt;
      // A brand-new draft: speech quality from its first segment on.
      _formatDraftId = draftId;
      _format = SegmentFormat.speech;
      await _recorder.start(path, format: SegmentFormat.speech);
      _startLevels();
      _emit(next.copyWith(segments: [segment]));
      _startTicker();
    } on Object catch (error, stack) {
      unawaited(Monitoring.captureException(error, stack));
      await _bestEffortStop();
      _emit(
        RecorderTransitions.fail(_state, RecorderService.recordingFailedError),
      );
    } finally {
      _starting = false;
    }
  }

  String? _formatDraftId;
  SegmentFormat? _format;

  /// The format new segments of [draftId] must use: the one the draft's first
  /// audio segment already has (an older draft may be 44.1 kHz; the joiner
  /// refuses mixed formats), or speech quality when there is none yet.
  Future<SegmentFormat> _formatFor(
    String draftId,
    List<DraftSegment> existing,
  ) async {
    final cached = _format;
    if (cached != null && _formatDraftId == draftId) return cached;
    var format = SegmentFormat.speech;
    for (final s in existing) {
      final layout = await WavRepair.layout(File(s.path));
      if (layout != null) {
        format = SegmentFormat(
          sampleRate: layout.sampleRate,
          channels: layout.channels,
        );
        break;
      }
    }
    _formatDraftId = draftId;
    _format = format;
    return format;
  }

  Future<void> _bestEffortStop() async {
    try {
      await _recorder.stop();
    } on Object catch (_) {
      // Already stopped.
    }
  }

  @override
  Future<void> continueDraft(String draftId) async {
    final next = RecorderTransitions.start(_state, draftId);
    if (identical(next, _state) || _starting) return;
    _starting = true;
    try {
      final draft = await _draftStore.get(draftId);
      if (draft == null) {
        _emit(
          RecorderTransitions.fail(
            _state,
            RecorderService.continueMissingError,
          ),
        );
        return;
      }
      if (await _storageLow()) {
        _emit(RecorderTransitions.fail(_state, storageFullError));
        return;
      }
      // The waveform of an earlier take must never end up on this draft.
      _waveform.reset();
      _narratorPersonId = draft.narratorPersonId;
      _topic = draft.topic;
      _promptId = draft.promptId;
      _aboutPersonId = draft.aboutPersonId;
      // An interrupted draft's last segment was re-measured on launch; treat
      // every kept segment as closed.
      final kept = [
        for (final seg in draft.segments)
          if (seg.durationMs > 0) seg.copyWith(closed: true),
      ];
      final path = await _draftStore.newSegmentPath(draftId);
      final segments = [...kept, DraftSegment(path: path, durationMs: 0)];
      // Indexed before capture starts, like a fresh take (AC-1).
      await _saveDraft(draftId, DraftStatus.recording, segments);
      _segmentStartedAt = _now();
      _lastFlush = _segmentStartedAt;
      _formatDraftId = null; // read the draft's own format, never assume
      final format = await _formatFor(draftId, kept);
      await _recorder.start(path, format: format);
      _startLevels();
      _emit(next.copyWith(segments: segments, elapsed: _totalDuration(kept)));
      _startTicker();
    } on Object catch (error, stack) {
      unawaited(Monitoring.captureException(error, stack));
      await _bestEffortStop();
      _emit(
        RecorderTransitions.fail(_state, RecorderService.recordingFailedError),
      );
    } finally {
      _starting = false;
    }
  }

  /// `RecorderState.error` value when recording could not start for lack of
  /// space; the screen maps it to `AppFailure.storageFull`.
  static const storageFullError = 'storage_full';

  Future<bool> _storageLow() async {
    final free = await freeBytes?.call();
    return free != null && free < minFreeBytes;
  }

  /// Capture ended without the app asking: auto-pause, keep the draft and
  /// never auto-resume (spec 02).
  void _onUnexpectedStop(SegmentStopReason reason) {
    if (_state.status != RecorderStatus.recording) return;
    unawaited(pause(reason: PauseReason.interruption));
  }

  @override
  Future<void> pause({PauseReason reason = PauseReason.user}) async {
    final next = RecorderTransitions.pause(_state, reason: reason);
    if (identical(next, _state)) return;
    _epoch++; // a rotation in flight must not reopen the microphone
    final closed = await _closeOpenSegment();
    _ticker?.cancel();
    unawaited(_stopLevels());
    await _saveDraft(_state.draftId!, DraftStatus.paused, closed);
    _emit(next.copyWith(segments: closed, elapsed: _totalDuration(closed)));
  }

  @override
  Future<void> resume() async {
    final next = RecorderTransitions.resume(_state);
    if (identical(next, _state) || _starting) return;
    _starting = true;
    try {
      final draftId = _state.draftId!;
      final path = await _draftStore.newSegmentPath(draftId);
      final segments = [
        ..._state.segments,
        DraftSegment(path: path, durationMs: 0),
      ];
      _segmentStartedAt = _now();
      _lastFlush = _segmentStartedAt;
      final format = await _formatFor(draftId, _state.segments);
      await _recorder.start(path, format: format);
      _startLevels();
      await _saveDraft(draftId, DraftStatus.recording, segments);
      _emit(next.copyWith(segments: segments));
      _startTicker();
    } on Object catch (error, stack) {
      unawaited(Monitoring.captureException(error, stack));
      await _bestEffortStop();
      unawaited(_stopLevels());
      // Stay paused: the closed segments are safe, the user can try again.
      _emit(_state.copyWith(error: RecorderService.recordingFailedError));
    } finally {
      _starting = false;
    }
  }

  @override
  Future<void> stop() async {
    final next = RecorderTransitions.stop(_state);
    if (identical(next, _state)) return;
    _epoch++;
    final closed = await _closeOpenSegment();
    _ticker?.cancel();
    unawaited(_stopLevels());
    await _saveDraft(_state.draftId!, DraftStatus.finished, closed);
    _emit(next.copyWith(segments: closed, elapsed: _totalDuration(closed)));
  }

  @override
  Future<void> discard() async {
    _epoch++;
    try {
      await _recorder.stop();
    } on Exception catch (_) {
      // Already stopped; discarding must never throw.
    }
    _ticker?.cancel();
    unawaited(_stopLevels());
    _waveform.reset();
    _emit(RecorderTransitions.discard(_state));
  }

  /// Stops the recorder and marks the open segment closed with its measured
  /// duration. No-op when there is no open segment (e.g. stop from paused).
  Future<List<DraftSegment>> _closeOpenSegment() async {
    final segments = [..._state.segments];
    if (segments.isEmpty || segments.last.closed) return segments;
    await _recorder.stop();
    final ms = _now().difference(_segmentStartedAt!).inMilliseconds;
    segments[segments.length - 1] = segments.last.copyWith(
      durationMs: ms,
      closed: true,
    );
    return segments;
  }

  Future<void> _rotate() async {
    if (_state.status != RecorderStatus.recording || _rotating) return;
    _rotating = true;
    final epoch = _epoch;
    // Every await below can overlap a stop / pause: bail out if so.
    bool cancelled() =>
        epoch != _epoch || _state.status != RecorderStatus.recording;
    try {
      final closed = await _closeOpenSegment();
      if (cancelled()) return;
      // The closed durations are real: put them in state first, so a failure
      // below keeps them (the new segment is not in state yet).
      _emit(_state.copyWith(segments: closed, elapsed: _totalDuration(closed)));
      final draftId = _state.draftId!;
      final path = await _draftStore.newSegmentPath(draftId);
      if (cancelled()) return;
      final segments = [...closed, DraftSegment(path: path, durationMs: 0)];
      _segmentStartedAt = _now(); // the new segment's own start
      _lastFlush = _segmentStartedAt;
      final format = await _formatFor(draftId, closed);
      await _recorder.start(path, format: format);
      if (cancelled()) {
        await _bestEffortStop(); // stop landed during start: close the mic
        return;
      }
      _startLevels();
      await _saveDraft(draftId, DraftStatus.recording, segments);
      if (cancelled()) return;
      _emit(_state.copyWith(segments: segments));
    } on Object catch (error, stack) {
      unawaited(Monitoring.captureException(error, stack));
      if (!cancelled()) await _failToPaused();
    } finally {
      _rotating = false;
    }
  }

  /// Capture broke mid-take: keep everything recorded so far, pause and
  /// tell the screen (never a silent dead recording).
  Future<void> _failToPaused() async {
    _epoch++;
    _ticker?.cancel();
    unawaited(_stopLevels());
    await _bestEffortStop();
    final segments = [..._state.segments];
    if (segments.isNotEmpty && !segments.last.closed) {
      // Only a segment still open in state is measured, from its own start.
      final started = _segmentStartedAt;
      segments[segments.length - 1] = segments.last.copyWith(
        durationMs: started == null
            ? segments.last.durationMs
            : _now().difference(started).inMilliseconds,
        closed: true,
      );
    }
    try {
      await _saveDraft(_state.draftId!, DraftStatus.paused, segments);
    } on Object catch (error, stack) {
      unawaited(Monitoring.captureException(error, stack));
    }
    _emit(
      _state.copyWith(
        status: RecorderStatus.paused,
        pauseReason: PauseReason.interruption,
        segments: segments,
        elapsed: _totalDuration(segments),
        error: RecorderService.recordingFailedError,
      ),
    );
  }

  Future<void> _pauseIfStorageLow() async {
    if (_state.status == RecorderStatus.recording && await _storageLow()) {
      await pause(reason: PauseReason.storage);
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_state.status != RecorderStatus.recording) return;
      final now = _now();
      if (freeBytes != null &&
          now.difference(_lastStorageCheck ?? _segmentStartedAt!) >=
              storageCheckInterval) {
        _lastStorageCheck = now;
        unawaited(_pauseIfStorageLow());
      }
      final openAge = now.difference(_segmentStartedAt!);
      if (_foreground && openAge >= rotationInterval) {
        unawaited(_rotate());
        return;
      }
      final segments = [..._state.segments];
      if (segments.isNotEmpty && !segments.last.closed) {
        segments[segments.length - 1] = segments.last.copyWith(
          durationMs: openAge.inMilliseconds,
        );
      }
      if (now.difference(_lastFlush!) >= flushInterval) {
        _lastFlush = now;
        unawaited(_saveDraft(_state.draftId!, DraftStatus.recording, segments));
      }
      _emit(
        _state.copyWith(segments: segments, elapsed: _totalDuration(segments)),
      );
    });
  }

  Duration _totalDuration(List<DraftSegment> segments) => segments.fold(
    Duration.zero,
    (sum, s) => sum + Duration(milliseconds: s.durationMs),
  );

  Future<void> _saveDraft(
    String draftId,
    DraftStatus status,
    List<DraftSegment> segments,
  ) async {
    final existing = await _draftStore.get(draftId);
    await _draftStore.save(
      StoryDraft(
        id: draftId,
        segments: segments,
        status: status,
        narratorPersonId: _narratorPersonId ?? existing?.narratorPersonId,
        topic: _topic ?? existing?.topic,
        promptId: _promptId ?? existing?.promptId,
        aboutPersonId: _aboutPersonId ?? existing?.aboutPersonId,
        createdAt: existing?.createdAt,
        updatedAt: _now(),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    _ticker?.cancel();
    if (_awake) {
      _awake = false;
      unawaited(_screenAwake?.set(enabled: false));
    }
    unawaited(_stopLevels());
    await _stops?.cancel();
    await _recorder.dispose();
    await _controller.close();
    await _levels.close();
  }
}
