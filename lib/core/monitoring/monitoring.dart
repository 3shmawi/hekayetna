import 'dart:async';
import 'dart:ui';

import 'package:family_stories/core/config/app_flavor.dart';
import 'package:family_stories/core/config/env.dart';
import 'package:family_stories/core/device/test_device.dart';
import 'package:family_stories/core/monitoring/monitored_span.dart';
import 'package:family_stories/core/monitoring/sentry_privacy.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:family_stories/core/privacy/consent.dart';
import 'package:flutter/widgets.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

export 'package:family_stories/core/monitoring/monitored_span.dart';

/// Crash reporting (Sentry), off until `SENTRY_DSN` is set in the env file
/// and on Google's test devices: then nothing is initialised and errors are
/// only logged to the console.
///
/// The rest of the app only talks to [Monitoring]. What is sent:
/// `sentry_privacy.dart` and docs/security.md → "What monitoring sends".
/// Crash reports don't wait for the usage-data consent (they hold no usage
/// data, core/privacy/consent.dart); performance traces do.
abstract final class Monitoring {
  /// Share of traces kept once the user allowed usage data (spec 18).
  static const tracesSampleRate = 0.2;

  static bool _enabled = false;
  static DateTime? _startedAt;
  static bool _homeReported = false;

  static bool get isEnabled => _enabled;

  static Future<void> run(Future<Widget> Function() appBuilder) async {
    final startedAt = _startedAt = DateTime.now().toUtc();
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      _log(details.exception, details.stack);
    };
    PlatformDispatcher.instance.onError = (error, stackTrace) {
      _log(error, stackTrace);
      return true;
    };
    // Sentry wraps the two handlers above and calls them.
    if (shouldStart(dsn: Env.sentryDsn, testDevice: TestDevice.isTestLab)) {
      await _start();
    }
    runApp(await appBuilder());
    if (_enabled) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_record(MonitoredSpan.appStart, startedAt)),
      );
    }
  }

  /// A DSN that could work, on a real person's device.
  @visibleForTesting
  static bool shouldStart({required String dsn, required bool testDevice}) {
    final uri = Uri.tryParse(dsn);
    return !testDevice &&
        uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isNotEmpty;
  }

  static Future<void> _start() async {
    try {
      await SentryFlutter.init(configure);
      _enabled = true;
    } on Object catch (error) {
      // Never stop the app for its crash reporter.
      debugPrint('Monitoring off: Sentry did not start (${error.runtimeType})');
    }
  }

  /// Every privacy-relevant option, stated even where it is the default.
  @visibleForTesting
  static void configure(SentryFlutterOptions options) {
    options
      ..dsn = Env.sentryDsn
      ..environment = AppFlavor.current.name
      ..sendDefaultPii = false
      ..beforeSend = SentryPrivacy.event
      ..beforeSendTransaction = SentryPrivacy.transaction
      ..beforeBreadcrumb = SentryPrivacy.breadcrumb
      // No pictures of the screen, ever.
      ..attachScreenshot = false
      // Off is the default; stated so an SDK change can't turn it on.
      // ignore: experimental_member_use
      ..attachViewHierarchy = false
      ..reportViewHierarchyIdentifiers = false
      // No automatic breadcrumbs except app lifecycle (screen names come
      // from the navigator observer).
      ..enableAutoNativeBreadcrumbs = false
      ..enableAppLifecycleBreadcrumbs = true
      ..enableWindowMetricBreadcrumbs = false
      ..enableBrightnessChangeBreadcrumbs = false
      ..enableTextScaleChangeBreadcrumbs = false
      ..enableMemoryPressureBreadcrumbs = false
      ..enableUserInteractionBreadcrumbs = false
      ..enablePrintBreadcrumbs = false
      ..recordHttpBreadcrumbs = false
      // No HTTP capture, logs or metrics.
      ..captureFailedRequests = false
      ..captureNativeFailedRequests = false
      ..enableLogs = false
      ..enableMetrics = false
      // Only the app's own spans.
      ..enableAutoPerformanceTracing = false
      ..enableUserInteractionTracing = false
      ..tracesSampler = (_) => sampleRate();
    options.replay
      ..sessionSampleRate = 0
      ..onErrorSampleRate = 0;
  }

  /// Traces say what the app was used for, so they need the usage-data
  /// consent.
  @visibleForTesting
  static double sampleRate() => Consent.analyticsAllowed ? tracesSampleRate : 0;

  static void _log(Object error, StackTrace? stackTrace) =>
      debugPrint('Monitoring: $error\n$stackTrace');

  static Future<void> captureException(
    Object error, [
    StackTrace? stackTrace,
  ]) async {
    _log(error, stackTrace);
    if (!_enabled || isOutage(error)) return;
    try {
      await Sentry.captureException(error, stackTrace: stackTrace);
    } on Object catch (e) {
      debugPrint('Monitoring: report not sent (${e.runtimeType})');
    }
  }

  /// Times [body] as [span]; just runs it when monitoring is off. [failed]
  /// marks a result that is an error without being thrown.
  static Future<T> trace<T>(
    MonitoredSpan span,
    Future<T> Function() body, {
    bool Function(T result)? failed,
  }) => _enabled ? _trace(span, body, failed) : body();

  static Future<T> _trace<T>(
    MonitoredSpan span,
    Future<T> Function() body,
    bool Function(T result)? failed,
  ) async {
    final transaction = Sentry.startTransaction(span.spanName, span.spanName);
    var ok = false;
    try {
      final result = await body();
      ok = !(failed?.call(result) ?? false);
      return result;
    } finally {
      unawaited(
        transaction.finish(
          status: ok ? const SpanStatus.ok() : const SpanStatus.internalError(),
        ),
      );
    }
  }

  /// Home has drawn stories read from the phone's database: the time since
  /// start-up, once per launch.
  static void reportHomeFirstFrame() {
    final startedAt = _startedAt;
    if (!_enabled || _homeReported || startedAt == null) return;
    _homeReported = true;
    unawaited(_record(MonitoredSpan.homeFirstFrame, startedAt));
  }

  static Future<void> _record(MonitoredSpan span, DateTime since) =>
      Sentry.startTransaction(
        span.spanName,
        span.spanName,
        startTimestamp: since,
      ).finish(status: const SpanStatus.ok());

  /// Nobody is identified to crash reporting.
  static Future<void> setUser(String? id) async {}

  /// Screen changes by route name, as breadcrumbs.
  static List<NavigatorObserver> get navigatorObservers => _enabled
      ? [SentryNavigatorObserver(enableAutoTransactions: false)]
      : const [];
}
