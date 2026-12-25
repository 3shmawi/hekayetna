import 'package:family_stories/core/local_db/local_store.dart';

/// What a queued change asks the server to do. Every one is safe to repeat.
enum OpType {
  storyUpdate,
  storyDelete,
  personCreate,
  personUpdate,
  relationshipCreate,
  relationshipConfirm,
}

/// One change made on this phone, waiting for (or refused by) the server.
class OutboxOp {
  const OutboxOp({
    required this.type,
    required this.rowKind,
    required this.rowId,
    required this.payload,
    this.seq = 0,
    this.attempts = 0,
    this.nextTryAt,
  });

  /// Place in the queue; 0 until it is stored.
  final int seq;
  final OpType type;
  final RowKind rowKind;
  final String rowId;

  /// The whole row as this phone wants it.
  final JsonMap payload;
  final int attempts;
  final DateTime? nextTryAt;
}
