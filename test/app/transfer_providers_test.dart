import 'dart:io';

import 'package:family_stories/app/app_providers.dart';
import 'package:family_stories/app/sync_providers.dart';
import 'package:family_stories/app/transfer_providers.dart';
import 'package:family_stories/core/di/dependencies.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/media/audio_cache.dart';
import 'package:family_stories/features/recording/data/memory_draft_store.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/sync_fakes.dart';
import '../helpers/transfer_fakes.dart';

class _Stories extends Mock implements StoryRepository {}

void main() {
  late Directory root;
  late LocalStore store;

  setUp(() {
    root = Directory.systemTemp.createTempSync('providers_');
    store = memoryStore();
  });

  tearDown(() async {
    await store.close();
    root.deleteSync(recursive: true);
  });

  ProviderContainer container({required LocalStore? local, bool? fastSend}) {
    final faults = Faults();
    final c = ProviderContainer(
      overrides: [
        localStoreProvider.overrideWithValue(local),
        syncRemoteProvider.overrideWithValue(FakeSyncRemote()),
        currentUserIdProvider.overrideWithValue('u1'),
        remoteStoryRepositoryProvider.overrideWithValue(_Stories()),
        draftStoreProvider.overrideWithValue(MemoryDraftStore()),
        transferRemoteProvider.overrideWithValue(FakeRemote(faults)),
        if (fastSend != null)
          transferSetupProvider.overrideWithValue(
            TransferSetup(
              cache: AudioCache(store: store, root: root),
              uploader: FakeUploader(faults, FakeRemote(faults)),
              fastSend: fastSend,
            ),
          ),
      ],
    );
    addTearDown(() async {
      await pumpEventQueue();
      c.dispose();
    });
    return c;
  }

  test('flag off and nothing left to send: the app is as before', () {
    final c = container(local: store);

    expect(c.read(fastSendProvider), isFalse);
    expect(c.read(transferQueueProvider), isNull);
    expect(c.read(audioCacheProvider), isNull);
    expect(c.read(transferStatesProvider), isEmpty);
  });

  test('without the local database the flag does nothing', () {
    final c = container(local: null, fastSend: true);

    expect(c.read(fastSendProvider), isFalse);
    expect(c.read(transferQueueProvider), isNull);
  });

  test('flag on: new stories go through the queue', () {
    final c = container(local: store, fastSend: true);

    expect(c.read(transferQueueProvider), isNotNull);
    expect(c.read(fastSendProvider), isTrue);
  });

  test('flag turned off with jobs left: they finish, the old way for new', () {
    final c = container(local: store, fastSend: false);

    expect(c.read(transferQueueProvider), isNotNull);
    expect(c.read(fastSendProvider), isFalse);
  });
}
