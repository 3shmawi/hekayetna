// Only the SDK can build a transaction, so a test uses its internal tracer.
// ignore_for_file: invalid_use_of_internal_member
// ignore_for_file: depend_on_referenced_packages

import 'dart:async';
import 'dart:io';

import 'package:family_stories/core/monitoring/monitoring.dart';
import 'package:family_stories/core/monitoring/sentry_privacy.dart';
import 'package:family_stories/core/privacy/consent.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry/src/sentry_tracer.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _BrokenFrames extends SentryStackTrace {
  _BrokenFrames() : super(frames: const []);

  @override
  List<SentryStackFrame> get frames => throw StateError('broken');
}

void main() {
  const secrets = [
    'Sara',
    'سارة',
    'token',
    'alexandria',
    'Mohamed',
    '/data/',
    'example.com',
  ];

  SentryEvent hostile(Object throwable) =>
      SentryEvent(
          throwable: throwable,
          message: SentryMessage('story "Sara in alexandria" سارة'),
          user: SentryUser(
            id: 'u1',
            email: 'sara@example.com',
            ipAddress: '1.2.3.4',
          ),
          request: SentryRequest(
            url: 'https://x.example.com/a?token=abc',
            data: {'name': 'Sara'},
            headers: {'Authorization': 'Bearer abc'},
          ),
          serverName: 'Mohamed',
          // The deprecated field must be cleared too.
          // ignore: deprecated_member_use
          extra: {'title': 'Sara'},
          tags: {'family': 'Sara'},
          transaction: '/data/user/0/Sara',
          breadcrumbs: [
            Breadcrumb(category: 'console', message: 'Sara typed سارة'),
            Breadcrumb(
              category: 'http',
              data: {'url': 'https://x.example.com'},
            ),
            Breadcrumb(
              category: 'navigation',
              data: {
                'state': 'didPush',
                'from': '/',
                'to': 'story',
                'to_arguments': {'title': 'Sara'},
              },
            ),
            Breadcrumb(category: 'navigation', data: {'to': '/story/Sara-1'}),
            Breadcrumb(category: 'app.lifecycle', data: {'state': 'resumed'}),
          ],
          exceptions: [
            SentryException(
              type: 'PostgrestException',
              value: 'Key (name)=(Sara) already exists',
              throwable: throwable,
              mechanism: Mechanism(type: 'generic', description: 'Sara'),
              stackTrace: SentryStackTrace(
                frames: [
                  SentryStackFrame(
                    absPath: '/data/user/0/Sara/a.dart',
                    fileName: 'package:family_stories/a.dart',
                    function: 'save',
                    lineNo: 3,
                    contextLine: 'final name = "Sara";',
                    vars: {'name': 'Sara'},
                  ),
                ],
              ),
            ),
          ],
        )
        ..contexts['flutter_error_details'] = {'information': 'Text("Sara")'}
        ..contexts['view_hierarchy'] = 'Sara'
        ..contexts.device = SentryDevice(name: "Mohamed's iPhone", model: 'x')
        ..contexts.app = SentryApp(deviceAppHash: 'Mohamed', version: '1.0.0');

  String json(SentryEvent e) => e.toJson().toString();

  test('an event keeps its type and stack, nothing personal', () {
    final out = SentryPrivacy.event(
      hostile(
        const PostgrestException(
          message: 'Key (name)=(Sara) already exists',
          code: '23505',
        ),
      ),
      Hint(),
    )!;
    final text = json(out);
    for (final secret in secrets) {
      expect(text, isNot(contains(secret)), reason: secret);
    }
    expect(out.exceptions!.single.value, 'server (23505)');
    expect(out.exceptions!.single.type, 'PostgrestException');
    final frame = out.exceptions!.single.stackTrace!.frames.single;
    expect(frame.function, 'save');
    expect(frame.fileName, 'package:family_stories/a.dart');
    expect(frame.absPath, 'a.dart');
    expect(out.breadcrumbs!.map((b) => b.data), [
      {'state': 'didPush', 'from': '/', 'to': 'story'},
      <String, dynamic>{},
      {'state': 'resumed'},
    ]);
    expect(out.contexts.keys, isNot(contains('flutter_error_details')));
    expect(out.contexts.device!.model, 'x');
  });

  test('the category never carries the message', () {
    expect(SentryPrivacy.category(StateError('Sara')), 'unexpected');
    expect(
      SentryPrivacy.category(const FileSystemException('x', '/data/Sara')),
      'unexpected',
    );
    expect(
      SentryPrivacy.category(PlatformException(code: 'سارة علي')),
      'unexpected',
    );
    expect(SentryPrivacy.category(null), 'error');
  });

  test('outages are dropped', () {
    for (final outage in [
      const SocketException('no network'),
      TimeoutException('slow'),
      const StorageException('down', statusCode: '503'),
    ]) {
      expect(
        SentryPrivacy.event(SentryEvent(throwable: outage), Hint()),
        isNull,
      );
    }
  });

  test('when the clean-up throws, the event is dropped', () {
    final event = SentryEvent(
      exceptions: [
        SentryException(type: 't', value: 'v', stackTrace: _BrokenFrames()),
      ],
    );
    expect(SentryPrivacy.event(event, Hint()), isNull);
  });

  test('breadcrumbs: only screen names and lifecycle', () {
    expect(SentryPrivacy.breadcrumb(null, Hint()), isNull);
    expect(
      SentryPrivacy.breadcrumb(Breadcrumb(message: 'Sara'), Hint()),
      isNull,
    );
    final kept = SentryPrivacy.breadcrumb(
      Breadcrumb(category: 'navigation', message: 'Sara', data: {'to': 'سارة'}),
      Hint(),
    )!;
    expect(kept.message, isNull);
    expect(kept.data, isEmpty);
  });

  test("only the app's own spans are sent, without ids or values", () async {
    final hub = Hub(
      SentryOptions(dsn: 'https://k@o0.ingest.sentry.io/1')
        ..tracesSampleRate = 1,
    );
    SentryTransaction make(String name) {
      final tracer = hub.startTransaction(name, name) as SentryTracer
        ..setData('story_id', 'Sara');
      // The receiver is needed again below.
      // ignore: cascade_invocations
      tracer.startChild('db', description: 'select Sara');
      return SentryTransaction(tracer)..user = SentryUser(id: 'Sara');
    }

    expect(SentryPrivacy.transaction(make('/story/Sara'), Hint()), isNull);
    final sent = SentryPrivacy.transaction(make('sync_run'), Hint())!;
    expect(sent.spans, isEmpty);
    expect(json(sent), isNot(contains('Sara')));
    await hub.close();
  });

  test('options: no pictures, no PII, no automatic capture', () {
    final options = SentryFlutterOptions();
    Monitoring.configure(options);
    expect(options.sendDefaultPii, isFalse);
    expect(options.attachScreenshot, isFalse);
    // The option under test is experimental in the SDK.
    // ignore: experimental_member_use
    expect(options.attachViewHierarchy, isFalse);
    expect(options.replay.sessionSampleRate, 0);
    expect(options.replay.onErrorSampleRate, 0);
    expect(options.enableAutoNativeBreadcrumbs, isFalse);
    expect(options.enableUserInteractionBreadcrumbs, isFalse);
    expect(options.enablePrintBreadcrumbs, isFalse);
    expect(options.recordHttpBreadcrumbs, isFalse);
    expect(options.captureFailedRequests, isFalse);
    expect(options.enableAutoPerformanceTracing, isFalse);
    expect(options.beforeSend, isNotNull);
    expect(options.beforeSendTransaction, isNotNull);
    expect(options.beforeBreadcrumb, isNotNull);
  });

  test('traces are sampled only with the usage-data consent', () async {
    SharedPreferences.setMockInitialValues({});
    await Consent.load();
    expect(Monitoring.sampleRate(), 0);
    await Consent.set(ConsentChoice.granted);
    expect(Monitoring.sampleRate(), 0.2);
    await Consent.set(ConsentChoice.denied);
    expect(Monitoring.sampleRate(), 0);
  });
}
