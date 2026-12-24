import 'package:family_stories/core/media/download_plan.dart';
import 'package:family_stories/core/network/connectivity.dart';
import 'package:flutter_test/flutter_test.dart';

DownloadCandidate c(String id, int day, {int bytes = 10, bool kept = false}) =>
    DownloadCandidate(
      id: id,
      createdAt: DateTime.utc(2026, 1, day),
      bytes: bytes,
      kept: kept,
    );

List<String> plan(
  List<DownloadCandidate> candidates, {
  DownloadPolicy policy = DownloadPolicy.wifi,
  ConnectionKind connection = ConnectionKind.wifi,
  int used = 0,
  int limit = 1000,
  int cap = 100,
}) => planDownloads(
  candidates: candidates,
  policy: policy,
  connection: connection,
  usedBytes: used,
  limitBytes: limit,
  runCap: cap,
);

void main() {
  for (final (policy, connection, allowed) in [
    (DownloadPolicy.wifi, ConnectionKind.wifi, true),
    (DownloadPolicy.wifi, ConnectionKind.mobile, false),
    (DownloadPolicy.wifi, ConnectionKind.none, false),
    (DownloadPolicy.wifiAndMobile, ConnectionKind.mobile, true),
    (DownloadPolicy.wifiAndMobile, ConnectionKind.none, false),
    (DownloadPolicy.never, ConnectionKind.wifi, false),
  ]) {
    test('${policy.name} on ${connection.name}: $allowed', () {
      expect(
        plan([c('a', 1, kept: true)], policy: policy, connection: connection),
        allowed ? ['a'] : isEmpty,
      );
    });
  }

  test('newest first, kept ahead of the rest', () {
    expect(plan([c('a', 1), c('b', 3), c('k', 2, kept: true)]), [
      'k',
      'b',
      'a',
    ]);
  });

  test('the run cap holds others, not kept ones', () {
    expect(
      plan([
        c('k', 1, bytes: 90, kept: true),
        c('a', 3, bytes: 60),
        c('b', 2, bytes: 40),
        c('d', 1),
      ]),
      ['k', 'a', 'b'],
    );
  });

  test('others never pass the storage limit; kept ones may', () {
    expect(
      plan(
        [c('k', 1, bytes: 50, kept: true), c('a', 2), c('b', 1, bytes: 1)],
        used: 90,
        limit: 100,
      ),
      ['k'],
    );
    expect(plan([c('a', 1)], used: 90, limit: 100), ['a']);
  });

  test('the estimate is 48 kbps', () {
    expect(estimatedAudioBytes(1200), 7200000);
    expect(autoDownloadRunCap, 100000000);
  });
}
