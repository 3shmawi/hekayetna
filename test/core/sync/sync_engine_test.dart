import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_engine.dart';
import 'package:family_stories/core/sync/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../helpers/sync_fakes.dart';

void main() {
  late TestClock clock;
  late LocalStore store;
  late FakeSyncRemote remote;
  late SyncEngine engine;
  late List<String> events;

  setUp(() {
    clock = TestClock();
    store = memoryStore(clock);
    remote = FakeSyncRemote()..put(RowKind.story, storyRow('s1'));
    events = [];
    engine = SyncEngine(
      store: store,
      remote: remote,
      userId: 'u1',
      clock: clock.call,
      report: (event, _) => events.add(event),
    );
  });

  tearDown(() async {
    await engine.dispose();
    await store.close();
  });

  Future<AppFailure?> sync() {
    clock.advance(const Duration(seconds: 1));
    return engine.sync();
  }

  Future<List<Object?>> titles() async => [
    for (final r in await store.rows(RowKind.story)) r['title'],
  ];

  Future<void> editOffline(String title) => store.change(
    OutboxOp(
      type: OpType.storyUpdate,
      rowKind: RowKind.story,
      rowId: 's1',
      payload: {...storyRow('s1'), 'title': title},
    ),
    spaceId: 'sp',
    body: {...storyRow('s1'), 'title': title},
  );

  test('the first pull fills the phone', () async {
    final failure = await sync();

    expect(failure, isNull);
    expect(await titles(), ['Om Ali']);
    expect(engine.status.value, const SyncStatus(SyncPhase.idle));
    expect(events, ['sync_completed']);
  });

  test('the next pull fetches only what changed', () async {
    remote.put(RowKind.story, storyRow('s2', title: 'Two'));
    await sync();
    remote.fetched.clear();
    remote.put(RowKind.story, storyRow('s2', title: 'Two again'));

    await sync();

    expect(remote.fetched.single.$1, RowKind.story);
    expect(remote.fetched.single.$2, ['s2']);
    expect(await titles(), unorderedEquals(['Om Ali', 'Two again']));
  });

  test('a story the member lost access to disappears (AC-3)', () async {
    await sync();
    remote.remove(RowKind.story, 's1');

    await sync();

    expect(await titles(), isEmpty);
  });

  test('an offline edit is visible at once and sent when online', () async {
    await sync();
    remote.pushError = (_) => const NetworkFailure();
    await editOffline('first');
    await editOffline('second');

    final offline = await sync();

    expect(offline, isA<NetworkFailure>());
    expect(engine.status.value.phase, SyncPhase.offline);
    expect(await titles(), ['second']);
    expect(await store.pendingOps(), hasLength(2));
    expect((await store.pendingOps()).first.attempts, 0);

    remote.pushError = null;
    remote.fetched.clear();
    await sync();

    expect(
      [for (final op in remote.pushed) op.payload['title']],
      ['first', 'second'],
    );
    expect(await store.pendingOps(), isEmpty);
    expect(remote.fetched.single.$2, ['s1']);
    expect(await titles(), ['second']);
  });

  test('a server error waits out its backoff', () async {
    await sync();
    var tries = 0;
    remote.pushError = (_) {
      tries++;
      return const ServerFailure();
    };
    await editOffline('mine');

    await sync();
    await sync(); // 1 s later: still waiting

    expect(tries, 1);
    final op = (await store.pendingOps()).single;
    expect(op.attempts, 1);

    clock.advance(const Duration(seconds: 5));
    await sync();

    expect(tries, 2);
    expect((await store.pendingOps()).single.attempts, 2);
  });

  test('it is given up after $maxServerAttempts server errors', () async {
    await sync();
    remote.pushError = (_) => const ServerFailure();
    final refused = <OutboxOp>[];
    engine.refused.listen(refused.add);
    await editOffline('mine');

    for (var i = 0; i < maxServerAttempts; i++) {
      clock.advance(const Duration(hours: 1));
      await sync();
    }
    await pumpEventQueue();

    expect(await store.pendingOps(), isEmpty);
    expect(await store.failedOps(), hasLength(1));
    expect(refused, hasLength(1));
  });

  test('a refused change restores the server truth and says so once', () async {
    await sync();
    remote.pushError = (_) => const UnauthorizedFailure();
    final refused = <OutboxOp>[];
    engine.refused.listen(refused.add);
    await editOffline('mine');

    await sync();
    await sync();
    await pumpEventQueue();

    expect(await titles(), ['Om Ali']);
    expect(refused, hasLength(1));
    expect(events, contains('outbox_op_failed'));
    expect(engine.status.value.refused, 1);

    remote.pushError = null;
    await engine.retryRefused(refused.single);

    expect(remote.pushed.single.payload['title'], 'mine');
    expect(await store.failedOps(), isEmpty);
    expect(await titles(), ['mine']);
  });

  test('a broken rule in the database is refused at once', () async {
    await sync();
    remote.pushError = (_) =>
        const ServerFailure(PostgrestException(message: 'fk', code: '23503'));
    await editOffline('mine');

    await sync();

    expect(await store.failedOps(), hasLength(1));
    expect(await titles(), ['Om Ali']);
  });

  test('a refused new person disappears from the phone', () async {
    await sync();
    remote.pushError = (_) => const ValidationFailure();
    await store.change(
      OutboxOp(
        type: OpType.personCreate,
        rowKind: RowKind.person,
        rowId: 'p1',
        payload: personRow('p1'),
      ),
      spaceId: 'sp',
      body: personRow('p1'),
    );

    await sync();

    expect(await store.rows(RowKind.person), isEmpty);
  });

  test('syncs asked for during a run share exactly one more run', () async {
    remote.gate = Completer<void>();
    final first = engine.sync();
    final second = engine.sync();
    final third = engine.sync();
    expect(identical(second, third), isTrue);

    remote.gate!.complete();
    remote.gate = null;
    await Future.wait([first, second, third]);

    expect(remote.pulls, 2);
  });

  group('loaded', () {
    test('throws when the first pull fails', () async {
      remote.pullError = const NetworkFailure();

      await expectLater(engine.loaded(), throwsA(isA<NetworkFailure>()));
      expect(events, ['sync_failed']);
    });

    test('does not ask the server again after a pull', () async {
      await engine.loaded();

      await engine.loaded();

      expect(remote.pulls, 1);
    });
  });

  test('no family empties the phone', () async {
    await sync();
    remote.space = null;

    await sync();

    expect(await store.rows(RowKind.story), isEmpty);
    expect(await store.rows(RowKind.space), isEmpty);
  });

  test('dispose leaves no retry timer and runs nothing again', () async {
    await pumpEventQueue(); // the unused engine of setUp settles first
    fakeAsync((async) {
      final local = memoryStore(clock);
      final server = FakeSyncRemote()
        ..pushError = (_) => const NetworkFailure();
      final other = SyncEngine(
        store: local,
        remote: server,
        userId: 'u1',
        clock: clock.call,
      );
      unawaited(
        local.change(
          const OutboxOp(
            type: OpType.storyDelete,
            rowKind: RowKind.story,
            rowId: 's1',
            payload: {},
          ),
          spaceId: 'sp',
        ),
      );
      unawaited(other.sync());
      async.flushMicrotasks();
      expect(async.pendingTimers, hasLength(1));

      unawaited(other.dispose());
      unawaited(other.sync());
      async.flushMicrotasks();

      expect(async.pendingTimers, isEmpty);
      expect(server.pulls, 0);
      unawaited(local.close());
      async.flushMicrotasks();
    });
  });
}
