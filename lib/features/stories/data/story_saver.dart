import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/recording/data/audio_format.dart';
import 'package:family_stories/features/recording/data/draft_store.dart';
import 'package:family_stories/features/recording/data/segment_joiner.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';

/// What the save form collected. Text is stored as typed (ends trimmed).
class StorySaveRequest {
  const StorySaveRequest({
    required this.title,
    required this.visibility,
    this.description = '',
    this.dateLabel = '',
    this.year,
    this.topic,
    this.narratorIds = const [],
    this.peopleIds = const [],
    this.recipientUserIds = const [],
    this.photoIds = const [],
    this.waveform,
  });

  final String title;
  final String description;
  final String dateLabel;
  final int? year;
  final String? topic;
  final StoryVisibility visibility;
  final List<String> narratorIds;
  final List<String> peopleIds;
  final List<String> recipientUserIds;
  final List<String> photoIds;

  /// 64 values, 0..100, or null (no waveform known).
  final List<int>? waveform;
}

enum SavePhase { preparing, uploading, creating }

/// What [StorySaver.prepare] did ahead of the Save tap: the take is joined,
/// hashed and uploaded (or was already there). No story row exists yet.
class PreparedUpload {
  const PreparedUpload({
    required this.draftId,
    required this.spaceId,
    required this.storyId,
    required this.storagePath,
    required this.bytes,
    required this.digest,
    required this.joinedPath,
  });

  final String draftId;
  final String spaceId;
  final String storyId;
  final String storagePath;
  final int bytes;
  final String digest;

  /// The file that was uploaded: the joined take, or the source file of an
  /// upload or a single non-WAV recording.
  final String joinedPath;
}

/// Turns a finished take into a story: join the segments, upload the audio,
/// create the story with its people, photos and recipients. On any failure
/// the draft stays on the phone and an uploaded orphan is removed; the draft
/// is deleted only after the story exists (spec 04, AC-6).
class StorySaver {
  StorySaver({
    required this.stories,
    required this.family,
    required this.drafts,
    required this.userId,
    this.joinTake = _joinTake,
    String Function()? newId,
    this.attemptTimeout = const Duration(minutes: 4),
  }) : _fixedId = newId;

  final StoryRepository stories;
  final FamilyRepository family;
  final DraftStore drafts;
  final String? userId;
  final Future<String> Function(StoryDraft draft) joinTake;
  final String Function()? _fixedId;

  /// How long one save waits before it reports "still uploading". The write
  /// itself is not cancelled by this: a later save of the same draft joins
  /// the attempt that is still running instead of starting a second one.
  final Duration attemptTimeout;

  final _inFlight = <String, _Attempt>{};

  /// One early upload per draft (see [prepare]).
  final _prepares = <String, _Prep>{};

  /// Saves the take. One attempt per draft runs at a time: a second call
  /// (a double tap) joins the running attempt. After [attemptTimeout] this
  /// returns [TimeoutFailure] and the attempt keeps running (a timeout does
  /// not cancel a write). The next call first asks the backend whether the
  /// story already exists (the attempt may have landed remotely while its
  /// future never resolves) and returns it if so. If not, and the old attempt
  /// is still hung, a new attempt starts: every step is idempotent for the
  /// same owner and audio (id from owner + draft + audio digest, existing
  /// story reused, an existing object reused only if its size matches), so
  /// the two cannot create two stories.
  Future<Result<Story>> save(
    StoryDraft draft,
    StorySaveRequest request, {
    void Function(SavePhase phase)? onPhase,
  }) async {
    var attempt = _inFlight[draft.id];
    var replaced = false;
    if (attempt != null && attempt.timedOut) {
      // The hung attempt may have landed remotely; the replacement checks
      // for the story and reconciles it with this request before anything
      // else (so a changed story is never taken for ours).
      attempt.superseded = true; // the hung one may still finish later
      attempt = null;
      replaced = true;
    }
    if (attempt == null) {
      final fresh = _Attempt()..supersededOther = replaced;
      attempt = fresh;
      _inFlight[draft.id] = fresh;
      fresh.result = _save(draft, request, onPhase, fresh);
      unawaited(
        fresh.result
            .whenComplete(() {
              if (identical(_inFlight[draft.id], fresh)) {
                _inFlight.remove(draft.id);
              }
            })
            .then((_) {}, onError: (_) {}), // the caller sees it
      );
    }
    final current = attempt;
    final result = await current.result.timeout(
      attemptTimeout,
      onTimeout: () {
        current.timedOut = true;
        return const Failed(TimeoutFailure());
      },
    );
    return result;
  }

