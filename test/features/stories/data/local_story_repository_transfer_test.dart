import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/features/stories/data/local_story_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/sync_fakes.dart';
import '../../../helpers/transfer_fakes.dart';

class _Remote extends Mock implements StoryRepository {}

/// A story still being sent is changed in the send queue, not through the
/// outbox: the server doesn't have it yet (spec 13).
void main() {
  late TransferHarness h;
  late SyncEngine engine;
  late LocalStoryRepository repo;

  setUp(() async {
    h = TransferHarness();
    engine = SyncEngine(
      store: h.store,
      remote: FakeSyncRemote(),
      userId: 'u1',
      clock: h.clock.call,
    );
    repo = LocalStoryRepository(
      engine: engine,
      remote: _Remote(),
      queue: h.queue,
    );
    h.faults.hangAt = 'compress';
    await h.queue.send(await h.draft(), TransferHarness.details());
    await h.faults.reached.future;
  });

  tearDown(() async {
    await engine.dispose();
    await h.dispose();
  });

  Future<Story> local() async => (await h.local())!;

  test('an edit changes the job and queues nothing', () async {
    final result = await repo.updateStory(
      (await local()).copyWith(title: 'New'),
    );

    expect(result, isA<Success<Story>>());
    expect((await h.job())!.story.title, 'New');
    expect(await h.store.pendingOps(), isEmpty);
  });

  test('a delete cancels the send', () async {
    final result = await repo.deleteStory('story-1');

    expect(result, isA<Success<void>>());
    expect(await h.job(), isNull);
    expect(await h.local(), isNull);
    expect(await h.store.rows(RowKind.story), isEmpty);
  });
}
