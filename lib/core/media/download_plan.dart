/// Which stories download by themselves after a sync (spec 14). Pure Dart.
library;

import 'package:family_stories/core/network/connectivity.dart';

/// "Download automatically" in Settings › Storage.
enum DownloadPolicy {
  wifi,
  wifiAndMobile,
  never;

  bool allows(ConnectionKind connection) => switch (this) {
    DownloadPolicy.never => false,
    DownloadPolicy.wifi => connection == ConnectionKind.wifi,
    DownloadPolicy.wifiAndMobile => connection != ConnectionKind.none,
  };
}

/// The storage limit choices.
enum StorageLimit {
  mb500(500 * 1000 * 1000),
  gb1(1000 * 1000 * 1000),
  gb2(2 * 1000 * 1000 * 1000),
  gb5(5 * 1000 * 1000 * 1000);

  const StorageLimit(this.bytes);
  final int bytes;
}

/// What one run may download without being asked, kept stories aside.
const int autoDownloadRunCap = 100 * 1000 * 1000;

/// The size of a story of [seconds] at 48 kbps (spec 13). A WAV fallback is
/// bigger; the real size is known once it is on the phone.
int estimatedAudioBytes(int seconds) => seconds * 48000 ~/ 8;

class DownloadCandidate {
  const DownloadCandidate({
    required this.id,
    required this.createdAt,
    required this.bytes,
    this.kept = false,
  });

  final String id;
  final DateTime createdAt;

  /// Estimated.
  final int bytes;
  final bool kept;
}

/// The ids to download, in order: kept stories first, then the others, newest
/// first in both. Kept ones are only held back by [policy]; the others also
/// stay within [runCap] and never push the phone past [limitBytes]
/// ([usedBytes] is what is already there or on its way).
List<String> planDownloads({
  required List<DownloadCandidate> candidates,
  required DownloadPolicy policy,
  required ConnectionKind connection,
  required int usedBytes,
  required int limitBytes,
  int runCap = autoDownloadRunCap,
}) {
  if (!policy.allows(connection)) return const [];
  final newest = [...candidates]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  final plan = <String>[];
  var used = usedBytes;
  for (final c in newest.where((c) => c.kept)) {
    plan.add(c.id);
    used += c.bytes;
  }
  var run = 0;
  for (final c in newest.where((c) => !c.kept)) {
    if (run + c.bytes > runCap || used + c.bytes > limitBytes) continue;
    plan.add(c.id);
    run += c.bytes;
    used += c.bytes;
  }
  return plan;
}
