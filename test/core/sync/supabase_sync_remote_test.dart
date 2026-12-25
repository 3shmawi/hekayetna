import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/supabase_sync_remote.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:family_stories/features/stories/data/story_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../helpers/fake_postgrest.dart';
import '../../helpers/sync_fakes.dart';

class _Client extends Mock implements SupabaseClient {}

class _Auth extends Mock implements GoTrueClient {}

class _Stories extends Mock implements StoryRepository {}

class _Family extends Mock implements FamilyRepository {}

OutboxOp _op(OpType type, RowKind kind, JsonMap payload) => OutboxOp(
  type: type,
  rowKind: kind,
  rowId: payload['id'] as String,
  payload: payload,
);

void main() {
  late FakeWorld world;
  late _Client client;
  late _Auth auth;
  late _Stories stories;
  late _Family family;
  late SupabaseSyncRemote remote;

  setUpAll(() {
    registerFallbackValue(Story.fromJson(storyRow('x')));
    registerFallbackValue(Person.fromJson(personRow('x')));
  });

  setUp(() {
    world = FakeWorld();
    client = _Client();
    auth = _Auth();
    stories = _Stories();
    family = _Family();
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
    when(
      () => client.rpc<JsonMap>(any(), params: any(named: 'params')),
    ).thenAnswer((i) {
      final call = Call('rpc', 'rpc', [i.namedArguments[#params]]);
      world.calls.add(call);
      return FakeQuery<JsonMap>(call, world);
    });
    remote = SupabaseSyncRemote(client, stories: stories, family: family);
  });

  group('pull', () {
    test('the manifest is read per kind', () async {
      world.responses['rpc.rpc'] = <String, dynamic>{
        'stories': [
          ['s1', 'v1'],
        ],
        'persons': <dynamic>[],
        'relationships': <dynamic>[],
        'members': <dynamic>[],
        'photos': <dynamic>[],
      };

      final manifest = await remote.manifest('sp');

      expect(manifest[RowKind.story], {'s1': 'v1'});
      expect(manifest[RowKind.photo], isEmpty);
      expect(manifest.containsKey(RowKind.space), isFalse);
      expect(world.on('rpc', 'rpc').single.args.single, {'p_space': 'sp'});
    });

    test('a manifest with a missing key throws, so nothing is erased', () {
      world.responses['rpc.rpc'] = <String, dynamic>{'stories': <dynamic>[]};

      expect(remote.manifest('sp'), throwsA(isA<Object>()));
    });

    test('mySpace is null without a family', () async {
      world.responses['family_memberships.select'] = <JsonMap>[];

      expect(await remote.mySpace(), isNull);
    });

    test('mySpace returns the family', () async {
      world.responses['family_memberships.select'] = <JsonMap>[
        {'family_spaces': spaceRow()},
      ];

      expect(await remote.mySpace(), spaceRow());
    });

    test('fetch asks only for the ids, join rows included', () async {
      world.responses['stories.select'] = <JsonMap>[storyRow('s1')];

      final rows = await remote.fetch(RowKind.story, ['s1']);

      expect(rows.single['id'], 's1');
      final call = world.on('stories', 'select').single;
      expect(call.args.single, contains('story_recipients'));
      expect(call.chain, ['inFilter(id,[s1])']);
    });

    test('a session that ended counts as offline', () {
      when(() => auth.currentUser).thenReturn(null);

      expect(remote.mySpace(), throwsA(isA<NetworkFailure>()));
    });
  });

  group('push', () {
    final story = storyRow('s1');

    test('storyUpdate updates the story', () async {
      when(
        () => stories.getStory('s1'),
      ).thenAnswer((_) async => Success(Story.fromJson(story)));
      when(
        () => stories.updateStory(any()),
      ).thenAnswer((_) async => Success(Story.fromJson(story)));

      await remote.push(_op(OpType.storyUpdate, RowKind.story, story));

      verify(() => stories.updateStory(any())).called(1);
    });

    test('storyUpdate of a vanished story is not found', () async {
      when(
        () => stories.getStory('s1'),
      ).thenAnswer((_) async => const Success(null));

      await expectLater(
        remote.push(_op(OpType.storyUpdate, RowKind.story, story)),
        throwsA(isA<NotFoundFailure>()),
      );
      verifyNever(() => stories.updateStory(any()));
    });

    test('storyDelete removes the row, then the audio', () async {
      when(
        () => stories.deleteStory('s1'),
      ).thenAnswer((_) async => const Success(null));
      when(
        () => stories.deleteAudio(any()),
      ).thenAnswer((_) async => const Success(null));

      await remote.push(_op(OpType.storyDelete, RowKind.story, story));

      verifyInOrder([
        () => stories.deleteStory('s1'),
        () => stories.deleteAudio('sp/u1/s1/a.m4a'),
      ]);
    });

    test('personCreate inserts with the signed-in member', () async {
      await remote.push(
        _op(OpType.personCreate, RowKind.person, personRow('p1')),
      );

      final values = world.on('persons', 'insert').single.args.single! as Map;
      expect(values['id'], 'p1');
      expect(values['created_by'], 'u1');
      expect(values.containsKey('linked_user_id'), isFalse);
    });

    test(
      'personCreate sends the dates; old queued ones keep the line on',
      () async {
        await remote.push(
          _op(OpType.personCreate, RowKind.person, {
            ...personRow('p1'),
            'death_date': '2021-12-24',
          }),
        );

        final values = world.on('persons', 'insert').single.args.single! as Map;
        expect(values['death_date'], '2021-12-24');
        expect(values['birth_date'], isNull);
        expect(values['show_mercy_line'], isTrue);
      },
    );

    test('an insert that already arrived succeeds', () async {
      world.responses['persons.insert'] = const PostgrestException(
        message: 'duplicate',
        code: '23505',
      );

      await remote.push(
        _op(OpType.personCreate, RowKind.person, personRow('p1')),
      );
    });

    test('any other insert error is passed on', () {
      world.responses['persons.insert'] = const PostgrestException(
        message: 'denied',
        code: '42501',
      );

      expect(
        remote.push(_op(OpType.personCreate, RowKind.person, personRow('p1'))),
        throwsA(isA<PostgrestException>()),
      );
    });

    test('personUpdate goes through the family repository', () async {
      when(
        () => family.updatePerson(any()),
      ).thenAnswer((_) async => Success(Person.fromJson(personRow('p1'))));

      await remote.push(
        _op(OpType.personUpdate, RowKind.person, personRow('p1')),
      );

      verify(() => family.updatePerson(any())).called(1);
    });

    test('relationshipCreate inserts a pending relationship', () async {
      await remote.push(
        _op(OpType.relationshipCreate, RowKind.relationship, {
          'id': 'r1',
          'space_id': 'sp',
          'person_id': 'a',
          'related_person_id': 'b',
          'type': 'parent',
          'status': 'confirmed',
        }),
      );

      final values =
          world.on('relationships', 'insert').single.args.single! as Map;
      expect(values['status'], 'pending');
      expect(values['type'], 'parent');
    });

    test('relationshipConfirm confirms', () async {
      when(
        () => family.confirmRelationship('r1'),
      ).thenAnswer((_) async => const Success(null));

      await remote.push(
        _op(OpType.relationshipConfirm, RowKind.relationship, {'id': 'r1'}),
      );

      verify(() => family.confirmRelationship('r1')).called(1);
    });
  });
}
