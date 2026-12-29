import 'dart:async';

import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/sync/outbox_op.dart';
import 'package:family_stories/core/sync/sync_plan.dart';
import 'package:family_stories/core/sync/sync_remote.dart';
import 'package:flutter/foundation.dart';

enum SyncPhase { idle, syncing, offline, failed }

/// What the screens and the tests see.
@immutable
class SyncStatus {
  const SyncStatus(this.phase, {this.refused = 0});
  final SyncPhase phase;

  /// Changes the server refused and the user can retry.
  final int refused;

  @override
  bool operator ==(Object other) =>
      other is SyncStatus && other.phase == phase && other.refused == refused;

  @override
  int get hashCode => Object.hash(phase, refused);
}

/// Counts for analytics. Never ids, names or titles.
typedef SyncReport = void Function(String event, Map<String, Object> data);

/// Keeps the on-device database in step with the server: sends the outbox,
/// then pulls what changed (spec 12). One run at a time.
class SyncEngine {
  SyncEngine({
    required this.store,
    required this.remote,
    required String userId,
    DateTime Function()? clock,
    this.report,
  }) : _clock = clock ?? DateTime.now,
       _ready = store.bindUser(userId);

  final LocalStore store;
  final SyncRemote remote;
  final DateTime Function() _clock;
  final SyncReport? report;

  /// Done once the database belongs to this member.
  final Future<void> _ready;

  final ValueNotifier<SyncStatus> status = ValueNotifier(
    const SyncStatus(SyncPhase.idle),
  );

  final _refused = StreamController<OutboxOp>.broadcast();

  /// Changes the server just refused, to tell the user once.
  Stream<OutboxOp> get refused => _refused.stream;

  final _completed = StreamController<void>.broadcast();

  /// A run that succeeded just ended.
  Stream<void> get completed => _completed.stream;

  Future<AppFailure?>? _running;
  Future<AppFailure?>? _next;
  Timer? _retry;
  bool _disposed = false;

  /// Runs a sync and returns its failure, or null. A call during a run gets
  /// the run after it, so a change made meanwhile is always included.
  Future<AppFailure?> sync() {
    final running = _running;
    if (running == null) return _start();
    return _next ??= running.then((_) {
      _next = null;
      return _start();
    });
  }

  /// Call before reading or writing the store: makes sure it is this
  /// member's and has been filled once. Throws the [AppFailure] when the
  /// first pull fails, so an empty database never looks like "no stories".
  Future<void> loaded() async {
    await _ready;
    if (await store.hasPulled()) return;
    final failure = await sync();
    if (failure != null && !await store.hasPulled()) throw failure;
  }

  Future<AppFailure?> _start() {
    if (_disposed) return Future.value();
    _retry?.cancel();
    return _running = Monitoring.trace(
      MonitoredSpan.syncRun,
      _run,
      failed: (failure) => failure != null,
    ).whenComplete(() => _running = null);
  }

  /// Waits for the current run, then stops for good (sign-out).
  Future<void> dispose() async {
    _disposed = true;
    _retry?.cancel();
    await _running;
    await _refused.close();
    await _completed.close();
  }

  /// Puts a refused change back in the queue as a new change on top of the
  /// server's current version.
  Future<AppFailure?> retryRefused(OutboxOp op) async {
    final current = await store.row(op.rowKind, op.rowId);
    final spaceId = op.payload['space_id'] as String? ?? '';
    await store.dropOp(op);
    await store.change(
      op,
      spaceId: spaceId,
      body: op.type == OpType.storyDelete ? null : {...?current, ...op.payload},
    );
    return await sync();
  }

