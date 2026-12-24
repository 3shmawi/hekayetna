/// The rules of a sync, without any I/O (spec 12, section 3).
library;

/// What one pull has to do for one kind of row.
class PullPlan {
  const PullPlan({required this.fetch, required this.gone});

  /// New or changed on the server.
  final List<String> fetch;

  /// Deleted, or no longer shared with this member.
  final Set<String> gone;
}

/// Compares the stored stamps with the manifest's. Stamps are compared for
/// equality only, so no clock is trusted.
PullPlan planPull({
  required Map<String, String> local,
  required Map<String, String> manifest,
}) => PullPlan(
  fetch: [
    for (final MapEntry(key: id, value: stamp) in manifest.entries)
      if (local[id] != stamp) id,
  ],
  gone: local.keys.toSet().difference(manifest.keys.toSet()),
);

/// Splits [items] into batches of at most [size].
List<List<T>> batches<T>(List<T> items, {int size = 100}) => [
  for (var i = 0; i < items.length; i += size)
    items.sublist(i, i + size > items.length ? items.length : i + size),
];

const _delays = [
  Duration(seconds: 2),
  Duration(seconds: 10),
  Duration(minutes: 1),
  Duration(minutes: 5),
  Duration(minutes: 15),
];

/// How long to wait after the [attempts]th failed try (1 = the first).
Duration retryDelay(int attempts) =>
    _delays[(attempts - 1).clamp(0, _delays.length - 1)];

/// After this many tries a change that keeps failing on the server's side
/// stops blocking the ones behind it. Being offline never counts.
const maxServerAttempts = 10;