  /// Does the part of a save that does not depend on the form, so the upload
  /// runs while the user types: space, join, size check, digest, the stable
  /// story id and path, then the upload (skipped when an object of the same
  /// size is already there). It never creates the story row; only [save]
  /// does. Calls for the same take share one run (in flight or finished); a
  /// changed take starts a new one and the old object is removed when no
  /// story uses it. A failure is returned, never thrown: [save] then runs
  /// the full flow as before.
  Future<Result<PreparedUpload>> prepare(StoryDraft draft) {
    final signature = _signature(draft);
    final existing = _prepares[draft.id];
    if (existing != null && existing.signature == signature) {
      return existing.future;
    }
    final prep = _Prep(signature);
    prep.future = _prepareNow(draft).then((r) {
      prep.done = true;
      if (r is Success<PreparedUpload>) {
        prep.value = r.value;
      } else if (identical(_prepares[draft.id], prep)) {
        _prepares.remove(draft.id); // nothing to reuse; save runs the flow
      }
      return r;
    });
    _prepares[draft.id] = prep;
    if (existing != null) unawaited(_dropReplaced(existing, prep));
    return prep.future;
  }

  /// Forget the early upload of [draftId] (the take was deleted or replaced)
  /// and remove its object unless a story row uses it. Best effort: errors
  /// are ignored, the draft's own files are not touched. After an app restart
  /// the memory of an early upload is gone, so an object left by an earlier
  /// run stays until its draft is saved.
  Future<void> discardPrepared(String draftId) async {
    final prep = _prepares.remove(draftId);
    if (prep == null) return;
    await _removeObjectIfUnused(prep);
  }

  Future<void> _dropReplaced(_Prep old, _Prep replacement) async {
    final next = await replacement.future;
    await _removeObjectIfUnused(
      old,
      keepPath: next is Success<PreparedUpload> ? next.value.storagePath : null,
    );
  }

  Future<void> _removeObjectIfUnused(_Prep prep, {String? keepPath}) async {
    try {
      final r = await prep.future;
      if (r is! Success<PreparedUpload>) return;
      final up = r.value;
      if (up.storagePath == keepPath) return;
      final row = await stories.getStory(up.storyId);
      // Only a definite "no row" allows the delete; unknown keeps the object.
      if (row case Success<Story?>(value: null)) {
        await stories.deleteAudio(up.storagePath);
      }
    } on Object catch (e, st) {
      unawaited(Monitoring.captureException(e, st));
    }
  }

  static String _signature(StoryDraft draft) => [
    for (final s in draft.segments) '${s.path}:${s.durationMs}:${s.closed}',
    draft.sourceFileName ?? '',
  ].join('|');

  /// Never throws: every error becomes a [Failed].
  Future<Result<PreparedUpload>> _prepareNow(StoryDraft draft) async {
    String? joined;
    try {
      final uid = userId;
      if (uid == null) return const Failed(UnauthorizedFailure());
      final FamilySpace? space;
      switch (await family.getMySpace()) {
        case Success(:final value):
          space = value;
        case Failed(:final failure):
          return Failed(failure);
      }
      if (space == null) return const Failed(NotFoundFailure());
      try {
        joined = await joinTake(draft);
      } on Exception catch (e) {
        return Failed(AppFailure.from(e));
      }
      final file = File(joined);
      final bytes = await file.length();
      if (bytes > AudioFormat.maxBytes) {
        return const Failed(AudioFileFailure(AudioFileFailureReason.tooLarge));
      }
      final digest = (await sha256.bind(file.openRead()).first).toString();
      final storyId = _fixedId?.call() ?? stableStoryId(uid, draft.id, digest);
      final ext = AudioFormat.ofTake(joined).extension;
      final storagePath = '${space.id}/$uid/$storyId/a.$ext';
      if (!await _isStored(storagePath, bytes)) {
        if (await stories.uploadAudio(joined, storagePath) case Failed(
          :final failure,
        )) {
          // A duplicate of an earlier upload is fine when it is verifiably
          // this audio; anything else is a real failure.
          if (!await _isStored(storagePath, bytes)) {
            await _dropJoined(draft, joined);
            return Failed(failure);
          }
        }
      }
      return Success(
        PreparedUpload(
          draftId: draft.id,
          spaceId: space.id,
          storyId: storyId,
          storagePath: storagePath,
          bytes: bytes,
          digest: digest,
          joinedPath: joined,
        ),
      );
    } on Object catch (e, st) {
      unawaited(Monitoring.captureException(e, st));
      final j = joined;
      if (j != null) await _dropJoined(draft, j);
      return Failed(AppFailure.from(e));
    }
  }

