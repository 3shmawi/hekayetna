import 'dart:io';

import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:family_stories/core/local_db/local_database.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/sync_fakes.dart';

OutboxOp _op(
  String id, {
  OpType type = OpType.storyUpdate,
  Map<String, dynamic> payload = const {'title': 'mine'},
}) => OutboxOp(type: type, rowKind: RowKind.story, rowId: id, payload: payload);

void main() {
  late TestClock clock;
  late LocalStore store;
  late List<Set<RowKind>> announced;

  setUp(() {
    clock = TestClock();
    store = memoryStore(clock);
    announced = [];
    store.changes.listen(announced.add);
  });

  tearDown(() => store.close());

  Future<void> pull({
    Map<String, String> stories = const {},
    Set<String> gone = const {},
    String space = 'sp',
    DateTime? startedAt,
  }) => store.applyPull(
    space: spaceRow(space),
    startedAt: startedAt ?? clock.now,
    fetched: {
      RowKind.story: [
        for (final MapEntry(key: id, value: title) in stories.entries)
          PulledRow(
            id: id,
            stamp: 'v1',
            body: storyRow(id, title: title, spaceId: space),
          ),
      ],
    },
    gone: {RowKind.story: gone},
  );

  Future<Object?> title(String id) async =>
      (await store.row(RowKind.story, id))?['title'];

  group('bindUser', () {
    test('keeps the data of the same member', () async {
      await store.bindUser('u1');
      await store.putSaved(RowKind.story, 's1', 'sp', storyRow('s1'));

      await store.bindUser('u1');

      expect(await store.rows(RowKind.story), hasLength(1));
    });

    test("erases another member's data before anyone reads it", () async {
      await store.bindUser('u1');
      await store.change(_op('s1'), spaceId: 'sp', body: storyRow('s1'));
      await pull();

      await store.bindUser('u2');

      expect(await store.rows(RowKind.story), isEmpty);
      expect(await store.pendingOps(), isEmpty);
      expect(await store.hasPulled(), isFalse);
    });
  });

  test('hasPulled is true only after a pull', () async {
    expect(await store.hasPulled(), isFalse);

    await pull();

    expect(await store.hasPulled(), isTrue);
  });

  group('change', () {
    test('writes the row and queues the op together', () async {
      await store.change(_op('s1'), spaceId: 'sp', body: storyRow('s1'));

      expect(await title('s1'), 'Om Ali');
      expect((await store.pendingOps()).single.rowId, 's1');
      await pumpEventQueue();
      expect(announced, [
        {RowKind.story},
      ]);
    });

    test('queues nothing when the row cannot be written', () async {
      await expectLater(
        store.change(_op('s1'), spaceId: 'sp', body: {'not': Object()}),
        throwsA(isA<Object>()),
      );

      expect(await store.pendingOps(), isEmpty);
      expect(await store.row(RowKind.story, 's1'), isNull);
    });

    test('a null body deletes the row', () async {
      await store.putSaved(RowKind.story, 's1', 'sp', storyRow('s1'));

      await store.change(_op('s1', type: OpType.storyDelete), spaceId: 'sp');

      expect(await store.row(RowKind.story, 's1'), isNull);
      expect((await store.pendingOps()).single.type, OpType.storyDelete);
    });
  });

  group('applyPull', () {
    test('writes new rows and removes the gone ones', () async {
      await pull(stories: {'s1': 'one', 's2': 'two'});
      clock.advance(const Duration(seconds: 1));

      await pull(gone: {'s1'});

      expect(await title('s1'), isNull);
      expect(await title('s2'), 'two');
      expect(await store.stamps(RowKind.story), {'s2': 'v1'});
    });

    test('leaves rows with an unsent change alone', () async {
      await store.change(_op('s1'), spaceId: 'sp', body: storyRow('s1'));
      await store.change(_op('s2', type: OpType.storyDelete), spaceId: 'sp');
      clock.advance(const Duration(seconds: 1));

      await pull(stories: {'s2': 'server'}, gone: {'s1'});

      expect(await title('s1'), 'Om Ali');
      expect(await title('s2'), isNull);
    });

    test('keeps rows written after the pull started', () async {
      final startedAt = clock.now;
      clock.advance(const Duration(seconds: 1));
      await store.putSaved(RowKind.story, 's1', 'sp', storyRow('s1'));

      await pull(gone: {'s1'}, startedAt: startedAt);

      expect(await title('s1'), 'Om Ali');
    });

    test('a different family replaces everything', () async {
      await pull(stories: {'old': 'old'});

      await pull(stories: {'new': 'new'}, space: 'other');

      expect(await title('old'), isNull);
      expect(await store.rows(RowKind.space), hasLength(1));
      expect((await store.rows(RowKind.space)).single['id'], 'other');
    });

    test('announces only the kinds that changed', () async {
      await pull(stories: {'s1': 'one'});
      await pumpEventQueue();
      announced.clear();

      await pull();
      await pull(stories: {'s2': 'two'});
      await pumpEventQueue();

      expect(announced, [
        {RowKind.story},
      ]);
    });
  });

  group('applyNoSpace', () {
    test('removes everything the member could see', () async {
      await pull(stories: {'s1': 'one'});
      await store.change(_op('s1'), spaceId: 'sp', body: storyRow('s1'));

      await store.applyNoSpace();

      expect(await store.rows(RowKind.story), isEmpty);
      expect(await store.rows(RowKind.space), isEmpty);
      expect(await store.pendingOps(), isEmpty);
      expect(await store.hasPulled(), isTrue);
    });

    test('says nothing when there was nothing to remove', () async {
      await store.applyNoSpace();
      await pumpEventQueue();
      announced.clear();

      await store.applyNoSpace();
      await pumpEventQueue();

      expect(announced, isEmpty);
    });
  });

  group('outbox', () {
    setUp(() => store.change(_op('s1'), spaceId: 'sp', body: storyRow('s1')));

    test('completeOp forgets the change and refetches the row', () async {
      await store.completeOp((await store.pendingOps()).single);

      expect(await store.pendingOps(), isEmpty);
      expect(await store.stamps(RowKind.story), {'s1': ''});
    });

    test('deferOp counts the attempt and remembers when', () async {
      final at = clock.now.add(const Duration(minutes: 1));

      await store.deferOp(
        (await store.pendingOps()).single,
        at,
        'ServerFailure',
      );

      final op = (await store.pendingOps()).single;
      expect(op.attempts, 1);
      expect(op.nextTryAt!.isAtSameMomentAs(at), isTrue);
    });

    test('failOp keeps the change aside for a retry', () async {
      await store.failOp(
        (await store.pendingOps()).single,
        'UnauthorizedFailure',
      );

      expect(await store.pendingOps(), isEmpty);
      expect((await store.failedOps()).single.payload, {'title': 'mine'});
      expect(await store.stamps(RowKind.story), {'s1': ''});
    });
  });

  test('wipe empties every table', () async {
    await store.bindUser('u1');
    await pull(stories: {'s1': 'one'});
    await store.change(_op('s1'), spaceId: 'sp', body: storyRow('s1'));

    await store.wipe();

    expect(await store.rows(RowKind.story), isEmpty);
    expect(await store.pendingOps(), isEmpty);
    expect(await store.hasPulled(), isFalse);
  });

  test('schema v5 created from scratch matches the tables', () async {
    final db = LocalDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    expect(db.schemaVersion, 5);
    await db.validateDatabaseSchema();
  });

  test('upgrading from v4 keeps the rows and adds the words', () async {
    // Arrange: a version 4 file, which had no cached words.
    final dir = Directory.systemTemp.createTempSync('migration_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    var db = LocalDatabase(NativeDatabase(file));
    await db.customStatement('DROP TABLE cached_words');
    await db.customStatement('PRAGMA user_version = 4');
    await db.close();

    // Act
    db = LocalDatabase(NativeDatabase(file));
    addTearDown(db.close);

    // Assert
    expect(await db.select(db.cachedWords).get(), isEmpty);
    await db.validateDatabaseSchema();
  });

  test('upgrading from v1 keeps the rows and adds the v2 tables', () async {
    // Arrange: a version 1 file, which had neither table, with one row.
    final dir = Directory.systemTemp.createTempSync('migration_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    var db = LocalDatabase(NativeDatabase(file));
    await db
        .into(db.localRows)
        .insert(
          LocalRowsCompanion.insert(
            kind: 'story',
            id: 's1',
            spaceId: 'sp',
            body: '{}',
            writtenAt: 1,
          ),
        );
    await db.customStatement('DROP TABLE transfers');
    await db.customStatement('DROP TABLE audio_files');
    await db.customStatement('DROP TABLE audio_pins');
    await db.customStatement('DROP TABLE memory_feedback');
    await db.customStatement('PRAGMA user_version = 1');
    await db.close();

    // Act
    db = LocalDatabase(NativeDatabase(file));
    addTearDown(db.close);

    // Assert
    expect((await db.select(db.localRows).get()).single.id, 's1');
    expect(await db.select(db.transfers).get(), isEmpty);
    expect(await db.select(db.audioFiles).get(), isEmpty);
    await db.validateDatabaseSchema();
  });

  test('upgrading from v2 keeps the audio files and adds the pins', () async {
    // Arrange: a version 2 file, which had no pins.
    final dir = Directory.systemTemp.createTempSync('migration_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    var db = LocalDatabase(NativeDatabase(file));
    await db
        .into(db.audioFiles)
        .insert(
          AudioFilesCompanion.insert(
            storyId: 's1',
            path: 'audio/s1.m4a',
            bytes: 3,
            source: 'own',
            createdAt: 1,
          ),
        );
    await db.customStatement('DROP TABLE audio_pins');
    await db.customStatement('DROP TABLE memory_feedback');
    await db.customStatement('PRAGMA user_version = 2');
    await db.close();

    // Act
    db = LocalDatabase(NativeDatabase(file));
    addTearDown(db.close);

    // Assert
    expect((await db.select(db.audioFiles).get()).single.storyId, 's1');
    expect(await db.select(db.audioPins).get(), isEmpty);
    await db.validateDatabaseSchema();
  });

  test('upgrading from v3 keeps the pins and adds the feedback', () async {
    // Arrange: a version 3 file, which had no memory feedback.
    final dir = Directory.systemTemp.createTempSync('migration_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    var db = LocalDatabase(NativeDatabase(file));
    await db
        .into(db.audioPins)
        .insert(
          AudioPinsCompanion.insert(scope: 'all', targetId: '', createdAt: 1),
        );
    await db.customStatement('DROP TABLE memory_feedback');
    await db.customStatement('PRAGMA user_version = 3');
    await db.close();

    // Act
    db = LocalDatabase(NativeDatabase(file));
    addTearDown(db.close);

    // Assert
    expect((await db.select(db.audioPins).get()).single.scope, 'all');
    expect(await db.select(db.memoryFeedbackEntries).get(), isEmpty);
    await db.validateDatabaseSchema();
  });

  test('wipe and a lost family both forget the pins', () async {
    Future<void> pin() => store.database
        .into(store.database.audioPins)
        .insert(
          AudioPinsCompanion.insert(scope: 'all', targetId: '', createdAt: 1),
        );
    Future<int> pins() async =>
        (await store.database.select(store.database.audioPins).get()).length;

    await pin();
    await store.wipe();
    final afterWipe = await pins();
    await pin();
    await store.applyNoSpace();

    expect(afterWipe, 0);
    expect(await pins(), 0);
  });
}
