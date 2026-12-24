import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/core/auth/auth.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/presentation/story_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/sync_fakes.dart';

void main() {
  late LocalStore store;
  late FakeSyncRemote remote;
  late ProviderContainer container;
  const filter = StoryFilter();

  setUp(() {
    store = memoryStore();
    remote = FakeSyncRemote()..put(RowKind.story, storyRow('s1'));
    container = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        syncRemoteProvider.overrideWithValue(remote),
        currentUserIdProvider.overrideWithValue('u1'),
      ],
    );
  });

  tearDown(() async {
    await pumpEventQueue(); // let the engine finish opening
    container.dispose();
    await store.close();
  });

  Future<List<Story>> feed() {
    // Unlistened providers are paused and would never finish.
    container.listen(storyFeedProvider(filter), (_, _) {});
    return container.read(storyFeedProvider(filter).future);
  }

  test('without a store the app reads from the network', () {
    final plain = ProviderContainer(
      overrides: [localStoreProvider.overrideWithValue(null)],
    );
    addTearDown(plain.dispose);

    expect(plain.read(syncEngineProvider), isNull);
    expect(
      plain.read(storyRepositoryProvider),
      same(plain.read(remoteStoryRepositoryProvider)),
    );
  });

  test('a sync that brings a change updates the feed by itself', () async {
    final states = <AsyncValue<List<Story>>>[];
    container.listen(storyFeedProvider(filter), (_, next) => states.add(next));
    await container.read(storyFeedProvider(filter).future);
    states.clear();
    remote.put(RowKind.story, storyRow('s2', title: 'Two'));

    await container.read(syncEngineProvider)!.sync();
    await pumpEventQueue();

    expect(container.read(storyFeedProvider(filter)).value, hasLength(2));
    expect(states, isNotEmpty);
    expect(states.every((s) => s.value != null), isTrue);
  });

  test('ids with an unsent change are listed as waiting', () async {
    container.listen(waitingToSendProvider, (_, _) {});
    final story = (await feed()).single;
    remote.pushError = (_) => const NetworkFailure();
    final repo = container.read(storyRepositoryProvider);

    await repo.updateStory(story.copyWith(title: 'Mine'));
    await pumpEventQueue();

    expect(await container.read(waitingToSendProvider.future), {'s1'});
  });

  test('sign-out sends what waits, then erases the phone (AC-6)', () async {
    container.listen(syncEngineProvider, (_, _) {});
    final story = (await feed()).single;
    remote.pushError = (_) => const NetworkFailure();
    await container
        .read(storyRepositoryProvider)
        .updateStory(story.copyWith(title: 'Mine'));
    await pumpEventQueue();
    remote.pushError = null;

    await Auth.beforeSignOut!();

    expect(remote.pushed.single.payload['title'], 'Mine');
    expect(await store.rows(RowKind.story), isEmpty);
    expect(await store.rows(RowKind.space), isEmpty);
    expect(await store.pendingOps(), isEmpty);
    expect(await store.hasPulled(), isFalse);
  });

  test('disposing the engine takes the sign-out hook away', () {
    container.read(syncEngineProvider);
    expect(Auth.beforeSignOut, isNotNull);

    container.dispose();

    expect(Auth.beforeSignOut, isNull);
  });
}
