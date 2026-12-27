import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/network/result.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/features/family/data/family_repository.dart';
import 'package:family_stories/features/family/data/local_family_repository.dart';
import 'package:family_stories/features/family/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/sync_fakes.dart';

class _Remote extends Mock implements FamilyRepository {}

void main() {
  late LocalStore store;
  late FakeSyncRemote server;
  late SyncEngine engine;
  late _Remote remote;
  late LocalFamilyRepository repo;
  late TestClock clock;

  setUp(() {
    clock = TestClock();
    store = memoryStore(clock);
    server = FakeSyncRemote()
      ..put(RowKind.person, personRow('p2', name: 'Zaki'))
      ..put(RowKind.person, personRow('p1', name: 'Amal'))
      ..put(RowKind.member, {
        'id': 'm1',
        'space_id': 'sp',
        'user_id': 'u1',
        'role': 'owner',
        'person_id': 'p1',
        'profiles': {'display_name': 'Mona'},
      });
    engine = SyncEngine(
      store: store,
      remote: server,
      userId: 'u1',
      clock: clock.call,
    );
    remote = _Remote();
    repo = LocalFamilyRepository(engine: engine, remote: remote, userId: 'u1');
  });

  tearDown(() async {
    await pumpEventQueue(); // let the engine finish opening
    await engine.dispose();
    await store.close();
  });

  Person person({String id = '', String name = 'Nour'}) =>
      Person(id: id, spaceId: 'sp', fullName: name, createdBy: 'u1');

  test('reads come from the phone, never the remote (AC-1)', () async {
    expect((await repo.getMySpace().unwrap())?.name, 'The Ashmawy family');
    final persons = await repo.listPersons('sp').unwrap();
    final members = await repo.listMembers('sp').unwrap();
    await repo.listRelationships('sp').unwrap();

    expect([for (final p in persons) p.fullName], ['Amal', 'Zaki']);
    expect(members.single.displayName, 'Mona');
    expect(await repo.getMyDisplayName().unwrap(), 'Mona');
    verifyNever(() => remote.getMySpace());
    verifyNever(() => remote.listPersons(any()));
    verifyNever(() => remote.listMembers(any()));
    verifyNever(() => remote.listRelationships(any()));
    verifyNever(() => remote.getMyDisplayName());
  });

  test('without a family the name comes from the server', () async {
    server
      ..space = null
      ..rows[RowKind.member]!.clear();
    when(
      () => remote.getMyDisplayName(),
    ).thenAnswer((_) async => const Success('Server name'));

    expect(await repo.getMyDisplayName().unwrap(), 'Server name');
  });

  test('offline, a new person is visible and waits', () async {
    await repo.getMySpace();
    server.pushError = (_) => const NetworkFailure();

    final created = await repo.createPerson(person()).unwrap();

    expect(created.id, isNotEmpty);
    final persons = await repo.listPersons('sp').unwrap();
    expect([for (final p in persons) p.fullName], contains('Nour'));
    expect((await store.pendingOps()).single.type, OpType.personCreate);
  });

  test('an edited person keeps the rest of the row', () async {
    await repo.getMySpace();
    server.pushError = (_) => const NetworkFailure();

    await repo.updatePerson(person(id: 'p1', name: 'Amal H')).unwrap();

    final persons = await repo.listPersons('sp').unwrap();
    expect([for (final p in persons) p.fullName], ['Amal H', 'Zaki']);
  });

  test('editing an unknown person fails', () async {
    final result = await repo.updatePerson(person(id: 'nope'));

    expect((result as Failed<Person>).failure, isA<NotFoundFailure>());
  });

  test('the same relationship is not added twice', () async {
    await repo.getMySpace();
    server.pushError = (_) => const NetworkFailure();
    Future<Relationship> add() => repo
        .addRelationship(
          personId: 'p1',
          relatedPersonId: 'p2',
          type: RelationshipType.sibling,
        )
        .unwrap();

    final first = await add();
    final second = await add();

    expect(second.id, first.id);
    expect(await store.pendingOps(), hasLength(1));
  });

  test('confirming a relationship is queued', () async {
    await repo.getMySpace();
    server.pushError = (_) => const NetworkFailure();
    final added = await repo
        .addRelationship(
          personId: 'p1',
          relatedPersonId: 'p2',
          type: RelationshipType.spouse,
        )
        .unwrap();

    await repo.confirmRelationship(added.id).unwrap();

    final all = await repo.listRelationships('sp').unwrap();
    expect(all.single.status, RelationshipStatus.confirmed);
    expect((await store.pendingOps()).last.type, OpType.relationshipConfirm);
  });

  test('online actions bring the phone in step', () async {
    await repo.getMySpace();
    const space = FamilySpace(id: 'sp', name: 'New', inviteCode: 'c');
    when(
      () => remote.joinSpace('c'),
    ).thenAnswer((_) async => const Success(space));
    when(
      () => remote.removeMember('m1'),
    ).thenAnswer((_) async => const Failed(NetworkFailure()));
    final pulls = server.pulls;

    await repo.joinSpace('c').unwrap();
    expect(server.pulls, pulls + 1);

    await repo.removeMember('m1');
    expect(server.pulls, pulls + 1);
  });

  test('hostile names go to the phone and back unchanged', () async {
    await repo.getMySpace();
    server.pushError = (_) => const NetworkFailure();
    for (final name in [
      'a' * 10000,
      "'; drop table local_rows; --",
      '<script>x</script>',
      '\u202Eabc',
    ]) {
      final created = await repo.createPerson(person(name: name)).unwrap();

      final persons = await repo.listPersons('sp').unwrap();
      expect(persons.firstWhere((p) => p.id == created.id).fullName, name);
    }
  });

  test('a Person row round-trips', () {
    final row = personRow('p')
      ..['gender'] = 'female'
      ..['bio'] = 'b'
      ..['linked_user_id'] = 'u'
      ..['birth_date'] = '1934-03-01'
      ..['death_date'] = '2021-02-28'
      ..['show_mercy_line'] = false;

    expect(Person.fromJson(row).toRow(), row);
  });

  test('removing a person sends queued changes first, then forgets', () async {
    await repo.listPersons('sp');
    server.pushError = (_) => Exception('offline');
    await repo.updatePerson(person(id: 'p2', name: 'Queued'));
    await pumpEventQueue();

    // Still unsent: the server is not asked.
    expect(await repo.deletePerson('p2'), isA<Failed<void>>());
    verifyNever(() => remote.deletePerson(any()));

    server.pushError = null;
    clock.advance(const Duration(days: 1)); // past the retry backoff
    when(() => remote.deletePerson('p2')).thenAnswer((_) async {
      expect(server.pushed, isNotEmpty, reason: 'the edit went first');
      server.remove(RowKind.person, 'p2');
      return const Success(null);
    });
    await repo.deletePerson('p2').unwrap();

    final left = await repo.listPersons('sp').unwrap();
    expect([for (final p in left) p.id], ['p1']);
  });

  test('leaving is refused while a change is waiting to be sent', () async {
    await repo.listPersons('sp');
    server.pushError = (_) => Exception('offline');
    await repo.createPerson(person());

    final result = await repo.leaveSpace('sp');

    expect(
      (result as Failed<bool>).failure,
      isA<FamilyFailure>().having(
        (f) => f.reason,
        'reason',
        FamilyFailureReason.unsentChanges,
      ),
    );
    verifyNever(() => remote.leaveSpace(any()));
  });

  test('after leaving, the family is gone from the phone', () async {
    await repo.listPersons('sp');
    when(() => remote.leaveSpace('sp')).thenAnswer((_) async {
      server.space = null;
      return const Success(true);
    });

    expect(await repo.leaveSpace('sp').unwrap(), isTrue);
    expect(await repo.getMySpace().unwrap(), isNull);
  });
}
