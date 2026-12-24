/// Which downloaded files make room when the storage limit is passed
/// (spec 14). Pure Dart.
library;

/// One file on the phone, as far as eviction cares.
class CachedFile {
  const CachedFile({
    required this.id,
    required this.bytes,
    required this.createdAt,
    this.own = false,
    this.lastPlayedAt,
  });

  final String id;
  final int bytes;

  /// Recorded on this phone: it may be the only copy.
  final bool own;

  /// Milliseconds since epoch.
  final int createdAt;
  final int? lastPlayedAt;
}

class EvictionPlan {
  const EvictionPlan({required this.delete, required this.protectedOverLimit});

  /// Ids to delete, in order.
  final List<String> delete;

  /// Own recordings and kept stories alone pass the limit.
  final bool protectedOverLimit;
}

/// Only downloaded files that aren't [kept] go, the least recently played
/// first (never played: the oldest), until everything fits in [limitBytes].
EvictionPlan planEviction({
  required List<CachedFile> files,
  required Set<String> kept,
  required int limitBytes,
}) {
  final evictable =
      [
        for (final f in files)
          if (!f.own && !kept.contains(f.id)) f,
      ]..sort((a, b) {
        final byUse = (a.lastPlayedAt ?? a.createdAt).compareTo(
          b.lastPlayedAt ?? b.createdAt,
        );
        return byUse != 0 ? byUse : a.id.compareTo(b.id);
      });
  var total = files.fold<int>(0, (sum, f) => sum + f.bytes);
  final protected = total - evictable.fold<int>(0, (s, f) => s + f.bytes);
  final delete = <String>[];
  for (final f in evictable) {
    if (total <= limitBytes) break;
    delete.add(f.id);
    total -= f.bytes;
  }
  return EvictionPlan(
    delete: delete,
    protectedOverLimit: protected > limitBytes,
  );
}
