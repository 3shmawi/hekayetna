import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

/// The words a scheduled reminder shows.
@immutable
class ReminderText {
  const ReminderText({
    required this.title,
    required this.body,
    required this.channelName,
    required this.channelDescription,
  });

  final String title;
  final String body;

  /// Android shows these in the system settings.
  final String channelName;
  final String channelDescription;
}

/// The device's reminders, behind an interface so tests use a fake. Every
/// method may throw: callers catch, and report without personal data.
abstract interface class Notifications {
  /// Sets the plugin up (asking nothing) and hears taps while the app runs.
  Future<void> init(void Function(String payload) onTap);

  /// The payload of the reminder that started the app, if one did.
  Future<String?> launchPayload();

  /// Whether the system lets the app notify; null when it can't be known.
  Future<bool?> enabled();

  /// Shows the system's permission question; true when allowed.
  Future<bool> requestPermission();

  /// The app's notification page in the system settings.
  Future<void> openSettings();

  /// The device's IANA time zone name.
  Future<String> timeZone();

  /// Ids still waiting to be shown.
  Future<Set<int>> pendingIds();

  /// Removes a reminder, waiting or already on screen.
  Future<void> cancel(int id);

  Future<void> schedule({
    required int id,
    required tz.TZDateTime at,
    required ReminderText text,
    required String payload,
  });
}

/// Used where no reminder may be scheduled (demo mode).
class NoNotifications implements Notifications {
  const NoNotifications();

  @override
  Future<void> init(void Function(String payload) onTap) async {}
  @override
  Future<String?> launchPayload() async => null;
  @override
  Future<bool?> enabled() async => null;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<void> openSettings() async {}
  @override
  Future<String> timeZone() async => 'UTC';
  @override
  Future<Set<int>> pendingIds() async => const {};
  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> schedule({
    required int id,
    required tz.TZDateTime at,
    required ReminderText text,
    required String payload,
  }) async {}
}
