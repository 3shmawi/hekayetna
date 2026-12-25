import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/transcripts/data/demo_transcript_repository.dart';
import 'package:family_stories/features/transcripts/data/models.dart';
import 'package:family_stories/features/transcripts/data/transcript_repository.dart';
import 'package:family_stories/features/transcripts/presentation/transcript_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../helpers/fake_postgrest.dart';
import '../../../helpers/sync_fakes.dart';

class _MockClient extends Mock implements SupabaseClient {}

class _Remote extends DemoTranscriptRepository {
  Result<StoryWords?> answer = const Success(null);

  @override
  Future<Result<StoryWords?>> words(String storyId) async => answer;
}

const _ready = StoryWords(
  status: TranscriptStatus.ready,
  segments: [TranscriptSegment(startMs: 0, endMs: 5, text: 'شبرا')],
);

void main() {
  test('server data is checked line by line', () {
    final words = StoryWords.fromJson(const {
      'status': 'ready',
      'segments': [
        {'startMs': 0, 'endMs': 1, 'text': 'ok'},
        {'startMs': '0', 'endMs': 1, 'text': 'x'},
        {'startMs': -1, 'endMs': 1, 'text': 'x'},
        {'startMs': 1, 'endMs': 2, 'text': '   '},
        {'text': 'x'},
        null,
        'x',
      ],
      'family_enabled': 'yes',
    });

    expect(words.segments.single.text, 'ok');
    expect(words.familyEnabled, isFalse);
    expect(StoryWords.fromJson(const {'status': 'odd'}).status, isNull);
    expect(StoryWords.fromJson(const {'segments': 5}).segments, isEmpty);
  });

  test('the current line is the last one that has started', () {
    const lines = [
      TranscriptSegment(startMs: 1000, endMs: 2000, text: 'a'),
      TranscriptSegment(startMs: 2000, endMs: 3000, text: 'b'),
    ];
    int at(int ms) => currentLine(lines, Duration(milliseconds: ms));

    expect([at(0), at(1000), at(1999), at(2000), at(99999)], [-1, 0, 0, 1, 1]);
    expect(currentLine(const [], Duration.zero), -1);
  });

  group('the copy on the phone', () {
    late LocalStore store;
    late _Remote remote;
    late CachedTranscriptRepository repo;

    setUp(() async {
      store = memoryStore();
      await store.bindUser('u1');
      await store.putSaved(RowKind.story, 's1', 'sp', storyRow('s1'));
      remote = _Remote();
      repo = CachedTranscriptRepository(remote: remote, store: store);
    });
    tearDown(() => store.close());

    Future<void> open() async {
      remote.answer = const Success(_ready);
      await repo.words('s1');
    }

    Future<StoryWords?> offline() async {
      remote.answer = const Failed(NetworkFailure());
      final result = await repo.words('s1');
      return result is Success<StoryWords?> ? result.value : null;
    }

    test('reads offline after it was opened once', () async {
      expect(await offline(), isNull);
      await open();

      expect((await offline())!.segments.single.text, 'شبرا');
    });

    test('goes when the server has no words any more', () async {
      await open();
      remote.answer = const Success(StoryWords());
      await repo.words('s1');

      expect(await offline(), isNull);
    });

    test('is not used when the server refuses', () async {
      await open();
      remote.answer = const Failed(UnauthorizedFailure());

      expect(await repo.words('s1'), isA<Failed<StoryWords?>>());
    });

    test('goes with opting out, sign-out and losing the family', () async {
      await open();
      await repo.setOptOut('s1', optOut: true);
      expect(await offline(), isNull);

      await open();
      await store.wipe();
      expect(await store.words('s1'), isNull);

      await store.bindUser('u1');
      await store.putSaved(RowKind.story, 's1', 'sp', storyRow('s1'));
      await open();
      await store.applyNoSpace();
      expect(await store.words('s1'), isNull);
    });

    test('goes when a sync changes or removes the story', () async {
      Future<void> pull({bool gone = false}) => store.applyPull(
        space: spaceRow(),
        startedAt: DateTime.now().add(const Duration(minutes: 1)),
        fetched: {
          RowKind.story: [
            if (!gone) PulledRow(id: 's1', stamp: 'v2', body: storyRow('s1')),
          ],
        },
        gone: {
          RowKind.story: {if (gone) 's1'},
        },
      );

      await open();
      await pull();
      expect(await store.words('s1'), isNull);

      await open();
      await pull(gone: true);
      expect(await store.words('s1'), isNull);
    });

    test('is never written for a story the phone does not have', () async {
      remote.answer = const Success(_ready);
      await repo.words('other');

      expect(await store.words('other'), isNull);
    });
  });

  group('server calls', () {
    late _MockClient client;
    late FakeWorld world;

    void rpc<T>(String name, Object? answer) {
      when(() => client.rpc<T>(name, params: any(named: 'params'))).thenAnswer((
        i,
      ) {
        final call = Call('rpc:$name', 'rpc', [i.namedArguments[#params]]);
        world.calls.add(call);
        world.responses['rpc:$name.rpc'] = answer;
        return FakeQuery<T>(call, world);
      });
    }

    setUp(() {
      client = _MockClient();
      world = FakeWorld();
      when(() => client.from(any())).thenAnswer(
        (i) => FakeTable(i.positionalArguments.first as String, world),
      );
    });

    test('search sends a cut, tidied query and reads the hits', () async {
      rpc<List<dynamic>>('search_transcripts', [
        {'story_id': 's1', 'start_ms': 4000, 'snippet': 'شبرا'},
      ]);

      final result = await SupabaseTranscriptRepository(
        client,
      ).search('  ${'a' * 500}  ', 'sp');

      expect((result as Success<List<WordsHit>>).value.single.startMs, 4000);
      final params = world.calls.single.args.single! as Map;
      expect((params['p_query'] as String).length, lessThanOrEqualTo(100));
      expect(params['p_space'], 'sp');
    });

    test("opting out someone else's story is a failure", () async {
      world.responses['stories.update'] = <Map<String, dynamic>>[];

      final result = await SupabaseTranscriptRepository(
        client,
      ).setOptOut('s1', optOut: true);

      expect(result, isA<Failed<void>>());
      expect(world.calls.single.chain, contains('eq(id,s1)'));
    });

    test('settings and words come from their functions', () async {
      rpc<Map<String, dynamic>?>('transcription_settings', {
        'available': true,
        'provider_name': 'X',
        'enabled': false,
        'is_owner': true,
      });
      rpc<Map<String, dynamic>?>('story_words', null);
      final repo = SupabaseTranscriptRepository(client);

      final settings = await repo.settings('sp');
      final words = await repo.words('s1');

      expect(
        (settings as Success<TranscriptionSettings?>).value!.providerName,
        'X',
      );
      expect((words as Success<StoryWords?>).value, isNull);
    });
  });

  test('the demo keeps its words to the sample story', () async {
    final repo = DemoTranscriptRepository();

    final hit = await repo.search('shubra', 'demo-space');
    expect((hit as Success<List<WordsHit>>).value.single.startMs, 0);
    await repo.setOptOut('s-om-ali', optOut: true);
    final after = await repo.search('shubra', 'demo-space');
    expect((after as Success<List<WordsHit>>).value, isEmpty);
  });
}
