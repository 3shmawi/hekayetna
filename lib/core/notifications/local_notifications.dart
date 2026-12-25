import 'package:family_stories/core/notifications/notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;

/// [Notifications] on flutter_local_notifications (22.3.3). Reminders use
/// inexact alarms, so no exact-alarm permission is needed.
class LocalNotifications implements Notifications {
  LocalNotifications([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Android: android/app/src/main/res/drawable/ic_stat_reminder.xml, kept
  /// from resource shrinking by res/raw/keep.xml.
  static const icon = 'ic_stat_reminder';
  static const _channelId = 'reminders';

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> init(void Function(String payload) onTap) async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(icon),
        // Asking is left to the app, at the right moment (spec 15).
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null) onTap(payload);
      },
    );
  }

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse?.payload;
  }

  @override
  Future<bool?> enabled() async => switch (defaultTargetPlatform) {
    TargetPlatform.android => await _android?.areNotificationsEnabled(),
    TargetPlatform.iOS => (await _ios?.checkPermissions())?.isEnabled,
    _ => null,
  };

  @override
  Future<bool> requestPermission() async => switch (defaultTargetPlatform) {
    TargetPlatform.android =>
      await _android?.requestNotificationsPermission() ?? false,
    TargetPlatform.iOS =>
      await _ios?.requestPermissions(alert: true, sound: true) ?? false,
    _ => false,
  };

  @override
  Future<void> openSettings() async {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        await _android?.openAppNotificationSettings();
      case TargetPlatform.iOS:
        await _ios?.openAppNotificationSettings();
      case _:
        break;
    }
  }

  @override
  Future<String> timeZone() async =>
      (await FlutterTimezone.getLocalTimezone()).identifier;

  @override
  Future<Set<int>> pendingIds() async => {
    for (final p in await _plugin.pendingNotificationRequests()) p.id,
  };

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> schedule({
    required int id,
    required tz.TZDateTime at,
    required ReminderText text,
    required String payload,
  }) => _plugin.zonedSchedule(
    id: id,
    title: text.title,
    body: text.body,
    scheduledDate: at,
    payload: payload,
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        text.channelName,
        channelDescription: text.channelDescription,
      ),
      iOS: const DarwinNotificationDetails(),
    ),
  );
}
