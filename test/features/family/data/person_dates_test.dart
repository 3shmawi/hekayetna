import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/features/family/data/demo_family_repository.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/local_family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:family_stories/features/stories/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/remembrance.dart';
import '../../../helpers/sync_fakes.dart';

class _Remote extends Mock implements FamilyRepository {}

void main() {
  test('a person round-trips the dates and the switch as yyyy-MM-dd', () {
    final row = remembered(mercy: false).toRow();

    final back = Person.fromJson(row);

    expect(row['birth_date'], '1934-03-02');
    expect(row['death_date'], '2021-12-24');
    expect(back.deathDate, DateTime.utc(2021, 12, 24));
    expect(back.showMercyLine, isFalse);
  });

  test('a row written before the columns reads as no dates, line on', () {
    final person = Person.fromJson(personRow('p'));

    expect(person.deathDate, isNull);
    expect(person.birthDate, isNull);
    expect(person.showMercyLine, isTrue);
  });

  test('the draft keeps whom a memory is about', () {
    final draft = StoryDraft(
      id: 'd',
      updatedAt: DateTime(2026),
      aboutPersonId: 'giddu',
    );

    expect(StoryDraft.fromJson(draft.toJson()).aboutPersonId, 'giddu');
    expect(draft.copyWith(topic: 't').aboutPersonId, 'giddu');
    expect(
      StoryDraft.fromJson(
        StoryDraft(id: 'e', updatedAt: DateTime(2026)).toJson(),
      ).aboutPersonId,
      isNull,
    );
  });

  test('the demo family keeps gender and dates', () async {
    final repo = DemoFamilyRepository();

    final created = await repo.createPerson(remembered()).unwrap();
    final listed = (await repo.listPersons('demo-space').unwrap()).firstWhere(
      (p) => p.id == created.id,
    );

    expect(listed.gender, PersonGender.male);
    expect(listed.deathDate, DateTime.utc(2021, 12, 24));
  });

  group('on the phone', () {
    late LocalStore store;
    late FakeSyncRemote server;
    late SyncEngine engine;
    late LocalFamilyRepository repo;

    setUp(() {
      store = memoryStore();
      server = FakeSyncRemote()..put(RowKind.person, personRow('giddu'));
      engine = SyncEngine(store: store, remote: server, userId: 'u1');
      repo = LocalFamilyRepository(
        engine: engine,
        remote: _Remote(),
        userId: 'u1',
      );
    });

    tearDown(() async {
      await pumpEventQueue();
      await engine.dispose();
      await store.close();
    });

    test('offline, the dates show at once and wait in the outbox', () async {
      await repo.getMySpace();
      server.pushError = (_) => const NetworkFailure();

      await repo.updatePerson(remembered(mercy: false)).unwrap();
      await pumpEventQueue();

      final listed = await repo.listPersons('sp').unwrap();
      expect(listed.single.deathDate, DateTime.utc(2021, 12, 24));
      expect(listed.single.showMercyLine, isFalse);
      final op = (await store.pendingOps()).single;
      expect(op.type, OpType.personUpdate);
      expect(op.payload['death_date'], '2021-12-24');
      expect(op.payload['show_mercy_line'], isFalse);
    });

    test('a date can be cleared', () async {
      await repo.getMySpace();
      await repo.updatePerson(remembered()).unwrap();

      await repo
          .updatePerson(
            const Person(
              id: 'giddu',
              spaceId: 'sp',
              fullName: 'Giddu',
              createdBy: 'u1',
            ),
          )
          .unwrap();

      final listed = await repo.listPersons('sp').unwrap();
      expect(listed.single.deathDate, isNull);
    });
  });
}