  Future<AppFailure?> _run() async {
    await _ready;
    final clock = Stopwatch()..start();
    await _setPhase(SyncPhase.syncing);
    AppFailure? failure;
    try {
      await _push();
      final changed = await _pull();
      report?.call('sync_completed', {
        'ms_bucket': _bucket(clock.elapsedMilliseconds, const [
          300,
          1000,
          5000,
        ]),
        'changed_bucket': _bucket(changed, const [0, 10, 100]),
      });
    } on Object catch (error, stackTrace) {
      failure = AppFailure.from(error);
      if (!isOutage(error)) {
        unawaited(Monitoring.captureException(error, stackTrace));
      }
      report?.call('sync_failed', {'kind': '${failure.runtimeType}'});
    }
    await _setPhase(switch (failure) {
      null => SyncPhase.idle,
      NetworkFailure() || TimeoutFailure() => SyncPhase.offline,
      _ => SyncPhase.failed,
    });
    await _scheduleRetry();
    if (failure == null && !_disposed) _completed.add(null);
    return failure;
  }

  Future<void> _setPhase(SyncPhase phase) async {
    if (_disposed) return;
    final refusedCount = (await store.failedOps()).length;
    status.value = SyncStatus(phase, refused: refusedCount);
  }

  /// Sends the queue in order. Order matters: a relationship needs its
  /// people, so a change that must wait holds back the ones behind it.
  Future<void> _push() async {
    for (final op in await store.pendingOps()) {
      // A deferred change waits out its backoff, whatever asked for a sync.
      if (op.nextTryAt?.isAfter(_clock()) ?? false) return;
      try {
        await remote.push(op);
      } on Object catch (error) {
        final failure = AppFailure.from(error);
        final kind = '${failure.runtimeType}';
        var verdict = pushVerdict(failure);
        if (verdict == PushVerdict.retry &&
            op.attempts + 1 >= maxServerAttempts) {
          verdict = PushVerdict.refused;
        }
        switch (verdict) {
          case PushVerdict.offline:
            rethrow;
          case PushVerdict.retry:
            await store.deferOp(
              op,
              _clock().add(retryDelay(op.attempts + 1)),
              kind,
            );
            return;
          case PushVerdict.refused:
            await store.failOp(op, kind);
            report?.call('outbox_op_failed', {
              'kind': op.type.name,
              'reason': kind,
            });
            if (!_refused.isClosed) _refused.add(op);
            continue;
        }
      }
      await store.completeOp(op);
    }
  }

  /// Returns how many rows changed.
  Future<int> _pull() async {
    final startedAt = _clock();
    final space = await remote.mySpace();
    if (space == null) {
      if (_disposed) return 0;
      await store.applyNoSpace();
      return 0;
    }
    final manifest = await remote.manifest(space['id'] as String);
    final fetched = <RowKind, List<PulledRow>>{};
    final gone = <RowKind, Set<String>>{};
    await Future.wait([
      for (final MapEntry(key: kind, value: stamps) in manifest.entries)
        () async {
          final plan = planPull(
            local: await store.stamps(kind),
            manifest: stamps,
          );
          gone[kind] = plan.gone;
          final rows = <PulledRow>[];
          for (final ids in batches(plan.fetch)) {
            for (final body in await remote.fetch(kind, ids)) {
              final id = body['id'] as String;
              rows.add(PulledRow(id: id, stamp: stamps[id] ?? '', body: body));
            }
          }
          fetched[kind] = rows;
        }(),
    ]);
    if (_disposed) return 0;
    await store.applyPull(
      space: space,
      startedAt: startedAt,
      fetched: fetched,
      gone: gone,
    );
    return fetched.values.fold<int>(0, (n, r) => n + r.length) +
        gone.values.fold<int>(0, (n, r) => n + r.length);
  }

  /// A change the server couldn't take yet is tried again on its own.
  /// Coming back online starts a sync from outside.
  Future<void> _scheduleRetry() async {
    if (_disposed) return;
    final waiting = await store.pendingOps();
    if (_disposed || waiting.isEmpty) return;
    final at = waiting.first.nextTryAt;
    var wait = at == null ? Duration.zero : at.difference(_clock());
    // Offline (not deferred): the last step of the backoff is often enough.
    if (wait <= Duration.zero) wait = retryDelay(5);
    _retry = Timer(wait, () => unawaited(sync()));
  }

  static String _bucket(int value, List<int> limits) {
    for (final limit in limits) {
      if (value <= limit) return '<=$limit';
    }
    return '>${limits.last}';
  }
}