  Future<bool> _isStored(String storagePath, int bytes) async {
    final stored = await stories.audioSize(storagePath);
    return stored is Success<int?> && stored.value == bytes;
  }

  /// The finished early upload that matches [draft], or null.
  _Prep? _preparedFor(StoryDraft draft) {
    final prep = _prepares[draft.id];
    return prep != null && prep.signature == _signature(draft) ? prep : null;
  }

  /// True while an attempt for [draftId] is still running (after a timeout
  /// the user may be told it is still going).
  bool isSaving(String draftId) => _inFlight.containsKey(draftId);

  /// The operation identity: the same owner, draft and audio CONTENT always
  /// give the same story id and path, also after an app restart (nothing to
  /// persist), and any change to the audio gives a different one, so an old
  /// upload can never be bound to a new recording.
  static String stableStoryId(
    String ownerId,
    String draftId,
    String audioSha256,
  ) {
    final d = sha256.convert(utf8.encode('$ownerId:$draftId:$audioSha256'));
    final b = d.bytes.sublist(0, 16);
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// Identity: this user's own save of this exact recording. `audioPath`
  /// carries the content-derived story id, so a match means the row came from
  /// this draft and audio. A mismatch is a real collision.
  static bool _isOurRecording(Story stored, Story wanted, String uid) =>
      stored.createdBy == uid &&
      stored.spaceId == wanted.spaceId &&
      stored.audioPath == wanted.audioPath &&
      stored.durationSeconds == wanted.durationSeconds;

  static bool _sameDetails(Story stored, Story wanted) =>
      stored.visibility == wanted.visibility &&
      stored.title == wanted.title &&
      stored.description == wanted.description &&
      stored.topic == wanted.topic &&
      stored.approxDateLabel == wanted.approxDateLabel &&
      stored.approxYear == wanted.approxYear;

  static bool _subset(Iterable<String> a, Iterable<String> b) =>
      b.toSet().containsAll(a);

  /// How an existing row relates to this request:
  /// - `conflict`: not this user's save of this recording (never expected).
  /// - `same`: identity, details and joins all match.
  /// - `completeJoins`: details match, only joins are missing remotely.
  /// - `update`: it is the user's own save, but details differ or the row has
  ///   joins the request lacks; the latest details win.
  static _Reconcile _reconcile(Story stored, Story wanted, String uid) {
    if (!_isOurRecording(stored, wanted, uid)) return _Reconcile.conflict;
    if (!_sameDetails(stored, wanted)) return _Reconcile.update;
    final pairs = <(List<String>, List<String>)>[
      (stored.narratorIds, wanted.narratorIds),
      (stored.peopleIds, wanted.peopleIds),
      (stored.photoIds, wanted.photoIds),
      if (wanted.visibility == StoryVisibility.selected)
        (stored.recipientUserIds, wanted.recipientUserIds),
    ];
    var missing = false;
    for (final (have, want) in pairs) {
      // Something remote the request does not contain: the user is re-saving
      // their own draft, so the request wins and the row is updated.
      if (!_subset(have, want)) return _Reconcile.update;
      if (!_subset(want, have)) missing = true;
    }
    return missing ? _Reconcile.completeJoins : _Reconcile.same;
  }

  /// Applies the request's details to the user's own existing row. On success
  /// the draft is released; on failure it stays.
  Future<Result<Story>> _applyUpdate(
    Story story,
    StoryDraft draft,
    _Attempt attempt,
  ) async {
    final done = await stories.updateStory(story);
    if (done is Failed<Story>) return done;
    await _release(draft, attempt);
    return done;
  }

  /// Deletes the draft once the story exists. A failure here (disk) must not
  /// turn a saved story into a failed save: it is reported and ignored.
  Future<void> _release(StoryDraft draft, _Attempt attempt) async {
    if (attempt.superseded) return;
    _prepares.remove(draft.id);
    try {
      await drafts.delete(draft.id);
    } on Object catch (e, st) {
      unawaited(Monitoring.captureException(e, st));
    }
  }

  /// Removes the joined file after a failed attempt, only when the joiner
  /// created it: never a segment or an imported file.
  Future<void> _dropJoined(StoryDraft draft, String joined) async {
    if (draft.isUpload || draft.segments.any((s) => s.path == joined)) return;
    await _deleteFile(joined);
  }

  Future<void> _deleteFile(String joined) async {
    try {
      final f = File(joined);
      if (f.existsSync()) await f.delete();
    } on Object catch (e, st) {
      unawaited(Monitoring.captureException(e, st));
    }
  }

  /// A failure after which the write may still land (late completion).
  static bool _uncertain(AppFailure f) =>
      f is TimeoutFailure || f is NetworkFailure || f is UnknownFailure;

  Future<Result<Story>> _save(
    StoryDraft draft,
    StorySaveRequest request,
    void Function(SavePhase phase)? onPhase,
    _Attempt attempt,
  ) async {
    var ok = false;
    try {
      final r = await _run(draft, request, onPhase, attempt);
      ok = r is Success<Story>;
      return r;
    } finally {
      // A failed attempt leaves no joined copy behind (disk); the draft's
      // own segments stay. A replaced attempt leaves it to its successor.
      final joined = attempt.joined;
      if (!ok && joined != null && !attempt.superseded) {
        await _dropJoined(draft, joined);
      }
    }
  }

  Future<Result<Story>> _run(
    StoryDraft draft,
    StorySaveRequest request,
    void Function(SavePhase phase)? onPhase,
    _Attempt attempt,
  ) async {
    void phase(SavePhase p) {
      if (!attempt.superseded) onPhase?.call(p);
    }

    final uid = userId;
    if (uid == null) return const Failed(UnauthorizedFailure());
    phase(SavePhase.preparing);
    // An early upload (prepare) of exactly this take is reused; if it is
    // still running, wait for it instead of starting a second upload. A
    // failed one is forgotten and the full flow runs, with today's messages.
    PreparedUpload? prepared;
    final prep = _preparedFor(draft);
    if (prep != null) {
      if (!prep.done) phase(SavePhase.uploading);
      final r = await prep.future;
      if (r is Success<PreparedUpload>) prepared = r.value;
    }

    final String spaceId;
    final String joined;
    final String storyId;
    final String storagePath;
    final int bytes;
    if (prepared != null) {
      spaceId = prepared.spaceId;
      joined = prepared.joinedPath;
      storyId = prepared.storyId;
      storagePath = prepared.storagePath;
      bytes = prepared.bytes;
      attempt.storyId = storyId;
    } else {
      final FamilySpace? space;
      switch (await family.getMySpace()) {
        case Success(:final value):
          space = value;
        case Failed(:final failure):
          return Failed(failure);
      }
      if (space == null) return const Failed(NotFoundFailure());
      spaceId = space.id;

      try {
        joined = await joinTake(draft);
      } on Exception catch (e) {
        return Failed(AppFailure.from(e));
      }
      attempt.joined = joined;
      final String digest;
      try {
        final file = File(joined);
        bytes = await file.length();
        // The bucket refuses more: say so now, before hashing or uploading.
        if (bytes > AudioFormat.maxBytes) {
          return const Failed(
            AudioFileFailure(AudioFileFailureReason.tooLarge),
          );
        }
        digest = (await sha256.bind(file.openRead()).first).toString();
      } on Exception catch (e) {
        return Failed(AppFailure.from(e));
      }
      storyId = _fixedId?.call() ?? stableStoryId(uid, draft.id, digest);
      attempt.storyId = storyId;

      // Recorded takes are WAV or M4A; uploads keep their own format.
      final ext = AudioFormat.ofTake(joined).extension;
      // Namespaced by uploader: the storage insert policy rejects any write
      // outside your own prefix.
      storagePath = '$spaceId/$uid/$storyId/a.$ext';
    }

    final story = Story(
      id: storyId,
      spaceId: spaceId,
      title: request.title.trim(),
      description: request.description.trim().isEmpty
          ? null
          : request.description.trim(),
      topic: request.topic ?? draft.topic,
      approxDateLabel: request.dateLabel.trim().isEmpty
          ? null
          : request.dateLabel.trim(),
      approxYear: request.year,
      visibility: request.visibility,
      audioPath: storagePath,
      durationSeconds: draft.durationSeconds,
      createdBy: '',
      createdAt: DateTime.now(),
      narratorIds: request.narratorIds,
      peopleIds: request.peopleIds,
      recipientUserIds: request.visibility == StoryVisibility.selected
          ? request.recipientUserIds
          : const [],
      photoIds: request.photoIds,
      waveform: request.waveform,
    );
    // An earlier attempt (before a restart, or one that timed out and then
    // finished) may already have created this story: use it, change nothing.
    final already = await stories.getStory(storyId);
    if (already case Success<Story?>(:final value?)) {
      // The row can exist already: an earlier attempt of this same save may
      // have landed (possibly without its joins). An exact match is reported
      // as saved; missing joins are added; if the user's own row differs
      // (they edited the details before retrying) it is updated with the
      // latest details. Only a row that is not this user's save of this
      // recording is a conflict, and the draft stays.
      switch (_reconcile(value, story, uid)) {
        case _Reconcile.same:
          await _release(draft, attempt);
          return Success(value);
        case _Reconcile.completeJoins:
          phase(SavePhase.creating);
          final done = await stories.createStory(story);
          if (done is Failed<Story>) return done;
          await _release(draft, attempt);
          return done;
        case _Reconcile.update:
          phase(SavePhase.creating);
          return await _applyUpdate(story, draft, attempt);
        case _Reconcile.conflict:
          return const Failed(ConflictFailure());
      }
    }

    if (prepared == null) {
      phase(SavePhase.uploading);
      switch (await stories.uploadAudio(joined, storagePath)) {
        case Failed(:final failure):
          // The failure may be a duplicate (an earlier attempt stored it) or
          // a real error. Reuse an existing object only when it is verifiably
          // this audio: same content-derived path, same size. Otherwise fail
          // and bind nothing.
          final stored = await stories.audioSize(storagePath);
          final same = stored is Success<int?> && stored.value == bytes;
          if (!same) return Failed(failure);
        case Success():
          break;
      }
    }

    phase(SavePhase.creating);
    final created = await stories.createStory(story);
    if (created is Failed<Story>) {
      // The row may exist even though the call failed (a late write, or a
      // duplicate id from an earlier attempt): look before concluding.
      final existing = await stories.getStory(storyId);
      if (existing case Success<Story?>(:final value?)) {
        switch (_reconcile(value, story, uid)) {
          case _Reconcile.same:
            await _release(draft, attempt);
            return Success(value);
          case _Reconcile.completeJoins:
            // The row landed late but lacks joins: report the failure so the
            // retry completes them; the draft and the upload stay.
            return created;
          case _Reconcile.update:
            // The row landed late with other details: the user's latest win.
            return await _applyUpdate(story, draft, attempt);
          case _Reconcile.conflict:
            return const Failed(ConflictFailure());
        }
      }
      // Remove the upload only when the failure is a definite rejection and
      // the story does not exist. After an uncertain failure the audio stays
      // so a retry reuses it and a late-created story keeps its audio.
      // Never while this attempt was replaced or replaced another: a second
      // attempt may be using the same object.
      // An unauthorized answer is ambiguous (a lapsed session looks the same
      // as a policy refusal), so the upload stays for the retry.
      if (!_uncertain(created.failure) &&
          created.failure is! UnauthorizedFailure &&
          existing is Success<Story?> &&
          !attempt.superseded &&
          !attempt.supersededOther) {
        await stories.deleteAudio(storagePath);
        _prepares.remove(draft.id); // the object is gone: upload again
      }
      return created;
    }
    await _release(draft, attempt);
    return created;
  }
}

Future<String> _joinTake(StoryDraft draft) {
  final first = draft.segments.isEmpty ? '' : draft.segments.first.path;
  // An uploaded file is sent as the user picked it: a WAV from another app
  // may carry chunks the segment joiner isn't meant to rewrite.
  if (draft.isUpload) return Future.value(first);
  if (draft.segments.length == 1 && !first.endsWith('.wav')) {
    return Future.value(first);
  }
  return SegmentJoiner.join(
    draft.segments,
    '${File(first).parent.path}/story.wav',
  );
}

enum _Reconcile { same, completeJoins, update, conflict }

class _Prep {
  _Prep(this.signature);

  /// Identifies the take this early upload is for.
  final String signature;
  late Future<Result<PreparedUpload>> future;
  bool done = false;
  PreparedUpload? value;
}

class _Attempt {
  late Future<Result<Story>> result;
  String? storyId;

  /// The file that was uploaded or is to be: may be a source file.
  String? joined;
  bool timedOut = false;

  /// A newer attempt replaced this one: it must not touch the draft, the
  /// shared audio or the UI.
  bool superseded = false;

  /// This attempt replaced a hung one that may still be writing.
  bool supersededOther = false;
}
