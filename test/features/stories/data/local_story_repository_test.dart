import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/features/stories/data/local_story_repository.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/sync_fakes.dart';

class _Remote extends Mock implements StoryRepository {}

void main() {
  late LocalStore store;
  late FakeSyncRemote server;
  late SyncEngine engine;
  late _Remote remote;
  late LocalStoryRepository repo;

  setUpAll(() => registerFallbackValue(Story.fromJson(storyRow('x'))));

  setUp(() {
    store = memoryStore();
    server = FakeSyncRemote()
      ..put(
        RowKind.story,
        storyRow(
          'old',
          createdAt: '2026-01-01T00:00:00Z',
          topic: 'food',
          year: 1960,
          narrators: ['fatma'],
          people: ['ali'],
        ),
      )
      ..put(RowKind.story, storyRow('new', title: 'No year'));
    engine = SyncEngine(store: store, remote: server, userId: 'u1');
    remote = _Remote();
    repo = LocalStoryRepository(engine: engine, remote: remote);
  });

  tearDown(() async {
    await pumpEventQueue(); // let the engine finish opening
    await engine.dispose();
    await store.close();
  });

  Future<List<String>> ids([StoryFilter? filter]) async => [
    for (final s in (await repo.listStories('sp', filter: filter).unwrap()))
      s.id,
  ];

  test('reads come from the phone, never the remote (AC-1)', () async {
    await ids();
    await repo.getStory('old').unwrap();

    verifyNever(() => remote.listStories(any(), filter: any(named: 'filter')));
    verifyNever(() => remote.getStory(any()));
  });

  test('stories come newest first', () async {
    expect(await ids(), ['new', 'old']);
  });

  test('filters follow the backend query', () async {
    expect(await ids(const StoryFilter(topic: 'food')), ['old']);
    expect(await ids(const StoryFilter(narratorId: 'fatma')), ['old']);
    expect(await ids(const StoryFilter(personId: 'ali')), ['old']);
    expect(await ids(const StoryFilter(yearFrom: 1950)), ['old']);
    expect(await ids(const StoryFilter(yearTo: 1970)), ['old']);
    expect(await ids(const StoryFilter(yearFrom: 1970)), isEmpty);
    expect(await ids(const StoryFilter(topic: 'none')), isEmpty);
  });

  test('a story that is not here yet is looked for with one sync', () async {
    await ids();
    server.put(RowKind.story, storyRow('shared', title: 'Just shared'));
    final pulls = server.pulls;

    final story = await repo.getStory('shared').unwrap();

    expect(story?.title, 'Just shared');
    expect(server.pulls, pulls + 1);
  });

  test('a story that does not exist is null', () async {
    expect(await repo.getStory('nope').unwrap(), isNull);
  });

  test('offline, an edit shows at once and waits in the outbox', () async {
    final story = (await repo.getStory('old').unwrap())!;
    server.pushError = (_) => const NetworkFailure();

    final saved = await repo.updateStory(story.copyWith(title: 'Mine'));

    expect(saved, isA<Success<Story>>());
    expect((await repo.getStory('old').unwrap())!.title, 'Mine');
    expect((await store.pendingOps()).single.type, OpType.storyUpdate);
  });

  test('editing a story that is not here fails', () async {
    await ids();

    final result = await repo.updateStory(Story.fromJson(storyRow('nope')));

    expect((result as Failed<Story>).failure, isA<NotFoundFailure>());
    expect(await store.pendingOps(), isEmpty);
  });

  test('a delete hides the story and remembers its audio', () async {
    await ids();
    server.pushError = (_) => const NetworkFailure();

    await repo.deleteStory('old').unwrap();

    expect(await ids(), ['new']);
    final op = (await store.pendingOps()).single;
    expect(op.type, OpType.storyDelete);
    expect(op.payload['audio_path'], 'sp/u1/old/a.m4a');
  });

  test('a saved new story is on the phone at once', () async {
    await ids();
    final story = Story.fromJson(storyRow('fresh', title: 'Fresh'));
    when(
      () => remote.createStory(any()),
    ).thenAnswer((_) async => Success(story));
    server.put(RowKind.story, story.toRow());

    await repo.createStory(story).unwrap();

    expect(await ids(), contains('fresh'));
  });

  test('the story saver asks the server whether a story exists', () async {
    final saving = SavingStoryRepository(engine: engine, remote: remote);
    final story = Story.fromJson(storyRow('old', title: 'Server'));
    when(() => remote.getStory('old')).thenAnswer((_) async => Success(story));

    final found = await saving.getStory('old').unwrap();

    expect(found?.title, 'Server');
    verify(() => remote.getStory('old')).called(1);
  });

  test('hostile text goes to the phone and back unchanged', () async {
    final story = (await repo.getStory('old').unwrap())!;
    server.pushError = (_) => const NetworkFailure();
    for (final text in [
      'a' * 10000,
      "'; drop table local_rows; --",
      '<script>alert(1)</script>',
      '\u202Eabc\u202C',
    ]) {
      await repo.updateStory(story.copyWith(title: text)).unwrap();

      expect((await repo.getStory('old').unwrap())!.title, text);
    }
  });

  test('a Story row round-trips', () {
    final story = Story.fromJson(
      storyRow('s', topic: 't', year: 1950, narrators: ['a'], people: ['b'])
        ..['waveform'] = [1, 2]
        ..['story_photos'] = [
          {'photo_id': 'ph'},
        ]
        ..['story_recipients'] = [
          {'grantee_user_id': 'u2'},
        ],
    );

    expect(Story.fromJson(story.toRow()).toRow(), story.toRow());
  });
}
