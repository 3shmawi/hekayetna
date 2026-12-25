import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const dsn = 'https://abc@o1.ingest.sentry.io/2';

  test('starts only with a usable DSN on a real device', () {
    expect(Monitoring.shouldStart(dsn: dsn, testDevice: false), isTrue);
    expect(Monitoring.shouldStart(dsn: dsn, testDevice: true), isFalse);
    for (final bad in [
      '',
      'not a dsn',
      'http://abc@o1.ingest.sentry.io/2',
      'https://o1.ingest.sentry.io/2',
      'https://abc@/2',
      '::::',
    ]) {
      expect(
        Monitoring.shouldStart(dsn: bad, testDevice: false),
        isFalse,
        reason: bad,
      );
    }
  });

  test('off: trace only runs the work, nothing else happens', () async {
    expect(Monitoring.isEnabled, isFalse);
    expect(Monitoring.navigatorObservers, isEmpty);
    expect(await Monitoring.trace(MonitoredSpan.syncRun, () async => 7), 7);
    await expectLater(
      Monitoring.trace<void>(
        MonitoredSpan.sendUpload,
        () async => throw StateError('x'),
      ),
      throwsStateError,
    );
    Monitoring.reportHomeFirstFrame();
    await Monitoring.captureException(StateError('x'), StackTrace.current);
  });
}
