import 'dart:io';

import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:family_stories/features/stories/data/supabase_story_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../helpers/fake_postgrest.dart';

class _MockClient extends Mock implements SupabaseClient {}

class _MockAuth extends Mock implements GoTrueClient {}

class _MockStorage extends Mock implements SupabaseStorageClient {}

class _MockFiles extends Mock implements StorageFileApi {}

Map<String, dynamic> _row({
  String id = 's1',
  String visibility = 'private',
  List<Map<String, String>> recipients = const [],
}) => {
  'id': id,
  'space_id': 'sp',
  'title': 'T',
  'visibility': visibility,
  'audio_path': 'sp/u1/$id/a.m4a',
  'duration_seconds': 9,
  'created_by': 'u1',
  'created_at': '2026-11-24T10:00:00Z',
  'story_narrators': [
    {'person_id': 'p1'},
  ],
  'story_people': <Map<String, String>>[],
  'story_photos': <Map<String, String>>[],
  'story_recipients': recipients,
};

Map<String, dynamic> _bare({String id = 's9', String visibility = 'private'}) =>
    _row(id: id, visibility: visibility)..['story_narrators'] = <Object>[];

Story _story({
  String id = 's1',
  StoryVisibility visibility = StoryVisibility.private,
  List<String> recipients = const [],
  List<int>? waveform,
}) => Story(
  id: id,
  spaceId: 'sp',
  title: 'T',
  visibility: visibility,
  audioPath: 'sp/u1/$id/a.m4a',
  durationSeconds: 9,
  createdBy: 'u1',
  createdAt: DateTime(2026),
  narratorIds: const ['p1'],
  recipientUserIds: recipients,
  waveform: waveform,
);

const _boom = PostgrestException(message: 'denied', code: '42501');

