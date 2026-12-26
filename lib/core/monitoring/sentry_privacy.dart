import 'package:family_stories/core/backend/backend_errors.dart';
import 'package:family_stories/core/monitoring/monitored_span.dart';
import 'package:family_stories/core/monitoring/scrubber.dart';
import 'package:family_stories/core/network/app_failure.dart';
import 'package:flutter/services.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// What may leave the phone in a crash report or a trace. Everything not
/// named here is removed; if the clean-up itself fails, the event is
/// dropped. Used as Sentry's `beforeSend`, `beforeSendTransaction` and
/// `beforeBreadcrumb`.
///
/// Native crashes (Android and iOS) are written by the native SDKs and do
/// not pass through here: see docs/security.md → "What monitoring sends".
abstract final class SentryPrivacy {
  /// Contexts that describe the app and the device, not the person.
  static const allowedContexts = {
    'app',
    'device',
    'os',
    'runtime',
    'gpu',
    'trace',
  };

  static const allowedTags = <String>{};

  static final _routeName = RegExp(r'^/?[a-z_]{0,40}$');
  static final _step = RegExp(r'^[a-zA-Z]{1,20}$');

  static SentryEvent? event(SentryEvent event, Hint hint) {
    try {
      final throwable = event.throwable as Object?;
      // Outages are not bugs (docs/security.md → "Monitoring: only real
      // bugs"), also the ones Sentry catches by itself.
      if (throwable != null && isOutage(throwable)) return null;
      _common(event);
      final message = event.message;
      if (message != null) {
        event.message = SentryMessage(Scrubber.scrub(message.formatted));
      }
      for (final exception in event.exceptions ?? <SentryException>[]) {
        exception
          // The message of an exception is free text (names, titles, rows):
          // only its kind and a safe code stay. Type and stack trace remain.
          ..value = category((exception.throwable as Object?) ?? throwable)
          ..type = exception.type == null
              ? null
              : Scrubber.scrub(exception.type!);
        final mechanism = exception.mechanism;
        if (mechanism != null) {
          exception.mechanism = Mechanism(
            type: mechanism.type,
            handled: mechanism.handled,
            synthetic: mechanism.synthetic,
          );
        }
        exception.stackTrace = _stack(exception.stackTrace);
      }
      for (final thread in event.threads ?? <SentryThread>[]) {
        thread.stacktrace = _stack(thread.stacktrace);
      }
      return event;
    } on Object {
      return null;
    }
  }

  static SentryTransaction? transaction(
    SentryTransaction transaction,
    Hint hint,
  ) {
    try {
      // Only the app's own four kinds of span.
      if (!MonitoredSpan.names.contains(transaction.transaction)) return null;
      _common(transaction);
      transaction.spans.clear();
      transaction.contexts.trace?.data = null;
      transaction.contexts.trace?.description = null;
      return transaction;
    } on Object {
      return null;
    }
  }

  /// Only screen changes (by route name) and app lifecycle steps.
  static Breadcrumb? breadcrumb(Breadcrumb? crumb, Hint hint) {
    try {
      if (crumb == null) return null;
      final data = crumb.data ?? const <String, dynamic>{};
      final Map<String, dynamic> kept;
      switch (crumb.category) {
        case 'navigation':
          kept = {
            // didPush, didPop, didReplace.
            if (data['state'] case final String v when _step.hasMatch(v))
              'state': v,
            for (final key in const ['from', 'to'])
              if (data[key] case final String v when _routeName.hasMatch(v))
                key: v,
          };
        case 'app.lifecycle':
          kept = {
            if (data['state'] case final String v when _step.hasMatch(v))
              'state': v,
          };
        case _:
          return null;
      }
      return Breadcrumb(
        category: crumb.category,
        type: crumb.type,
        level: crumb.level,
        timestamp: crumb.timestamp,
        data: kept,
      );
    } on Object {
      return null;
    }
  }

  /// A short, fixed description of an error: never its message.
  static String category(Object? error) {
    if (error == null) return 'error';
    final code = switch (error) {
      PlatformException(:final code) => code,
      _ => backendErrorCode(error),
    };
    final kind = switch (AppFailure.from(error)) {
      NetworkFailure() => 'network',
      TimeoutFailure() => 'timeout',
      UnauthorizedFailure() => 'unauthorized',
      ConflictFailure() => 'conflict',
      NotFoundFailure() => 'not_found',
      ValidationFailure() => 'validation',
      ServerFailure() => 'server',
      StorageFullFailure() => 'storage_full',
      AudioFileFailure() => 'audio_file',
      FamilyFailure() => 'family',
      AuthFailure() => 'auth',
      UnknownFailure() => 'unexpected',
    };
    return code != null && RegExp(r'^[A-Za-z0-9_\-]{1,40}$').hasMatch(code)
        ? '$kind ($code)'
        : kind;
  }

  static void _common(SentryEvent event) {
    event
      ..user = null
      ..request = null
      ..serverName = null
      // Deprecated, but whatever a plugin puts there must not be sent.
      // ignore: deprecated_member_use
      ..extra = null
      ..tags = {
        for (final MapEntry(:key, :value)
            in (event.tags ?? const <String, String>{}).entries)
          if (allowedTags.contains(key)) key: Scrubber.scrub(value),
      }
      ..breadcrumbs = [
        for (final crumb in event.breadcrumbs ?? <Breadcrumb>[])
          ?breadcrumb(crumb, Hint()),
      ]
      ..transaction = event.transaction == null
          ? null
          : Scrubber.scrub(event.transaction!);
    event.contexts.removeWhere((key, _) => !allowedContexts.contains(key));
    // "Mohamed's iPhone" is a name; the install hash identifies a person's
    // phone.
    event.contexts.device?.name = null;
    event.contexts.app?.deviceAppHash = null;
    event.contexts.app?.viewNames = null;
  }

  /// The frames rebuilt from the fields that locate code: no variables,
  /// source lines or folders.
  static SentryStackTrace? _stack(SentryStackTrace? trace) => trace == null
      ? null
      : SentryStackTrace(
          frames: [
            for (final frame in trace.frames)
              SentryStackFrame(
                absPath: _codePath(frame.absPath),
                fileName: _codePath(frame.fileName),
                function: frame.function,
                module: frame.module,
                lineNo: frame.lineNo,
                colNo: frame.colNo,
                inApp: frame.inApp,
                package: _codePath(frame.package),
                native: frame.native,
                platform: frame.platform,
                imageAddr: frame.imageAddr,
                symbolAddr: frame.symbolAddr,
                instructionAddr: frame.instructionAddr,
                symbol: frame.symbol,
              ),
          ],
          registers: trace.registers,
          lang: trace.lang,
          snapshot: trace.snapshot,
          // Obfuscated builds are read with these: without them Sentry
          // can't match the uploaded symbols.
          // ignore: invalid_use_of_internal_member
          buildId: trace.buildId,
          // Same reason.
          // ignore: invalid_use_of_internal_member
          baseAddr: trace.baseAddr,
        );

  static String? _codePath(String? path) =>
      path == null || path.startsWith('package:') || path.startsWith('dart:')
      ? path
      : path.split(RegExp(r'[/\\]')).last;
}
