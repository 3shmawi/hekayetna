import 'package:family_stories/core/backend/backend_errors.dart';
import 'package:family_stories/core/local_db/local_store.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/sync/outbox_op.dart';

/// The server side of a sync. Implementations throw; the engine decides
/// what an error means with [pushVerdict].
abstract class SyncRemote {
  /// The member's family, or null when they have none.
  Future<JsonMap?> mySpace();

  /// id → stamp of every row this member can see, for each synced kind.
  Future<Map<RowKind, Map<String, String>>> manifest(String spaceId);

  /// The rows with these [ids] that the member may see, join rows included.
  Future<List<JsonMap>> fetch(RowKind kind, List<String> ids);

  /// Sends one queued change. Repeating a change that already arrived must
  /// succeed.
  Future<void> push(OutboxOp op);
}

/// What the outbox does after a failed push.
enum PushVerdict {
  /// No connection: stop, nothing else will work either.
  offline,

  /// The server had a problem: try this change again later.
  retry,

  /// The server refused the change: it will never be accepted as it is.
  refused,
}

PushVerdict pushVerdict(AppFailure failure) => switch (failure) {
  NetworkFailure() || TimeoutFailure() => PushVerdict.offline,
  ServerFailure(:final cause) when backendRefusedData(cause) =>
    PushVerdict.refused,
  ServerFailure() || UnknownFailure() => PushVerdict.retry,
  _ => PushVerdict.refused,
};