void main() {
  setUpAll(() {
    registerFallbackValue(const FileOptions());
    registerFallbackValue(File('x'));
  });

  late FakeWorld world;
  late StoryRepository repo;
  late _MockFiles files;

  setUp(() {
    world = FakeWorld();
    final client = _MockClient();
    final auth = _MockAuth();
    final storage = _MockStorage();
    files = _MockFiles();
    when(() => client.from(any())).thenAnswer(
      (i) => FakeTable(i.positionalArguments.first as String, world),
    );
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentUser).thenReturn(
      const User(
        id: 'u1',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01T00:00:00Z',
      ),
    );
    when(() => client.storage).thenReturn(storage);
    when(() => storage.from('story-audio')).thenReturn(files);
    repo = SupabaseStoryRepository(client);
  });

  group('listStories', () {
    test('asks for the space, newest first, and returns the rows', () async {
      world.responses['stories.select'] = [_row(id: 'a'), _row(id: 'b')];
      final r = await repo.listStories('sp');
      expect(r, isA<Success<List<Story>>>());
      expect((r as Success<List<Story>>).value.map((s) => s.id), ['a', 'b']);
      final call = world.on('stories', 'select').single;
      expect(call.chain.first, startsWith('eq(space_id,sp'));
      expect(call.chain.last, startsWith('order(created_at'));
    });

    test('topic and decade filters are sent to the server', () async {
      world.responses['stories.select'] = [_row()];
      await repo.listStories(
        'sp',
        filter: const StoryFilter(
          topic: 'funny_memories',
          yearFrom: 1950,
          yearTo: 1959,
        ),
      );
      final chain = world.on('stories', 'select').single.chain.join(' ');
      expect(chain, contains('eq(topic,funny_memories'));
      expect(chain, contains('gte(approx_year,1950'));
      expect(chain, contains('lte(approx_year,1959'));
    });

    test('narrator filter keeps only the stories of that narrator', () async {
      world.responses['stories.select'] = [_row(id: 'a')];
      final r = await repo.listStories(
        'sp',
        filter: const StoryFilter(narratorId: 'someone-else'),
      );
      expect((r as Success<List<Story>>).value, isEmpty);
    });

    test('a backend error becomes Failed', () async {
      world.responses['stories.select'] = _boom;
      expect(await repo.listStories('sp'), isA<Failed<List<Story>>>());
    });
  });

  group('getStory', () {
    test('returns the story', () async {
      world.responses['stories.select'] = [_row()];
      final r = await repo.getStory('s1');
      expect((r as Success<Story?>).value?.id, 's1');
      expect(
        world.on('stories', 'select').single.chain.first,
        startsWith('eq(id,s1'),
      );
    });

    test('no rows (or no access) is Success(null), not an error', () async {
      world.responses['stories.select'] = <Map<String, dynamic>>[];
      expect((await repo.getStory('s1') as Success<Story?>).value, isNull);
    });

    test('a backend error becomes Failed', () async {
      world.responses['stories.select'] = _boom;
      expect(await repo.getStory('s1'), isA<Failed<Story?>>());
    });
  });

  group('createStory', () {
    test('inserts the story, then its narrators, and reads it back', () async {
      world.responses['stories.insert'] = {'id': 's9'};
      world.responses['story_narrators.insert'] = null;
      world.responses['stories.select'] = [_bare()];
      final r = await repo.createStory(_story(id: '', waveform: [1, 2, 3]));
      expect(r, isA<Success<Story>>());
      final insert = world.on('stories', 'insert').single;
      final values = insert.args.single! as Map;
      final newId = values['id']! as String;
      expect(newId, matches(RegExp(r'^[0-9a-f-]{36}$')));
      // Inserted without `.select()`: the row is read back afterwards.
      expect(insert.chain.join(' '), isNot(contains('select')));
      expect(values['created_by'], 'u1');
      expect(values['visibility'], 'private');
      expect(values['waveform'], [1, 2, 3]);
      final narrators =
          world.on('story_narrators', 'insert').single.args.single! as List;
      expect(narrators.single, {
        'story_id': newId,
        'person_id': 'p1',
        'position': 0,
      });
    });

    test('a backend without the waveform column still saves the story, once, '
        'without the waveform', () async {
      world.sequences['stories.insert'] = [
        const PostgrestException(
          message:
              "Could not find the 'waveform' column of 'stories' in the "
              'schema cache',
          code: 'PGRST204',
        ),
        {'id': 's9'},
      ];
      world.responses['story_narrators.insert'] = null;
      world.responses['stories.select'] = [_bare()];
      final r = await repo.createStory(_story(id: '', waveform: [1, 2, 3]));
      expect((r as Success<Story>).value.id, 's9');
      final inserts = world.on('stories', 'insert');
      expect(inserts, hasLength(2));
      expect((inserts[0].args.single! as Map)['waveform'], [1, 2, 3]);
      expect((inserts[1].args.single! as Map).containsKey('waveform'), isFalse);
      // The joins are written once, for the one story that exists.
      expect(world.on('story_narrators', 'insert'), hasLength(1));
    });

    test('other insert errors are not retried and are reported', () async {
      world.responses['stories.insert'] = const PostgrestException(
        message: 'new row violates row-level security policy',
        code: '42501',
      );
      final r = await repo.createStory(_story(id: '', waveform: [1, 2, 3]));
      expect(r, isA<Failed<Story>>());
      expect(world.on('stories', 'insert'), hasLength(1));
      expect(world.on('story_narrators', 'insert'), isEmpty);
    });

    test('a permission error that mentions waveform is not retried', () async {
      world.responses['stories.insert'] = const PostgrestException(
        message: 'permission denied for column waveform',
        code: '42501',
      );
      final r = await repo.createStory(_story(id: '', waveform: [1, 2, 3]));
      expect(r, isA<Failed<Story>>());
      expect(world.on('stories', 'insert'), hasLength(1));
    });

    test(
      'Postgres undefined_column (42703) for waveform is also retried once',
      () async {
        world.sequences['stories.insert'] = [
          const PostgrestException(
            message: 'column "waveform" of relation "stories" does not exist',
            code: '42703',
          ),
          {'id': 's9'},
        ];
        world.responses['story_narrators.insert'] = null;
        world.responses['stories.select'] = [_bare()];
        final r = await repo.createStory(_story(id: '', waveform: [1]));
        expect(r, isA<Success<Story>>());
        expect(world.on('stories', 'insert'), hasLength(2));
      },
    );

    test('a missing column other than waveform is not retried', () async {
      world.responses['stories.insert'] = const PostgrestException(
        message:
            "Could not find the 'description' column of 'stories' in the "
            'schema cache',
        code: 'PGRST204',
      );
      final r = await repo.createStory(_story(id: '', waveform: [1]));
      expect(r, isA<Failed<Story>>());
      // guard() may repeat a failed call (existing behaviour); what matters
      // is that no attempt falls back to a row without the waveform.
      for (final c in world.on('stories', 'insert')) {
        expect((c.args.single! as Map).containsKey('waveform'), isTrue);
      }
    });

    test('the fallback retries once: a failing retry is reported, no third '
        'insert', () async {
      world.sequences['stories.insert'] = [
        const PostgrestException(
          message:
              "Could not find the 'waveform' column of 'stories' in the "
              'schema cache',
          code: 'PGRST204',
        ),
        const PostgrestException(message: 'denied', code: '42501'),
      ];
      final r = await repo.createStory(_story(id: '', waveform: [1]));
      expect(r, isA<Failed<Story>>());
      expect(world.on('stories', 'insert'), hasLength(2));
      expect(world.on('story_narrators', 'insert'), isEmpty);
    });

    test('without a waveform the insert never carries the column', () async {
      world.responses['stories.insert'] = {'id': 's9'};
      world.responses['story_narrators.insert'] = null;
      world.responses['stories.select'] = [_bare()];
      await repo.createStory(_story(id: ''));
      final values = world.on('stories', 'insert').single.args.single! as Map;
      expect(values.containsKey('waveform'), isFalse);
    });

    test('"selected" stories insert exactly the chosen recipients', () async {
      world.responses['stories.insert'] = {'id': 's9'};
      world.responses['stories.select'] = [_bare(visibility: 'selected')];
      await repo.createStory(
        _story(
          id: '',
          visibility: StoryVisibility.selected,
          recipients: const ['u2', 'u3'],
        ),
      );
      final grants =
          world.on('story_recipients', 'insert').single.args.single! as List;
      final newId =
          (world.on('stories', 'insert').single.args.single! as Map)['id'];
      expect(grants, [
        {'story_id': newId, 'grantee_user_id': 'u2', 'granted_by': 'u1'},
        {'story_id': newId, 'grantee_user_id': 'u3', 'granted_by': 'u1'},
      ]);
    });

    Story full() => Story(
      id: 's9',
      spaceId: 'sp',
      title: 'T',
      visibility: StoryVisibility.selected,
      audioPath: 'sp/u1/s9/a.m4a',
      durationSeconds: 9,
      createdBy: 'u1',
      createdAt: DateTime(2026),
      narratorIds: const ['p1', 'p2'],
      peopleIds: const ['p3'],
      photoIds: const ['ph1'],
      recipientUserIds: const ['u2'],
    );

    test('all four join tables are written, once each, with the same rows '
        'as before', () async {
      world.responses['stories.insert'] = {'id': 's9'};
      world.responses['stories.select'] = [_bare(visibility: 'selected')];
      for (final t in [
        'story_narrators',
        'story_people',
        'story_photos',
        'story_recipients',
      ]) {
        world.responses['$t.insert'] = null;
      }
      final r = await repo.createStory(full());
      expect(r, isA<Success<Story>>());
      List<Object?> rows(String t) =>
          world.on(t, 'insert').single.args.single! as List<Object?>;
      expect(rows('story_narrators'), [
        {'story_id': 's9', 'person_id': 'p1', 'position': 0},
        {'story_id': 's9', 'person_id': 'p2', 'position': 1},
      ]);
      expect(rows('story_people'), [
        {'story_id': 's9', 'person_id': 'p3'},
      ]);
      expect(rows('story_photos'), [
        {'story_id': 's9', 'photo_id': 'ph1'},
      ]);
      expect(rows('story_recipients'), [
        {'story_id': 's9', 'grantee_user_id': 'u2', 'granted_by': 'u1'},
      ]);
      // The story row goes in before any join row.
      final firstJoin = world.calls.indexWhere(
        (c) => c.table.startsWith('story_') && c.op == 'insert',
      );
      expect(
        world.calls.indexWhere((c) => c.table == 'stories'),
        lessThan(firstJoin),
      );
    });

    test(
      'a failing join table is reported and the others still finish',
      () async {
        world.responses['stories.insert'] = {'id': 's9'};
        world.responses['stories.select'] = [_bare(visibility: 'selected')];
        world.responses['story_narrators.insert'] = null;
        world.responses['story_people.insert'] = _boom;
        world.responses['story_photos.insert'] = null;
        world.responses['story_recipients.insert'] = null;
        final r = await repo.createStory(full());
        expect(r, isA<Failed<Story>>());
        expect(world.on('story_photos', 'insert'), hasLength(1));
        expect(world.on('story_recipients', 'insert'), hasLength(1));
      },
    );

    test(
      'a duplicate id of the same pending story adds only missing joins',
      () async {
        world.sequences['stories.insert'] = [
          const PostgrestException(message: 'duplicate', code: '23505'),
        ];
        world.responses['stories.select'] = [_row()];
        world.responses['story_people.insert'] = null;
        final r = await repo.createStory(
          Story(
            id: 's1',
            spaceId: 'sp',
            title: 'T',
            visibility: StoryVisibility.private,
            audioPath: 'sp/u1/s1/a.m4a',
            durationSeconds: 9,
            createdBy: 'u1',
            createdAt: DateTime(2026),
            narratorIds: const ['p1'],
            peopleIds: const ['p7'],
          ),
        );
        expect(r, isA<Success<Story>>());
        // p1 already linked: not inserted again; p7 is new.
        expect(world.on('story_narrators', 'insert'), isEmpty);
        expect(world.on('story_people', 'insert').single.args.single, [
          {'story_id': 's1', 'person_id': 'p7'},
        ]);
        expect(world.on('story_narrators', 'delete'), isEmpty);
        expect(world.on('story_people', 'delete'), isEmpty);
        expect(world.on('story_recipients', 'delete'), isEmpty);
      },
    );

    test("a duplicate id of another member's story is an error", () async {
      world.responses['stories.insert'] = const PostgrestException(
        message: 'duplicate',
        code: '23505',
      );
      world.responses['stories.select'] = [_row()..['created_by'] = 'u2'];
      expect(await repo.createStory(_story()), isA<Failed<Story>>());
      expect(world.on('story_narrators', 'insert'), isEmpty);
    });

    test('a story that cannot be read back is not reported as saved', () async {
      world.responses['stories.insert'] = null;
      world.responses['stories.select'] = <Map<String, dynamic>>[];
      expect(await repo.createStory(_story(id: '')), isA<Failed<Story>>());
    });

    test('private and family stories insert no recipients', () async {
      world.responses['stories.insert'] = {'id': 's9'};
      world.responses['stories.select'] = [_bare()];
      await repo.createStory(_story(id: '', recipients: const ['u2']));
      expect(world.on('story_recipients', 'insert'), isEmpty);
    });

    test(
      'a backend error becomes Failed and nothing else is written',
      () async {
        world.responses['stories.insert'] = _boom;
        expect(await repo.createStory(_story(id: '')), isA<Failed<Story>>());
        expect(world.on('story_narrators', 'insert'), isEmpty);
      },
    );
  });

  group('updateStory', () {
    test('updates the row and re-syncs the join tables', () async {
      world.responses['stories.select'] = [_row()];
      final r = await repo.updateStory(_story().copyWith(title: 'New'));
      expect(r, isA<Success<Story>>());
      final update = world.on('stories', 'update').single;
      expect((update.args.single! as Map)['title'], 'New');
      expect((update.args.single! as Map).containsKey('visibility'), isFalse);
      expect(world.on('story_narrators', 'delete'), hasLength(1));
      expect(world.on('story_people', 'delete'), hasLength(1));
      expect(world.on('story_photos', 'delete'), hasLength(1));
      expect(world.on('story_narrators', 'insert'), hasLength(1));
    });

    test(
      'changing visibility removes old grants and sends the new value',
      () async {
        world.responses['stories.select'] = [_row()];
        await repo.updateStory(_story(visibility: StoryVisibility.family));
        expect(world.on('story_recipients', 'delete'), hasLength(1));
        expect(
          (world.on('stories', 'update').single.args.single!
              as Map)['visibility'],
          'family',
        );
      },
    );

    test('a selected story keeps its people: only changes are sent', () async {
      world.responses['stories.select'] = [
        _row(
          visibility: 'selected',
          recipients: [
            {'grantee_user_id': 'u2'},
            {'grantee_user_id': 'u3'},
          ],
        ),
      ];
      await repo.updateStory(
        _story(
          visibility: StoryVisibility.selected,
          recipients: const ['u2', 'u4'],
        ),
      );
      final delete = world.on('story_recipients', 'delete').single;
      expect(delete.chain.join(' '), contains('inFilter(grantee_user_id,[u3]'));
      final insert = world.on('story_recipients', 'insert').single;
      expect(
        [
          for (final r in insert.args.single! as List)
            (r as Map).values.toList()[1],
        ],
        ['u4'],
      );
    });

    test('adding one person removes nobody', () async {
      world.responses['stories.select'] = [
        _row(
          visibility: 'selected',
          recipients: [
            {'grantee_user_id': 'u2'},
          ],
        ),
      ];
      await repo.updateStory(
        _story(
          visibility: StoryVisibility.selected,
          recipients: const ['u2', 'u4'],
        ),
      );
      expect(world.on('story_recipients', 'delete'), isEmpty);
      expect(world.on('story_recipients', 'insert'), hasLength(1));
    });

    test('a backend error becomes Failed', () async {
      world.responses['stories.select'] = [_row()];
      world.responses['stories.update'] = _boom;
      expect(await repo.updateStory(_story()), isA<Failed<Story>>());
    });
  });

  group('deleteStory', () {
    test('deletes by id', () async {
      expect(await repo.deleteStory('s1'), isA<Success<void>>());
      final call = world.on('stories', 'delete').single;
      expect(call.chain.single, startsWith('eq(id,s1'));
    });

    test('a backend error becomes Failed', () async {
      world.responses['stories.delete'] = _boom;
      expect(await repo.deleteStory('s1'), isA<Failed<void>>());
    });
  });

  group('audio', () {
    test('upload timeout scales with size, within 2 and 15 minutes', () {
      expect(
        SupabaseStoryRepository.uploadTimeout(1024),
        const Duration(minutes: 2),
      );
      // 16 MB at 32 KB/s = 512 s.
      expect(
        SupabaseStoryRepository.uploadTimeout(16 * 1024 * 1024),
        const Duration(seconds: 512),
      );
      expect(
        SupabaseStoryRepository.uploadTimeout(100 * 1024 * 1024),
        const Duration(minutes: 15),
      );
    });

    test('uploadAudio is tried once, even on a retryable error', () async {
      final f = File('${Directory.systemTemp.path}/repo_up_test.wav')
        ..writeAsBytesSync([1, 2, 3]);
      addTearDown(f.deleteSync);
      var calls = 0;
      when(
        () => files.upload(
          any<String>(),
          any<File>(),
          fileOptions: any(named: 'fileOptions'),
        ),
      ).thenAnswer((_) async {
        calls++;
        throw const SocketException('down');
      });
      expect(await repo.uploadAudio(f.path, 'p'), isA<Failed<String>>());
      expect(calls, 1);
    });

    test('createAudioUrl asks for a 15 minute signed URL', () async {
      when(
        () => files.createSignedUrl('p', 900),
      ).thenAnswer((_) async => 'https://x/y');
      final r = await repo.createAudioUrl('p');
      expect((r as Success<String>).value, 'https://x/y');
      verify(() => files.createSignedUrl('p', 900)).called(1);
    });

    test('createAudioUrl failure becomes Failed', () async {
      when(
        () => files.createSignedUrl(any(), any()),
      ).thenThrow(const StorageException('no'));
      expect(await repo.createAudioUrl('p'), isA<Failed<String>>());
    });

    test('deleteAudio removes the object', () async {
      when(() => files.remove(['p'])).thenAnswer((_) async => []);
      expect(await repo.deleteAudio('p'), isA<Success<void>>());
      verify(() => files.remove(['p'])).called(1);
    });

    test('deleteAudio failure becomes Failed', () async {
      when(() => files.remove(any())).thenThrow(const StorageException('no'));
      expect(await repo.deleteAudio('p'), isA<Failed<void>>());
    });

    test('uploadAudio failure becomes Failed', () async {
      when(
        () => files.upload(
          any<String>(),
          any<File>(),
          fileOptions: any(named: 'fileOptions'),
        ),
      ).thenThrow(const StorageException('no'));
      expect(
        await repo.uploadAudio('/tmp/none.wav', 'p'),
        isA<Failed<String>>(),
      );
    });
  });
}
