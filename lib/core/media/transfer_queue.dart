import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/core/media/audio_compressor.dart';
import 'package:family_stories/core/media/mp4_faststart.dart';
import 'package:family_stories/core/media/transfer_remote.dart';
import 'package:family_stories/core/media/transfer_store.dart';
import 'package:family_stories/core/media/transfer_uploader.dart';
import 'package:family_stories/core/media/waveform_from_wav.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_plan.dart';
import 'package:family_stories/features/recording/data/audio_format.dart';
import 'package:family_stories/features/recording/data/draft_store.dart';
import 'package:family_stories/features/recording/data/segment_joiner.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter/foundation.dart';

/// What a screen shows about a story being sent.
@immutable
class TransferState {
  const TransferState(this.stage, {this.progress, this.error});
  final TransferStage stage;

  /// 0 to 1 while uploading, when the system says. Kept in memory only.
  final double? progress;
  final TransferError? error;

  @override
  bool operator ==(Object other) =>
      other is TransferState &&
      other.stage == stage &&
      other.progress == progress &&
      other.error == error;

  @override
  int get hashCode => Object.hash(stage, progress, error);
}

/// Analytics: counts and buckets only. Never names, titles, paths or ids.
typedef TransferReport = void Function(String event, Map<String, Object> data);

/// Sends stories like a messaging app (spec 13): compress, upload in the
/// background, create the row. Each stage is stored before its work starts,
/// so a kill, a lost connection or a restart resumes where it was, and the
/// story is created exactly once. The draft stays until the server has the
/// story.
class TransferQueue {
  TransferQueue({
    required this.store,
    required this.compressor,
    required this.uploader,
    required this.remote,
    required this.cache,
    required this.drafts,
    required this.userId,
    required this.drainOutbox,
    required this.refreshSession,
    DateTime Function()? clock,
    this.report,
    this.waveform = waveformFromWav,
    String Function()? newId,
    this.sentLinger = const Duration(seconds: 3),
    this.networkRetry = const Duration(minutes: 1),
  }) : _clock = clock ?? DateTime.now,
       _newId = newId ?? randomUuid {
    _events = uploader.events.listen(_onEvent);
  }

  final TransferStore store;
  final AudioCompressor compressor;
  final Uploader uploader;
  final TransferRemote remote;
  final AudioCache cache;
  final DraftStore drafts;
  final String userId;

  /// Sends queued changes first: a narrator added offline has to exist
  /// before the story can name them.
  final Future<void> Function() drainOutbox;
  final Future<void> Function() refreshSession;
  final TransferReport? report;
  final Future<List<int>?> Function(String wavPath) waveform;

  /// How long a "Sent" state stays after the job is gone.
  final Duration sentLinger;
  final DateTime Function() _clock;
  final String Function() _newId;

  static const maxUploads = 2;

  /// How long a story waits for the network before it is tried anyway.
  final Duration networkRetry;

  /// A signed URL lasts two hours; an upload still waiting after this gets a
  /// new one.
  static const urlLifetime = Duration(minutes: 100);

  /// The state of every story being sent, by story id.
  final ValueNotifier<Map<String, TransferState>> states = ValueNotifier(
    const {},
  );

  late final StreamSubscription<UploadEvent> _events;
  final _running = <String>{};
  final _again = <String>{};
  final _uploading = <String>{};
  final _work = <Future<void>>{};
  final _timers = <String, Timer>{};
  Future<void> _compression = Future.value();
  String? _compressingId;
  bool _compressorReported = false;
  Future<void>? _resuming;
  bool _disposed = false;

  int get _now => _clock().millisecondsSinceEpoch;

