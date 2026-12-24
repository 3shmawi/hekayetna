import 'dart:async';

import 'package:family_stories/core/notifications/notifications.dart';
import 'package:timezone/timezone.dart' as tz;

typedef Scheduled = ({
  int id,
  tz.TZDateTime at,
  ReminderText text,
  String payload,
});

/// Records what would reach the device. [log] is every call in order.
class FakeNotifications implements Notifications {
  FakeNotifications({
    this.allowed = false,
    this.grant = true,
    this.launch,
    this.zone = 'Africa/Cairo',
  });

  bool? allowed;
  bool grant;
  String? launch;
  String zone;
  bool throwOnSchedule = false;

  /// Completes to let a schedule call return (to test interleaving).
  Completer<void>? gate;

  final Map<int, Scheduled> pending = {};
  final List<String> log = [];
  int asked = 0;
  int openedSettings = 0;
  int launchReads = 0;
  void Function(String payload)? tap;

  @override
  Future<void> init(void Function(String payload) onTap) async {
    log.add('init');
    tap = onTap;
  }

  @override
  Future<String?> launchPayload() async {
    launchReads++;
    return launch;
  }

  @override
  Future<bool?> enabled() async => allowed;

  @override
  Future<bool> requestPermission() async {
    asked++;
    if (grant) allowed = true;
    return grant;
  }

  @override
  Future<void> openSettings() async => openedSettings++;

  @override
  Future<String> timeZone() async => zone;

  @override
  Future<Set<int>> pendingIds() async => pending.keys.toSet();

  @override
  Future<void> cancel(int id) async {
    log.add('cancel $id');
    pending.remove(id);
  }

  @override
  Future<void> schedule({
    required int id,
    required tz.TZDateTime at,
    required ReminderText text,
    required String payload,
  }) async {
    if (throwOnSchedule) throw StateError('no');
    log.add('schedule $payload');
    await gate?.future;
    pending[id] = (id: id, at: at, text: text, payload: payload);
  }
}
