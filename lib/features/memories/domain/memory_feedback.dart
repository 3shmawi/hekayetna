import 'package:family_stories/features/memories/domain/memory.dart';
import 'package:flutter/foundation.dart';

/// How long "Fewer like this" lasts.
const kFewerFor = Duration(days: 90);

/// What the member asked not to see (kept on this phone).
@immutable
class MemoryFeedback {
  const MemoryFeedback({this.hidden = const {}, this.fewer = const {}});

  /// [Memory.key]s that never come back.
  final Set<String> hidden;

  /// When "Fewer like this" was last chosen for a kind.
  final Map<MemoryKind, DateTime> fewer;

  bool isFewer(MemoryKind kind, DateTime day) {
    final at = fewer[kind];
    return at != null && day.difference(at) < kFewerFor;
  }
}