  static String randomUuid() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// Starts sending [draft] as the story [details] describes, and returns at
  /// once with the story as Home shows it. Sending the same draft again
  /// returns the job it already has.
  Future<Story> send(StoryDraft draft, Story details) async {
    final id = _newId();
    final story = Story(
      id: id,
      spaceId: details.spaceId,
      title: details.title,
      description: details.description,
      topic: details.topic,
      approxDateLabel: details.approxDateLabel,
      approxYear: details.approxYear,
      visibility: details.visibility,
      audioPath: '', // known once the file's format is
      durationSeconds: draft.durationSeconds,
      createdBy: userId,
      createdAt: _clock(),
      narratorIds: details.narratorIds,
      peopleIds: details.peopleIds,
      photoIds: details.photoIds,
      recipientUserIds: details.visibility == StoryVisibility.selected
          ? details.recipientUserIds
          : const [],
    );
    final job = await store.insert(
      TransferJob(
        storyId: id,
        draftId: draft.id,
        story: story,
        stage: TransferStage.queued,
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    if (job.storyId == id) {
      _show(job);
      _start(job.storyId);
    }
    return job.story;
  }

  /// The audio of a story that isn't ready yet: the joined recording.
  Future<String?> previewPath(String storyId) async {
    final job = await store.get(storyId);
    for (final path in [job?.filePath, job?.wavPath]) {
      if (path == null) continue;
      final absolute = cache.absolute(path);
      if (File(absolute).existsSync()) return absolute;
    }
    return null;
  }

  /// Changes the details of a story that is still being sent. False when it
  /// isn't (any more): the change then goes the usual way.
  Future<bool> edit(Story story) async {
    var edited = false;
    await store.update(story.id, (job) {
      if (job.stage == TransferStage.done) return job;
      edited = true;
      final old = job.story;
      return job.copyWith(
        story: Story(
          id: old.id,
          spaceId: old.spaceId,
          title: story.title,
          description: story.description,
          topic: story.topic,
          approxDateLabel: story.approxDateLabel,
          approxYear: story.approxYear,
          visibility: story.visibility,
          audioPath: old.audioPath,
          durationSeconds: old.durationSeconds,
          createdBy: old.createdBy,
          createdAt: old.createdAt,
          narratorIds: story.narratorIds,
          peopleIds: story.peopleIds,
          photoIds: story.photoIds,
          recipientUserIds: story.recipientUserIds,
          waveform: old.waveform,
        ),
      );
    });
    return edited;
  }

  /// The user deleted the story while it was being sent: stop, and leave
  /// nothing on the phone or the server. False when there is no job.
  Future<bool> cancel(String storyId) async {
    final job = await store.get(storyId);
    if (job == null) return false;
    // The job first: whatever is running sees it is gone and stops.
    await store.delete(storyId);
    _timers.remove(storyId)?.cancel();
    _hide(storyId);
    await _quietly(() => uploader.cancel(storyId));
    _release(storyId);
    if (_compressingId == storyId) await _quietly(compressor.cancel);
    if (job.storagePath == null) {
      await store.store.deleteRow(RowKind.story, storyId);
      store.store.announce({RowKind.story});
    } else {
      // The object or the row may already be there: the outbox removes both,
      // now or when the phone is back online.
      await _queueDelete(job.story);
    }
    await _quietly(() => cache.remove(storyId));
    await _quietly(() => drafts.delete(job.draftId));
    _track(_quietly(drainOutbox));
    return true;
  }

  Future<void> _queueDelete(Story story) => store.store.change(
    OutboxOp(
      type: OpType.storyDelete,
      rowKind: RowKind.story,
      rowId: story.id,
      payload: story.toRow(),
    ),
    spaceId: story.spaceId,
  );

  /// The user's "Try again".
  Future<void> retry(String storyId) async {
    final job = await store.update(
      storyId,
      (j) => j.stage != TransferStage.failed
          ? j
          : j.copyWith(
              stage: j.filePath == null
                  ? TransferStage.queued
                  : TransferStage.uploaded,
              // "Not there" then means "send it", not "it went wrong".
              error: () => TransferError.network,
              attempts: 0,
              nextTryAt: 0,
              reuploaded: false,
              updatedAt: _now,
            ),
    );
    if (job == null) return;
    report?.call('story_send_retried', const {});
    _show(job);
    _start(storyId);
  }

  /// At start-up, on return to the app and when the connection is back.
  Future<void> resume() =>
      _resuming ??= _resume().whenComplete(() => _resuming = null);

  Future<void> _resume() async {
    if (_disposed) return;
    var known = const <String, UploadOutcome>{};
    try {
      known = await uploader.reconcile();
    } on Object catch (error, stackTrace) {
      unawaited(Monitoring.captureException(error, stackTrace));
    }
    for (var job in await store.all()) {
      final id = job.storyId;
      if (_disposed) return;
      if (_running.contains(id)) continue;
      _show(job);
      if (job.stage == TransferStage.uploading) {
        final outcome = known[id];
        if (outcome == UploadOutcome.running) {
          if (_now - job.updatedAt < urlLifetime.inMilliseconds) {
            _uploading.add(id);
            continue;
          }
          await _quietly(() => uploader.cancel(id));
        } else if (outcome != null && outcome != UploadOutcome.canceled) {
          await _finishUpload(id, outcome);
          continue;
        }
        // Nothing knows about it: send it again.
        _uploading.remove(id);
        await _move(id, TransferStage.ready);
      } else if (job.stage == TransferStage.waitingNetwork) {
        job =
            await store.update(
              id,
              (j) => j.copyWith(
                stage: j.filePath == null
                    ? TransferStage.queued
                    : TransferStage.uploaded,
                nextTryAt: 0,
              ),
            ) ??
            job;
        _show(job);
      }
      _start(id);
    }
  }

  /// Completes when nothing is being worked on (uploads in the system's
  /// hands don't count).
  @visibleForTesting
  Future<void> settled() async {
    while (_work.isNotEmpty) {
      await Future.wait(_work.toList());
    }
  }

  /// Stops listening and waiting. Uploads already handed to the system go
  /// on; their jobs are still here next time.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    await _events.cancel();
  }

  // ---------- the machine ----------

  void _track(Future<void> work) {
    _work.add(work);
    unawaited(work.whenComplete(() => _work.remove(work)));
  }

  void _start(String storyId) {
    if (!_disposed) _track(_drive(storyId));
  }

  /// Takes one job as far as it can go. One runner per job.
  Future<void> _drive(String storyId) async {
    if (!_running.add(storyId)) {
      _again.add(storyId);
      return;
    }
    try {
      while (!_disposed) {
        final job = await store.get(storyId);
        if (job == null) return;
        _show(job);
        final wait = job.nextTryAt - _now;
        if (wait > 0) {
          _later(storyId, Duration(milliseconds: wait));
          return;
        }
        if (!await _step(job)) return;
      }
    } finally {
      _running.remove(storyId);
      if (_again.remove(storyId)) _start(storyId);
    }
  }

  void _later(String storyId, Duration wait) {
    _timers.remove(storyId)?.cancel();
    if (_disposed) return;
    _timers[storyId] = Timer(wait, () => _start(storyId));
  }

  /// One stage. True to carry on with the next one now.
  Future<bool> _step(TransferJob job) async {
    try {
      return await switch (job.stage) {
        TransferStage.queued || TransferStage.compressing => Monitoring.trace(
          MonitoredSpan.sendPrepare,
          () => _prepare(job),
        ),
        TransferStage.ready => Monitoring.trace(
          MonitoredSpan.sendUpload,
          () => _upload(job),
        ),
        TransferStage.uploaded => Monitoring.trace(
          MonitoredSpan.sendVerify,
          () => _verify(job),
        ),
        TransferStage.savingRow => Monitoring.trace(
          MonitoredSpan.sendSaveRow,
          () => _saveRow(job),
        ),
        TransferStage.done => _cleanUp(job),
        // Waiting for an event, the connection or the user.
        TransferStage.uploading ||
        TransferStage.waitingNetwork ||
        TransferStage.failed => Future.value(false),
      };
    } on Object catch (error, stackTrace) {
      if (await store.get(job.storyId) == null) return false; // cancelled
      unawaited(Monitoring.captureException(error, stackTrace));
      _release(job.storyId);
      await _fail(
        job.storyId,
        job.stage.index <= TransferStage.compressing.index
            ? TransferError.join
            : TransferError.unknown,
      );
      return false;
    }
  }

  Future<TransferJob?> _move(
    String storyId,
    TransferStage stage, {
    TransferError? Function()? error,
  }) async {
    final job = await store.update(
      storyId,
      (j) => j.copyWith(stage: stage, error: error, updatedAt: _now),
    );
    if (job != null) _show(job);
    return job;
  }

  Future<void> _fail(String storyId, TransferError error) async {
    final before = await store.get(storyId);
    if (before == null) return;
    await _move(storyId, TransferStage.failed, error: () => error);
    report?.call('story_send_failed', {
      'stage': before.stage.name,
      'kind': error.name,
    });
  }

  /// Goes on when the connection comes back. A slow or captive network never
  /// "comes back", so it is also tried again on its own.
  Future<void> _waitForNetwork(String storyId) async {
    final job = await _move(
      storyId,
      TransferStage.waitingNetwork,
      error: () => TransferError.network,
    );
    if (job == null || _disposed) return;
    _timers.remove(storyId)?.cancel();
    _timers[storyId] = Timer(networkRetry, () => unawaited(resume()));
  }

  /// The server's side failed: try [stage] again after the backoff.
  Future<void> _retryLater(String storyId, TransferStage stage) async {
    final job = await store.get(storyId);
    if (job == null) return;
    final attempts = job.attempts + 1;
    if (attempts >= maxServerAttempts) {
      await _fail(storyId, TransferError.server);
      return;
    }
    final next = await store.update(
      storyId,
      (j) => j.copyWith(
        stage: stage,
        attempts: attempts,
        nextTryAt: _now + retryDelay(attempts).inMilliseconds,
        updatedAt: _now,
      ),
    );
    if (next == null) return;
    _show(next);
    _later(storyId, retryDelay(attempts));
  }

  /// One session refresh and one more try, then give up.
  Future<bool> _unauthorized(String storyId, TransferStage again) async {
    final job = await store.get(storyId);
    if (job == null) return false;
    if (job.error == TransferError.unauthorized) {
      await _fail(storyId, TransferError.unauthorized);
      return false;
    }
    await _quietly(refreshSession);
    await _move(storyId, again, error: () => TransferError.unauthorized);
    return true;
  }

  /// What a failed server call means for the job, at [stage].
  Future<bool> _onFailure(
    String storyId,
    AppFailure failure,
    TransferStage stage,
  ) async {
    switch (failure) {
      case NetworkFailure() || TimeoutFailure():
        await _waitForNetwork(storyId);
      case UnauthorizedFailure():
        return await _unauthorized(storyId, stage);
      case AudioFileFailure(reason: AudioFileFailureReason.tooLarge):
        await _fail(storyId, TransferError.tooLarge);
      case ConflictFailure():
        await _fail(storyId, TransferError.conflict);
      case ValidationFailure():
        await _fail(storyId, TransferError.unknown);
      case _:
        await _retryLater(storyId, stage);
    }
    return false;
  }

  // ---------- join and compress ----------

  Future<bool> _prepare(TransferJob job) {
    // One encoder at a time, in the order asked.
    final done = _compression.then((_) => _prepareNow(job.storyId));
    _compression = done.then((_) {}, onError: (_) {});
    return done;
  }

  Future<bool> _prepareNow(String id) async {
    final job = await _move(id, TransferStage.compressing);
    if (job == null) return false;
    final draft = await drafts.get(job.draftId);
    if (draft == null || draft.segments.isEmpty) {
      await _fail(id, TransferError.join);
      return false;
    }
    await cache.directory();
    await cache.deleteFiles(id); // whatever a kill left half made
    final first = draft.segments.first.path;
    final format = AudioFormat.ofTake(first);
    final single = draft.isUpload || draft.segments.length == 1;

    String? wav;
    var file = '';
    var type = AudioFormat.wav;
    var compressed = false;
    List<int>? bars;
    if (single && format != AudioFormat.wav) {
      // A picked file, or a single AAC take: sent as it is.
      file = cache.relativePath(id, format.extension);
      await File(first).copy(cache.absolute(file));
      type = format;
    } else {
      wav = cache.relativePath(id, 'join.wav');
      if (draft.isUpload) {
        await File(first).copy(cache.absolute(wav));
      } else {
        await SegmentJoiner.join(draft.segments, cache.absolute(wav));
      }
      if (await store.update(id, (j) => j.copyWith(wavPath: () => wav)) ==
          null) {
        await cache.deleteFiles(id);
        return false;
      }
      bars = await _bars(cache.absolute(wav));
      final m4a = cache.relativePath(id, 'm4a');
      try {
        _compressingId = id;
        await compressor.compress(cache.absolute(wav), cache.absolute(m4a));
        await faststart(cache.absolute(m4a));
        file = m4a;
        type = AudioFormat.m4a;
        compressed = true;
      } on Object catch (error, stackTrace) {
        if (await store.get(id) == null) {
          await cache.deleteFiles(id);
          return false;
        }
        // A missing codec or an odd device: send the WAV, as before.
        if (!_compressorReported) {
          _compressorReported = true;
          unawaited(Monitoring.captureException(error, stackTrace));
        }
        file = cache.relativePath(id, 'wav');
        final partial = File(cache.absolute(m4a));
        if (partial.existsSync()) await partial.delete();
        await File(cache.absolute(wav)).copy(cache.absolute(file));
      } finally {
        _compressingId = null;
      }
    }

    if (await store.get(id) == null) {
      await cache.deleteFiles(id);
      return false;
    }
    final output = File(cache.absolute(file));
    final bytes = await output.length();
    if (bytes > AudioFormat.maxBytes) {
      await cache.deleteFiles(id);
      await store.update(id, (j) => j.copyWith(wavPath: () => null));
      await _fail(id, TransferError.tooLarge);
      return false;
    }
    // From here the story plays from this file, sent or not.
    await cache.registerOwn(id, output);
    final next = await store.update(id, (j) {
      final path = '${j.spaceId}/$userId/$id/a.${type.extension}';
      return j.copyWith(
        stage: TransferStage.ready,
        filePath: () => file,
        wavPath: () => null,
        contentType: type.contentType,
        bytes: bytes,
        storagePath: path,
        compressed: compressed,
        story: Story.fromJson({
          ...j.story.toRow(),
          'audio_path': path,
          'waveform': bars,
        }),
        updatedAt: _now,
      );
    });
    if (next == null) {
      await cache.remove(id);
      return false;
    }
    _show(next);
    await cache.deleteFiles(id, keep: file);
    return true;
  }

  /// The bars are decoration: a failure never stops a send.
  Future<List<int>?> _bars(String wav) async {
    try {
      return await waveform(wav);
    } on Object catch (error, stackTrace) {
      unawaited(Monitoring.captureException(error, stackTrace));
      return null;
    }
  }

  // ---------- upload ----------

  Future<bool> _upload(TransferJob job) async {
    final id = job.storyId;
    final file = job.filePath;
    if (file == null || !File(cache.absolute(file)).existsSync()) {
      // The file is gone (cleared storage): make it again from the draft.
      return await _move(id, TransferStage.queued) != null;
    }
    // Stays ready until a slot is free.
    if (!_uploading.contains(id) && _uploading.length >= maxUploads) {
      return false;
    }
    _uploading.add(id);
    if (await _move(id, TransferStage.uploading) == null) {
      _release(id);
      return false;
    }
    final url = await remote.signedUploadUrl(job.storagePath!);
    switch (url) {
      case Failed(failure: ConflictFailure()):
        // Already there: the size check decides.
        _release(id);
        return await _move(id, TransferStage.uploaded) != null;
      case Failed(:final failure):
        _release(id);
        return await _onFailure(id, failure, TransferStage.ready);
      case Success(:final value):
        if (await store.get(id) == null) {
          _release(id);
          return false;
        }
        try {
          await uploader.start(
            storyId: id,
            filePath: cache.absolute(file),
            url: value,
            contentType: job.contentType!,
          );
        } on Object {
          // Not reported: the error could quote the signed URL.
          _release(id);
          await _retryLater(id, TransferStage.ready);
          return false;
        }
        if (await store.get(id) == null) {
          await _quietly(() => uploader.cancel(id));
          _release(id);
        }
        return false;
    }
  }

  void _release(String storyId) {
    if (_uploading.remove(storyId)) _track(_pump());
  }

  /// A free slot goes to the oldest job waiting for one.
  Future<void> _pump() async {
    if (_disposed) return;
    for (final job in await store.all()) {
      if (job.stage == TransferStage.ready && !_running.contains(job.storyId)) {
        _start(job.storyId);
      }
    }
  }

  void _onEvent(UploadEvent event) {
    if (event.outcome != UploadOutcome.running) {
      _track(_finishUpload(event.storyId, event.outcome));
      return;
    }
    final state = states.value[event.storyId];
    if (event.progress == null || state?.stage != TransferStage.uploading) {
      return;
    }
    states.value = {
      ...states.value,
      event.storyId: TransferState(
        TransferStage.uploading,
        progress: event.progress,
      ),
    };
  }

  Future<void> _finishUpload(String storyId, UploadOutcome outcome) async {
    final job = await store.get(storyId);
    if (job == null || job.stage != TransferStage.uploading) return;
    switch (outcome) {
      case UploadOutcome.running:
        return;
      case UploadOutcome.complete || UploadOutcome.duplicate:
        await _move(storyId, TransferStage.uploaded);
      case UploadOutcome.tooLarge:
        await _fail(storyId, TransferError.tooLarge);
      case UploadOutcome.unauthorized:
        await _unauthorized(storyId, TransferStage.ready);
      case UploadOutcome.network:
        await _waitForNetwork(storyId);
      case UploadOutcome.server:
        await _retryLater(storyId, TransferStage.ready);
      case UploadOutcome.canceled:
        // By the system, not by us (a cancel of ours removes the job first).
        await _retryLater(storyId, TransferStage.ready);
    }
    _release(storyId);
    _start(storyId);
  }

  Future<bool> _verify(TransferJob job) async {
    final id = job.storyId;
    final path = job.storagePath;
    if (path == null) {
      return await _move(id, TransferStage.queued) != null;
    }
    switch (await remote.storedSize(path)) {
      case Failed(:final failure):
        return await _onFailure(id, failure, TransferStage.uploaded);
      case Success(:final value) when value == job.bytes:
        final next = await store.update(
          id,
          (j) => j.copyWith(
            stage: TransferStage.savingRow,
            error: () => null,
            attempts: 0,
          ),
        );
        if (next != null) _show(next);
        return next != null;
      // Back from being offline or a retry: it may never have been sent.
      case Success(value: null) when job.error == TransferError.network:
        return await _move(id, TransferStage.ready, error: () => null) != null;
      case Success():
        if (job.reuploaded) {
          await _fail(id, TransferError.sizeMismatch);
          return false;
        }
        if (await remote.deleteObject(path) case Failed(:final failure)) {
          return await _onFailure(id, failure, TransferStage.uploaded);
        }
        final next = await store.update(
          id,
          (j) => j.copyWith(stage: TransferStage.ready, reuploaded: true),
        );
        if (next != null) _show(next);
        return next != null;
    }
  }

  // ---------- the row, then tidying ----------

  Future<bool> _saveRow(TransferJob job) async {
    final id = job.storyId;
    await _quietly(drainOutbox);
    final latest = await store.get(id);
    if (latest == null) return false;
    final result = await remote.saveStory(latest.story);
    if (await store.get(id) == null) {
      // Cancelled while the row was on its way: take it back.
      if (result is Success<Story>) await _queueDelete(latest.story);
      return false;
    }
    switch (result) {
      case Success(:final value):
        // Edited meanwhile: go round again and save the new version.
        await store.finish(id, sent: latest.story, saved: value);
        return true;
      case Failed(:final failure):
        return await _onFailure(id, failure, TransferStage.savingRow);
    }
  }

  Future<bool> _cleanUp(TransferJob job) async {
    final id = job.storyId;
    await _quietly(() => drafts.delete(job.draftId));
    await _quietly(() => cache.deleteFiles(id, keep: job.filePath));
    await store.delete(id);
    states.value = {
      ...states.value,
      id: const TransferState(TransferStage.done),
    };
    _timers.remove(id)?.cancel();
    if (!_disposed) _timers[id] = Timer(sentLinger, () => _hide(id));
    store.store.announce({RowKind.story});
    report?.call('story_sent', {
      'ms_bucket': _msBucket(_now - job.createdAt),
      'bytes_bucket': _bytesBucket(job.bytes ?? 0),
      'compressed': job.compressed,
    });
    await _quietly(drainOutbox);
    return false;
  }

  static String _msBucket(int ms) {
    if (ms < 10000) return '<10s';
    if (ms < 60000) return '10-60s';
    if (ms < 600000) return '1-10m';
    return '10m+';
  }

  static String _bytesBucket(int bytes) {
    final mb = bytes / (1024 * 1024);
    if (mb < 1) return '<1MB';
    if (mb < 5) return '1-5MB';
    if (mb < 20) return '5-20MB';
    return '20MB+';
  }

  void _show(TransferJob job) {
    if (_disposed) return;
    final old = states.value[job.storyId];
    final next = TransferState(
      job.stage,
      progress: old?.stage == job.stage ? old?.progress : null,
      error: job.error,
    );
    if (old != next) states.value = {...states.value, job.storyId: next};
  }

  void _hide(String storyId) {
    if (_disposed || !states.value.containsKey(storyId)) return;
    states.value = {...states.value}..remove(storyId);
  }

  Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error, stackTrace) {
      unawaited(Monitoring.captureException(error, stackTrace));
    }
  }
}
