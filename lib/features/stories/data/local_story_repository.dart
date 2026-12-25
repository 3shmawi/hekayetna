import 'dart:async';

import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/transfer_queue.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';

/// Stories from the on-device database (spec 12). Reads never wait for the
/// network once the first sync is done; edits show at once and are sent by
/// the [SyncEngine]. Audio and new stories saved from the form still go to
/// [remote] directly; a story the [queue] is sending is changed there.
class LocalStoryRepository implements StoryRepository {
  LocalStoryRepository({
    required this.engine,
    required this.remote,
    this.queue,
  });

  final SyncEngine engine;
  final StoryRepository remote;
  final TransferQueue? queue;

  LocalStore get _store => engine.store;

  @override
  Future<Result<List<Story>>> listStories(
    String spaceId, {
    StoryFilter? filter,
  }) => _local(() async {
    final rows = await _store.rows(RowKind.story, spaceId: spaceId);
    final f = filter ?? const StoryFilter();
    return [
      for (final r in rows)
        if (Story.fromJson(r) case final s when f.matches(s)) s,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  });

  /// A story that isn't here yet may have been shared a moment ago (opened
  /// from a link): one sync decides.
  @override
  Future<Result<Story?>> getStory(String storyId) => _local(() async {
    var row = await _store.row(RowKind.story, storyId);
    if (row == null) {
      final failure = await engine.sync();
      row = await _store.row(RowKind.story, storyId);
      if (row == null && failure != null) throw failure;
    }
    return row == null ? null : Story.fromJson(row);
  });

  @override
  Future<Result<Story>> updateStory(Story story) => _local(() async {
    if (await queue?.edit(story) ?? false) return story;
    final current = await _store.row(RowKind.story, story.id);
    if (current == null) throw const NotFoundFailure();
    await _store.change(
      OutboxOp(
        type: OpType.storyUpdate,
        rowKind: RowKind.story,
        rowId: story.id,
        payload: story.toRow(),
      ),
      spaceId: story.spaceId,
      body: {...current, ...story.toRow()},
    );
    unawaited(engine.sync());
    return story;
  });

  /// Queues the delete; the audio file goes with it, after the row.
  @override
  Future<Result<void>> deleteStory(String storyId) => _local(() async {
    if (await queue?.cancel(storyId) ?? false) return;
    final current = await _store.row(RowKind.story, storyId);
    if (current == null) return;
    await _store.change(
      OutboxOp(
        type: OpType.storyDelete,
        rowKind: RowKind.story,
        rowId: storyId,
        payload: current,
      ),
      spaceId: current['space_id'] as String,
    );
    unawaited(engine.sync());
  });

  @override
  Future<Result<Story>> createStory(Story story) =>
      _saved(remote.createStory(story));

  @override
  Future<Result<String>> createAudioUrl(String audioPath) =>
      remote.createAudioUrl(audioPath);

  @override
  Future<Result<String>> uploadAudio(String localPath, String storagePath) =>
      remote.uploadAudio(localPath, storagePath);

  @override
  Future<Result<int?>> audioSize(String storagePath) =>
      remote.audioSize(storagePath);

  @override
  Future<Result<void>> deleteAudio(String storagePath) =>
      remote.deleteAudio(storagePath);

  Future<Result<Story>> _saved(Future<Result<Story>> saving) async {
    final result = await saving;
    if (result case Success(:final value)) {
      await _store.putSaved(
        RowKind.story,
        value.id,
        value.spaceId,
        value.toRow(),
      );
      unawaited(engine.sync());
    }
    return result;
  }

  Future<Result<T>> _local<T>(Future<T> Function() action) =>
      localGuard(engine, action);
}

/// [guard] for on-device work: waits for the first sync and never repeats
/// it, because the engine already does its own retries.
Future<Result<T>> localGuard<T>(
  SyncEngine engine,
  Future<T> Function() action,
) => guard(
  () async {
    await engine.loaded();
    return await action();
  },
  retries: 0,
  timeout: const Duration(minutes: 1),
);

/// What the story saver talks to: it asks the server, not the phone, whether
/// a story already exists, and what it saves shows up on the phone at once.
class SavingStoryRepository extends LocalStoryRepository {
  SavingStoryRepository({required super.engine, required super.remote});

  @override
  Future<Result<Story?>> getStory(String storyId) async {
    final result = await remote.getStory(storyId);
    if (result case Success(value: final story?)) {
      await _saved(Future.value(Success(story)));
    }
    return result;
  }
}
